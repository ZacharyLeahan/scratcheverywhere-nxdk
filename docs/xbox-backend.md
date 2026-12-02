# Original Xbox backend

The `xbox` renderer and windowing backend use the NV2A GPU directly through
the XODK GPU command buffer and contiguous GPU heap. The Xbox input backend reads XID gamepad reports through XODK.

Use these CMake selections for a dedicated Xbox build:

```text
SE_RENDERER=xbox
SE_WINDOWING=xbox
SE_AUDIO_ENGINE=xbox
```

The default `xbox` audio engine queues stereo PCM buffers on an XODK APU voice. The completion callback wakes a worker thread to mix the next buffer.

Existing Xbox CMake caches selecting `nv2a` rendering or `nv2a`/`sdl3` windowing
migrate to `xbox`. Saved renderer/windowing names `NV2A` and legacy `SDL3`
migrate to `Xbox` when using the Xbox renderer. The canonical command-line
option is `--xbox`; `--nv2a` remains a compatibility alias.

The existing NV2A texture-cache directory names and formats are preserved.
Compatible cache files from the removed renderer remain readable through a
naming-only compatibility helper, without linking its implementation.

GPU-specific diagnostic flags keep their `NV2A` names.
`SE_XBOX_NV2A_HYBRID_HUE`, `SE_XBOX_NV2A_BENCHMARK`, and
`SE_XBOX_NV2A_RESIDENCY_EXPERIMENT` remain OFF by default.

Use `SE_XBOX_TRACE_JIT_EXEC=ON` to log native and interpreter counters when each Scratch thread completes. Busy games can finish thousands of short threads per second. Normal releases leave this diagnostic off.
