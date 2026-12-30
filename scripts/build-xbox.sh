#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
cache="$root/.cache/toolchains"
revision=$(cat "$root/cmake/xodk-revision.txt")
source_dir="$cache/xodk-src-$revision"
if [[ "$(uname -s)" == Darwin ]]; then
    export XODK_LLVM="${XODK_LLVM:-$(brew --prefix llvm@21)}"
    export PATH="$(brew --prefix lld@21)/bin:$PATH"
fi
if [[ -z "${XODK_DIR:-}" ]]; then
    cmake "-DSOURCE_DIR=$source_dir" -P "$root/cmake/prepare-xodk.cmake"
    export XODK_DIR="$source_dir/build/sdk/xodk"
    host_tools="$XODK_DIR/bin"
else
    cmake "-DSOURCE_DIR=$source_dir" -DSOURCE_ONLY=ON -P "$root/cmake/prepare-xodk.cmake"
    host_tools="$XODK_DIR/bin"
    if [[ "$(uname -s)-$(uname -m)" != Linux-x86_64 ]]; then
        host_tools="$cache/xodk-host/$revision"
        if [[ ! -x "$host_tools/cxbe" || ! -x "$host_tools/extract-xiso" ]]; then
            git -C "$source_dir" submodule update --init --depth 1 third_party/extract-xiso
            mkdir -p "$host_tools"
            c++ -O2 "$source_dir"/tools/cxbe/*.cpp -o "$host_tools/cxbe"
            cc -O2 -D"__$(uname -s | tr '[:lower:]' '[:upper:]')__" "$source_dir/third_party/extract-xiso/extract-xiso.c" -o "$host_tools/extract-xiso"
        fi
    fi
fi
export CATALOG_NON_INTERACTIVE=1
build="${BUILD_DIR:-build-xodk}"
# CMake caches the SDK's absolute include paths on the first configure.
# Refresh its language flags when reusing a build configured for another release.
if [[ -f "$build/CMakeCache.txt" ]]; then
    previous_sdk=$(sed -n 's/^SE_XODK_SDK_DIR:[^=]*=//p' "$build/CMakeCache.txt")
    previous_source=$(sed -n 's/^XODK_SOURCE_DIR:[^=]*=//p' "$build/CMakeCache.txt")
    if [[ "$previous_sdk" != "$XODK_DIR" || "$previous_source" != "$source_dir" ]]; then
        set -- -U CMAKE_C_FLAGS -U CMAKE_CXX_FLAGS -U CMAKE_ASM_FLAGS "$@"
    fi
fi
mkdir -p romfs
cmake -S . -B "$build" -DCMAKE_TOOLCHAIN_FILE="$root/cmake/toolchain-xodk.cmake" \
    -DSE_XODK_SDK_DIR:INTERNAL="$XODK_DIR" -DXODK_SOURCE_DIR="$source_dir" -DXODK_HOST_TOOLS="$host_tools" -DXBOX=ON -DCMAKE_BUILD_TYPE=Release "$@"
cmake --build "$build" --parallel "${BUILD_JOBS:-4}"
