# The installed driver's version, asked only when a caller asks: loading this module makes no NI call.

"""
    DAQmxVersion

The installed NI-DAQmx driver's version: `major`, `minor`, `update`. `VersionNumber(v)` converts it.
"""
struct DAQmxVersion
    major::UInt32
    minor::UInt32
    update::UInt32
end

Base.show(io::IO, v::DAQmxVersion) = print(io, "NI-DAQmx v", v.major, ".", v.minor, ".", v.update)
Base.VersionNumber(v::DAQmxVersion) = VersionNumber(v.major, v.minor, v.update)

"""
    library_version() -> DAQmxVersion

Ask the installed NI-DAQmx driver for its version. Throws if the driver library cannot be loaded, or a
[`DAQmxError`](@ref) if the driver refuses.
"""
function library_version()
    major, minor, update = Ref{UInt32}(0), Ref{UInt32}(0), Ref{UInt32}(0)
    @check DAQmxGetSysNIDAQMajorVersion(major)
    @check DAQmxGetSysNIDAQMinorVersion(minor)
    @check DAQmxGetSysNIDAQUpdateVersion(update)
    return DAQmxVersion(major[], minor[], update[])
end

"""
    is_library_available() -> Bool

Whether the NI-DAQmx driver library loads and answers a version query. Makes that call each time it is asked.
"""
function is_library_available()
    try
        return DAQmxGetSysNIDAQMajorVersion(Ref{UInt32}(0)) == 0
    catch
        return false
    end
end
