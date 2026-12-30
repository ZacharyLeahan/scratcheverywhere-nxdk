# Building Scratch Everywhere for the original Xbox

The Xbox target builds Kooscode’s XODK from source and uses the native NV2A renderer. The [SDK pin](../cmake/xodk-revision.txt) selects [`9da9255c`](https://github.com/ZacharyLeahan/xodk/commit/9da9255cbc6b0e5f0b6df9e9815acdffac61d954), 48 commits after v0.1.15 on upstream’s `dev-main`. Headers, target libraries, and native packaging tools come from that checkout. The NXDK comparison uses [`112f0f4a`](https://github.com/XboxDev/nxdk/commit/112f0f4a52076a6db1f8f67c6ca7b118cc9341e9).

## Native build

Install Git, CMake, GNU Make, a host C/C++ compiler, curl, unzip, shasum, Python 3, Clang 21, LLVM 21 and LLD 21. With Xcode Command Line Tools installed on macOS, run the following commands.

```sh
brew install cmake make llvm@21 lld@21
bash scripts/build-xbox.sh
```

On Linux, set `XODK_LLVM` to the LLVM installation prefix (for example `/usr/lib/llvm-21`). The first build fetches XODK, its submodules and the LLVM runtime sources, then compiles and caches the SDK under `.cache/toolchains`. Later builds reuse it.

Open `build-xodk/scratch-xbox.iso` in xemu, or install `build-xodk/default.xbe` on a modded Xbox. Put projects in `E:\ScratchEverywhere` for the project browser. To boot directly into a project, place a copy at `romfs/project.sb3` before building. Remove that copy and rebuild to return to the browser.

Set `BUILD_DIR` for a separate configuration or `BUILD_JOBS` to change compiler parallelism. Pass extra CMake arguments to enable frame profiling in a separate directory.

```sh
BUILD_DIR=build-xodk-profile bash scripts/build-xbox.sh \
  -DSE_XBOX_PROFILE_FRAMES=ON -DSE_XBOX_TRACE_LOG_HOST=10.0.2.2
```

The default audio engine streams to the Xbox APU. `SE_XBOX_ALLOW_EXPANDED_RAM=ON` lets an upgraded console use its additional memory. Project downloads, cloud variables and DECtalk are included in the default configuration. See the [backend notes](xbox-backend.md) and [xemu performance measurements](xbox-xodk-performance.md).

## Container build

```sh
docker build --file docker/Dockerfile.xbox --target exporter \
  --output type=local,dest=build-xbox-export .
```

The same Dockerfile builds the XBE and XISO in the Xbox GitHub Actions workflow.

## Historical NXDK builds

Earlier upstream merges, hardware results and artifact hashes below apply to the indicated revisions.

## Upstream synchronization (October 26, 2026)

Merged upstream `main` through
[`ac8a468b`](https://github.com/ScratchEverywhere/ScratchEverywhere/commit/ac8a468bb42681127bd3a0ba1507a1d7f0f4390d),
including the new bytecode VM (`4cb9003d`) and libdlgmod update (`94b040fb`).
The pre-merge fork tip is retained at
`backup/pre-upstream-20261026-8a1efc0f`.

The upstream ROMFS repair supersedes the fork's overlapping embedded-archive
workaround: embedded projects always retain their archive in memory, even when
`sb3InRam=false`; only external archives are subject to the 6/24MiB RAM budget.
The failed-file-open fallback now copies the caller's stream into owned memory
rather than retaining a stream the caller subsequently destroys. The fork
keeps complete authored Xbox map lists instead of truncating them.

Upstream split the runtime into smaller files. The empty-input defaults were
carried into `runtime_inputs.cpp`, preserving false/zero/empty results in legacy
execution and VM fallbacks. Xbox's physical Start hold still opens pause after
three seconds of wall time in `runtime_loop.cpp`. Upstream's bytecode VM remains
enabled by default; it was not disabled to resolve the merge. SB2 costume name
lookup, per-project controller profiles, multi-controller/reset/replay behavior,
browser confirmation-release gating and the GPU/color/pen fixes are retained.

Validation: the NXDK regular and embedded builds passed, as did all 1,756 host
color-effect cases. An embedded fixture explicitly set `sb3InRam=false` and
`useBytecode=true`. GDB verified archive retention was true and stopped in the
new bytecode executor. The fixture rendered its SVG after loader completion and
reported PASSES=3, ERRORS=0, EMPTY ADD=7. A second boot selected the legacy engine
under GDB before sprite parsing, stopped in its executor, and produced a
pixel-identical passing image. Networking was skipped under GDB only for these
two diagnostic runs. Evidence is in ignored `build-xbox/upstream-sync`, with
matching diagnostic ISO/XBE/ELF files and settings retained under `fixture/`.

The final normal build restores menu mode, has no embedded fixture, and disables
debug symbols and renderer/game tracing. Its XBE is 9,633,792 bytes, SHA-256
`f90ec7b0ba1aaa460dcbaa8cfbdce69945ae878eed422f97042d72852dab918f`.
It reached the populated browser in xemu without debugger overrides. At sync completion this build had not yet been tested on the physical Xbox.
It was subsequently installed in a separate test folder for Appel and Asteroids
checks; the regular Games launcher retains the previous production build.
See `xbox-game-qualification.md` for that testing and the later SB2 text repair.
Qualification across all twenty games remains incomplete.
The normal-build emulator smoke test also passed browser selection, SB2
named-costume rendering, the installed D-pad profile (a crate push), physical
Start-hold pause, and Exit Project back to the browser with an 800ms confirm.
Images are `normal-browser.png`, `normal-sb2-moved.png`, `normal-pause.png` and
`normal-browser-return.png`; `validation.json` records artifact hashes.

## Upstream synchronization (October 27, 2026)

Merged upstream `main` through
[`0bacdb6d`](https://github.com/ScratchEverywhere/ScratchEverywhere/commit/0bacdb6d0d7d7285d4ca8f46ae59e5cd6fb3a174)
(`feat: add wii u audio backend`) into the fork without conflicts. All existing
Xbox fixes are retained. The new backend is guarded by `AUDIO_WIIU`; Xbox still
builds SDL3 audio. Although the shared backend enum gains an entry, settings
store `AudioEngine` by name, so an existing `"SDL3"` setting needs no migration.

The separate NXDK build in
`build-xbox/upstream-wiiu-audio-20261027/build` passed with the normal menu,
forced 480p, native allocator, and renderer/game/menu tracing disabled. Debug
symbols are retained for matching GDB sessions. Existing emulator images and
previous matching symbols were preserved. The resulting artifacts are:

| Output | Bytes | SHA-256 |
| --- | ---: | --- |
| `default.xbe` | 9,699,328 | `e332255e51c0bed0847e5601b4e8abe2547ff56cc857187c704131829b413b69` |
| `scratch-xbox.iso` | 10,289,152 | `7eb5a9d5a0306c2ad52324a41e3809c28386589c5c6eff38d88f111bb7a313f6` |
| `scratch-xbox-symbols.elf` | 129,528,740 | `a36d536901e1f8dec17730a6ddbbaf6a4f0e3890f478b96262619835e45ae4d2` |

A fresh dependency resolution also advanced dr_libs from `ea33eedd` to
`a466dbe8` under the existing dependency specification. Its three changes fix
AIFF decoding, WAV fact-chunk handling, and unsigned 8-bit PCM centering. Host
probes verified the corrected 8-bit conversion and identical decoded samples
for Sokoban's IMA ADPCM music against the previous decoder and FFmpeg
(2,408,256 mono frames). Six other checked Git dependencies were unchanged.
The host audio-resampler suite also passed all 160 cases and its EOF, gain,
pitch-change and reset checks.

The XBE was uploaded to a separate hardware test folder,
`F:\scratch-upstream-wiiu-audio-20261027`, with complete temporary and final
FTP readbacks. On the 128MB Xbox it reached the populated browser, selected
Sokoban, completed puzzles 1–3 with all four D-pad directions, and restarted a
puzzle with Black. Fifteen observed board states matched the independent
model, ending at level 4 / moves 14. A 120-second HDMI capture matched the
project's music across its loop, with no full-scale samples; the measured loop
delay was approximately 94ms. Y mute produced eight seconds of exact digital
silence. These are measured playback checks; subjective audio acceptance and
qualification across all twenty games remain open.

At this sync checkpoint the regular Games launcher remains the preceding
`2b8b5778` build, confirmed by full FTP readback. No installed project archive
was changed. Build/dependency manifests, decoder probes, and hardware evidence
are retained under ignored `build-xbox/upstream-wiiu-audio-20261027` and
`build-xbox/hardware/upstream-wiiu-*` paths.

## Upstream synchronization (October 30, 2026)

Merged upstream `main` through
[`59057691`](https://github.com/ScratchEverywhere/ScratchEverywhere/commit/59057691)
from fork main `d35d77e7`. This imports eleven upstream commits after `ec2400eb`,
including microphone/loudness support, the NV2A effect-cache allocation retry,
NDS audio/assets fixes, PSP SDL3 migration and other platform build fixes.
The merge preserves the complete fork history and all existing Xbox/game work;
`backup/pre-upstream-20261030` retains the previous main locally. Existing
unmerged feature branches remain separate and unchanged.

The host event-dispatch harness now provides the new loudness dependency and
checks unavailable microphones and rising threshold crossings. Audio resampling
(160 streaming cases plus EOF/gain/pitch/reset), hat dispatch/allocation,
typed arithmetic/logic bytecode and costume-cache lifetime checks passed.

A native-only renderer configuration exposed the existing cross-renderer texture
cache dependency on `Image_Xbox` and SDL headers. Use the documented dual-backend
configuration (`SE_RENDERER=all`, `SE_WINDOWING=all`, `SE_AUDIO_ENGINE=all`)
for this validation. Native Xbox audio returns -1 for an unsupported microphone.
No console deployment or new hardware acceptance is implied by this sync.

The dual-backend NXDK Release build passed with forced 480p, native allocator,
and frame/thread profiling disabled. The resulting `build-xbox/default.xbe`
SHA-256 is `eb3492c2b7149a14200d02486a5d12b95cf886ebdb26655c255ac5f738a24535`.
Build logs are retained locally in `/tmp/upstream-sync-20261030-build-all.log`.

### Checking the disc image used for testing

When the build cache sets `EXTRACT_XISO_BIN=OFF`, a successful build updates the
XBE without regenerating `scratch-xbox.iso`; an older ISO may still be present.
Check the disc's embedded `default.xbe` against the executable under test before
using matching debugger symbols. The October 30 native regression uses a fresh
separate image with complete embedded-XBE byte comparison, not the stale primary
ISO. This does not change the cache's intentional packaging setting.

## Upstream synchronization (November 5, 2026)

Merged all 40 upstream commits through `7893048a` from fork main `2bf9fd13`.
The previous fork tip is retained locally at `backup/pre-upstream-20261105`.
This imports the SLJIT runtime, Xbox x87 JIT backend and 512KB main-thread stack,
string/list optimizations, numeric/boolean parity fixes, costume-cache changes,
translations and platform/build repairs.

The merge retains the fork's deferred thread disposal, broadcast index, controller
handoffs, pause/reset behavior, SVG growth, source-color collision recovery,
alpha-correct brightness and bounded pen readback. Broadcast dispatch now uses
upstream's JavaScript case normalization while keeping its cached listener index.
Upstream's numeric cache/conversion implementation supersedes the overlapping
fork optimization. JIT builds use upstream native arithmetic signatures so the
JIT can recognize them; non-JIT builds retain the fork's typed arithmetic ops.
The bytecode analyzer understands those retained ops, and cache version 7
invalidates older layouts. Host harnesses follow the new shared conversion/list
helpers and upstream's costume-cache state.

Validation: the normal dual-backend NXDK Release build succeeds with JIT on.
Fifteen host checks pass: numeric conversions, list operations, typed arithmetic,
thread lifetime, broadcast indexing, hat dispatch/allocation, costume lifetime,
Xbox costume caching, NV2A texture padding/DXT layout, color effects, collision
grid, native/SDL controller behavior and upstream string-conversion peepholes.
No physical-console deployment or runtime qualification is implied by this sync.
