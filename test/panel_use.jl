# What a click on a panel starts runs in a task of its own (`MicroscopeControl.gui_on`). `acted(f)` does `f`, a click made by
# the test, and returns when what it started has ended.
function acted(f)
    before = MicroscopeControl._UNDER_WAY[]
    result = f()
    timedwait(() -> MicroscopeControl._UNDER_WAY[] <= before, 20.0; pollint = 0.005) === :ok ||
        error("what the click started had not ended after 20 s")
    return result
end
