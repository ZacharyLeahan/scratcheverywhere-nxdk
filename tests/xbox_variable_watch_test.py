#!/usr/bin/env python3
"""Exercise the real watch header with a controlled clock and stage (ASan/UBSan)."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--json-include", type=Path)
args = parser.parse_args()
json_include = args.json_include
if json_include is None:
    cache = ROOT / os.environ.get("BUILD_DIR", "build-xodk") / "CMakeCache.txt"
    if cache.exists():
        for line in cache.read_text().splitlines():
            if line.startswith("yyjson_SOURCE_DIR:STATIC="):
                json_include = Path(line.split("=", 1)[1]) / "src"
if json_include is None or not (json_include / "yyjson.h").exists():
    parser.error("configure the Xbox build first, or pass --json-include with yyjson.h")

with tempfile.TemporaryDirectory(prefix="xbox-variable-watch-") as directory:
    work = Path(directory)
    (work / "SDL3").mkdir()
    (work / "SDL3/SDL_timer.h").write_text("""#pragma once
#include <cstdint>
using Uint64 = std::uint64_t;
inline Uint64 testTick = 1000;
inline Uint64 SDL_GetTicks() { return testTick; }
""")
    (work / "runtime.hpp").write_text("""#pragma once
#include <map>
#include <string>
#include <vector>
#include <se_json.hpp>
struct Variable { std::string name, value; };
struct Stage {
    std::map<std::string, Variable> variables;
    std::string name;
    bool isStage = false, isClone = false, toDelete = false, visible = true;
    int currentCostume = 0;
    double xPosition = 0, yPosition = 0;
    float rotation = 90;
};
namespace Scratch {
inline Stage *stageSprite = nullptr;
#ifdef SE_XBOX_TRACE_WATCH_VARIABLES_ENABLED
inline std::vector<Stage *> sprites;
#endif
}
""")
    (work / "blockExecutor.hpp").write_text("""#pragma once
#include <runtime.hpp>
namespace BlockExecutor {
inline unsigned reads = 0;
struct Value { std::string text; std::string asString() const { return text; } };
inline Value getVariableValue(const std::string &id, Stage *stage) {
    ++reads; return {stage->variables.at(id).value};
}
}
""")
    (work / "log.hpp").write_text("""#pragma once
#include <string>
#include <vector>
namespace Log {
inline std::vector<std::string> lines;
inline void log(const std::string &line) { lines.push_back(line); }
}
""")
    (work / "xbox_variable_watch_config.hpp").write_text(
        '#define SE_XBOX_TRACE_WATCH_VARIABLES "PLAYER X,TICK,LEVEL #,MISSING,BAD,'
        'sprite:frog:x,sprite:frog:y,sprite:frog:costume,sprite:frog:direction,'
        'sprite:frog:visible,sprite:missing:x,sprite:clone:x,sprite:frog:unknown"\n'
    )
    source = work / "watch.cpp"
    source.write_text(r'''
#include <SDL3/SDL_timer.h>
#include <blockExecutor.hpp>
#include <log.hpp>
#include "xbox_variable_watch.hpp"
#include <cassert>
#include <iostream>
#include <limits>

int main() {
    Stage stage{{{"x", {"PLAYER X", "12.5"}}, {"tick", {"TICK", "0"}},
                 {"level", {"LEVEL #", "2"}}, {"bad", {"BAD", "\xff"}}}};
    Scratch::stageSprite = &stage;
#ifdef SE_XBOX_TRACE_WATCH_VARIABLES_ENABLED
    Stage frog, clone, deleting, stageShadow, cloneOnly;
    frog.name = "frog"; frog.xPosition = 12.3456789; frog.yPosition = -0.125;
    frog.currentCostume = 2; frog.rotation = 180;
    clone.name = "frog"; clone.isClone = true; clone.xPosition = 999;
    deleting.name = "frog"; deleting.toDelete = true; deleting.xPosition = 777;
    stageShadow.name = "frog"; stageShadow.isStage = true; stageShadow.xPosition = 555;
    cloneOnly.name = "clone"; cloneOnly.isClone = true;
    Scratch::sprites = {nullptr, &clone, &deleting, &stageShadow, &frog, &cloneOnly};
#endif
    XboxVariableWatch::reset();
    XboxVariableWatch::sample();
#ifdef SE_XBOX_TRACE_WATCH_VARIABLES_ENABLED
    assert(Log::lines.size() == 1);
    auto first = sejson::Mut::parse(Log::lines[0].substr(12));
    assert(first["sample"].get<int>() == 0 && first["tick_ms"].get<int>() == 1000);
    assert(first["variables"]["PLAYER X"].get<std::string>() == "12.5");
    assert(first["variables"]["LEVEL #"].get<std::string>() == "2");
    assert(first["variables"]["MISSING"].is_null());
    assert(first["variables"]["BAD"].get<std::string>() == "\xef\xbf\xbd");
    assert(std::stod(first["variables"]["sprite:frog:x"].get<std::string>()) == frog.xPosition);
    assert(std::stod(first["variables"]["sprite:frog:y"].get<std::string>()) == -0.125);
    assert(first["variables"]["sprite:frog:costume"].get<std::string>() == "3");
    assert(std::stod(first["variables"]["sprite:frog:direction"].get<std::string>()) == 180);
    assert(first["variables"]["sprite:frog:visible"].get<std::string>() == "true");
    assert(first["variables"]["sprite:missing:x"].is_null());
    assert(first["variables"]["sprite:clone:x"].is_null());
    assert(first["variables"]["sprite:frog:unknown"].is_null());
    const unsigned reads = BlockExecutor::reads;
    for (testTick = 1001; testTick < 1100; ++testTick) XboxVariableWatch::sample();
    assert(Log::lines.size() == 1 && BlockExecutor::reads == reads);
    XboxVariableWatch::sample(); // Unchanged values produce no second packet.
    assert(Log::lines.size() == 1);
    stage.variables.at("x").value = "13";
    testTick = 1199; XboxVariableWatch::sample();
    assert(Log::lines.size() == 1);
    testTick = 1200; XboxVariableWatch::sample();
    assert(Log::lines.size() == 2);
    auto second = sejson::Mut::parse(Log::lines.back().substr(12));
    assert(second["sample"].get<int>() == 1 && second["tick_ms"].get<int>() == 1200);
    assert(second["variables"]["PLAYER X"].get<std::string>() == "13");
    Scratch::stageSprite = nullptr;
    testTick = 1300; XboxVariableWatch::sample();
    assert(Log::lines.size() == 2);
    Scratch::stageSprite = &stage;

    XboxVariableWatch::reset(); Log::lines.clear(); BlockExecutor::reads = 0;
    for (unsigned i = 0; i < 4100; ++i) {
        testTick = 2000 + i * 100;
        stage.variables.at("tick").value = std::to_string(i);
        XboxVariableWatch::sample();
    }
    assert(Log::lines.size() == 4097); // 4096 samples, then one limit marker.
    assert(BlockExecutor::reads == 4096 * 4);
    assert(sejson::Mut::parse(Log::lines[4095].substr(12))["sample"].get<int>() == 4095);
    assert(Log::lines.back().find("limit reached") != std::string::npos);
    XboxVariableWatch::reset();
    testTick += 100; XboxVariableWatch::sample();
    assert(sejson::Mut::parse(Log::lines.back().substr(12))["sample"].get<int>() == 0);
    // Observer reads never replace or add to the source variables.
    assert(stage.variables.size() == 4);
    assert(stage.variables.at("x").value == "13");
    assert(stage.variables.at("level").value == "2");
    assert(stage.variables.at("bad").value == "\xff");
    const auto stageBefore = stage.variables.at("x").value;
    frog.xPosition = 16.75; frog.yPosition = -9;
    frog.currentCostume = 3; frog.rotation = -90; frog.visible = false;
    testTick += 100; XboxVariableWatch::sample();
    auto moved = sejson::Mut::parse(Log::lines.back().substr(12))["variables"];
    assert(std::stod(moved["sprite:frog:x"].get<std::string>()) == 16.75);
    assert(std::stod(moved["sprite:frog:y"].get<std::string>()) == -9);
    assert(moved["sprite:frog:costume"].get<std::string>() == "4" && moved["sprite:frog:visible"].get<std::string>() == "false");
    assert(std::stod(moved["sprite:frog:direction"].get<std::string>()) == -90);
    assert(stage.variables.at("x").value == stageBefore);
    assert(frog.xPosition == 16.75 && frog.yPosition == -9 && !frog.visible);

    frog.xPosition = std::numeric_limits<double>::quiet_NaN();
    frog.yPosition = std::numeric_limits<double>::infinity();
    testTick += 100; XboxVariableWatch::sample();
    auto invalid = sejson::Mut::parse(Log::lines.back().substr(12))["variables"];
    assert(invalid["sprite:frog:x"].is_null() && invalid["sprite:frog:y"].is_null());
    stage.variables.emplace("literal", Variable{"sprite:frog:x", "literal stage value"});
    testTick += 100; XboxVariableWatch::sample();
    auto literal = sejson::Mut::parse(Log::lines.back().substr(12))["variables"];
    assert(literal["sprite:frog:x"].get<std::string>() == "literal stage value");
    frog.toDelete = true;
    testTick += 100; XboxVariableWatch::sample();
    auto removed = sejson::Mut::parse(Log::lines.back().substr(12))["variables"];
    assert(removed["sprite:frog:x"].get<std::string>() == "literal stage value");
    assert(removed["sprite:frog:costume"].is_null());
    assert(removed["sprite:frog:visible"].is_null());
    assert(stage.variables.at("literal").value == "literal stage value");
    std::cout << "Watch cadence, suppression, text, cap, reset, original-sprite fields and read-only checks passed.\n";
#else
    assert(Log::lines.empty() && BlockExecutor::reads == 0);
    std::cout << "Disabled watch performs no logging or variable reads.\n";
#endif
}
''')
    json_obj = work / "yyjson.o"
    subprocess.run(["clang", "-O1", "-fsanitize=address,undefined", "-c", str(json_include / "yyjson.c"), "-o", str(json_obj)], check=True)
    for enabled in [False, True]:
        exe = work / ("watch-on" if enabled else "watch-off")
        subprocess.run([
            "clang++", "-std=c++17", "-D__XBOX__", "-fsanitize=address,undefined",
            *(["-DSE_XBOX_TRACE_WATCH_VARIABLES_ENABLED"] if enabled else []),
            "-I", str(work), "-I", str(ROOT / "include"), "-I", str(json_include),
            str(source), str(json_obj), "-o", str(exe),
        ], check=True)
        subprocess.run([str(exe)], check=True)
