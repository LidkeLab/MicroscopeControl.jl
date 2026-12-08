# Loading MicroscopeControl makes no NI-DAQmx call, and a function the installed driver lacks fails only when it is
# called, and a variadic wrapper passes its trailing arguments as C reads them. A child process loads the package with a
# stub C library under NI's library name first on the library path; the stub logs being opened and each call. Linux
# with a C compiler only; elsewhere the test says it was skipped.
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
                /* A variadic NI function, its variable part read back as C reads it: the Julia arguments are a
                   Float32, an Int16, a String, a Ref{UInt32}, a Vector{UInt8} and a Bool. */
                #include <stdarg.h>
                int32_t DAQmxSetChanAttribute(void *task, const char *channel, int32_t attribute, ...) {
                    mark("variadic");
                    va_list ap;
                    va_start(ap, attribute);
                    double f = va_arg(ap, double);
                    int i = va_arg(ap, int);
                    const char *s = va_arg(ap, const char *);
                    uint32_t *out = va_arg(ap, uint32_t *);
                    unsigned char *buf = va_arg(ap, unsigned char *);
                    int b = va_arg(ap, int);
                    va_end(ap);
                    *out = 1000u + (uint32_t)attribute;
                    snprintf((char *)buf, 64, "%s %g %d %s %d", channel, f, i, s, b);
                    return 0;
                }
                """)
            run(`$cc -shared -fPIC -o $(joinpath(dir, "libnidaqmx.so")) $src`)
            log = joinpath(dir, "stub.log")
            script = """
                using MicroscopeControl
                println("after load: ", isfile(ENV["NIDAQMX_STUB_LOG"]) ? read(ENV["NIDAQMX_STUB_LOG"], String) : "nothing")
                N = MicroscopeControl.NIDAQmx
                println("version: ", N.library_version())
                println("missing: ", try N.DAQmxStartTask(C_NULL); "returned" catch e; sprint(showerror, e) end)
                out = Ref{UInt32}(0); buf = zeros(UInt8, 64)
                status = N.DAQmxSetChanAttribute(C_NULL, "Dev1/ai0", Int32(7), 2.5f0, Int16(-7), "text", out, buf, true)
                println("variadic: ", status, " ", Int(out[]), " ", String(buf[1:(findfirst(iszero, buf) - 1)]))
                """
            cmd = addenv(`$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project()) -e $script`,
                         "LD_LIBRARY_PATH" => dir * ":" * get(ENV, "LD_LIBRARY_PATH", ""),
                         "NIDAQMX_STUB_LOG" => log)
            out = read(pipeline(ignorestatus(cmd); stderr = devnull), String)
            @test occursin("after load: nothing", out)
            @test occursin("version: NI-DAQmx v26.8.0", out)
            @test split(strip(read(log, String)), "\n") == ["opened", "major", "minor", "update", "variadic"]
            @test occursin("missing: ", out) && occursin("DAQmxStartTask", out)
            # The variadic wrapper passed each argument as C's `...` reads it: a Float32 as a double, an Int16 as an
            # int, a String as char *, a Ref and a Vector as pointers to their contents, a Bool as an int.
            @test occursin("variadic: 0 1007 Dev1/ai0 2.5 -7 text 1", out)
        end
    end
end

end # module NIDAQmxLoadTests
