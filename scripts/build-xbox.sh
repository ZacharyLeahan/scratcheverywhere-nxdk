#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
cache="$root/.cache/toolchains"
version=0.1.15
revision=f4a654822dfb8e008c4cf9ae75f8dfd6cadeb729
release="xodk_v${version}_linux_x86_64"
release_dir="$cache/xodk-release"
if [[ -z "${XODK_DIR:-}" ]]; then
    export XODK_DIR="$release_dir/$release/xodk"
    if [[ ! -f "$XODK_DIR/lib/libxodk.a" ]]; then
        mkdir -p "$release_dir"
        archive="$release_dir/$release.zip"
        curl --fail --location --retry 3 "https://github.com/kooscode/xodk/releases/download/v$version/$release.zip" -o "$archive"
        echo "4185eae4f49e46b1494b00a445d6bc84c3fcfe87b679d30bd54646ff30fa51a9  $archive" | shasum -a 256 -c -
        unzip -oq "$archive" -d "$release_dir"
    fi
fi
source_dir="$cache/xodk-src-$revision"
if [[ ! -d "$source_dir/.git" ]]; then
    git clone --no-checkout https://github.com/ZacharyLeahan/xodk.git "$source_dir"
    git -C "$source_dir" fetch origin "$revision"
    git -C "$source_dir" checkout --detach "$revision"
fi
[[ "$(git -C "$source_dir" rev-parse HEAD)" == "$revision" ]]
git -C "$source_dir" submodule update --init third_party/mbedtls
host_tools="$XODK_DIR/bin"
if [[ "$(uname -s)-$(uname -m)" != Linux-x86_64 ]]; then
    host_tools="$cache/xodk-host/$revision"
    if [[ ! -x "$host_tools/cxbe" || ! -x "$host_tools/extract-xiso" ]]; then
        git -C "$source_dir" submodule update --init third_party/extract-xiso
        mkdir -p "$host_tools"
        c++ -O2 "$source_dir"/tools/cxbe/*.cpp -o "$host_tools/cxbe"
        cc -O2 -D"__$(uname -s | tr '[:lower:]' '[:upper:]')__" "$source_dir/third_party/extract-xiso/extract-xiso.c" -o "$host_tools/extract-xiso"
    fi
fi
if [[ "$(uname -s)" == Darwin ]]; then
    export XODK_LLVM="${XODK_LLVM:-$(brew --prefix llvm@21)}"
    export PATH="$(brew --prefix lld@21)/bin:$PATH"
fi
export CATALOG_NON_INTERACTIVE=1
build="${BUILD_DIR:-build-xodk}"
# CMake caches the SDK's absolute include paths on the first configure.
# Refresh its language flags when reusing a build configured for another release.
if [[ -f "$build/CMakeCache.txt" ]]; then
    previous_source=$(sed -n 's/^XODK_SOURCE_DIR:[^=]*=//p' "$build/CMakeCache.txt")
    if [[ -n "$previous_source" && "$previous_source" != "$source_dir" ]]; then
        set -- -U CMAKE_C_FLAGS -U CMAKE_CXX_FLAGS -U CMAKE_ASM_FLAGS "$@"
    fi
fi
mkdir -p romfs
cmake -S . -B "$build" -DCMAKE_TOOLCHAIN_FILE="$root/cmake/toolchain-xodk.cmake" \
    -DXODK_SOURCE_DIR="$source_dir" -DXODK_HOST_TOOLS="$host_tools" -DXBOX=ON -DCMAKE_BUILD_TYPE=Release "$@"
cmake --build "$build" --parallel "${BUILD_JOBS:-4}"
