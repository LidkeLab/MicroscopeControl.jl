# What a click on a panel starts runs in a task of its own (`MicroscopeControl.gui_on`). `acted(f)` does `f`, a click made by
# the test, and lets that task run: the stand-ins answer at once, so the command has ended when this returns. For one that
# does not, `until` says when it has.
function acted(f; until = () -> true)
    result = f()
    sleep(0.01)
    timedwait(until, 10.0; pollint = 0.005) === :ok || error("what the click started had not ended after 10 s")
    return result
end
