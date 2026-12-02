#!/usr/bin/env python3
"""Exercise the native Xbox frame gate with a controlled vertical blank counter."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = (root / "source/renderers/xbox/renderer_xbox.cpp").read_text()
start = source.index("std::optional<bool> Renderer_Xbox::gameFrameDue(")
method = source[start:source.index("\n}", start) + 2]

with tempfile.TemporaryDirectory(prefix="xbox-cadence-") as directory:
    work = Path(directory)
    (work / "test.cpp").write_text(r"""
#include <cassert>
#include <cstdint>
#include <optional>

static uint32_t blank;
static uint32_t xodk_gpu_get_vertical_blank_count() { return blank; }
struct Renderer_Xbox {
    int refreshHz;
    uint32_t lastGameBlank;
    std::optional<bool> gameFrameDue(int fps);
};
""" + method + r"""
int main() {
    Renderer_Xbox renderer{60, 0};
    for (blank = 1; blank <= 3600; ++blank) {
        assert(renderer.gameFrameDue(30) == (blank % 2 == 0));
        assert(renderer.gameFrameDue(30) == false);
    }
    blank += 10;
    assert(renderer.gameFrameDue(30) == true);
    assert(renderer.gameFrameDue(30) == false); // a late poll cannot cause a burst

    ++blank;
    assert(renderer.gameFrameDue(60) == true);
    assert(renderer.gameFrameDue(60) == false);

    renderer = {50, UINT32_MAX - 1};
    blank = UINT32_MAX;
    assert(renderer.gameFrameDue(25) == false);
    blank = 0;
    assert(renderer.gameFrameDue(25) == true);
    assert(!renderer.gameFrameDue(30).has_value());
    assert(!renderer.gameFrameDue(120).has_value());
    assert(!renderer.gameFrameDue(0).has_value());
    renderer.refreshHz = 0;
    assert(!renderer.gameFrameDue(30).has_value());
}
""")
    exe = work / "test"
    subprocess.run(["c++", "-std=c++17", str(work / "test.cpp"), "-o", str(exe)], check=True)
    subprocess.run([str(exe)], check=True)
print("PASS: 60 Hz cadence, repeated/late polls, 50 Hz, counter wrap and timer fallback")
