#include <log.hpp>
#include <os.hpp>
#include <direct.h>
#include <xodk/console/storage.h>
#include <xodk/graphics/video.h>
#include <xodk/network/network.h>
#include <xodk/runtime/memory.h>
#include <xodk/title/title.h>

extern "C" const unsigned long xodk_main_thread_stack_size = 512 * 1024;

namespace OS {
bool toExit = false;
bool loadedSettings = false;
bool isExpanded = false;
std::string *customProjectsPath = nullptr;
} // namespace OS

static bool initNetworking() {
    if (xodk_network_is_started()) return true;
    xodk_ipv4_settings settings{};
    settings.mode = XODK_NETWORK_DHCP;
    const auto result = xodk_network_initialize(&settings);
    if (result != XODK_NETWORK_INITIALIZE_SUCCESS) {
        Log::logWarning(xodk_network_describe_initialize_result(result));
        return false;
    }
    Log::initNetworkTrace();
    return true;
}

static OS::SystemAction systemAction = OS::SystemAction::None;

void OS::requestSystemAction(SystemAction action) {
    systemAction = action;
    toExit = true;
}

bool OS::init() {
    xodk_video_set_mode(640, 480, 32, XODK_VIDEO_DEFAULT_REFRESH_HZ);

    // Verify D: is mounted
    if (!xodk_console_is_drive_mounted('D')) {
        Log::logError("D: mount failure!\n");
        return false;
    }

    // Mount C:
    if (!xodk_console_is_drive_mounted('C')) {
        bool ret = xodk_console_mount_drive('C', "\\Device\\Harddisk0\\Partition2\\");
        if (!ret) {
            Log::logError("C: mount failure!\n");
            return false;
        }
    }

    // Mount E:
    if (!xodk_console_is_drive_mounted('E')) {
        bool ret = xodk_console_mount_drive('E', "\\Device\\Harddisk0\\Partition1\\");
        if (!ret) {
            Log::logError("E: mount failure!\n");
            return false;
        }
    }

    _mkdir("E:\\ScratchEverywhere");
    remove("E:\\ScratchEverywhere\\debug.txt");

    Log::log("OS initialized.");

    // Expanded-RAM detection must not depend on the optional heap override.
    isExpanded = xodk_runtime_get_total_memory_bytes() > 64u * 1024u * 1024u;

    initNetworking();
    return true;
}

void OS::deinit() {
#ifdef SE_XBOX_TRACE_LOG_HOST
    Log::closeNetworkTrace();
#endif
    xodk_network_shutdown();
    if (systemAction == SystemAction::None) return;
    fflush(NULL);
    if (systemAction == SystemAction::Launcher) xodk_title_launch("E:\\Dashboard\\default.xbe", nullptr);
    if (systemAction == SystemAction::Shutdown) xodk_title_power_off();
    xodk_title_reboot();
}

std::string OS::getPlatform() {
    return "Xbox";
}

bool OS::isEnhancedPlatform() {
    return isExpanded;
}

std::string OS::getFilesystemRootPrefix() {
    return "D:\\";
}

std::string OS::getConfigFolderLocation() {
    return getScratchFolderLocation();
}

std::string OS::getScratchFolderLocation() {
    const std::string custom = getCustomScratchFolderLocation();
    if (!custom.empty()) return custom;
    return "E:\\ScratchEverywhere\\";
}

std::string OS::getRomFSLocation() {
#ifdef USE_BUNDLE
    return "";
#endif
    return "D:\\romfs\\";
}

bool OS::isOnline() {
    if (!xodk_network_is_started()) return false;
    xodk_network_interface_addresses addresses{};
    xodk_network_get_addresses(&addresses);
    return addresses.link_up && addresses.address.octets[0] != 0;
}

bool OS::initWifi() {
    return initNetworking();
}

void OS::deInitWifi() {
    return;
}

std::string OS::getUsername() {
    return "Player";
}
