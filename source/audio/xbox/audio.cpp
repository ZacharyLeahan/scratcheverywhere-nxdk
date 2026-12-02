#include "audio_xbox.hpp"
#include "audiostack.hpp"
#include <SDL3/SDL.h>
#include <atomic>
#include <xodk/audio/apu.h>

// The DPC only signals completion. Mixing and decoding run on the audio thread.
struct SoundDevice_XboxAudio::Output {
#ifdef ENABLE_AUDIO
    static constexpr int frames = 2048;
    xodk_audio_voice voice{};
    alignas(64) int16_t samples[2][frames * 2]{};
    xodk_audio_buffer buffers[2]{{samples[0], sizeof(samples[0])}, {samples[1], sizeof(samples[1])}};
    SDL_Semaphore *played = nullptr;
    SDL_Thread *thread = nullptr;
    std::atomic<bool> running{false};
    bool acquired = false;
    bool created = false;

    static void completed(xodk_audio_voice *, void *context) {
        SDL_SignalSemaphore(static_cast<Output *>(context)->played);
    }
    static int SDLCALL mix(void *context) {
        auto &out = *static_cast<Output *>(context);
        int index = 0;
        for (;;) {
            SDL_WaitSemaphore(out.played);
            if (!out.running.load()) return 0;
            Mixer::requestSound(out.samples[index], frames);
            if (xodk_audio_queue_buffer(&out.voice, &out.buffers[index]) != XODK_AUDIO_SUCCESS) return 1;
            if (xodk_audio_get_voice_state(&out.voice) != XODK_AUDIO_PLAYING)
                xodk_audio_start_voice(&out.voice);
            index ^= 1;
        }
    }
    ~Output() {
        if (created) xodk_audio_set_buffer_callback(&voice, nullptr, nullptr);
        if (thread) {
            running.store(false);
            SDL_SignalSemaphore(played);
            SDL_WaitThread(thread, nullptr);
        }
        if (created) {
            xodk_audio_stop_voice(&voice);
            xodk_audio_destroy_voice(&voice);
        }
        if (played) SDL_DestroySemaphore(played);
        if (acquired) xodk_audio_release();
    }
#endif
};

SoundDevice_XboxAudio::SoundDevice_XboxAudio() {
#ifdef ENABLE_AUDIO
    output = new Output;
    auto &out = *output;
    auto result = xodk_audio_acquire();
    out.acquired = result == XODK_AUDIO_SUCCESS;
    xodk_audio_format format{static_cast<uint32_t>(Mixer::rate), 2, 2, XODK_AUDIO_PCM, XODK_AUDIO_STREAM_2D};
    if (out.acquired) {
        result = xodk_audio_create_voice(&out.voice, &format);
        out.created = result == XODK_AUDIO_SUCCESS;
    }
    if (out.created) {
        out.played = SDL_CreateSemaphore(0);
        if (!out.played) { error = SDL_GetError(); return; }
        xodk_audio_set_buffer_callback(&out.voice, Output::completed, &out);
        for (auto &buffer : out.buffers) {
            result = xodk_audio_queue_buffer(&out.voice, &buffer);
            if (result != XODK_AUDIO_SUCCESS) break;
        }
        if (result == XODK_AUDIO_SUCCESS) {
            out.running.store(true);
            out.thread = SDL_CreateThread(Output::mix, "Scratch audio", &out);
            if (!out.thread) { error = SDL_GetError(); return; }
            result = xodk_audio_start_voice(&out.voice);
        }
    }
    if (result != XODK_AUDIO_SUCCESS) error = xodk_audio_describe_result(result);
#else
    error = "Audio is not enabled.";
#endif
}

SoundDevice_XboxAudio::~SoundDevice_XboxAudio() {
    delete output;
#ifdef ENABLE_AUDIO
    Mixer::cleanupAudio();
#endif
}
