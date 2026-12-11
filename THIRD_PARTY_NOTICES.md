# Third-party notices

JoSwitcher source code is licensed under the MIT License. Compiled executables
contain the AutoHotkey runtime, which is licensed under GNU GPL v2 or later.
AutoHotkey permits scripts and compiled scripts to use their own license; the
runtime retains its original license.

- AutoHotkey: <https://github.com/AutoHotkey/AutoHotkey>
- Runtime source releases: <https://github.com/AutoHotkey/AutoHotkey/releases>
- Runtime license: <https://github.com/AutoHotkey/AutoHotkey/blob/alpha/license.txt>
- Ahk2Exe build tool: <https://github.com/AutoHotkey/Ahk2Exe>

When distributing a binary, include these notices and the AutoHotkey license,
and provide the corresponding runtime source in accordance with its license.
The project build script copies the project license, these notices, and the
matching runtime's `license.txt` into dist as `AutoHotkey-LICENSE.txt`.
