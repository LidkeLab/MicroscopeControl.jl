"""
Platform-dependent shared-library names.

Each library is a global assigned in `__init__`, so the value is resolved
at load time on the running machine rather than baked in during
precompilation. `@ccall libdcam.f(...)` then works on any platform.

Override any path with the matching environment variable, e.g.
`MICROSCOPECONTROL_LIBDCAM=/opt/hamamatsu/lib/libdcamapi.so`.

Checked with the vendors' libraries: `libdcam` against DCAM-API Lite v26.6.7175 on
Ubuntu 26.04 (capture confirmed) and on Windows (resolves to `dcamapi.dll`); `libmadlib`
against Madlib 2.0.1 on both. The env-var override exists so a wrong guess
costs nothing.
"""
module Libraries

export libdcam, libmadlib, libatcore, libidspeak
public isavailable

"""
    libdcam::String

Name or path of the Hamamatsu DCAM-API shared library the DCAM4 driver calls. It is empty until the module's
`__init__` runs, then set to the environment variable `MICROSCOPECONTROL_LIBDCAM` if defined, else
`"dcamapi.dll"` on Windows or `"libdcamapi.so"` on Linux, else `""` on any other system.
The bare names are left to the system's library search. Read it at call time (`@ccall libdcam.f(...)`);
a copy taken during precompilation would hold the empty string.
"""
global libdcam::String = ""

"""
    libmadlib::String

Path or name of the Mad City Labs Madlib shared library the Nano-Drive stage driver calls. It is empty until
the module's `__init__` runs, then set to the environment variable `MICROSCOPECONTROL_LIBMADLIB` if defined,
else `C:\\Program Files\\Mad City Labs\\NanoDrive\\Madlib.dll` on Windows or `"libmadlib.so"` on Linux,
else `""` on any other system. Read it at call time; a copy taken during precompilation would hold the
empty string.
"""
global libmadlib::String = ""

"""
    libatcore::String

Name or path of the Andor SDK3 core library the `AndorSDK3Camera` driver calls. It is empty until the module's
`__init__` runs, then set to the environment variable `MICROSCOPECONTROL_LIBATCORE` if defined, else
`C:\\Program Files\\Andor SDK3\\atcore.dll` on Windows or the unversioned `"libatcore.so"` on Linux, else `""` on any
other system. On Linux the bare name is left to the loader's path: Andor's `install_andor` puts the library in
`/usr/local/lib` and registers that folder. Read it at call time; a copy taken during precompilation would hold the
empty string.
"""
global libatcore::String = ""

"""
    libidspeak::String

Name or path of the IDS peak comfortC library the `IDSPeakCamera` driver calls. It is empty until the module's
`__init__` runs, then set to the environment variable `MICROSCOPECONTROL_LIBIDSPEAK` if defined; else, on Windows,
`api\\lib\\x86_64\\ids_peak_comfort_c.dll` under the folder IDS's installer names in `IDS_PEAK_COMFORT_SDK_PATH`
(`C:\\Program Files\\IDS\\ids_peak\\comfort_sdk` when that variable is not set); else the unversioned
`"libids_peak_comfort_c.so"` on Linux, left to the loader's path; else `""` on any other system. The full path matters
on Windows: the library's own dependencies sit beside it and are found from there. Read it at call time; a copy taken
during precompilation would hold the empty string.
"""
global libidspeak::String = ""

_pick(key, win, linux) = get(ENV, "MICROSCOPECONTROL_" * uppercase(key),
    Sys.iswindows() ? win :
    Sys.islinux()   ? linux :
    "")

function __init__()
    global libdcam = _pick("libdcam",
        "dcamapi.dll", "libdcamapi.so")
    global libmadlib = _pick("libmadlib",
        raw"C:\Program Files\Mad City Labs\NanoDrive\Madlib.dll",
        "libmadlib.so")
    global libatcore = _pick("libatcore",
        raw"C:\Program Files\Andor SDK3\atcore.dll",
        "libatcore.so")
    global libidspeak = _pick("libidspeak",
        joinpath(get(ENV, "IDS_PEAK_COMFORT_SDK_PATH", raw"C:\Program Files\IDS\ids_peak\comfort_sdk"),
                 "api", "lib", "x86_64", "ids_peak_comfort_c.dll"),
        "libids_peak_comfort_c.so")
end

"""
    isavailable(lib::AbstractString) -> Bool

Whether `lib` can actually be opened on this machine. Lets a device
constructor fail with a clear message instead of a raw dlopen error
from inside a `@ccall`. Public, not exported.
"""
function isavailable(lib::AbstractString)
    isempty(lib) && return false
    try
        h = Base.Libc.Libdl.dlopen(lib)
        Base.Libc.Libdl.dlclose(h)
        true
    catch
        false
    end
end

end # module
