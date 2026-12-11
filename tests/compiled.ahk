#Requires AutoHotkey v2.0
#SingleInstance Off
#Include ..\src\config.ahk

directory := A_Temp "\KeySwitcher-compiled-test-" DllCall("GetCurrentProcessId")
DirCreate(directory)
pid := 0
try {
    FileCopy(A_ScriptDir "\..\dist\JoSwitcher.exe", directory "\JoSwitcher.exe")
    profiles := NewProfiles()
    profiles["notepad.exe"] := {Enabled: true, Remaps: Map("sc03a", "vka2sc01d")}
    profiles["OtherApp.exe"] := {Enabled: false, Remaps: Map("sc03a", "vk1bsc001")}
    ConfigSave(directory "\config.ini", profiles)
    Run('"' directory '\JoSwitcher.exe" --check', directory, , &pid)
    if ProcessWaitClose(pid, 5)
        throw Error("Compiled initialization check did not exit")
    Run('"' directory '\JoSwitcher.exe"', directory, , &pid)
    main := WinWait("JoSwitcher ahk_pid " pid " ahk_class AutoHotkeyGUI", , 5)
    if !main
        throw Error("Compiled main window did not open")
    ControlClick("Button2", "ahk_id " main) ; Remove app: first profile is selected.
    confirmation := WinWait("JoSwitcher ahk_pid " pid " ahk_class #32770", , 3)
    if !confirmation
        throw Error("Remove-app confirmation did not open")
    ControlClick("Button1", "ahk_id " confirmation)
    if ProcessWaitClose(pid, 5)
        throw Error("Settings change did not reload the compiled app")
    newMain := 0
    deadline := A_TickCount + 5000
    while A_TickCount < deadline {
        newMain := WinExist("JoSwitcher ahk_class AutoHotkeyGUI ahk_exe JoSwitcher.exe")
        if newMain
            break
        Sleep(50)
    }
    if !newMain
        throw Error("Main window did not reopen after saving")
    pid := WinGetPID("ahk_id " newMain)
    loaded := ConfigLoad(directory "\config.ini")
    if loaded.Count != 1 || loaded.Has("notepad.exe") || loaded["OtherApp.exe"].Enabled
        throw Error("Saved settings did not survive reload")
    FileAppend("PASS: Compiled GUI saves settings, reloads and reopens`n", "*")
    WinActivate("ahk_id " newMain)
    WinWaitActive("ahk_id " newMain, , 3)
    SendEvent("{Escape}")
    Sleep(100)
    if DllCall("IsWindowVisible", "ptr", newMain) || !ProcessExist(pid)
        throw Error("Compiled close-to-tray behavior failed")
    FileAppend("PASS: Compiled app closes to tray`n", "*")
    ProcessClose(pid)
    ProcessWaitClose(pid, 3)
    pid := 0
    Run('"' directory '\JoSwitcher.exe"', directory, , &pid)
    main := WinWait("JoSwitcher ahk_pid " pid " ahk_class AutoHotkeyGUI", , 5)
    if !main || ConfigLoad(directory "\config.ini").Count != 1
        throw Error("Settings did not survive a fresh restart")
    FileAppend("PASS: Settings survive a fresh compiled-app restart`n", "*")
    Cleanup()
    ExitApp(0)
} catch as err {
    FileAppend("FAIL: " err.Message "`n" err.Stack "`n", "**")
    Cleanup()
    ExitApp(1)
}

Cleanup() {
    global pid, directory
    if pid && ProcessExist(pid) {
        try ProcessClose(pid)
        ProcessWaitClose(pid, 3)
    }
    try DirDelete(directory, true)
}
