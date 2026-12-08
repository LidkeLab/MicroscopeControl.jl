# IDS peak comfortC: what the `IDSPeakCamera` driver relies on

Vendor facts the driver turns on, each either read from the vendor's header or measured on a camera. The lab's
instrument archive has no IDS folder yet; until it does, this file lives beside the driver.

- **Library**: IDS peak comfortC, `ids_peak_comfort_c.dll`, reporting version 1.16.0 (IDS peak 2.x setup
  `ids-peak-win-standard-setup-64-26.06.2.exe`). Default path
  `%IDS_PEAK_COMFORT_SDK_PATH%\api\lib\x86_64\ids_peak_comfort_c.dll`; the installer sets that variable.
- **Header** (the source for every signature, struct and constant below):
  `comfort_sdk\api\include\ids_peak_comfort_c\ids_peak_comfort_c.h` of that installation.
- **Camera measured on**: IDS U3-3040CP-M-GL Rev.2.2 (model string `U3-304xCP-M`, firmware 3.90.27889, USB3 Vision),
  December 2026, Windows 11. "Measured" below means on this camera with this library.

## ABI (from the header)

- Every function returns `peak_status`, a C `int`. `0` is success; `0x4xxx` values are warnings, `0x8xxx` errors.
  Used by the driver: `0x8003` ACCESS_DENIED, `0x8005` CAMERA_NOT_AVAILABLE, `0x8007` INVALID_PARAMETER, `0x8008`
  OUT_OF_RANGE, `0x800A` (too few buffers), `0x800B` TIMEOUT, `0x800D` NO_DATA.
- `peak_bool` is a 1-byte value, both passed and returned. Functions named `...IsEnabled`, `...IsComplete` return it
  directly, not a status.
- `...GetAccessStatus` functions return a `peak_access_status` directly: bit `0x0100` accessible, `0x1000` readable,
  `0x2000` writeable, low byte `0x01` supported. Seen: `0x3101` read/write, `0x1101` read-only, `0x0101` not
  accessible now, `0x0001` not supported.
- Handles (`peak_camera_handle`, `peak_frame_handle`) are pointers. A camera id is a `uint64`.
- Structs, all plain: `peak_position {uint32 x, y}`, `peak_size {uint32 width, height}`,
  `peak_roi {peak_position offset; peak_size size}`, `peak_trigger_mode {int target; int channel}`,
  `peak_buffer {uint8* memoryAddress; size_t memorySize; void* context}`.
  `peak_camera_descriptor` is 652 bytes: id at 0 (uint64), type at 8 (int), model at 12 (64 chars), serial at 76 (64
  chars), user-defined name at 140 (64 chars). `peak_acquisition_info` is 276 bytes and begins with three `uint32`:
  frames that found no buffer (underrun), frames dropped in transfer, incomplete frames. An enumeration entry is 72
  bytes, its symbolic name first (64 chars).
- `peak_Library_GetLastError` is per thread: it must be called on the thread that got the failing status.
- Constants: infinite frame count `0xFFFFFFFF`; gain types analog `0x1001`, digital `0x2001`, master channel `0x0007`;
  trigger targets frame start `0x1001`, level-controlled exposure `0x2001`; trigger channels software `0x1101`, Line0
  `0x8000` (Line n is `0x8000 + n`); edges rising 1, falling 2, any 3; GFA module "remote device" 0.
- Pixel formats (PFNC codes): Mono8 `0x01080001`, Mono10 `0x01100003`, Mono12 `0x01100005`, Mono10p `0x010A0046`,
  Mono12p `0x010C0047`.

## Measured

**Library and camera**
- `peak_Library_Init`/`Exit` are counted; an init after the last exit works.
- A second `peak_Camera_Open` of an open camera answers `0x8005`; its access status is `0x0101` while open anywhere.
- `peak_Camera_ResetToDefaultSettings` takes about 0.5 s. After it: region offset (8, 4), size 1440 x 1080, Mono8,
  exposure 15 ms, gains 1.0, 20 Hz, trigger off.

**Region**
- The sensor is 1456 x 1088 (`WidthMax`, `HeightMax`), pixel 3.45 um (`SensorPixelWidth`). Offsets count from 0.
- `peak_ROI_Size_GetRange` gives as its largest size what fits from the region's *current* offset (1448 x 1084 after a
  reset), so it is not the sensor size. Smallest size 256 x 1, steps 2 x 1; offset steps 2 x 1.
- An odd width or column offset answers `0x8007`, a region off the sensor `0x8008`.

**Frames in memory**
- No row padding. The required buffer size is the pixel bytes rounded up to a multiple of 8. At least 3 buffers must
  be announced before a start (`0x800A` otherwise).
- Mono10/Mono12: 16-bit little-endian, the value in the low bits. Mono10p/Mono12p: the pixels' bits end to end, least
  significant first, continuing across rows with no padding. Checked on the `GreyHorizontalRamp` test pattern: all
  five formats give the same ramp, rising along x.
- A frame's buffer address is the address that was announced.

**Acquisition**
- `peak_Acquisition_Start(N)` stops by itself after N frames; the frames stay readable until all are read, then a
  wait answers `0x8003`. A start is refused while a frame is unreleased. `Stop` succeeds when nothing runs.
- Frame ids start at 0 at each start. A frame that finds no free buffer is lost and its id skipped; the underrun
  counter counts it.
- `peak_Acquisition_WaitForFrame` refuses a timeout of 0, and with no frame returns after about 10 ms however short
  the timeout; with a frame it returns at once.
- `RevokeAll` with no buffers answers `0x800D`; while running, `0x8003`.
- Full frame over USB 3: Mono8 at the reported maximum of 252 Hz and Mono12p at 164 Hz arrived complete. Unpacked
  Mono12 at its reported maximum (164 Hz, 520 MB/s) lost a frame in transfer ("dropped" counter), and ran clean at
  100 Hz.

**Exposure, rate, gain**
- Exposure 21 us to 2 s on a grid of a few us; settable while acquiring. Region, pixel format and trigger are refused
  while acquiring (`0x8003`).
- The frame rate's maximum depends on exposure, region and format; the camera lowers its rate when the exposure is
  raised and does not raise it again by itself. With a trigger enabled the frame rate is read-only.
- Gains: analog 1.0 to 25.41, digital 1.0 to 15.996, stored as 32-bit floats.

**Trigger**
- Inputs: Line0 (opto-coupled), Line2 and Line3 (GPIO). Line1 is output only. Frame start and level-controlled
  exposure are both offered on lines 0, 2, 3; the software channel offers frame start only.
- `peak_Trigger_Execute` works only after the start; a software trigger gives a frame about 6 ms later at 1 ms
  exposure.
- With level-controlled exposure enabled, `ExposureTime` is neither readable nor writable (`peak_ExposureTime_Get`
  answers `0x8003`), and the trigger edge is not accessible. Changing only the trigger configuration while that
  trigger stays enabled leaves the camera in that exposure mode: disable the trigger first.

**Generic feature access (GFA)**
- GFA reads work at any time. A GFA write needs `peak_GFA_EnableWriteAccess(true)`, and while that is on *every*
  ordinary comfortC setter and getter answers `0x8003`. Values written persist after write access is disabled.
- A feature the camera does not have has access status `0x0001`.
- `peak_Camera_ResetToDefaultSettings` did not reset `TestPattern`.

## Not measured

- A hardware trigger pulse on any line (no source was wired): the configuration reads back, no frame was triggered.
- The input lines' voltage levels; read them from the camera's technical manual before wiring.
- Linux.
