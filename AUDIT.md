# Security review of OpenKey

Done before starting Inflect, to decide whether OpenKey was safe to build on.

Reviewed: upstream commit `89c2fd3`, December 2026. All macOS and shared engine source was read in full.
The Windows code was only searched for network, process and file APIs. Upstream's prebuilt downloads were **not** examined.

**Result: no keylogger, no malicious code found.**

| Question | Finding in upstream |
|---|---|
| Are keystrokes stored? | Only the current line, in memory, to support backspacing into earlier words. Cleared on click, Return, shortcuts. Never written to disk or logged. |
| What is saved? | Settings, macros, and a list of app bundle IDs with their language (smart switch), in user defaults. |
| Network | One request: `version.json` from GitHub at launch. Sends no user data. |
| Clipboard | Read and written only by the code conversion tool, when the user starts it. |
| Processes, scripts, dynamic loading | No shell commands or `dlopen`. An AppleScript to open System Settings on very old macOS. |
| Binaries in the repository | Only images, icons and Xcode/Finder state files. No build scripts. |

Weak points, fixed or removed in Inflect:
- The updater launched `~/Library/Application Support/OpenKey/OpenKeyUpdate.app` without checking its signature. Its source is not in the repository.
- Hardened runtime was not enabled, so other processes could more easily inject code into an app holding Accessibility permission.
- Saved macro and smart switch data was parsed without bounds checks.

Still true: like every tool of this kind, the app sees all keystrokes except in secure input fields, and needs Accessibility permission.
Windows only, code not included in Inflect: `OpenKeyUpdate.exe` installs a downloaded zip without verifying a signature.
