#pragma once
#include <audio.hpp>
#include <se_export.hpp>

class SE_EXPORT SoundDevice_XboxAudio : public SoundDevice {
    struct Output;
    Output *output = nullptr;
  public:
    SoundDevice_XboxAudio();
    ~SoundDevice_XboxAudio() override;
};
