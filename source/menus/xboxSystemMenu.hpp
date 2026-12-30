#pragma once

#include "settingsMenu.hpp"
#include <filesystem.hpp>
#include <os.hpp>

class XboxSystemMenu : public SettingsMenu {
    OS::SystemAction selection = OS::SystemAction::None;
    std::string confirmation;
    bool launcherMissing = false;

    void action(UI::Builder &b, const std::string &label, OS::SystemAction value) {
        button(b, label, [this, label, value] {
            launcherMissing = value == OS::SystemAction::Launcher && !FileSystem::fileExists("E:\\Dashboard\\default.xbe");
            selection = value;
            confirmation = "Confirm: " + label;
        });
    }

  public:
    bool visible = false;

    void close() {
        selection = OS::SystemAction::None;
        launcherMissing = false;
        visible = false;
    }

    void build(UI::Builder &b) override {
        b.element({.w = UI::Size::grow(), .h = UI::Size::grow(), .childDirection = UI::ChildDir::UpDown,
                   .hAlign = UI::Align::Center, .vAlign = UI::Align::Center}, [&] {
            button(b, "ui.action.cancel", [this] { close(); });
            if (launcherMissing) {
                b.text({.text = "Launcher not found", .color = UI::Theme::palette.text});
            } else if (selection != OS::SystemAction::None) {
                button(b, confirmation, [this] { OS::requestSystemAction(selection); });
            } else {
                action(b, "Return to launcher", OS::SystemAction::Launcher);
                action(b, "Restart Xbox", OS::SystemAction::Restart);
                action(b, "Shut down Xbox", OS::SystemAction::Shutdown);
                b.text({.text = "Reset: hold both triggers, Back and Start for 2 seconds", .color = UI::Theme::palette.text});
            }
        });
    }
};
