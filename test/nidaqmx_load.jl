# Loading MicroscopeControl makes no NI-DAQmx call, and a function the installed driver lacks fails only when it is
# called. A child process loads the package with a stub C library under NI's library name first on the library path;
# the stub logs being opened and each call. Linux with a C compiler only; elsewhere the test says it was skipped.
module NIDAQmxLoadTests

using Test
using MicroscopeControl
const N = MicroscopeControl.NIDAQmx

@testset "loading makes no NI call; a missing function fails only when called" begin
    # DAQmx.jl asked the driver for its version in `__init__`. NIDAQmx has no `__init__`.
    @test !isdefined(N, :__init__)
    # A child process loads MicroscopeControl with a stub `libnidaqmx.so` first on the library path. The stub
    # logs when it is opened and each call. Loading must open nothing; asking the version must open it and
    # reach the stub through the generated wrappers; a function the stub lacks must throw only when called.
    cc = Sys.which("cc")
    if !Sys.islinux() || cc === nothing
        @info "NIDAQmx load test skipped: needs Linux and a C compiler (cc)"
    else
        mktempdir() do dir
            src = joinpath(dir, "stub.c")
            write(src, """
                #include <stdio.h>
                #include <stdlib.h>
                #include <stdint.h>
                static void mark(const char *what) {
                    const char *path = getenv("NIDAQMX_STUB_LOG");
                    FILE *f = path ? fopen(path, "a") : NULL;
                    if (f) { fprintf(f, "%s\\n", what); fclose(f); }
                }
                __attribute__((constructor)) static void opened(void) { mark("opened"); }
                int32_t DAQmxGetSysNIDAQMajorVersion(uint32_t *v) { mark("major"); *v = 26; return 0; }
                int32_t DAQmxGetSysNIDAQMinorVersion(uint32_t *v) { mark("minor"); *v = 8; return 0; }
                int32_t DAQmxGetSysNIDAQUpdateVersion(uint32_t *v) { mark("update"); *v = 0; return 0; }
                """)
            run(`$cc -shared -fPIC -o $(joinpath(dir, "libnidaqmx.so")) $src`)
            log = joinpath(dir, "stub.log")
            script = """
                using MicroscopeControl
                println("after load: ", isfile(ENV["NIDAQMX_STUB_LOG"]) ? read(ENV["NIDAQMX_STUB_LOG"], String) : "nothing")
                N = MicroscopeControl.NIDAQmx
                println("version: ", N.library_version())
                println("missing: ", try N.DAQmxStartTask(C_NULL); "returned" catch e; sprint(showerror, e) end)
                """
            cmd = addenv(`$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project()) -e $script`,
                         "LD_LIBRARY_PATH" => dir * ":" * get(ENV, "LD_LIBRARY_PATH", ""),
                         "NIDAQMX_STUB_LOG" => log)
            out = read(pipeline(ignorestatus(cmd); stderr = devnull), String)
            @test occursin("after load: nothing", out)
            @test occursin("version: NI-DAQmx v26.8.0", out)
            @test split(strip(read(log, String)), "\n") == ["opened", "major", "minor", "update"]
            @test occursin("missing: ", out) && occursin("DAQmxStartTask", out)
        end
    end
end

end # module NIDAQmxLoadTests
