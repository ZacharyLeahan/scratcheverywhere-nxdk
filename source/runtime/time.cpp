#include "time.hpp"
#include <chrono>
#include <cmath>
#include <cstddef>
#include <ctime>

#ifdef __XBOX__
#include <SDL3/SDL_time.h>
#endif

namespace {
double virtualUnixMs = -1;

std::tm localCalendar() {
    if (virtualUnixMs >= 0) {
        const time_t virtualTime = static_cast<time_t>(virtualUnixMs / 1000.0);
        std::tm calendar{};
#if defined(_WIN32) && !defined(__XBOX__)
        gmtime_s(&calendar, &virtualTime);
#else
        gmtime_r(&virtualTime, &calendar);
#endif
        return calendar;
    }
#ifdef __XBOX__
    SDL_Time now{};
    SDL_DateTime local{};
    std::tm calendar{};
    if (SDL_GetCurrentTime(&now) && SDL_TimeToDateTime(now, &local, true)) {
        calendar.tm_year = local.year - 1900;
        calendar.tm_mon = local.month - 1;
        calendar.tm_mday = local.day;
        calendar.tm_wday = local.day_of_week;
        calendar.tm_hour = local.hour;
        calendar.tm_min = local.minute;
        calendar.tm_sec = local.second;
    }
    return calendar;
#else
    const time_t unixTime = time(nullptr);
    return *localtime(&unixTime);
#endif
}
} // namespace

int TimeSE::getHours() {
    return localCalendar().tm_hour;
}

int TimeSE::getMinutes() {
    return localCalendar().tm_min;
}

int TimeSE::getSeconds() {
    return localCalendar().tm_sec;
}

int TimeSE::getDay() {
    return localCalendar().tm_mday;
}

int TimeSE::getDayOfWeek() {
    return localCalendar().tm_wday + 1;
}

int TimeSE::getMonth() {
    return localCalendar().tm_mon + 1;
}

int TimeSE::getYear() {
    return localCalendar().tm_year + 1900;
}

double TimeSE::getDaysSince2000() {
    if (virtualUnixMs >= 0) return (std::floor(virtualUnixMs) - 946684800000.0) / 86400000.0;
#ifdef __XBOX__
    SDL_Time now{};
    if (!SDL_GetCurrentTime(&now)) return 0.0;
    return (now / 1000000 - 946684800000LL) / 86400000.0;
#else
    const auto now = std::chrono::system_clock::now();

    static const auto start = [] {
        struct tm start_tm = {.tm_sec = 0, .tm_min = 0, .tm_hour = 0, .tm_mday = 1, .tm_mon = 0, .tm_year = 2000 - 1900};
        return std::chrono::system_clock::from_time_t(mktime(&start_tm));
    }();

    const auto millis = std::chrono::duration_cast<std::chrono::milliseconds>(now - start).count();

    return millis / 86400000.0;
#endif
}

int64_t TimeSE::getUnixSeconds() {
    if (virtualUnixMs >= 0) return static_cast<int64_t>(virtualUnixMs / 1000.0);
    return static_cast<int64_t>(time(nullptr));
}

void TimeSE::setVirtualUnixMs(double unixMs) {
    virtualUnixMs = unixMs;
}

double TimeSE::getVirtualUnixMs() {
    return virtualUnixMs;
}
