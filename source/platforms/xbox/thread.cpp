#include <SDL3/SDL.h>
#include <thread.hpp>
#include <mutex>

struct SE_Thread::Impl {
    SDL_Thread *thread;
    bool active = false;
};

struct ThreadData {
    void (*entryPoint)(void *);
    void *args;
};

static int SDLCALL runThread(void *data) {
    ThreadData *ctx = static_cast<ThreadData *>(data);
    ctx->entryPoint(ctx->args);
    delete ctx;
    return 0;
}

SE_Thread::SE_Thread() : impl(nullptr) {}

bool SE_Thread::create(void (*entryPoint)(void *), void *args, size_t stackSize, int prio, int coreID, const std::string &name) {
    if (impl != nullptr) return false;

    impl = new Impl;

    ThreadData *data = new ThreadData;
    data->entryPoint = entryPoint;
    data->args = args;

    SDL_PropertiesID props = SDL_CreateProperties();
    SDL_SetPointerProperty(props, SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER, reinterpret_cast<void *>(runThread));
    SDL_SetPointerProperty(props, SDL_PROP_THREAD_CREATE_USERDATA_POINTER, data);
    SDL_SetStringProperty(props, SDL_PROP_THREAD_CREATE_NAME_STRING, name.c_str());
    SDL_SetNumberProperty(props, SDL_PROP_THREAD_CREATE_STACKSIZE_NUMBER, stackSize ? stackSize : 512 * 1024);
    impl->thread = SDL_CreateThreadWithProperties(props);
    SDL_DestroyProperties(props);
    if (!impl->thread) {
        delete data;
        delete impl;
        impl = nullptr;
        return false;
    }

    impl->active = true;
    return true;
}

SE_Thread::~SE_Thread() {
    join();
}

void SE_Thread::join() {
    if (impl != nullptr) {
        if (impl->active) {
            SDL_WaitThread(impl->thread, nullptr);
            impl->active = false;
        }
        delete impl;
        impl = nullptr;
    }
}

void SE_Thread::detach() {
    if (impl != nullptr && impl->active) {
        SDL_DetachThread(impl->thread);
        impl->active = false;
    }
}

void SE_Thread::sleep(uint16_t milliseconds) {
    SDL_Delay(milliseconds);
}

unsigned int SE_Thread::getCurrentThreadId() {
    return static_cast<unsigned int>(SDL_GetCurrentThreadID());
}

struct SE_Mutex::Impl {
    std::recursive_mutex mtx;
};

SE_Mutex::SE_Mutex() {
    init();
}

void SE_Mutex::init() {
    if (!impl) {
        impl = new Impl;
    }
}

SE_Mutex::~SE_Mutex() {
    if (impl) {
        delete impl;
        impl = nullptr;
    }
}

void SE_Mutex::lock() {
    if (!impl) init();
    impl->mtx.lock();
}

void SE_Mutex::unlock() {
    if (!impl) return;
    impl->mtx.unlock();
}

bool SE_Mutex::tryLock() {
    if (!impl) init();
    return impl->mtx.try_lock();
}