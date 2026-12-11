# Contributing

Thanks for taking a look. Bug reports, small fixes, and ideas are all welcome.

This repo has a Windows app in `src/` and a separate VS Code extension in
`vscode-extension/`. Let us know which one you're working on in your issue or PR.

## Windows app

Use AutoHotkey v2. Keep the existing split between config, remapping, the GUI,
and startup code. Held target keys must be released when focus changes, when
remapping is paused, and when the app reloads or exits.

Before sending a Windows change:

1. Run `test.ps1` on an interactive Windows desktop.
2. Build with `build.ps1` and launch `dist\JoSwitcher.exe`.
3. Exercise the manual acceptance checks in the README if changing remapping.

## VS Code extension

From `vscode-extension/`, run:

```sh
npm ci
npm run check
npm test
npm run test:host
npm run package
```

The host tests need VS Code's `code` command on PATH and open a temporary test
window. You can also open the extension folder in VS Code and press F5 to try
your change in an Extension Development Host.

Remaps should stay inside editable editors. When changing shortcut handling,
check that pause/disable restores the original keys and that other shortcuts in
`keybindings.json` stay intact.

## Reporting a bug

Include the app or extension version, your Windows or VS Code version, the
source and target keys, and a few steps that reproduce the problem. You don't
need to send your whole config—a small example is usually better.

Keep generated builds, `node_modules`, and personal config files out of PRs.
