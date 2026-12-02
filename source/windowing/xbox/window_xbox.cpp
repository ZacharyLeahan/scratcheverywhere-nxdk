#include "window_xbox.hpp"
#include "input_xbox.hpp"
#include "renderer_xbox.hpp"
#include <input.hpp>
#include <log.hpp>
#include <os.hpp>
#include <renderer.hpp>

#ifdef __XBOX__
#include <xodk/graphics/video.h>
#endif

WindowXbox::WindowXbox(int width, int height, const std::string &title) {
    (void)title;
    Renderer_Xbox::initVideo();
    Renderer_Xbox::VideoDisplaySettings vds = Renderer_Xbox::getVideoDisplaySettings();

    this->width = vds.width > 0 ? vds.width : width;
    this->height = vds.height > 0 ? vds.height : height;
    this->pixelDensity = 1.0f;

#ifdef __XBOX__
    if (!xodk_video_set_mode(this->width, this->height, vds.bpp, XODK_VIDEO_DEFAULT_REFRESH_HZ)) {
        this->width = 640;
        this->height = 480;
        if (!xodk_video_set_mode(this->width, this->height, 32, XODK_VIDEO_DEFAULT_REFRESH_HZ)) {
            error = "Failed to set Xbox video mode";
            return;
        }
    }
    const auto vm = xodk_video_get_mode();
    this->width = vm.width;
    this->height = vm.height;
#endif

    Input::setGlobalInputDevice(new InputDevice_Xbox);

    Log::log("WindowXbox initialized: " + std::to_string(this->width) + "x" + std::to_string(this->height));
}

void WindowXbox::cleanup() {
    Input::destroyGlobalInputDevice();
}

bool WindowXbox::shouldClose() {
    return OS::toExit || shouldCloseFlag;
}

void WindowXbox::pollEvents() {
#ifdef __XBOX__
    InputDevice_Xbox::pollControllers();
#endif
}

void WindowXbox::swapBuffers() {
    if (Render::getGlobalRenderer()) {
        Render::endFrame();
    }
}

void WindowXbox::resize(int width, int height) {
    this->width = width;
    this->height = height;
    this->pixelDensity = 1.0f;
    Render::setRenderScale();
    Render::resizeSVGs();
}

int WindowXbox::getWidth() const {
    return width;
}

int WindowXbox::getHeight() const {
    return height;
}

float WindowXbox::getPixelDensity() const {
    return pixelDensity;
}

void *WindowXbox::getHandle() {
    return nullptr;
}
