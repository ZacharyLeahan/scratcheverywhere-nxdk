#include <SDL3/SDL_timer.h>
#include <timer.hpp>
#include <replay.hpp>

std::atomic<int64_t> Replay::clockNs{-1};

static inline uint64_t nowNs() {
    const int64_t virtualNs = Replay::clockNs.load(std::memory_order_relaxed);
    if (virtualNs >= 0) return static_cast<uint64_t>(virtualNs);
    return SDL_GetTicksNS();
}

Timer::Timer(const bool autoStart) {
    if (autoStart) start();
}

void Timer::start() {
    startTime = nowNs();
}

uint64_t Timer::getTimeMs() {
    uint64_t currentTime = nowNs();
    uint64_t diffNs = currentTime - startTime;
    return diffNs / 1000000;
}

double Timer::getTimeMsDouble() {
    uint64_t currentTime = nowNs();

    uint64_t diffNs = currentTime - startTime;
    return static_cast<double>(diffNs) / 1000000.0;
}
