# XODK performance in xemu

With per-script logging off on both SDKs, Appel Level 1 sustained 30.30 FPS on NXDK and 30.29 FPS on XODK. XODK reduced average script time from 8.93 to 7.02 ms per frame (21%) and average render time from 10.16 to 9.74 ms. The extra time available per frame is the main gain in this capped scene.

## Appel Level 1

| SDK | Completed-script logging | FPS | Mean frame (ms) | Mean window p95 (ms) | Script phase (ms/frame) | Render (ms/frame) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| NXDK | On, previous default | 6.06 | 165.13 | 167.73 | 153.14 | 11.72 |
| NXDK | Off, comparison build | 30.30 | 33.00 | 35.08 | 8.93 | 10.16 |
| XODK | On | 30.29 | 33.02 | 34.33 | 15.29 | 9.17 |
| XODK | Off, new default | 30.29 | 33.02 | 34.26 | 7.02 | 9.74 |

The project browser opened the same controller-adapted Appel from the emulated hard drive in each trial (SHA-256 `6ccd3f176055b750b43a4b1c75d67c56ab0c07428930338d46d53f93e5fb825e`). Queued inputs selected Play and Level 1, then moved right and jumped. The emulator captured the opening terrain. The two logging-off builds finished at the same wall in Level 1. The slower NXDK logging-on run finished nearer the spawn point. [XODK gameplay capture](benchmarks/xbox-xodk/appel-level1.png) Each row covers four consecutive 120-frame windows after the scripted input, with one additional boundary window discarded.

The old Xbox diagnostic formats and writes one line every time a Scratch thread finishes. An Appel window could generate roughly 25,000 of those lines. All four builds kept UDP frame profiling enabled. Console output and network transport are part of the logging-on result. The new default preserves the counters and makes their output opt-in with `SE_XBOX_TRACE_JIT_EXEC=ON`. On XODK, disabling those lines freed another 8.27 ms of script time per frame in this test. For the NXDK comparison row, we disabled only the same log statement on top of the baseline patch.

## Fixture and Hopper

The following trials kept the previous per-script diagnostic enabled on both SDKs to measure the port before the logging change. Hopper's scripted round averaged 30.30 FPS on both. The simpler Xbox fixture crossed 50 ms more often with XODK.

| Workload | SDK | FPS | Mean frame (ms) | Mean window p95 (ms) | Render (ms/frame) | Script phase (ms/frame) | Frames over 50 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Xbox fixture | NXDK | 30.04 | 33.29 | 50.42 | 11.45 | 16.17 | 144 / 1,440 |
| Xbox fixture | XODK | 30.00 | 33.33 | 50.57 | 11.13 | 16.67 | 355 / 1,440 |
| Hopper title | NXDK | 30.30 | 33.01 | 34.30 | 9.29 | 0.89 | 22 / 1,440 |
| Hopper title | XODK | 30.29 | 33.02 | 33.57 | 9.43 | 0.23 | 3 / 1,440 |
| Hopper round | NXDK | 30.30 | 33.01 | 34.27 | 9.37 | 1.07 | 17 / 1,440 |
| Hopper round | XODK | 30.30 | 33.01 | 33.59 | 9.26 | 0.49 | 7 / 1,440 |

The round used the same queued Start, A and D-pad Right inputs after warm-up. Both builds reached the score screen. Scores varied across runs, which affects the exact sequence of game states. On the fixture, the p95 on both builds was close to the 50 ms hitch threshold.

## How the measurements were taken

- Scratch Everywhere upstream was merged at `3c06449e`. The NXDK comparison used the fork's resulting merge `62dc1840`, NXDK `14d5ee97` and the fork's Homebrew LLVM 23 build. Upstream's new replay code needed a small baseline-only compatibility patch to compile with NXDK. Replay was idle throughout. [Baseline patch](benchmarks/xbox-xodk/nxdk-baseline.patch)
- The XODK side used v0.1.3, commit `2df93fdf`, with LLVM 21. Both sides were Release builds with the native renderer, window and audio engine, the bytecode VM and SLJIT, a forced 640 × 480 output, frame profiling and UDP logging. Downloads, cloud variables and DECtalk were off for the comparison. The regular release enables all three.
- The host used Apple M2 (24 GB) and xemu-macos 0.16.4 with the Vulkan/MoltenVK renderer. Each run started from private copies of the same HDD and EEPROM, NAT networking, xemu's RAM setting at 128 MB, and a keyboard-backed port-one controller. Both guests selected the runtime's 6 MiB archive budget during the Appel disk test, which is the smaller-memory configuration. The measurements use guest clocks. Other host processes were active during some passes. [Emulator release](https://github.com/MichaelJSr/xemu-macos/releases/tag/v0.16.4)
- Appel used one measured run per configuration. The filtered UDP receiver continuously drained the socket and retained every frame report. Each fixture and Hopper trial recorded seven consecutive 120-frame reports over UDP. The table discards the first window of each boot and pools six windows from each of two boots. FPS is one million divided by mean frame time in microseconds. The p95 column averages the guest's window percentiles. Render and script times are measured phases of the runtime loop. [Guest frame reports](benchmarks/xbox-xodk/frame-profiles.txt)

To reproduce a profiled build, use a separate build directory and place the chosen project at `romfs/project.sb3`.

```sh
BUILD_DIR=build-xodk-profile bash scripts/build-xbox.sh \
  -DSE_RENDERER=xbox -DSE_WINDOWING=xbox -DSE_AUDIO_ENGINE=xbox \
  -DSE_XBOX_FORCE_480P=ON -DSE_XBOX_PROFILE_FRAMES=ON \
  -DSE_XBOX_TRACE_LOG_HOST=10.0.2.2 \
  -DSE_CLOUDVARS=OFF -DSE_DOWNLOAD=OFF -DSE_DECTALK=OFF
```

Add `-DSE_XBOX_TRACE_JIT_EXEC=ON` to reproduce the earlier logging behavior. For the Appel disk test, build without an embedded project and use the same seeded disk on both sides. Use the same SB3 bytes on both sides. The generated Xbox fixture had SHA-256 `76b8d0ddaa1cf52e660707246a35876f45d4ca4775c3586ff31bb5e9faef8387`, and the tested Hopper archive had SHA-256 `0eb1e25bef8850ffce783888d74d82add0e4718873beda01fcc33a44a90e9db8`. Start the existing UDP receiver before booting the ISO. The `FrameProfile` records carry the window metrics. [Network logging instructions](xbox-network-logging.md)

## Release smoke test

The default XODK build booted on a 64 MB xemu guest, listed projects from the emulated E drive, and opened 2048 with the controller. The game reached its title screen. This smoke test covers a separate, unprofiled release configuration.

The initial embedded Appel XODK run repeatedly restarted while parsing its 3 MB project JSON. Reading the stored SB3 directly from the executable removed two full-archive copies and let the embedded build render the title screen. That run still reported allocation failures for an approximately 8 MB MP3 and some SVG buffers. Use the hard-drive project browser for this game. The external copy reached Level 1 and supplied the performance measurements.
