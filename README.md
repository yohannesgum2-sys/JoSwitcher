# JoSwitcher

Change a key where you need it, and leave it alone everywhere else.

JoSwitcher comes in two versions, both in this repo:

| Version | What it does |
| --- | --- |
| **Windows app** | Remaps keys while a chosen app has focus. Switch away, minimize it, or close it, and the remap stops. |
| **VS Code extension** | Maps keys and shortcuts to editor commands or text, only inside editable VS Code editors. |

For example, you can make Caps Lock act as Ctrl in Notepad without changing it
in your other apps. Or make F6 type `λ` in VS Code without touching the terminal
or your keyboard settings.

## Downloads

Grab a build from the [releases page](https://github.com/yohannesgum2-sys/JoSwitcher/releases):

- **Windows:** download `JoSwitcher-Windows.zip`, extract it, and run `JoSwitcher.exe`.
- **VS Code:** download `JoSwitcher-VSCode.vsix`, then open the command palette
  and run **Extensions: Install from VSIX…**. After installing, run
  **JoSwitcher: Add Remap**.

The two versions work independently. The extension doesn't need AutoHotkey or
the Windows app. Its setup, examples, and build instructions are in the
[extension README](vscode-extension/README.md).

The rest of this page covers the Windows app.

## Run the Windows app

Double-click `dist\JoSwitcher.exe`. The compiled app does not require an
AutoHotkey installation. Keep it in a writable folder so it can save `config.ini`
next to the executable.

To run from source, install [AutoHotkey v2](https://www.autohotkey.com/) and run:

```powershell
& "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" .\src\main.ahk
```

Source runs store `config.ini` in the project root. No configuration file is
needed initially; the GUI creates one when settings change.

## Set up your first remap

1. Click **Add app**. Select a running window or browse to an `.exe`.
2. Select the profile and click **Add remap**.
3. Click **Capture source** and press one key. Release it, then click
   **Capture target** and press the replacement key. Click **Save remap**.
4. Switch to the target application to use the mapping.

The profile checkbox enables or disables all of that application's remaps.
Duplicate source keys within one profile are rejected. Executable names are
case-insensitive; all instances with the same executable name share a profile.
Left and right modifiers are captured separately. Escape is a capturable key;
use the dialog's **Cancel** button to cancel an active capture.

Settings changes save and restart the remapper, reopening the window and keeping
the selected profile and pause state. Closing the main window hides it to the
system tray. Double-click the tray icon or choose **Open** to return.

### Tray menu

- **Open** — show the main window.
- **Pause all** — temporarily stop all remaps and release held targets.
- **Start with Windows** — create or remove `JoSwitcher.lnk` in your Startup folder.
- **Exit** — release held targets and quit.

The startup shortcut launches quietly in the tray. Moving the application after
enabling startup requires toggling that option off and on again.

## Configuration

Each executable has its own section. `enabled` is `0` or `1`. Remap keys are
scan codes, and values contain both a virtual key and scan code, so punctuation
such as `=` or `[` never conflicts with INI syntax.

```ini
[notepad.exe]
enabled=1
sc03A=vkA2sc01D
```

This maps Caps Lock to Left Ctrl only in Notepad. See `config.example.ini` for
multiple profiles. GUI-written files use UTF-16 to preserve Unicode names.
Exit the application before editing `config.ini` manually, then restart it.
If a setting is invalid, the app tells you what's wrong instead of dropping it.
The previous config stays in place until the new one has been checked and saved.

## Build

Install AutoHotkey v2 and its Ahk2Exe compiler, then:

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

If your tools are installed somewhere else, pass their paths:

```powershell
.\build.ps1 -Compiler "C:\Tools\Ahk2Exe.exe" -Base "C:\Tools\AutoHotkey64.exe"
```

The output is `dist\JoSwitcher.exe`. The equivalent compiler invocation is:

```powershell
& "C:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe" /in src\main.ahk /out dist\JoSwitcher.exe /base "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"
```

The build includes both project and runtime license notices. It finds the
runtime's `license.txt` beside the interpreter or in its parent folder; use
`-RuntimeLicense` to supply that file for a custom installation.

## Tests

Run the integration suite on an interactive Windows desktop. It creates temporary
windows, switches focus, and sends test keys; leave the keyboard alone until it ends.

```powershell
.\test.ps1
# Or:
.\test.ps1 -AutoHotkey "C:\Tools\AutoHotkey64.exe"
# After building, verify the compiled GUI's save/reload and restart behavior:
.\test.ps1 -Compiled
```

Tests cover INI round trips, Unicode, invalid and duplicate settings, real dynamic
hotkeys, unrelated windows, focus loss, minimize, close, two profiles using the
same source, shared targets, pause, GUI dialogs, key capture, and startup shortcuts.
Disposable helper processes and files are cleaned up after the run.

For an initialization check without leaving the app running:

```powershell
& "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" /ErrorStdOut .\src\main.ahk --check
```

For a quick check by hand:

- Remap a key in Notepad; confirm other programs keep the original key.
- Alt-tab, minimize and close Notepad; confirm original behavior returns.
- Hold a remapped modifier while switching windows; confirm nothing stays stuck.
- Give two applications different targets for the same source; test both.
- Exit and restart; confirm profiles, checkboxes and remaps are retained.

## How it works

`HotIf` scopes wildcard, hook-based key-down hotkeys to `WinActive("ahk_exe ...")`.
Targets use `{Blind}{target DownR}` / `{Blind}{target Up}`. A separate key-up
condition follows ownership of each held source, even after focus changes. A 20 ms
timer releases targets when their owning window loses focus. Sources remain tracked
until released, preventing a held key from transferring into another profile.
Reference counts protect targets shared by multiple remapped sources. Pause,
reload and exit also release held targets.

## Project layout

```text
src/main.ahk     Entry point, tray, startup shortcut, save/reload
src/config.ahk   INI persistence and validation
src/remap.ahk    Scoped hotkeys and held-target lifecycle
src/gui.ahk      Main window, app picker, key capture
tests/          Windows integration suite and disposable window helper
build.ps1       Compile a standalone 64-bit executable
test.ps1        Run integration tests
vscode-extension/  VS Code extension, its tests, and VSIX packaging
```

## Limits

- Windows desktop only; AutoHotkey v2 is required for source execution/building.
- Remaps are per key, not per physical keyboard. Separating keyboards requires
  the Interception driver with AutoHotInterception.
- Elevated apps require JoSwitcher to run as administrator too.
- Some games and anti-cheat systems block or forbid remapping tools.
- Mouse buttons, wheel actions and key combinations are outside version 1's scope.
- Keys without a scan code cannot be configured.

## Found a bug or have an idea?

[Open an issue](https://github.com/yohannesgum2-sys/JoSwitcher/issues). Say whether
you're using the Windows app or the VS Code extension, which keys you're
remapping, and what happened. A small example makes it much easier to reproduce.

Pull requests are welcome too. See [CONTRIBUTING.md](CONTRIBUTING.md) for the
build and test commands.

## License

Both versions' source code is MIT licensed. See [LICENSE](LICENSE).
The Windows executable includes the AutoHotkey runtime, which keeps its own
license; details are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
