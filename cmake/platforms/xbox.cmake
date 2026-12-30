set(SE_DEFAULT_OUTPUT_NAME "scratch-xbox")

# Only the direct hardware backend is supported. Migrate existing build caches.
if(SE_RENDERER STREQUAL "nv2a")
    message(STATUS "Renaming cached Xbox renderer nv2a -> xbox")
    set(SE_RENDERER "xbox" CACHE STRING "Select the desired renderer backend." FORCE)
endif()
if(SE_WINDOWING STREQUAL "nv2a" OR SE_WINDOWING STREQUAL "sdl3")
    message(STATUS "Migrating cached Xbox windowing backend -> xbox")
    set(SE_WINDOWING "xbox" CACHE STRING "Select the desired windowing backend." FORCE)
endif()
set(SE_RENDERER_VALID_OPTIONS "xbox")
set(SE_WINDOWING_VALID_OPTIONS "xbox")
set(SE_AUDIO_ENGINE_VALID_OPTIONS "xbox")
set(SE_AUDIO_ENGINE_DEFAULT "xbox")
set(SE_ZIP_BACKEND_VALID_OPTIONS "miniz")
set(SE_DEPS_VALID_OPTIONS "fallback" "system")
set(SE_ALLOW_JS_EXTENSIONS ON)
set(SE_LUA_BACKEND_VALID_OPTIONS "fallback" "lua51")

set(SE_DECTALK_DEFAULT ON)
set(SE_CACHING_DEFAULT ON)
set(SE_BUNDLE_DEFAULT ON)
set(SE_ALLOW_BUNDLE ON)
set(SE_ALLOW_CLOUDVARS ON)
set(SE_ALLOW_DOWNLOAD ON)
set(SE_ALLOW_SOUND_CACHE OFF)
set(SE_TLS_BACKEND_VALID_OPTIONS "mbedtls" "xbox")
if(XODK_SOURCE_DIR)
    set(SE_TLS_BACKEND_PRIORITY "mbedtls" "xbox")
else()
    set(SE_TLS_BACKEND_PRIORITY "xbox")
endif()

set(SE_HAS_TOUCH OFF)
set(SE_HAS_MOUSE OFF)
set(SE_HAS_KEYBOARD OFF)
set(SE_HAS_CONTROLLER ON)

set(SE_HAS_THREADS ON)

set(SE_PLATFORM_DEFINITIONS "__XBOX__" "SE_NO_OPENGL" "STBI_NO_SIMD")
set(SE_PLATFORM "xbox")

# SDK headers and POSIX socket probes
add_compile_definitions("__XBOX__" "SE_NO_OPENGL" "STBI_NO_SIMD")
set(HAVE_WINSOCK2_H "" CACHE INTERNAL "Use XODK POSIX sockets" FORCE)
set(HAVE_ARPA_INET_H 1 CACHE INTERNAL "XODK POSIX byte order" FORCE)
include_directories(BEFORE "${CMAKE_CURRENT_SOURCE_DIR}/include/platforms/xbox")

# Various Xbox-specific configuration settings
option(SE_XBOX_DEBUG_SYMBOLS "Keep DWARF symbols for xemu guest debugging" OFF)
option(SE_XBOX_LOG_TO_DISK "Append Xbox log messages to E:/ScratchEverywhere/debug.txt" OFF)
set_property(SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/source/log.cpp"
    APPEND PROPERTY COMPILE_DEFINITIONS "SE_XBOX_LOG_TO_DISK=$<BOOL:${SE_XBOX_LOG_TO_DISK}>")
option(SE_NV2A_PROFILE "Enable NV2A profiling" OFF)
option(SE_XBOX_NV2A_HARDWARE_COLOR_ADJUSTMENTS "NV2A color effects" ON)
option(SE_XBOX_ALLOW_EXPANDED_RAM "Allow expanded consoles to use their additional RAM" ON)
option(SE_XBOX_TRACE_GAME_STATE "Log stage variables when opening the runtime pause menu" OFF)
option(SE_XBOX_TRACE_MENU_INPUT "Log bounded Xbox menu handoff input snapshots" OFF)
option(SE_XBOX_TRACE_RENDERER "Log render-cache statistics" OFF)

include("${CMAKE_CURRENT_LIST_DIR}/../udp_trace_config.cmake")
se_configure_udp_trace(XBOX
    OUT_ENABLED _XBOX_UDP_TRACE_ENABLED
    SOURCES
        "${CMAKE_CURRENT_SOURCE_DIR}/source/log.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/platforms/xbox/os.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/udp_trace.cpp"
)
set(SE_XBOX_TRACE_WATCH_VARIABLES "" CACHE STRING "Optional comma-separated stage variables or sprite fields for live diagnostic samples")

if(NOT SE_XBOX_TRACE_WATCH_VARIABLES STREQUAL "")
    if(NOT _XBOX_UDP_TRACE_ENABLED)
        message(FATAL_ERROR "SE_XBOX_TRACE_WATCH_VARIABLES requires SE_XBOX_TRACE_LOG_HOST")
    endif()
    string(LENGTH "${SE_XBOX_TRACE_WATCH_VARIABLES}" trace_watch_length)
    if(trace_watch_length GREATER 512 OR NOT SE_XBOX_TRACE_WATCH_VARIABLES MATCHES "^[-A-Za-z0-9_ #:,]+$")
        message(FATAL_ERROR "Watch names must use ASCII letters, digits, spaces, _, #, :, or -; separate names with commas")
    endif()
    string(REPLACE "," ";" trace_watch_names "${SE_XBOX_TRACE_WATCH_VARIABLES}")
    list(LENGTH trace_watch_names trace_watch_count)
    if(trace_watch_count GREATER 16)
        message(FATAL_ERROR "At most 16 fields may be watched")
    endif()
    set(trace_watch_normalized)
    foreach(name IN LISTS trace_watch_names)
        string(STRIP "${name}" name)
        string(LENGTH "${name}" name_length)
        if(name_length LESS 1 OR name_length GREATER 48)
            message(FATAL_ERROR "Each watched variable name must contain 1 to 48 characters")
        endif()
        list(APPEND trace_watch_normalized "${name}")
    endforeach()
    list(JOIN trace_watch_normalized "," trace_watch_definition)
    configure_file("${CMAKE_CURRENT_SOURCE_DIR}/cmake/xbox_variable_watch_config.hpp.in"
        "${CMAKE_CURRENT_BINARY_DIR}/generated/xbox_variable_watch_config.hpp" @ONLY)
    set_property(SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/runtime_loop.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_TRACE_WATCH_VARIABLES_ENABLED)
    set_property(SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/runtime_loop.cpp"
        APPEND PROPERTY INCLUDE_DIRECTORIES "${CMAKE_CURRENT_BINARY_DIR}/generated")
endif()

if(SE_XBOX_TRACE_MENU_INPUT)
    set_property(SOURCE
        "${CMAKE_CURRENT_SOURCE_DIR}/source/menus/projectMenu.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/menus/pauseMenu.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/windowing/xbox/input_xbox.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_TRACE_MENU_INPUT)
endif()

if(SE_XBOX_TRACE_RENDERER)
    set_property(SOURCE
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/renderer_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/image_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/windowing/sdl3/window_sdl3.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/windowing/xbox/window_xbox.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_TRACE_RENDERER)
endif()

if(SE_XBOX_TRACE_GAME_STATE)
    set_property(SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/source/menus/pauseMenu.cpp" APPEND PROPERTY
        COMPILE_DEFINITIONS SE_XBOX_TRACE_GAME_STATE)
endif()

if(SE_XBOX_NV2A_HARDWARE_COLOR_ADJUSTMENTS)
    set_property(SOURCE
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/renderer_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/image_xbox.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_NV2A_HARDWARE_COLOR_ADJUSTMENTS
    )
endif()

if(SE_NV2A_PROFILE)
    set_property(SOURCE
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/renderer_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/image_xbox.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_NV2A_PROFILE
    )
endif()

# Debugging flags
option(SE_XBOX_NV2A_FRAME_CAPTURE "Capture 600 runtime frames in memory with routine Xbox logging suppressed" OFF)

option(SE_XBOX_NV2A_HYBRID_HUE "Use experimental GPU hue rendering for eligible draws (CPU fallback retained)" OFF)
option(SE_XBOX_NV2A_TEST_SUITE "Run the consolidated NV2A hardware regression, workload and visual suite at startup" OFF)
# Retired probe cache entries must never reactivate individual startup tests.
get_cmake_property(nv2a_cached_variables CACHE_VARIABLES)
foreach(nv2a_cached_variable IN LISTS nv2a_cached_variables)
    if(nv2a_cached_variable MATCHES "^SE_XBOX_NV2A_.*_PROBE$")
        unset(${nv2a_cached_variable} CACHE)
        unset(${nv2a_cached_variable})
    endif()
endforeach()
option(SE_XBOX_FORCE_480P "Use 640x480 instead of automatic Xbox HD mode selection" OFF)

if(SE_XBOX_FORCE_480P)
    add_compile_definitions(SE_XBOX_FORCE_480P)
endif()

if(SE_XBOX_NV2A_TEST_SUITE)
    # Only these two sources see test interfaces. No runtime feature is enabled.
    set_property(SOURCE
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/renderer_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/image_xbox.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_NV2A_TEST_SUITE SE_XBOX_TRACE_RENDERER)
    set_property(SOURCE
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/renderer_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/image_xbox.cpp"
        APPEND PROPERTY INCLUDE_DIRECTORIES "${CMAKE_CURRENT_SOURCE_DIR}/tests/nv2a/xbox")
endif()

if(SE_XBOX_NV2A_HYBRID_HUE)
    set_property(SOURCE
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/renderer_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/image_xbox.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_NV2A_HYBRID_HUE)
endif()

if(SE_XBOX_NV2A_FRAME_CAPTURE)
    if(NOT SE_XBOX_NV2A_HYBRID_HUE OR NOT SE_XBOX_TRACE_RENDERER)
        message(FATAL_ERROR "SE_XBOX_NV2A_FRAME_CAPTURE requires hybrid hue and renderer tracing")
    endif()
    set_property(SOURCE
        "${CMAKE_CURRENT_SOURCE_DIR}/source/log.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/renderer_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/image_xbox.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_NV2A_FRAME_CAPTURE)
endif()

if(SE_XBOX_NV2A_HYBRID_HUE AND SE_XBOX_TRACE_RENDERER)
    # Separate tracing macro: keep production color definitions source-specific.
    set_property(SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/runtime_loop.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_NV2A_PIPELINE_TRACE)
endif()

add_compile_definitions(__XBOX__ SE_NO_OPENGL STBI_NO_SIMD MINIZ_NO_TIME=1)
add_compile_options(-fno-math-errno)
# These will run with -O3 optimizations.
file(GLOB_RECURSE SE_MAX_OPTIMIZE_SOURCES CONFIGURE_DEPENDS
    "${CMAKE_CURRENT_SOURCE_DIR}/source/filesystem.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/source/audio/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/source/audio.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/source/audiostack.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/source/windowing/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/source/platforms/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/source/menus/*.cpp")

# These will receive -O2 optimizations.
file(GLOB_RECURSE SE_OPTIMIZE_SOURCES CONFIGURE_DEPENDS
    "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/zip/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/unzip.cpp")

# These will receive -O1 optimizations.
file(GLOB_RECURSE SE_BASIC_OPTIMIZE_SOURCES CONFIGURE_DEPENDS
    "${CMAKE_CURRENT_SOURCE_DIR}/source/*.cpp")

# Give the explicit ZIP settings precedence over the general runtime settings.
# The catch-all source list receives only the remaining files.
list(REMOVE_ITEM SE_MAX_OPTIMIZE_SOURCES ${SE_OPTIMIZE_SOURCES})
list(REMOVE_ITEM SE_BASIC_OPTIMIZE_SOURCES ${SE_MAX_OPTIMIZE_SOURCES} ${SE_OPTIMIZE_SOURCES})

# Apply optimization rules
set_source_files_properties(${SE_MAX_OPTIMIZE_SOURCES} PROPERTIES COMPILE_OPTIONS "-O3")
set_source_files_properties(${SE_OPTIMIZE_SOURCES} PROPERTIES COMPILE_OPTIONS "-O2")
set_source_files_properties(${SE_BASIC_OPTIMIZE_SOURCES} PROPERTIES COMPILE_OPTIONS "-O1")

set_property(SOURCE source/font_atlas.cpp source/renderers/xbox/text_xbox.cpp source/renderers/xbox/image_xbox.cpp source/renderers/xbox/renderer_xbox.cpp APPEND PROPERTY COMPILE_OPTIONS -fexceptions)

option(COPY_PROJECTS_TO_XBOX "Include ROMFS Scratch projects on the Xbox disc" OFF)
set_property(SOURCE source/runtime/parser/zip_project_loader.cpp APPEND PROPERTY COMPILE_OPTIONS -frtti)
macro(package_platform)
    if(NOT XODK_DIR)
        set(XODK_DIR "${XODK_ROOT}")
        set(XODK_HOST_TOOLS "${XODK_ROOT}/bin")
    endif()
    get_filename_component(xodk_llvm_bin "${CMAKE_C_COMPILER}" DIRECTORY)
    find_package(Python3 COMPONENTS Interpreter REQUIRED)
    if(SE_XBOX_DEBUG_SYMBOLS)
        target_compile_options(scratch-everywhere PRIVATE -gdwarf-4)
        find_program(XODK_GNU_OBJCOPY NAMES gobjcopy objcopy HINTS /opt/homebrew/opt/binutils/bin REQUIRED)
        add_custom_command(TARGET scratch-everywhere POST_BUILD
            COMMAND "${XODK_GNU_OBJCOPY}" --remove-leading-char -O elf32-i386 "$<TARGET_FILE:scratch-everywhere>" "${CMAKE_CURRENT_BINARY_DIR}/scratch-xbox-symbols.elf"
            VERBATIM)
    endif()
    if(XODK_ROOT)
        foreach(dependency dtc miniz)
            if(TARGET ${dependency})
                target_compile_options(${dependency} PRIVATE -include "${CMAKE_CURRENT_SOURCE_DIR}/include/platforms/xbox/libc_compat.h")
            endif()
        endforeach()
    else()
        foreach(lib xodk c++ c++abi unwind c clang_rt.builtins)
            target_link_libraries(scratch-everywhere PRIVATE "${XODK_DIR}/lib/lib${lib}.a")
        endforeach()
    endif()
    target_link_options(scratch-everywhere PRIVATE -safeseh:no)
    set_target_properties(scratch-everywhere PROPERTIES SUFFIX ".exe")
    set(xbox_memory_flag "-LIMIT64MB:yes")
    if(SE_XBOX_ALLOW_EXPANDED_RAM)
        set(xbox_memory_flag "-LIMIT64MB:no")
    endif()
    add_custom_command(TARGET scratch-everywhere POST_BUILD
        COMMAND "${Python3_EXECUTABLE}" -I "${XODK_DIR}/bin/check_kernel_imports.py" "${xodk_llvm_bin}/llvm-readobj" "$<TARGET_FILE:scratch-everywhere>"
        COMMAND "${Python3_EXECUTABLE}" -I "${XODK_DIR}/bin/compact_unwind_tables.py" "$<TARGET_FILE:scratch-everywhere>"
        COMMAND "${xodk_llvm_bin}/llvm-objcopy" --strip-debug "$<TARGET_FILE:scratch-everywhere>" "${CMAKE_CURRENT_BINARY_DIR}/scratch-stripped.exe"
        COMMAND "${XODK_HOST_TOOLS}/cxbe" "-OUT:${CMAKE_CURRENT_BINARY_DIR}/default.xbe" "-TITLE:${SE_APP_NAME}" "-TITLEID:SE-053" "${xbox_memory_flag}" "${CMAKE_CURRENT_BINARY_DIR}/scratch-stripped.exe"
        VERBATIM)
    file(GLOB disc_projects CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/romfs/*.sb" "${CMAKE_CURRENT_SOURCE_DIR}/romfs/*.sb2" "${CMAKE_CURRENT_SOURCE_DIR}/romfs/*.sb3")
    set(copy_disc_projects)
    if(COPY_PROJECTS_TO_XBOX AND disc_projects)
        set(copy_disc_projects COMMAND "${CMAKE_COMMAND}" -E copy ${disc_projects} "${CMAKE_CURRENT_BINARY_DIR}/iso_root")
    endif()
    add_custom_target(xbox-package ALL
        DEPENDS scratch-everywhere
        COMMAND "${CMAKE_COMMAND}" -E remove_directory "${CMAKE_CURRENT_BINARY_DIR}/iso_root"
        COMMAND "${CMAKE_COMMAND}" -E make_directory "${CMAKE_CURRENT_BINARY_DIR}/iso_root"
        COMMAND "${CMAKE_COMMAND}" -E copy "${CMAKE_CURRENT_BINARY_DIR}/default.xbe" "${CMAKE_CURRENT_BINARY_DIR}/iso_root/default.xbe"
        COMMAND "${CMAKE_COMMAND}" "-DSE_BUNDLE=${SE_BUNDLE}"
            "-DSE_ROMFS_DIR=${CMAKE_CURRENT_SOURCE_DIR}/romfs"
            "-DSE_ISO_ROOT=${CMAKE_CURRENT_BINARY_DIR}/iso_root"
            -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/xbox-assets.cmake"
        ${copy_disc_projects}
        COMMAND "${XODK_HOST_TOOLS}/extract-xiso" -c "${CMAKE_CURRENT_BINARY_DIR}/iso_root" "${CMAKE_CURRENT_BINARY_DIR}/scratch-xbox.iso"
        COMMENT "Building scratch-xbox.iso"
        VERBATIM
    )
endmacro()

option(SE_XBOX_PROFILE_FRAMES "Log aggregated frame timing every 120 rendered frames" OFF)
if(SE_XBOX_PROFILE_FRAMES)
    set_property(SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/renderer_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/runtime_loop.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/bytecode_executor.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/executor/BlockExecutorThreads.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_PROFILE_FRAMES)
endif()

option(SE_XBOX_TRACE_JIT_EXEC "Log execution counters for every completed Scratch thread" OFF)
if(SE_XBOX_TRACE_JIT_EXEC)
    set_property(SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/bytecode_executor.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_TRACE_JIT_EXEC)
endif()

option(SE_XBOX_PROFILE_THREADS "Include detailed thread/native costs in frame profiles" OFF)
if(SE_XBOX_PROFILE_THREADS)
    if(NOT SE_XBOX_PROFILE_FRAMES)
        message(FATAL_ERROR "Thread profiling requires SE_XBOX_PROFILE_FRAMES")
    endif()
    # Keep conditional inline profiler definitions identical in every caller.
    set_property(SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/source/renderers/xbox/renderer_xbox.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/runtime_loop.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/bytecode_executor.cpp"
        "${CMAKE_CURRENT_SOURCE_DIR}/source/runtime/executor/BlockExecutorThreads.cpp"
        APPEND PROPERTY COMPILE_DEFINITIONS SE_XBOX_PROFILE_THREADS)
endif()
