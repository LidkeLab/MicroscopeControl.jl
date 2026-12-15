"""
    rowmajor_to_yx(buf::AbstractVector, width::Integer, height::Integer; stride::Integer = width)

Convert a camera SDK's row-major (C-order) frame buffer to the lab image layout: a `(height, width)` array with
`[y, x]` indexing and `[1, 1]` at the top left. See `docs/src/conventions.md` and lab decision 0040
(`conventions/image-layout.md` in the admiral repository).

An SDK hands back `height` rows of `stride` elements each, the first `width` of which are pixels. `stride` is the
row length in elements, `rowbytes` divided by the bytes per pixel; it exceeds `width` when the camera pads its
rows, and the padding is dropped. This is where a driver transposes a camera image: a driver calls it, or its in-place
form [`rowmajor_to_yx!`](@ref MicroscopeControl.HardwareInterfaces.CameraInterface.rowmajor_to_yx!), once, on the
buffer the SDK filled, and nothing downstream permutes the result. (`AndorSDK3Camera`'s `Mono12Packed` decode, two
pixels in three bytes, writes `[y, x]` itself.) Public, not exported.

```julia
rowmajor_to_yx(UInt16[11, 12, 13, 21, 22, 23], 3, 2)   # [11 12 13; 21 22 23], size (2, 3)
```
"""
function rowmajor_to_yx(buf::AbstractVector, width::Integer, height::Integer; stride::Integer = width)
    stride >= width ||
        throw(ArgumentError("stride ($stride) is less than width ($width)"))
    length(buf) >= stride * height ||
        throw(ArgumentError("buffer of $(length(buf)) elements is too short for $height rows of stride $stride"))
    rows = reshape(view(buf, 1:stride*height), Int(stride), Int(height))   # [x, y], padding included
    return permutedims(view(rows, 1:Int(width), :))
end

"""
    rowmajor_to_yx!(dest::AbstractMatrix, buf::AbstractVector, width::Integer, height::Integer; stride::Integer = width)

[`rowmajor_to_yx`](@ref MicroscopeControl.HardwareInterfaces.CameraInterface.rowmajor_to_yx), written into `dest`
instead of a new array: `dest` must be `(height, width)`, and may be a frame of a stack (`view(stack, :, :, i)`), so a
driver that fills a stack copies each frame once. A `buf` that may share memory with `dest` is copied first
(`Base.unalias`, which copies when `Base.mightalias` cannot rule an overlap out), so the result is right whatever the
two share: written in place, the copy would read `buf` after writing over it. Which separate parts of one array count
as possibly shared differs between Julia versions (on 1.11, another frame of the same stack); such a pair costs one
copy of `buf`. A `buf` of its own, as a driver's buffer is, is not copied. Returns `dest`. Throws `DimensionMismatch`
for a `dest` of another size, and `ArgumentError` as `rowmajor_to_yx` does. Public, not exported.
"""
function rowmajor_to_yx!(dest::AbstractMatrix, buf::AbstractVector, width::Integer, height::Integer;
                         stride::Integer = width)
    size(dest) == (height, width) ||
        throw(DimensionMismatch("the destination is $(size(dest)); " *
                                "a frame of $height rows of $width is ($height, $width)"))
    stride >= width ||
        throw(ArgumentError("stride ($stride) is less than width ($width)"))
    length(buf) >= stride * height ||
        throw(ArgumentError("buffer of $(length(buf)) elements is too short for $height rows of stride $stride"))
    buf = Base.unalias(dest, buf)                                          # a copy only if they may share memory
    rows = reshape(view(buf, 1:stride*height), Int(stride), Int(height))   # [x, y], padding included
    return permutedims!(dest, view(rows, 1:Int(width), :), (2, 1))
end
