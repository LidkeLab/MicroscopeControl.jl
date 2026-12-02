# Run by andor_sdk3.jl in a child Julia process, so that this process's signal setting and any late signal stay here:
# one real SIGINT sent to this process right after the effect of each library call that transfers ownership
# (`AT_InitialiseLibrary`, `AT_Open`, `AT_Close`, `AT_FinaliseLibrary`), against the recording fake of `atcore`. The
# interrupt reaches the driver exactly where Ctrl-C would: after the library's side effect and before the driver's
# record of it. It prints one line per check, `CHECK<TAB><label><TAB>true|false`, and `DONE` once every check has run.
# Unix only (`kill`). The checks that follow each interrupt are that it arrives as an `InterruptException`, and that
# the driver's records and the library's state agree afterwards: nothing open, the library finalized, no violation.
# Two checks more per scenario at the end: an interrupt that waits for the end of a deferral does not hide the failures
# that came with it (`shutdown`, and the undoing of a failed `initialize`). Then the same for every deferral whose body
# can fail (the finalize, the close of a probe, the stop), with the signal sent just before the call that is then made to
# fail; and an interrupt that arrives while the undoing of a failed `initialize` waits for the registry.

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
    fired::Bool
end
function interrupting(cameras...)
    fake = FakeAtCore(cameras...)
    armed = Armed(:none, false)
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
    armed = Armed(:none, false)
    fake.hook = call -> if call.name === armed.target && !armed.fired
        armed.fired = true
        sigint()
        spin(0.5)
    end
    return fake, armed
end

# Whether an error or warning record names the library's failure of `call` among what it reports.
holds(x, call) = x isa AS.AndorSDK3Error ? x.call == call :
                 x isa Pair ? holds(last(x), call) :
                 x isa AbstractVector ? any(y -> holds(y, call), x) : false
reported(logger, call) = any(r -> r.level >= Base.CoreLogging.Warn && any(kv -> holds(last(kv), call), pairs(r.kwargs)), logger.logs)
logging(f) = (logger = Test.TestLogger(); e = Base.CoreLogging.with_logger(() -> caught(f), logger); (e, logger))

consistent(fake) = !fake.initialised && all(!c.open for c in fake.cameras) && isempty(AS.open_handles(fake)) &&
                   violations(fake) == String[]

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

    # shutdown, a release that fails and the interrupt waiting for the end of the deferral: the failure is still logged
    fake, armed = interrupting(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    inject!(fake; call = :AT_FinaliseLibrary, code = 10)
    armed.target = :AT_Close
    logger = Test.TestLogger()
    e = Base.CoreLogging.with_logger(logger) do
        caught(() -> shutdown(camera))
    end
    check("SIGINT in shutdown with a failed release: it throws InterruptException", e isa InterruptException)
    check("SIGINT in shutdown with a failed release: the failure that came with it is logged",
          any(r -> r.level == Base.CoreLogging.Error && occursin("shutdown did not complete cleanly", r.message) &&
                   any(f -> first(f) == "release the library", r.kwargs[:failures]), logger.logs))
    check("SIGINT in shutdown with a failed release: closed, the library still up for the next release",
          camera.phase === :closed && fake.initialised && AS.LIBRARY[fake].up)
    clear_injections!(fake)
    fake.after_hook = nothing
    shutdown(camera)
    cooldown()

    # initialize that fails, and the interrupt waiting for the end of the deferral that undoes it: the cause is logged
    fake, armed = interrupting(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
    armed.target = :AT_Close
    logger = Test.TestLogger()
    e = Base.CoreLogging.with_logger(logger) do
        caught(() -> initialize(camera))
    end
    check("SIGINT while a failed initialize is undone: it throws InterruptException", e isa InterruptException)
    check("SIGINT while a failed initialize is undone: the cause is logged",
          any(r -> r.level == Base.CoreLogging.Error && get(r.kwargs, :cause, nothing) isa ErrorException &&
                   occursin("NoSuchFeature", r.kwargs[:cause].msg), logger.logs))
    check("SIGINT while a failed initialize is undone: closed, forgotten, library finalized",
          consistent(fake) && camera.phase === :closed && camera.handle == -1 && !camera.library_held)

    # shutdown of a closed camera whose finalize fails while an interrupt is waiting: the interrupt is thrown, the failure
    # is reported, and the library stays up for the next release
    fake, armed = interrupting_before(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
    initialize(camera)
    inject!(fake; call = :AT_FinaliseLibrary, code = 10)
    logging(() -> shutdown(camera))                  # the camera closes, the finalize fails: the library is up, held by none
    inject!(fake; call = :AT_FinaliseLibrary, code = 10)
    armed.target = :AT_FinaliseLibrary
    e, logger = logging(() -> shutdown(camera))
    check("SIGINT with a failed finalize, shutdown of a closed camera: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed finalize, shutdown of a closed camera: the failure is reported", reported(logger, "AT_FinaliseLibrary"))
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
    e, logger = logging(() -> AS.list_cameras(fake))
    check("SIGINT with a failed finalize in list_cameras: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed finalize in list_cameras: the failure is reported", reported(logger, "AT_FinaliseLibrary"))
    check("SIGINT with a failed finalize in list_cameras: the library is still up", fake.initialised && AS.LIBRARY[fake].up)
    fake.hook = nothing
    clear_injections!(fake)
    AS.list_cameras(fake)
    check("... and the next listing finalizes it", consistent(fake))
    cooldown()

    # list_cameras, the close of a probe fails while an interrupt is waiting: reported with its index, still recorded
    fake, armed = interrupting_before(zyla_camera(serial = "TEST-A"))
    inject!(fake; call = :AT_Close, code = 10)
    armed.target = :AT_Close
    e, logger = logging(() -> AS.list_cameras(fake))
    check("SIGINT with a failed close of a probe in list_cameras: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed close of a probe in list_cameras: the failure is reported", reported(logger, "AT_Close"))
    check("SIGINT with a failed close of a probe in list_cameras: the probe is still recorded and open",
          [h.index for h in AS.open_handles(fake)] == [0] && fake.cameras[1].open)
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
    e, logger = logging(() -> initialize(camera))
    check("SIGINT with a failed close of a probe in initialize: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed close of a probe in initialize: the failure is reported", reported(logger, "AT_Close"))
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
    e, logger = logging(() -> abort(camera))
    check("SIGINT with a failed stop in abort: it throws InterruptException", e isa InterruptException)
    check("SIGINT with a failed stop in abort: the failure is reported", reported(logger, "AT_Flush"))
    check("SIGINT with a failed stop in abort: the camera is unconfirmed, with the failure kept",
          camera.phase === :unknown && camera.last_error isa AS.AndorSDK3Error)
    fake.hook = nothing
    clear_injections!(fake)
    abort(camera)
    shutdown(camera)
    check("... and the next abort confirms it", camera.phase === :closed && consistent(fake))
    cooldown()

    # initialize that fails, and the interrupt arriving while the undoing waits for the registry, which another task holds
    fake = FakeAtCore(zyla_camera())
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
    fake.hook = call -> if call.name === :AT_IsImplemented && call.feature == "NoSuchFeature"
        fake.hook = nothing
        # another task takes the registry and sleeps; the signal comes from outside while it sleeps and the caller waits
        # for the registry (Julia hands an interrupt to the task that blocked last, here the caller)
        @async @lock AS.REGISTRY_LOCK begin
            run(`sh -c "sleep 3; kill -INT $(getpid())"`; wait = false)     # generous: the machine may be busy
            sleep(8)
        end
        yield()
    end
    e, logger = logging(() -> initialize(camera))
    check("SIGINT while the undoing of a failed initialize waits for the registry: it throws InterruptException",
          e isa InterruptException)
    check("SIGINT while the undoing of a failed initialize waits for the registry: the camera says it is not complete",
          camera.phase === :half_open && camera.handle != -1 && camera.library_held && fake.cameras[1].open)
    check("SIGINT while the undoing of a failed initialize waits for the registry: the cause is reported",
          any(r -> r.level == Base.CoreLogging.Error && get(r.kwargs, :cause, nothing) isa ErrorException, logger.logs))
    shutdown(camera)
    check("... and shutdown finishes it", camera.phase === :closed && consistent(fake) && !camera.library_held)

    println("DONE")
end

main()
