# JoSwitcher for VS Code

Give a key a different job inside your editor.

Make `ctrl+alt+j` move the cursor down, have F6 type `λ`, or assign a shortcut
to a command you use all the time. Remaps only apply in editable VS Code text
editors, so the terminal, search boxes, and other apps keep their usual keys.

## Install

Download `JoSwitcher-VSCode.vsix` from the
[releases page](https://github.com/yohannesgum2-sys/JoSwitcher/releases). In VS Code,
press **Ctrl+Shift+P**, run **Extensions: Install from VSIX…**, and choose the file.

After installing, run **JoSwitcher: Add Remap**. There's also a **JoSwitcher**
panel in Explorer if you'd rather manage your mappings there.

## Add a remap

1. Run **JoSwitcher: Add Remap**.
2. Enter a source shortcut in VS Code syntax, such as `f6`, `ctrl+alt+j`, or
   `ctrl+k ctrl+j`. On macOS, use `cmd` for Command shortcuts.
3. Choose a target:
   - **Common key action**: Enter, Tab, Backspace, Delete, arrows, copy, paste, undo, etc.
   - **VS Code command**: any available command, including commands from other extensions.
   - **Insert text**: type a character or text at the cursor.
4. The extension saves its settings, opens the current VS Code profile's
   `keybindings.json`, adds its editor-scoped bindings, and saves the file.

Examples: `ctrl+alt+j` → cursor down, `f6` → type `λ`, or `ctrl+alt+c` → copy.
Normal letters can also be sources, but they replace typing that letter while
the remap is enabled. Use shortcuts or function keys for frequently used text.

## Manage remaps

- **JoSwitcher: Pause / Resume All**, also available in the status bar.
- **JoSwitcher: Enable / Disable Remap**, available on each Explorer panel item.
- **JoSwitcher: Remove Remap**, removes the setting and generated shortcut.
- **JoSwitcher: Apply Remaps to Keyboard Shortcuts**, regenerates bindings after
  manual source/ID edits or when setting up another VS Code profile.
- **JoSwitcher: Open Settings**, opens the extension's settings.

Pausing or disabling a remap gives you the original key back straight away.
Your mappings stay saved when you restart VS Code.

JoSwitcher updates its own entries in `keybindings.json` and leaves your other
shortcuts and comments alone. Applying mappings saves that file, including any
unsaved edits you've already made. If something prevents a save, fix the error
and run **Apply Remaps** again.

## Configuration

Use Settings (JSON) for command arguments or multiline inserted text:

The `keySwitcher` settings namespace is kept for compatibility with existing mappings.

```json
{
  "keySwitcher.enabled": true,
  "keySwitcher.remaps": [
    {
      "id": "down",
      "key": "ctrl+alt+j",
      "enabled": true,
      "target": { "command": "cursorDown" }
    },
    {
      "id": "lambda",
      "key": "f6",
      "target": { "text": "λ" }
    },
    {
      "id": "snippet",
      "key": "f7",
      "target": {
        "command": "editor.action.insertSnippet",
        "args": { "snippet": "console.log(${1:value});$0" }
      }
    }
  ]
}
```

IDs and normalized source shortcuts must be unique. A target is either a
command (with optional arguments) or nonempty text. Run Apply Remaps after
manually adding a remap or changing a source/ID. Target and enable changes take
effect immediately. Each VS Code profile has its own settings and keybindings.

## Scope and limitations

This uses VS Code's keyboard shortcut system and editor commands. It cannot
generate OS-level key-down/key-up events or turn a standalone modifier into
another modifier (for example, Caps Lock → Ctrl). Target shortcuts such as
Ctrl+C are represented by their VS Code command, not simulated keyboard events.
Use the Windows desktop JoSwitcher app for physical modifier remapping.

Bindings use `editorTextFocus && !editorReadonly`, so they do not intercept keys
outside editable text editors. Chords and scan-code key notation are supported.
On layouts with AltGr, choose shortcuts that do not interfere with character
entry. For layout-dependent keys, VS Code's **Developer: Toggle Keyboard
Shortcuts Troubleshooting** helps identify the correct source syntax.

To remove all generated bindings, remove all remaps and run Apply Remaps before
uninstalling. Disabled/uninstalled extensions leave generated entries inactive
because their context keys are not enabled.

## Develop and package

Requires Node.js 20 or newer, npm, and VS Code 1.85 or newer.

```sh
npm ci
npm run check
npm test
npm run test:host
npm run package
```

Open this folder in VS Code and press F5 for an Extension Development Host.
The package command creates `dist/JoSwitcher-VSCode.vsix`. The publisher name
`joswitcher` is local package metadata; claim/change it before publishing to
the Visual Studio Marketplace.

`test:host` requires the `code` command on PATH and opens an isolated VS Code
window with temporary settings. It verifies activation, generated shortcuts,
multicursor text insertion, command targets, pause/disable, removal, and preserving
unrelated shortcuts. Your normal VS Code settings are not used by this test.

Manual extension-host checks:

1. Add `f6` → insert text. Verify the remap in an editor and normal F6 behavior
   in the terminal, search field, and another application.
2. Pause/resume, disable/enable one mapping, and verify original shortcuts return.
3. Add a command remap, then remove it. Check unrelated shortcuts survive.
4. Reload the VS Code window and verify settings and remaps persist.

## License

MIT. See LICENSE. This extension is independent of AutoHotkey and does not
require the desktop JoSwitcher app.

## Bugs and ideas

[Open an issue](https://github.com/yohannesgum2-sys/JoSwitcher/issues) with the key
you mapped, its target, and what went wrong. The same repo also contains the
Windows app, so mention that you're using the VS Code extension.
