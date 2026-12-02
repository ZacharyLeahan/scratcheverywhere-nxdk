#!/usr/bin/env python3
"""Exercise the real Xbox date reporters with a controlled SDK clock."""
import datetime as dt
import pathlib
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
UTC = dt.timezone.utc
epoch = dt.datetime(2000, 1, 1, tzinfo=UTC)
file_epoch = dt.datetime(1970, 1, 1, tzinfo=UTC)
cases = [
    # UTC instants and console offsets; local and UTC dates deliberately differ.
    (dt.datetime(1999, 12, 31, 23, 59, 59, 999000, UTC), 0),
    (epoch, 0),
    (epoch, -300),
    (epoch + dt.timedelta(hours=12), 330),
    (dt.datetime(2000, 2, 29, 23, 59, 59, 123000, UTC), 120),
    (dt.datetime(2026, 10, 26, 0, 0, 0, 1000, UTC), -240),
    (dt.datetime(2026, 12, 31, 23, 45, 12, 750000, UTC), 840),
    (dt.datetime(2100, 3, 1, 1, 2, 3, 456000, UTC), -720),
]

checks = []
for instant, offset in cases:
    local = instant.astimezone(dt.timezone(dt.timedelta(minutes=offset)))
    delta = instant - file_epoch
    ticks = ((delta.days * 86400 + delta.seconds) * 1000000 + delta.microseconds) * 1000
    expected = (instant - epoch).total_seconds() / 86400
    checks.append(f"""
    clockLocal = {{{local.year}, {local.month}, {local.day}, {local.hour}, {local.minute},
                  {local.second}, {local.microsecond * 1000}, {(local.weekday() + 1) % 7}, {offset * 60}}};
    clockUtc = {ticks}LL;
    assert(TimeSE::getYear() == {local.year});
    assert(TimeSE::getMonth() == {local.month});
    assert(TimeSE::getDay() == {local.day});
    assert(TimeSE::getDayOfWeek() == {(local.weekday() + 1) % 7 + 1});
    assert(TimeSE::getHours() == {local.hour});
    assert(TimeSE::getMinutes() == {local.minute});
    assert(TimeSE::getSeconds() == {local.second});
    assert(std::abs(TimeSE::getDaysSince2000() - ({expected!r})) < 1e-10);
""")

with tempfile.TemporaryDirectory(prefix="xbox-time-") as directory:
    work = pathlib.Path(directory)
    (work / "SDL3").mkdir()
    (work / "SDL3/SDL_time.h").write_text("""#pragma once
#include <cstdint>
using SDL_Time = int64_t;
struct SDL_DateTime { int year, month, day, hour, minute, second, nanosecond, day_of_week, utc_offset; };
bool SDL_GetCurrentTime(SDL_Time*);
bool SDL_TimeToDateTime(SDL_Time, SDL_DateTime*, bool);
""")
    (work / "clock.cpp").write_text("""#include "time.hpp"
#include <SDL3/SDL_time.h>
#include <cassert>
#include <cmath>
#include <cstdlib>
#include <ctime>
static SDL_DateTime clockLocal;
static SDL_Time clockUtc;
static int localReads = 0, utcReads = 0;
bool SDL_GetCurrentTime(SDL_Time* out) { *out = clockUtc; ++utcReads; return true; }
bool SDL_TimeToDateTime(SDL_Time t, SDL_DateTime* out, bool local) {
    assert(t == clockUtc && local); *out = clockLocal; ++localReads; return true;
}
// Any accidental return to the broken CRT path must fail this test.
extern "C" struct tm* localtime(const time_t*) { std::abort(); }
extern "C" time_t mktime(struct tm*) { std::abort(); }
int main() {
""" + "".join(checks) + f"""
    assert(localReads == {len(cases) * 7});
    assert(utcReads == {len(cases) * 8});
    TimeSE::setVirtualUnixMs(946684800000LL);
    assert(TimeSE::getYear() == 2000 && TimeSE::getHours() == 0 && TimeSE::getDaysSince2000() == 0.0);
}}
""")
    exe = work / "clock"
    subprocess.run([
        "clang++", "-std=c++17", "-D__XBOX__", "-fsanitize=address,undefined",
        "-I", str(work), "-I", str(ROOT / "include/runtime"),
        "-I", str(ROOT / "include"), str(ROOT / "source/runtime/time.cpp"),
        str(work / "clock.cpp"), "-o", str(exe),
    ], check=True)
    subprocess.run([str(exe)], check=True)

print(f"Xbox date reporters passed {len(cases)} clock cases (ASan/UBSan).")
