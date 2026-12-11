#Include ..\src\main.ahk

; Run with --background. Uses disposable windows and configuration only.
testDir := A_Temp "\KeySwitcher-tests-" DllCall("GetCurrentProcessId")
DirCreate(testDir)
testWindows := []
testProcesses := []
testEvents := []
testCount := 0
OnError(TestError)
try {
    TestConfiguration()
    TestEngineAndGui()
    FileAppend("PASS: " testCount " assertions`n", "*")
    TestCleanup()
    ExitApp(0)
} catch as err {
    TestError(err)
}

Assert(condition, description) {
    global testCount
    if !condition
        throw Error(description)
    testCount += 1
    FileAppend("PASS: " description "`n", "*")
}

TestError(err, *) {
    FileAppend("FAIL: " err.Message " (line " err.Line ")`n" err.Stack "`n", "**")
    TestCleanup()
    ExitApp(1)
}

TestCleanup() {
    global testWindows, testProcesses, testDir
    RemapReleaseAll()
    for window in testWindows
        try window.Destroy()
    for pid in testProcesses
        try ProcessClose(pid)
    try DirDelete(testDir, true)
}

TestConfiguration() {
    global testDir
    path := testDir "\config.ini"
    Assert(ConfigLoad(path).Count = 0, "Missing config starts with no profiles")
    profiles := NewProfiles()
    profiles["notepad.exe"] := {Enabled: true, Remaps: Map("sc03a", "vka2sc01d", "sc00d", "vkdbsc01a")}
    profiles["Other App.exe"] := {Enabled: false, Remaps: Map("sc03a", "vka4sc038")}
    profiles["Editor-日本語.exe"] := {Enabled: true, Remaps: Map()}
    ConfigSave(path, profiles)
    loaded := ConfigLoad(path)
    Assert(loaded.Count = 3, "All application sections survive round-trip")
    Assert(loaded["NOTEPAD.EXE"].Remaps["SC03A"] = "vka2sc01d", "Executable and source lookup is case insensitive")
    Assert(loaded["notepad.exe"].Remaps["sc00d"] = "vkdbsc01a", "Punctuation keys survive INI round-trip")
    Assert(!loaded["Other App.exe"].Enabled, "Disabled profile survives restart")
    Assert(loaded.Has("Editor-日本語.exe"), "Unicode executable names survive restart")
    loaded.Delete("Other App.exe")
    loaded["notepad.exe"].Remaps.Delete("sc00d")
    ConfigSave(path, loaded)
    loaded := ConfigLoad(path)
    Assert(!loaded.Has("Other App.exe") && !loaded["notepad.exe"].Remaps.Has("sc00d"), "Deleted profiles and remaps do not reappear")
    loaded["broken.exe"] := {Enabled: true, Remaps: Map("=", "[")}
    rejected := false
    try ConfigSave(path, loaded)
    catch
        rejected := true
    Assert(rejected && ConfigLoad(path).Count = 2, "Invalid save preserves the last valid config")
    bad := testDir "\invalid.ini"
    FileAppend("[bad.exe]`nenabled=1`nsc03A=not-a-key`n", bad)
    rejected := false
    try ConfigLoad(bad)
    catch
        rejected := true
    Assert(rejected, "Invalid handwritten remap is rejected")
    duplicate := testDir "\duplicate.ini"
    FileAppend("[bad.exe]`nenabled=1`nsc03A=vka2sc01d`nSC03A=vka4sc038`n", duplicate)
    rejected := false
    try ConfigLoad(duplicate)
    catch
        rejected := true
    Assert(rejected, "Duplicate handwritten source is rejected")
}

RecordTarget(keys) {
    global testEvents
    testEvents.Push(keys)
    SendEvent(keys)
}

ActivateTestWindow(hwnd) {
    WinActivate("ahk_id " hwnd)
    if !WinWaitActive("ahk_id " hwnd, , 3)
        throw Error("Test window could not become active")
    Sleep(60)
}

InjectKey(code, direction) {
    SendLevel(1) ; Exercise registered hook hotkeys; target sends remain level 0.
    SendEvent("{Blind}{" code " " direction "}")
    SendLevel(0)
    Sleep(80)
}

LaunchTestWindow(exeName) {
    global testDir, testProcesses
    runtime := testDir "\" exeName
    FileCopy(A_AhkPath, runtime)
    title := "KeySwitcher " exeName " " DllCall("GetCurrentProcessId")
    Run('"' runtime '" /ErrorStdOut "' A_ScriptDir '\window.ahk" "' title '"', , , &pid)
    testProcesses.Push(pid)
    hwnd := WinWait(title, , 5)
    if !hwnd
        throw Error("Could not launch helper " exeName)
    return hwnd
}

TestEngineAndGui() {
    global gProfiles, gSendTarget, gHeld, gTargetCounts, gPaused, gCapturing
    global gMain, gDialog, gProfileList, gRemapList, gStartupLink, testDir, testWindows, testEvents
    SplitPath(A_AhkPath, &ownExe)
    first := Gui(, "KeySwitcher first target")
    first.AddEdit("w280 h120", "")
    first.Show()
    testWindows.Push(first)
    second := LaunchTestWindow("KeySwitcherTestApp.exe")
    unrelated := LaunchTestWindow("KeySwitcherUnmappedApp.exe")
    disabled := LaunchTestWindow("KeySwitcherDisabled.exe")
    source := Format("sc{:03x}", GetKeySC("F6"))
    otherSource := Format("sc{:03x}", GetKeySC("F8"))
    ctrl := Format("vk{:02x}sc{:03x}", GetKeyVK("LCtrl"), GetKeySC("LCtrl"))
    alt := Format("vk{:02x}sc{:03x}", GetKeyVK("LAlt"), GetKeySC("LAlt"))
    gProfiles := NewProfiles()
    gProfiles[ownExe] := {Enabled: true, Remaps: Map(source, ctrl, otherSource, ctrl)}
    gProfiles["KeySwitcherTestApp.exe"] := {Enabled: true, Remaps: Map(source, alt)}
    gProfiles["KeySwitcherDisabled.exe"] := {Enabled: false, Remaps: Map(source, ctrl)}
    gSendTarget := RecordTarget
    RemapRegister(gProfiles)

    ActivateTestWindow(first.Hwnd)
    InjectKey(source, "Down")
    Assert(gHeld.Has(source) && GetKeyState("LCtrl"), "Registered remap presses target in active app")
    InjectKey(source, "Up")
    Assert(!gHeld.Has(source) && !GetKeyState("LCtrl"), "Key up releases target")
    ActivateTestWindow(unrelated)
    count := testEvents.Length
    InjectKey(source, "Down")
    InjectKey(source, "Up")
    Assert(testEvents.Length = count && gHeld.Count = 0, "Unrelated foreground app receives no remap")
    ActivateTestWindow(disabled)
    InjectKey(source, "Down")
    InjectKey(source, "Up")
    Assert(testEvents.Length = count && gHeld.Count = 0, "Disabled profile receives no remap")

    ActivateTestWindow(first.Hwnd)
    InjectKey(source, "Down")
    ActivateTestWindow(unrelated)
    Assert(!GetKeyState("LCtrl") && !gHeld[source].Active, "Focus loss timer releases held target")
    InjectKey(source, "Up")
    Assert(gHeld.Count = 0, "Source up is caught after focus changes")

    ActivateTestWindow(first.Hwnd)
    InjectKey(source, "Down")
    WinMinimize("ahk_id " first.Hwnd)
    Sleep(120)
    Assert(!GetKeyState("LCtrl"), "Minimizing target releases held target")
    ActivateTestWindow(unrelated)
    InjectKey(source, "Up")
    WinRestore("ahk_id " first.Hwnd)

    ActivateTestWindow(first.Hwnd)
    InjectKey(source, "Down")
    ActivateTestWindow(second)
    InjectKey(source, "Down")
    Assert(!GetKeyState("LCtrl") && !GetKeyState("LAlt"), "Held source does not transfer into a different profile")
    InjectKey(source, "Up")
    ActivateTestWindow(second)
    InjectKey(source, "Down")
    Assert(GetKeyState("LAlt") && !GetKeyState("LCtrl"), "Second profile uses its own remap for the same source")
    WinClose("ahk_id " second)
    Sleep(120)
    Assert(!GetKeyState("LAlt"), "Closing target releases held target")
    ActivateTestWindow(unrelated)
    InjectKey(source, "Up")

    ActivateTestWindow(first.Hwnd)
    InjectKey(source, "Down")
    InjectKey(otherSource, "Down")
    Assert(gTargetCounts[ctrl] = 2, "Two source keys can share a held target")
    InjectKey(source, "Up")
    Assert(GetKeyState("LCtrl"), "Releasing one source preserves target held by another")
    InjectKey(otherSource, "Up")
    Assert(!GetKeyState("LCtrl") && gTargetCounts.Count = 0, "Final source releases shared target")

    InjectKey(source, "Down")
    TogglePause()
    Critical("Off")
    Sleep(80)
    Assert(gPaused && !GetKeyState("LCtrl"), "Pause all immediately releases targets")
    InjectKey(source, "Up")
    count := testEvents.Length
    InjectKey(source, "Down")
    InjectKey(source, "Up")
    Assert(testEvents.Length = count, "Paused engine does not remap new keypresses")
    TogglePause()

    RefreshProfiles(ownExe)
    Assert(gProfileList.GetCount() = 3 && gRemapList.GetCount() = 2, "Main GUI displays application profiles and remaps")
    OpenMain()
    HideMain()
    Assert(!DllCall("IsWindowVisible", "ptr", gMain.Hwnd), "Closing main window hides it to tray")
    OpenMain()
    ShowAppPicker()
    Assert(IsObject(gDialog), "Application picker opens")
    CloseDialog()
    ShowRemapDialog()
    Assert(IsObject(gDialog) && gCapturing, "Remap dialog disables remapping during capture")
    CloseDialog()
    Assert(!gCapturing, "Closing remap dialog restores capture state")

    state := {Exe: ownExe, Source: "", Target: "", Stage: "source"}
    NewDialog("Capture test")
    state.Prompt := gDialog.AddText("w300", "")
    state.SourceLabel := gDialog.AddText("w300", "")
    state.TargetLabel := gDialog.AddText("w300", "")
    state.CaptureButton := gDialog.AddButton(, "Capture")
    state.SaveButton := gDialog.AddButton(, "Save")
    gDialog.Show()
    gCapturing := true
    StartCapture(state)
    InjectKey(source, "Down")
    InjectKey(source, "Up")
    Assert(state.Source = "" && InStr(state.Prompt.Text, "already"), "Capture dialog rejects duplicate source")
    StartCapture(state)
    InjectKey("F9", "Down")
    InjectKey("F9", "Up")
    Assert(state.Source = Format("sc{:03x}", GetKeySC("F9")), "InputHook captures source scan code")
    StartCapture(state)
    InjectKey("RCtrl", "Down")
    InjectKey("RCtrl", "Up")
    Assert(state.Target = Format("vk{:02x}sc{:03x}", GetKeyVK("RCtrl"), GetKeySC("RCtrl")), "InputHook captures side-specific modifier target")
    StartCapture(state)
    InjectKey("Escape", "Down")
    InjectKey("Escape", "Up")
    Assert(IsObject(gDialog) && state.Target = "vk1bsc001", "Escape can be captured without closing the dialog")
    CloseDialog()

    originalLink := gStartupLink
    gStartupLink := testDir "\KeySwitcher.lnk"
    ToggleStartup()
    FileGetShortcut(gStartupLink, &target, &workdir, &args)
    Assert(target = A_AhkPath && InStr(args, "--background"), "Windows startup shortcut points to interpreter and source")
    ToggleStartup()
    Assert(!FileExist(gStartupLink), "Startup toggle removes shortcut")
    gStartupLink := originalLink
}
