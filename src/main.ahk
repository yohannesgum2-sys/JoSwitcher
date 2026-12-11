#Requires AutoHotkey v2.0
#SingleInstance Force
#Include config.ahk
#Include remap.ahk
#Include gui.ahk

;@Ahk2Exe-SetName JoSwitcher
;@Ahk2Exe-SetDescription Per-application keyboard remapper
;@Ahk2Exe-SetVersion 1.0.0
;@Ahk2Exe-SetCopyright MIT License

Persistent()
SendMode("Event")
SetKeyDelay(-1, -1)
InstallKeybdHook()
gAppDir := A_IsCompiled ? A_ScriptDir : A_ScriptDir "\.."
gConfigPath := gAppDir "\config.ini"
gStartupLink := A_Startup "\JoSwitcher.lnk"
; A path-specific marker is stable across Reload's new process ID.
gReloadState := gAppDir "\.reopen.ini"
gProfiles := NewProfiles()

OnExit(AppExit)
try {
    gProfiles := ConfigLoad(gConfigPath)
    BuildTray()
    BuildMainWindow()
    RemapRegister(gProfiles)
} catch as err {
    MsgBox("JoSwitcher could not start.`n`n" err.Message, "JoSwitcher", "Iconx")
    ExitApp(1)
}

if HasArgument("--check") {
    ExitApp(0)
}
if FileExist(gReloadState) {
    selected := IniRead(gReloadState, "window", "profile", "")
    gPaused := IniRead(gReloadState, "window", "paused", "0") = "1"
    FileDelete(gReloadState)
    UpdateTrayState()
    RefreshProfiles(selected)
    OpenMain()
} else if !HasArgument("--background") {
    OpenMain()
}

HasArgument(value) {
    for arg in A_Args
        if arg = value
            return true
    return false
}

BuildTray() {
    A_TrayMenu.Delete()
    A_TrayMenu.Add("Open", OpenMain)
    A_TrayMenu.Add("Pause all", TogglePause)
    A_TrayMenu.Add("Start with Windows", ToggleStartup)
    A_TrayMenu.Add()
    A_TrayMenu.Add("Exit", (*) => ExitApp())
    A_TrayMenu.Default := "Open"
    A_TrayMenu.ClickCount := 2
    UpdateTrayState()
}

UpdateTrayState() {
    global gPaused, gStartupLink
    if gPaused
        A_TrayMenu.Check("Pause all")
    else
        A_TrayMenu.Uncheck("Pause all")
    if FileExist(gStartupLink)
        A_TrayMenu.Check("Start with Windows")
    else
        A_TrayMenu.Uncheck("Start with Windows")
    A_IconTip := gPaused ? "JoSwitcher - paused" : "JoSwitcher - per-app remapping"
}

TogglePause(*) {
    global gPaused
    gPaused := !gPaused
    if gPaused
        RemapReleaseAll()
    UpdateTrayState()
    UpdateStatus()
}

ToggleStartup(*) {
    global gStartupLink, gAppDir
    try {
        if FileExist(gStartupLink) {
            FileDelete(gStartupLink)
        } else if A_IsCompiled {
            FileCreateShortcut(A_ScriptFullPath, gStartupLink, gAppDir,
                "--background", "JoSwitcher per-app remapping", A_ScriptFullPath)
        } else {
            FileCreateShortcut(A_AhkPath, gStartupLink, gAppDir,
                '"' A_ScriptFullPath '" --background', "JoSwitcher per-app remapping", A_AhkPath)
        }
        UpdateTrayState()
    } catch as err {
        MsgBox("Could not update Windows startup.`n`n" err.Message, "JoSwitcher", "Iconx")
    }
}

SaveAndReload(selected := "") {
    global gConfigPath, gProfiles, gReloadState, gPaused
    try {
        ConfigSave(gConfigPath, gProfiles)
        IniWrite(selected, gReloadState, "window", "profile")
        IniWrite(gPaused ? "1" : "0", gReloadState, "window", "paused")
        RemapReleaseAll()
        Reload()
    } catch as err {
        if FileExist(gReloadState)
            FileDelete(gReloadState)
        ; Restore the UI's data to what the running engine is actually using.
        MsgBox("Could not apply settings.`n`n" err.Message, "JoSwitcher", "Iconx")
        Reload()
    }
}

AppExit(*) {
    RemapReleaseAll()
}
