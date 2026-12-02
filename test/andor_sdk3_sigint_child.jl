# Run by andor_sdk3.jl in a child Julia process (`--threads=1,1`: the main task on the interactive thread, a second thread
# for a task that holds a lock), so that this process's signal setting and any late signal stay here: one real SIGINT
# sent to this process right after the effect of each library call that transfers ownership (`AT_InitialiseLibrary`,
# `AT_Open`, `AT_Close`, `AT_FinaliseLibrary`), against the recording fake of `atcore`. The interrupt reaches the driver
# exactly where Ctrl-C would: after the library's side effect and before the driver's record of it. It prints one line per
# check, `CHECK<TAB><label><TAB>true|false`, and `DONE` once every check has run. Unix only (`kill`). The checks that
# follow each interrupt are that it arrives as an `InterruptException`, and that the driver's records and the library's
# state agree afterwards: nothing open, the library finalized, no violation.
# Then, with the signal sent just before a call that is made to fail, in every deferral whose body can fail: the
# interrupt waits for the end of the deferral, and the failure travels with it (`current_exceptions()` lists it beneath
# the interrupt), and no lock is left held (`AT_InitialiseLibrary`, `AT_Open`, a probe's close, the finalize, `abort`'s
# stop, the stop of a frame in `capture`, `shutdown`'s stop). Last, without a clock: a holder on the second thread waits
# until the task under test is queued behind it, sends the signal, and holds until that task has the interrupt (the
# undoing of a failed `initialize`, and `shutdown`, each waiting for the registry), and one that holds the lock of the
# buffers the library may still use while a failed stop has to publish its state.

using MicroscopeControl, Test

Base.exit_on_sigint(false)                       # a script exits at SIGINT unless told otherwise

include(joinpath(@__DIR__, "andor_sdk3_fake.jl"))
using .AndorSDK3Fake
const AS = MicroscopeControl.HardwareImplementations.AndorSDK3

check(label, ok) = (println("CHECK\t", label, "\t", ok === true); flush(stdout); nothing)
caught(f) = try
    f()
    nothing
catch e
    e
end

# The signal Ctrl-C sends, to this process: Julia's signal thread takes it and has it thrown on thread 1 at a
# safepoint where interrupts are not deferred.
sigint() = ccall(:kill, Cint, (Cint, Cint), getpid(), 2)
"Wait `seconds` at safepoints, in Julia code: where interrupts are enabled, an interrupt ends the wait early."
function spin(seconds)
    t0 = time()
    while time() - t0 < seconds
        GC.safepoint()
    end
end
# Julia forces an interrupt through the deferral when SIGINTs come quickly (each adds weight that decays over about a
# second), so the checks wait between them.
cooldown() = sleep(2.0)

# A fake that sends one SIGINT right after the effect of the first `target` call, once the test arms it, and waits
# long enough in Julia code for the signal to be taken. A driver that has deferred Ctrl-C around the call and its record
# gets the interrupt when that deferral ends; one that has not gets it inside the wait, before it has recorded anything.
mutable struct Armed
    target::Symbol
    feature::Union{Nothing,String}
    fired::Bool
end
function interrupting(cameras...)
    fake = FakeAtCore(cameras...)
    armed = Armed(:none, nothing, false)
    fake.after_hook = name -> begin
        if name === armed.target && !armed.fired
            armed.fired = true
            sigint()
            spin(0.5)
        end
    end
    return fake, armed
end

# A fake that sends one SIGINT just before the first `target` call, once the test arms it, and waits in Julia code for it
# to be taken. The call then runs inside the driver's deferral, which holds the interrupt back until the call has answered
# (here with an injected failure): a driver that does not defer gets the interrupt at once, inside the wait.
function interrupting_before(cameras...)
    fake = FakeAtCore(cameras...)
    armed = Armed(:none, nothing, false)
    fake.hook = call -> if call.name === armed.target && (armed.feature === nothing || call.feature == armed.feature) &&
                           !armed.fired
        armed.fired = true
        sigint()
        spin(0.5)
    end
    return fake, armed
end

# Whether the library's failure of `call` is among what an exception, or a step of a list of them, reports.
holds(x, call) = x isa AS.AndorSDK3Error ? x.call == call :
                 x isa AS.AndorSDK3ShutdownError ? holds(x.failures, call) :
                 x isa Pair ? holds(last(x), call) :
                 x isa AbstractVector ? any(y -> holds(y, call), x) : false
# What `f` threw, and the exceptions Julia holds for it, oldest first: the failures that came with the error travel there.
function thrown(f)
    try
        f()
        return (nothing, Any[])
    catch e
        return (e, Any[x.exception for x in current_exceptions()])
    end
end
# No lock of the driver is left held by the task that returned from an operation.
free(camera) = !islocked(AS.REGISTRY_LOCK) && !islocked(camera.lock)

consistent(fake) = !fake.initialised && all(!c.open for c in fake.cameras) && isempty(AS.open_handles(fake)) &&
                   violations(fake) == String[]

# Whether the tasks queued on `l` include one: what the holder below waits for (no public call says so).
queued(l::ReentrantLock) = (c = l.cond_wait; @lock c.lock !isempty(c.waitq))

# A task on the other thread that takes the registry, says so (`holding`), waits until the main task is queued behind it,
# sends the real SIGINT, and keeps the registry until the main task has the interrupt and says so (`release`). The wait
# for it is bounded, and the task's value says whether the caller released it (`:ok`) or the bound did (`:timed_out`): a
# caller that waits for the registry again after it has the interrupt is held until the bound.
function holding_registry(holding, release::Threads.Atomic{Bool})
    return Threads.@spawn :default begin
        Threads.threadid() == 1 && error("the holder must not share the main task's thread")
        @lock AS.REGISTRY_LOCK begin
            notify(holding)
            while !queued(AS.REGISTRY_LOCK)
                sleep(0.001)
            end
            sigint()
            timedwait(() -> release[], 10.0; pollint = 0.001)
        end
    end
end

function main()
    # initialize, the library initialised and the interrupt arriving before the count is taken
    fake, armed = interrupting(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    armed.target = :AT_InitialiseLibrary
    e = caught(() -> initialize(camera))
    check("SIGINT after AT_InitialiseLibrary: initialize throws InterruptException", e isa InterruptException)
    check("SIGINT after AT_InitialiseLibrary: the library is finalized again, nothing held",
          consistent(fake) && !camera.library_held && camera.phase === :closed)
    cooldown()

    # initialize, the camera opened and the interrupt arriving before the handle is recorded as the camera's
    fake, armed = interrupting(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    armed.target = :AT_Open
    e = caught(() -> initialize(camera))
    check("SIGINT after AT_Open: initialize throws InterruptException", e isa InterruptException)
    check("SIGINT after AT_Open: the camera is closed again and the library finalized",
          consistent(fake) && camera.phase === :closed && camera.handle == -1)
    cooldown()

    # initialize, a camera looked at and closed (the probe of the one that is not wanted)
    fake, armed = interrupting(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
    camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
    armed.target = :AT_Close
    e = caught(() -> initialize(camera))
    check("SIGINT after AT_Close of a probe: initialize throws InterruptException", e isa InterruptException)
    check("SIGINT after AT_Close of a probe: everything closed and the library finalized",
          consistent(fake) && camera.phase === :closed)
    cooldown()

    # list_cameras, the camera opened and the interrupt arriving before the probe is recorded
    fake, armed = interrupting(zyla_camera())
    armed.target = :AT_Open
    e = caught(() -> AS.list_cameras(fake))
    check("SIGINT after AT_Open in list_cameras: it throws InterruptException", e isa InterruptException)
    check("SIGINT after AT_Open in list_cameras: the probe is closed and the library finalized", consistent(fake))
    cooldown()

    # shutdown, the camera closed and the interrupt arriving before the driver has forgotten the handle
    fake, armed = interrupting(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    armed.target = :AT_Close
    e = caught(() -> shutdown(camera))
    check("SIGINT after AT_Close in shutdown: it throws InterruptException", e isa InterruptException)
    check("SIGINT after AT_Close in shutdown: closed, forgotten, library finalized",
          consistent(fake) && camera.phase === :closed && camera.handle == -1 && !camera.library_held)
    cooldown()

    # shutdown, the library finalized and the interrupt arriving before the driver has recorded it
    fake, armed = interrupting(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    armed.target = :AT_FinaliseLibrary
    e = caught(() -> shutdown(camera))
    check("SIGINT after AT_FinaliseLibrary: shutdown throws InterruptException", e isa InterruptException)
    check("SIGINT after AT_FinaliseLibrary: the record says the library is down",
          consistent(fake) && camera.phase === :closed && !AS.LIBRARY[fake].up)
    # and a later initialize starts the library again, rather than believing it is up
    fake.after_hook = nothing
    initialize(camera)
    check("after that, initialize starts the library again and works", camera.phase === :idle && fake.initialised)
    shutdown(camera)
    check("... and shutdown leaves nothing", consistent(fake))

    cooldown()

    # list_cameras, the library finalized and the interrupt arriving before the driver's record of it
    fake, armed = interrupting(zyla_camera())
    armed.target = :AT_FinaliseLibrary
    e = caught(() -> AS.list_cameras(fake))
    check("SIGINT after AT_FinaliseLibrary in list_cameras: it throws InterruptException", e isa InterruptException)
    check("SIGINT after AT_FinaliseLibrary in list_cameras: the record says the library is down",
          consistent(fake) && !AS.LIBRARY[fake].up)
    cooldown()

    # the close of a camera's own handle, called on its own: the handle is forgotten in the same step as the close
    fake, armed = interrupting(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    armed.target = :AT_Close
    e = caught(() -> AS.close_held!(camera))
    check("SIGINT after AT_Close in close_held!: it throws InterruptException", e isa InterruptException)
    check("SIGINT after AT_Close in close_held!: the handle is forgotten and the camera closed",
          camera.handle == -1 && camera.phase === :closed && isempty(AS.open_handles(fake)) && !fake.cameras[1].open)
    fake.after_hook = nothing
    AS.release_library!(fake, camera)               # `shutdown` does this next, after the close
    check("... and giving back the library then leaves nothing", consistent(fake))
    cooldown()

    # shutdown, a release that fails and the interrupt waiting for the end of the deferral: the failure travels with it
    fake, armed = interrupting(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    inject!(fake; call = :AT_FinaliseLibrary, code = 10)
    armed.target = :AT_Close
    e, stack = thrown(() -> shutdown(camera))
    check("SIGINT in shutdown with a failed release: it throws InterruptException", e isa InterruptException)
    check("SIGINT in shutdown with a failed release: the failure that came with it is beneath it",
          holds(stack, "AT_FinaliseLibrary") && stack[end] === e)
    check("SIGINT in shutdown with a failed release: closed, the library still up for the next release",
          camera.phase === :closed && fake.initialised && AS.LIBRARY[fake].up)
    clear_injections!(fake)
    fake.after_hook = nothing
    shutdown(camera)
    cooldown()

    # initialize that fails, and the interrupt waiting for the end of the deferral that undoes it: the cause is beneath it
    fake, armed = interrupting(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
    armed.target = :AT_Close
    e, stack = thrown(() -> initialize(camera))
    check("SIGINT while a failed initialize is undone: it throws InterruptException", e isa InterruptException)
    check("SIGINT while a failed initialize is undone: the cause is beneath it",
          any(x -> x isa ErrorException && occursin("NoSuchFeature", x.msg), stack))
    check("SIGINT while a failed initialize is undone: closed, forgotten, library finalized",
          consistent(fake) && camera.phase === :closed && camera.handle == -1 && !camera.library_held)

    # shutdown of a closed camera whose finalize fails while an interrupt is waiting: the interrupt is thrown, the failure
    # travels with it, and the library stays up for the next release
    fake, armed = interrupting_before(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    inject!(fake; call = :AT_FinaliseLibrary, code = 10)
    caught(() -> shutdown(camera))                   # the camera closes, the finalize fails: the library is up, held by none
    inject!(fake; call = :AT_FinaliseLibrary, code = 10)
    armed.target = :AT_FinaliseLibrary
    e, stack = thrown(() -> shutdown(camera))
    check("SIGINT with a failed finalize, shutdown of a closed camera: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed finalize, shutdown of a closed camera: the failure is beneath it", holds(stack, "AT_FinaliseLibrary"))
    check("SIGINT with a failed finalize, shutdown of a closed camera: the library is still up for the next release",
          fake.initialised && AS.LIBRARY[fake].up && AS.LIBRARY[fake].count == 0)
    clear_injections!(fake)
    fake.hook = nothing
    shutdown(camera)
    check("... and the next shutdown finalizes it", consistent(fake))
    cooldown()

    # list_cameras, the same
    fake, armed = interrupting_before(zyla_camera())
    inject!(fake; call = :AT_FinaliseLibrary, code = 10)
    armed.target = :AT_FinaliseLibrary
    e, stack = thrown(() -> AS.list_cameras(fake))
    check("SIGINT with a failed finalize in list_cameras: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed finalize in list_cameras: the failure is beneath it", holds(stack, "AT_FinaliseLibrary"))
    check("SIGINT with a failed finalize in list_cameras: the library is still up, no lock held",
          fake.initialised && AS.LIBRARY[fake].up && !islocked(AS.REGISTRY_LOCK))
    fake.hook = nothing
    clear_injections!(fake)
    AS.list_cameras(fake)
    check("... and the next listing finalizes it", consistent(fake))
    cooldown()

    # list_cameras, the close of a probe fails while an interrupt is waiting: the failure travels, the probe is still recorded
    fake, armed = interrupting_before(zyla_camera(serial = "TEST-A"))
    inject!(fake; call = :AT_Close, code = 10)
    armed.target = :AT_Close
    e, stack = thrown(() -> AS.list_cameras(fake))
    check("SIGINT with a failed close of a probe in list_cameras: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed close of a probe in list_cameras: the failure is beneath it", holds(stack, "AT_Close"))
    check("SIGINT with a failed close of a probe in list_cameras: the probe is still recorded and open, no lock held",
          [h.index for h in AS.open_handles(fake)] == [0] && fake.cameras[1].open && !islocked(AS.REGISTRY_LOCK))
    fake.hook = nothing
    clear_injections!(fake)
    AS.list_cameras(fake)
    check("... and the next listing closes it", consistent(fake))
    cooldown()

    # initialize, the same
    fake, armed = interrupting_before(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
    camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
    inject!(fake; call = :AT_Close, code = 10)
    armed.target = :AT_Close
    e, stack = thrown(() -> initialize(camera))
    check("SIGINT with a failed close of a probe in initialize: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed close of a probe in initialize: the failure is beneath it", holds(stack, "AT_Close"))
    check("SIGINT with a failed close of a probe in initialize: the probe is recorded, the camera closed again",
          [(h.index, h.owner) for h in AS.open_handles(fake)] == [(0, :probe)] && camera.phase === :closed && !camera.library_held)
    fake.hook = nothing
    clear_injections!(fake)
    initialize(camera)
    shutdown(camera)
    check("... and the next initialize closes it and works", consistent(fake))
    cooldown()

    # abort, the stop fails while an interrupt is waiting
    fake, armed = interrupting_before(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    inject!(fake; call = :AT_Flush, code = 10)
    armed.target = :AT_Flush
    e, stack = thrown(() -> abort(camera))
    check("SIGINT with a failed stop in abort: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed stop in abort: the failure is beneath it", holds(stack, "AT_Flush"))
    check("SIGINT with a failed stop in abort: the camera is unconfirmed, with the failure kept, no lock held",
          camera.phase === :unknown && camera.last_error isa AS.AndorSDK3Error && free(camera))
    fake.hook = nothing
    clear_injections!(fake)
    abort(camera)
    shutdown(camera)
    check("... and the next abort confirms it", camera.phase === :closed && consistent(fake))
    cooldown()

    # The same at the sites the checks above do not reach: a library error and a real SIGINT on one call. Each leaves
    # no lock held (a bare deferral whose body throws with a signal pending would leave its enclosing `@lock` taken).
    # initialize, AT_InitialiseLibrary
    fake, armed = interrupting_before(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    inject!(fake; call = :AT_InitialiseLibrary, code = 10)
    armed.target = :AT_InitialiseLibrary
    e, stack = thrown(() -> initialize(camera))
    check("SIGINT with a failed AT_InitialiseLibrary: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed AT_InitialiseLibrary: the failure is beneath it", holds(stack, "AT_InitialiseLibrary"))
    check("SIGINT with a failed AT_InitialiseLibrary: nothing held, no lock held", free(camera) && camera.phase === :closed &&
          !camera.library_held && !AS.LIBRARY[fake].up)
    fake.hook = nothing
    clear_injections!(fake)
    initialize(camera)
    shutdown(camera)
    check("... and the next initialize works", consistent(fake))
    cooldown()

    # initialize, AT_Open
    fake, armed = interrupting_before(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    inject!(fake; call = :AT_Open, code = 10)
    armed.target = :AT_Open
    e, stack = thrown(() -> initialize(camera))
    check("SIGINT with a failed AT_Open: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed AT_Open: the failure is beneath it", holds(stack, "AT_Open"))
    check("SIGINT with a failed AT_Open: nothing held, no lock held", free(camera) && camera.phase === :closed &&
          !camera.library_held && isempty(AS.open_handles(fake)))
    fake.hook = nothing
    clear_injections!(fake)
    initialize(camera)
    shutdown(camera)
    check("... and the next initialize works (AT_Open)", consistent(fake))
    cooldown()

    # capture, the stop of the frame that arrived (the stop in the hold that read it)
    fake, armed = interrupting_before(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, frame_timeout_s = 60.0)
    initialize(camera)
    inject!(fake; call = :AT_Flush, code = 10, skip = 1)                # the start's flush works, the stop's does not
    armed.target, armed.feature = :AT_Command, "AcquisitionStop"
    e, stack = thrown(() -> capture(camera))
    check("SIGINT with a failed stop in capture: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed stop in capture: the failure is beneath it", holds(stack, "AT_Flush") && stack[end] === e)
    check("SIGINT with a failed stop in capture: unconfirmed, no lock held",
          camera.phase === :unknown && camera.last_error isa AS.AndorSDK3Error && free(camera))
    fake.hook = nothing
    clear_injections!(fake)
    abort(camera)
    shutdown(camera)
    check("... and the next abort confirms it (capture)", camera.phase === :closed && consistent(fake))
    cooldown()

    # shutdown, the stop of an unconfirmed camera fails and the interrupt waits: the close is still made
    fake, armed = interrupting_before(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    AS.set_phase!(camera, :unknown)
    inject!(fake; call = :AT_Flush, code = 10)
    armed.target = :AT_Flush
    e, stack = thrown(() -> shutdown(camera))
    check("SIGINT with a failed stop in shutdown: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed stop in shutdown: the failure is beneath it", holds(stack, "AT_Flush"))
    check("SIGINT with a failed stop in shutdown: the camera was closed all the same, no lock held",
          camera.phase === :closed && camera.handle == -1 && free(camera) && !fake.cameras[1].open)
    fake.hook = nothing
    clear_injections!(fake)
    shutdown(camera)
    check("... and the next shutdown finishes", consistent(fake))
    cooldown()

    # --- no clock: the holder sends the signal once the task under test is queued behind it ------------------------
    check("the child has one interactive thread (the main task) and one default thread (the holder)",
          Threads.nthreads(:interactive) == 1 && Threads.nthreads(:default) == 1 && Threads.threadid() == 1)

    # initialize that fails, and the interrupt arriving while the undoing waits for the registry, which a holder on the
    # other thread keeps until the caller has the interrupt
    fake = FakeAtCore(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
    release, holding = Threads.Atomic{Bool}(false), Base.Event()
    holder = Ref{Task}()
    fake.hook = call -> if call.name === :AT_IsImplemented && call.feature == "NoSuchFeature"
        fake.hook = nothing
        holder[] = holding_registry(holding, release)
        wait(holding)
    end
    e, stack = thrown(() -> initialize(camera))
    release[] = true
    check("SIGINT while the undoing of a failed initialize waits for the registry: it throws InterruptException",
          e isa InterruptException)
    check("SIGINT while the undoing of a failed initialize waits for the registry: the camera says it is not complete",
          camera.phase === :half_open && camera.handle != -1 && camera.library_held && fake.cameras[1].open)
    check("SIGINT while the undoing of a failed initialize waits for the registry: the cause is beneath the interrupt",
          any(x -> x isa ErrorException && occursin("NoSuchFeature", x.msg), stack) && stack[end] === e)
    check("... the caller had the interrupt while the registry was still held: it waited for nothing more", fetch(holder[]) === :ok)
    shutdown(camera)
    check("... and shutdown finishes it", camera.phase === :closed && consistent(fake) && !camera.library_held)
    cooldown()

    # shutdown of an unconfirmed camera, waiting for the registry: the stop is made, the wait is interrupted, the camera
    # is left stopped and open, and a second shutdown closes it
    fake = FakeAtCore(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    AS.set_phase!(camera, :unknown)
    release, holding = Threads.Atomic{Bool}(false), Base.Event()
    holder = holding_registry(holding, release)
    wait(holding)
    e, stack = thrown(() -> shutdown(camera))
    release[] = true
    check("SIGINT while shutdown waits for the registry: it throws InterruptException", e isa InterruptException)
    check("SIGINT while shutdown waits for the registry: the camera is stopped and still open",
          camera.phase === :idle && camera.handle != -1 && fake.cameras[1].open && !fake.cameras[1].acquiring)
    check("... the caller had the interrupt while the registry was still held", fetch(holder) === :ok)
    shutdown(camera)
    check("... and the second shutdown closes it", camera.phase === :closed && consistent(fake))
    cooldown()

    # a failed stop publishes its state before anything that can wait: the buffers the library may still use are kept under a
    # lock that another thread holds, and the holder sees the failure published while the stop waits for it
    fake = FakeAtCore(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    inject!(fake; call = :AT_Flush, code = 10)
    holding, published = Base.Event(), Ref(false)
    holder = Ref{Task}()
    fake.hook = call -> if call.name === :AT_Flush
        fake.hook = nothing
        holder[] = Threads.@spawn :default begin
            lock(AS.LEAK_LOCK)
            try
                notify(holding)
                # no sleep: the main thread, which runs the event loop that wakes a timer, is spinning for this lock
                t0 = time()
                while time() - t0 < 10.0 && !(camera.phase === :unknown && camera.last_error isa AS.AndorSDK3Error)
                    GC.safepoint()
                end
                published[] = camera.phase === :unknown && camera.last_error isa AS.AndorSDK3Error
            finally
                unlock(AS.LEAK_LOCK)
            end
        end
        wait(holding)
    end
    e = caught(() -> abort(camera))
    wait(holder[])
    check("a failed stop publishes :unknown and last_error before it waits for the lock of the kept buffers",
          e isa AS.AndorSDK3Error && published[])
    check("... and the buffers are kept", camera.phase === :unknown && isempty(camera.buffers) && !isempty(AS.LEAKED_BUFFERS))
    fake.hook = nothing
    clear_injections!(fake)
    abort(camera)
    shutdown(camera)
    check("... and the next abort confirms it (the lock of the kept buffers)", consistent(fake) && camera.phase === :closed)

    println("DONE")
end

main()
