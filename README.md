<img src="icon.png" width="96" alt="">

# Inflect

**Inflect is a fork of [OpenKey](https://github.com/tuyenvm/OpenKey) by Mai Vũ Tuyên.** The typing engine and most of the app are his work. Inflect is a separate project, not affiliated with or endorsed by OpenKey. Please report Inflect problems here, not to OpenKey.

Inflect is a Vietnamese input method for macOS: Telex, VNI, macros, per-app language memory and code table conversion. It is macOS only and makes no network connections.

Forked in December 2026 from OpenKey commit [`89c2fd3`](https://github.com/tuyenvm/OpenKey/commit/89c2fd3). The full OpenKey history is kept in this repository.

## Install

Requires macOS 13 or later, on Apple silicon or Intel.

**[Download the latest version](https://github.com/ducbao414/inflect/releases/latest)** (notarized by Apple), or [build it yourself](#build-and-test).

### Before you install

Use only one Vietnamese input method at a time, or they will interfere with each other.

**1. Quit other Vietnamese input apps**, such as OpenKey or EVKey, from their menu bar icon. Inflect will not start next to OpenKey.

**2. Stop them from opening at login**

1. Open System Settings → General → Login Items & Extensions (called Login Items on older macOS versions).
2. Under Open at Login, select the app and click −.
3. If the app is also in the list of background items further down, turn it off there.

If it still comes back after a restart, turn off the open at login option in that app's own settings (in OpenKey: "Khởi động cùng macOS").

**3. Remove Apple's built-in Vietnamese input (Telex, VNI, etc.)**

1. Open System Settings → Keyboard.
2. Under Text Input, click Edit… next to Input Sources.
3. If ABC or U.S. is not in the list, click +, choose English, and add ABC.
4. Select the Vietnamese input source and click −.
5. Click Done, and make sure ABC or U.S. is your current input source. Inflect pauses while a non-English input source is active.

### Install Inflect

1. Unzip the download and move `Inflect.app` to Applications.
2. Open it, and allow it in System Settings → Privacy & Security → Accessibility.

On first launch Inflect copies your OpenKey settings and macros, except smart switch. OpenKey's own settings are not changed.

The menu bar shows **í** while Vietnamese is on and **i** while it is off. Option+Z switches. If Inflect cannot work, the first line of its menu says why.

## What changed from OpenKey

**Vietnamese stops working, only plain letters come out**
- macOS disables an event tap whose callback is too slow. OpenKey ignored that notice and stayed dead until restarted or until the Mac slept and woke. The tap is now re-enabled at once, with a check every 2 seconds as a backup.
- "viet", space, backspace, "ej" gave "vietej". Reopened words can be edited again.
- Smart switch could apply the previous app's language after switching apps, and system helpers (Dock, login window, Touch ID prompt) could change it.
- The convert hotkey showed a modal alert inside the event tap, which blocked it.
- Clicking away from a misspelled word (with "restore if invalid" on) left the old word in the engine.

**Different default**
- Smart switch ("Chuyển chế độ thông minh"), which remembers a language for each app, is off. It made Vietnamese seem to turn off at random. You can turn it on in the control panel.

**Other fixes**
- Out-of-bounds reads, a crash with quick consonants on long words, and a crash on empty key history (VNI / compound Unicode).
- Misplaced tones for "oao" with modern orthography, and "thuou" + w.
- Restoring a 32-key word duplicated it, code conversion lowercased all text, and "reset to defaults" saved two wrong values.
- The Chromium fix had no effect in the regular version of Microsoft Edge.
- Fewer window server queries while typing.
- Launch at login works again, and the project builds with current Xcode.

**Removed**
- The update check and updater, and the Windows and Linux code.

## Build and test

    IDENTITY=- TEAM= ./build.sh   # ad-hoc signed app in ./build
    Tests/run.sh                  # types every Vietnamese syllable through the real event callback, then fuzzes it
    swift Tools/make_icons.swift  # redraws the icons

To sign with a Developer ID certificate, set `IDENTITY` and `TEAM` to your own. With ad-hoc signing, macOS asks for Accessibility permission again after every rebuild.

## Privacy

An input method sees what you type. Inflect keeps only the current line in memory and never stores, logs or sends it. See [AUDIT.md](AUDIT.md) for the security review.

## License

[GPL version 3](LICENSE), the same as OpenKey.
© 2019 Mai Vũ Tuyên (OpenKey), © 2026 Bao Nguyen (changes in Inflect).
