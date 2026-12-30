#include "input_xbox.hpp"
#include "controller_state.hpp"
#include <xbox_menu_trace.hpp>
#include <algorithm>
#include <blockExecutor.hpp>
#include <cstdint>
#include <cstring>
#include <gamepad_config.hpp>
#include <input.hpp>
#include <log.hpp>
#include <math.hpp>
#include <renderer.hpp>
#ifdef ENABLE_MENU
#include <menuManager.hpp>
#endif
#include <runtime.hpp>

#ifdef __XBOX__
#include <SDL3/SDL_timer.h>
#include <xodk/input/usb.h>
#include <xodk/input/xid.h>
#include <xodk/title/title.h>

static constexpr int CONTROLLER_DEADZONE_X = XboxNativeInput::deadzoneX;
static constexpr int CONTROLLER_DEADZONE_Y = XboxNativeInput::deadzoneY;
static constexpr int CONTROLLER_DEADZONE_TRIGGER = XboxNativeInput::buttonThreshold;
static XboxNativeInput::Controllers s_controllers;
static std::array<uint32_t, 4> padIds{};
#endif

InputDevice_Xbox::InputDevice_Xbox() {
    Input::setControllerType(ControllerType::Xbox);
    GamepadConfig::setBackendSupported(true);
    xodk_usb_start();
    xodk_xid_register_driver();
}

InputDevice_Xbox::~InputDevice_Xbox() {
    xodk_usb_stop();
    s_controllers = {};
    padIds = {};
}

void InputDevice_Xbox::pollControllers() {
    xodk_usb_poll_hubs();
    std::array<bool, 4> present{};
    const auto now = static_cast<uint32_t>(SDL_GetTicks());
    for (auto *dev = xodk_xid_first_device(); dev; dev = xodk_xid_next_device(dev)) {
        if (xodk_xid_get_class(dev) != XODK_XID_CLASS_GAME_CONTROLLER) continue;
        const int port = xodk_xid_get_port(dev) - 1;
        if (port < 0 || port >= 4) continue;
        present[port] = true;
        const auto id = xodk_xid_get_unique_id(dev);
        if (padIds[port] != id) {
            padIds[port] = id;
            s_controllers.connect(port);
        }
        XboxNativeInput::Report report;
        const auto size = xodk_xid_take_report(dev, report.data(), report.size());
        if (size) s_controllers.submit(port, report.data(), size, now);
    }
    for (size_t i = 0; i < present.size(); ++i) {
        if (!present[i] && padIds[i]) {
            s_controllers.disconnect(i);
            padIds[i] = 0;
        }
    }
    if (s_controllers.resetRequested(now)) xodk_title_reboot();
}

std::array<int, 2> InputDevice_Xbox::getTouchPosition() {
    std::array<int, 2> pos = {0, 0};
    if (Input::mousePointer.isMoving) {
        pos[0] = static_cast<int>((Input::mousePointer.x * Render::renderScale) + (Render::getWidth() * 0.5f));
        pos[1] = static_cast<int>((-Input::mousePointer.y * Render::renderScale) + (Render::getHeight() * 0.5f));
        return pos;
    }
    return pos;
}

void InputDevice_Xbox::getInput() {
    Input::inputButtons.clear();
    Input::inputKeys.clear();
    Input::mousePointer.isPressed = false;
    Input::mousePointer.isMoving = false;
    Input::leftJoystick = {0, 0};
    Input::rightJoystick = {0, 0};

#ifdef __XBOX__
    pollControllers();
    XboxNativeInput::Report report;
    const bool backPressed = s_controllers.consumeBackPress();
    if (s_controllers.copyActive(report)) {
        uint16_t dButtons = uint16_t(report[2]) | (uint16_t(report[3]) << 8);
        uint8_t btnA = report[4];
        uint8_t btnB = report[5];
        uint8_t btnX = report[6];
        uint8_t btnY = report[7];
        uint8_t btnBlack = report[8]; // shoulderR
        uint8_t btnWhite = report[9]; // shoulderL
        uint8_t triggerL = report[10];
        uint8_t triggerR = report[11];
        int16_t stickLX = XboxNativeInput::axis(report, 12);
        int16_t stickLY = XboxNativeInput::axis(report, 14);
        int16_t stickRX = XboxNativeInput::axis(report, 16);
        int16_t stickRY = XboxNativeInput::axis(report, 18);

        // D-Pad
        if (dButtons & (1 << 0)) {
            Input::buttonPress("dpadUp");
            if (btnWhite > 30) Input::mousePointer.y += 3;
        }
        if (dButtons & (1 << 1)) {
            Input::buttonPress("dpadDown");
            if (btnWhite > 30) Input::mousePointer.y -= 3;
        }
        if (dButtons & (1 << 2)) {
            Input::buttonPress("dpadLeft");
            if (btnWhite > 30) Input::mousePointer.x -= 3;
        }
        if (dButtons & (1 << 3)) {
            Input::buttonPress("dpadRight");
            if (btnWhite > 30) Input::mousePointer.x += 3;
        }

        // Start & Back
        if (dButtons & (1 << 4)) Input::buttonPress("start");
        if (backPressed || (dButtons & (1 << 5))) Input::inputButtons.push_back("back");

        // Thumb clicks
        if (dButtons & (1 << 6)) Input::buttonPress("LeftStickPressed");
        if (dButtons & (1 << 7)) Input::buttonPress("RightStickPressed");

        // Face Buttons
        if (btnA > 30) Input::buttonPress("A");
        if (btnB > 30) Input::buttonPress("B");
        if (btnX > 30) Input::buttonPress("X");
        if (btnY > 30) Input::buttonPress("Y");

        // Shoulders & Virtual Mouse
        if (btnWhite > 30) {
            Input::buttonPress("shoulderL");
            Input::mousePointer.isMoving = true;
        } else {
            Input::mousePointer.isMoving = false;
        }

        if (btnBlack > 30) {
            Input::buttonPress("shoulderR");
            if (btnWhite > 30 && Input::mousePointer.isMoving) {
                Input::mousePointer.isPressed = true;
            }
        }

        // Analog Triggers
        if (triggerL > CONTROLLER_DEADZONE_TRIGGER) Input::buttonPress("LT");
        if (triggerR > CONTROLLER_DEADZONE_TRIGGER) {
            Input::buttonPress("RT");
            if (btnWhite > 30 && Input::mousePointer.isMoving) {
                Input::mousePointer.isPressed = true;
            }
        }

        // Left Thumbstick directions
        if (stickLX > CONTROLLER_DEADZONE_X) Input::buttonPress("LeftStickRight");
        if (stickLX < -CONTROLLER_DEADZONE_X) Input::buttonPress("LeftStickLeft");
        if (stickLY < -CONTROLLER_DEADZONE_Y) Input::buttonPress("LeftStickDown");
        if (stickLY > CONTROLLER_DEADZONE_Y) Input::buttonPress("LeftStickUp");

        // Right Thumbstick directions
        if (stickRX > CONTROLLER_DEADZONE_X) Input::buttonPress("RightStickRight");
        if (stickRX < -CONTROLLER_DEADZONE_X) Input::buttonPress("RightStickLeft");
        if (stickRY < -CONTROLLER_DEADZONE_Y) Input::buttonPress("RightStickDown");
        if (stickRY > CONTROLLER_DEADZONE_Y) Input::buttonPress("RightStickUp");

        // Normalized joystick values (-1.0f to 1.0f)
        Input::leftJoystick.first = static_cast<float>(stickLX) / 32767.0f;
        Input::leftJoystick.second = static_cast<float>(-stickLY) / 32767.0f; // invert Y for standard convention
        Input::rightJoystick.first = static_cast<float>(stickRX) / 32767.0f;
        Input::rightJoystick.second = static_cast<float>(-stickRY) / 32767.0f;

        // Move mouse pointer with analog stick when shoulderL is held
        if (btnWhite > 30) {
            if (std::abs(stickLX) > CONTROLLER_DEADZONE_X) {
                Input::mousePointer.x += static_cast<int>(stickLX / 8000);
            }
            if (std::abs(stickLY) > CONTROLLER_DEADZONE_Y) {
                Input::mousePointer.y += static_cast<int>(stickLY / 8000);
            }
        }

        Input::mousePointer.x = std::clamp((float)Input::mousePointer.x, -Scratch::projectWidth * 0.5f, Scratch::projectWidth * 0.5f);
        Input::mousePointer.y = std::clamp((float)Input::mousePointer.y, -Scratch::projectHeight * 0.5f, Scratch::projectHeight * 0.5f);
    }

#endif
    GamepadConfig::updateFromButtons(true);

    if (!Input::inputKeys.empty()) {
        Input::inputKeys.push_back("any");
    }

#ifdef __XBOX__
    static bool previousStart = false;
    const bool startPressed = std::find(Input::inputButtons.begin(), Input::inputButtons.end(), "start") != Input::inputButtons.end();
    if (startPressed && !previousStart && Scratch::stageSprite != nullptr &&
#ifdef ENABLE_MENU
        MenuManager::currentMenu == MenuId::Ingame &&
#endif
        Scratch::stoppedByRequest) {
        Scratch::greenFlagClicked();
        Log::log("Xbox Start: restarted stopped project.");
    }
    previousStart = startPressed;
#endif
    BlockExecutor::executeKeyHats();
    XboxMenuTrace::gameFrame();
    GamepadConfig::applyCursor();
    BlockExecutor::doSpriteClicking();
}

void InputDevice_Xbox::setClipboardText(const std::string &text) {
    (void)text;
}
