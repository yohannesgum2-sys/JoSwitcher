gMain := 0
gProfileList := 0
gRemapList := 0
gStatus := 0
gProfileRows := []
gRemapRows := []
gRefreshing := false
gDialog := 0
gCaptureHook := 0

BuildMainWindow() {
    global gMain, gProfileList, gRemapList, gStatus
    gMain := Gui(, "JoSwitcher")
    gMain.SetFont("s10", "Segoe UI")
    gMain.AddText("x16 y14 w290", "Application profiles (check to enable)")
    gMain.AddText("x330 y14 w350", "Remaps for selected application")
    gProfileList := gMain.AddListView("x16 y40 w294 h280 Checked -Multi", ["Application"])
    gProfileList.OnEvent("ItemSelect", ProfileSelected)
    gProfileList.OnEvent("ItemCheck", ProfileChecked)
    gProfileList.ModifyCol(1, 265)
    gRemapList := gMain.AddListView("x330 y40 w354 h280 -Multi", ["From", "To"])
    gRemapList.ModifyCol(1, 165)
    gRemapList.ModifyCol(2, 165)
    gMain.AddButton("x16 y334 w138", "Add app").OnEvent("Click", ShowAppPicker)
    gMain.AddButton("x172 y334 w138", "Remove app").OnEvent("Click", RemoveApp)
    gMain.AddButton("x330 y334 w166", "Add remap").OnEvent("Click", ShowRemapDialog)
    gMain.AddButton("x514 y334 w170", "Remove remap").OnEvent("Click", RemoveRemap)
    gStatus := gMain.AddText("x16 y384 w668 h44", "")
    gMain.OnEvent("Close", HideMain)
    gMain.OnEvent("Escape", HideMain)
    RefreshProfiles()
}

OpenMain(*) {
    global gMain
    gMain.Show("w700 h436")
    WinActivate("ahk_id " gMain.Hwnd)
}

HideMain(*) {
    global gMain, gDialog
    if IsObject(gDialog)
        CloseDialog()
    gMain.Hide()
}

SelectedProfile() {
    global gProfileList, gProfileRows
    row := gProfileList.GetNext()
    return row && row <= gProfileRows.Length ? gProfileRows[row] : ""
}

RefreshProfiles(selected := "") {
    global gProfiles, gProfileList, gProfileRows, gRefreshing
    gRefreshing := true
    try {
        gProfileList.Delete()
        gProfileRows := []
        for exe, profile in gProfiles {
            gProfileRows.Push(exe)
            options := profile.Enabled ? "Check" : "-Check"
            if exe = selected || (selected = "" && gProfileRows.Length = 1)
                options .= " Select Focus"
            gProfileList.Add(options, exe)
        }
    } finally {
        gRefreshing := false
    }
    RefreshRemaps()
}

ProfileSelected(control, row, selected) {
    global gRefreshing
    if selected && !gRefreshing
        RefreshRemaps()
}

ProfileChecked(control, row, checked) {
    global gRefreshing, gProfiles, gProfileRows
    if gRefreshing || row > gProfileRows.Length
        return
    exe := gProfileRows[row]
    if gProfiles[exe].Enabled = checked
        return
    gProfiles[exe].Enabled := checked
    SaveAndReload(exe)
}

RefreshRemaps(*) {
    global gRemapList, gRemapRows, gProfiles
    gRemapList.Delete()
    gRemapRows := []
    exe := SelectedProfile()
    if exe != "" && gProfiles.Has(exe) {
        for source, target in gProfiles[exe].Remaps {
            gRemapRows.Push(source)
            gRemapList.Add(, KeyLabel(source), KeyLabel(target))
        }
    }
    UpdateStatus()
}

UpdateStatus(*) {
    global gStatus, gPaused
    if !IsObject(gStatus)
        return
    gStatus.Text := (gPaused ? "Paused. Resume from the tray menu." : "Remaps apply only while the selected app is active.")
        . "`nClosing this window keeps JoSwitcher running in the tray."
}

RemoveApp(*) {
    global gProfiles
    exe := SelectedProfile()
    if exe = ""
        return
    if MsgBox("Remove the profile for " exe " and all its remaps?", "JoSwitcher", "YesNo Icon?") != "Yes"
        return
    gProfiles.Delete(exe)
    SaveAndReload()
}

RemoveRemap(*) {
    global gRemapList, gRemapRows, gProfiles
    exe := SelectedProfile()
    row := gRemapList.GetNext()
    if exe = "" || !row
        return
    gProfiles[exe].Remaps.Delete(gRemapRows[row])
    SaveAndReload(exe)
}

NewDialog(title) {
    global gDialog, gMain
    if IsObject(gDialog) {
        WinActivate("ahk_id " gDialog.Hwnd)
        return false
    }
    gDialog := Gui("+Owner" gMain.Hwnd, title)
    gDialog.SetFont("s10", "Segoe UI")
    gDialog.OnEvent("Close", CloseDialog)
    gDialog.OnEvent("Escape", CloseDialog)
    gMain.Opt("+Disabled")
    return true
}

CloseDialog(*) {
    global gDialog, gMain, gCaptureHook, gCapturing
    if IsObject(gCaptureHook) {
        gCaptureHook.OnEnd := (*) => 0
        gCaptureHook.Stop()
        gCaptureHook := 0
    }
    gCapturing := false
    gMain.Opt("-Disabled")
    if IsObject(gDialog)
        gDialog.Destroy()
    gDialog := 0
    WinActivate("ahk_id " gMain.Hwnd)
}

ShowAppPicker(*) {
    global gDialog
    if !NewDialog("Add application")
        return
    gDialog.AddText("x16 y14 w590", "Choose a running window, or browse to an executable.")
    list := gDialog.AddListView("x16 y44 w590 h260 -Multi", ["Window title", "Executable"])
    list.ModifyCol(1, 365)
    list.ModifyCol(2, 195)
    gDialog.AddButton("x16 y320 w110", "Refresh").OnEvent("Click", RefreshAppWindows.Bind(list))
    gDialog.AddButton("x138 y320 w140", "Browse for .exe").OnEvent("Click", BrowseApp)
    gDialog.AddButton("x368 y320 w110 Default", "Add selected").OnEvent("Click", AddSelectedApp.Bind(list))
    gDialog.AddButton("x490 y320 w116", "Cancel").OnEvent("Click", CloseDialog)
    list.OnEvent("DoubleClick", AddSelectedApp.Bind(list))
    RefreshAppWindows(list)
    gDialog.Show("w622 h370")
}

RefreshAppWindows(list, *) {
    global gMain, gDialog
    list.Delete()
    for hwnd in WinGetList() {
        if hwnd = gMain.Hwnd || (IsObject(gDialog) && hwnd = gDialog.Hwnd)
            continue
        try {
            title := WinGetTitle("ahk_id " hwnd)
            exe := WinGetProcessName("ahk_id " hwnd)
            if title != "" && ValidExeName(exe)
                list.Add(, title, exe)
        }
    }
}

AddSelectedApp(list, *) {
    row := list.GetNext()
    if row
        AddAppProfile(list.GetText(row, 2))
}

BrowseApp(*) {
    path := FileSelect(1, , "Choose an application", "Applications (*.exe)")
    if path = ""
        return
    SplitPath(path, &exe)
    AddAppProfile(exe)
}

AddAppProfile(exe) {
    global gProfiles
    if !ValidExeName(exe) {
        MsgBox("Choose a valid .exe file.", "JoSwitcher", "Icon!")
        return
    }
    if gProfiles.Has(exe) {
        MsgBox("A profile for " exe " already exists.", "JoSwitcher", "Icon!")
        return
    }
    remaps := Map()
    remaps.CaseSense := "Off"
    gProfiles[exe] := {Enabled: true, Remaps: remaps}
    CloseDialog()
    SaveAndReload(exe)
}

ShowRemapDialog(*) {
    global gDialog, gCapturing
    exe := SelectedProfile()
    if exe = "" {
        MsgBox("Add or select an application first.", "JoSwitcher", "Icon!")
        return
    }
    if !NewDialog("Add remap - " exe)
        return
    gCapturing := true
    RemapReleaseAll()
    state := {Exe: exe, Source: "", Target: "", Stage: "source"}
    state.Prompt := gDialog.AddText("x16 y16 w440 h34", "Click Capture, then press the source key.")
    state.SourceLabel := gDialog.AddText("x16 y62 w440 h24", "From: not captured")
    state.TargetLabel := gDialog.AddText("x16 y96 w440 h24", "To: not captured")
    gDialog.AddText("x16 y132 w440 h40", "Capture one keyboard key at a time, including modifiers.`nUse Cancel to dismiss; Escape can be captured as a key.")
    state.CaptureButton := gDialog.AddButton("x16 y190 w130", "Capture source")
    state.CaptureButton.OnEvent("Click", StartCapture.Bind(state))
    state.SaveButton := gDialog.AddButton("x170 y190 w130 Disabled", "Save remap")
    state.SaveButton.OnEvent("Click", SaveCapturedRemap.Bind(state))
    gDialog.AddButton("x324 y190 w130", "Cancel").OnEvent("Click", CloseDialog)
    gDialog.Show("w472 h236")
}

StartCapture(state, *) {
    global gCaptureHook
    state.CaptureButton.Enabled := false
    state.SaveButton.Enabled := false
    state.Prompt.Text := "Press the " state.Stage " key (30 second timeout)..."
    gCaptureHook := InputHook("L0 I1 T30")
    gCaptureHook.KeyOpt("{All}", "ES")
    gCaptureHook.OnEnd := CaptureEnded.Bind(state)
    gCaptureHook.Start()
}

CaptureEnded(state, hook) {
    global gProfiles, gDialog, gCaptureHook
    if !IsObject(gDialog)
        return
    gCaptureHook := 0
    state.CaptureButton.Enabled := true
    if hook.EndReason != "EndKey" {
        state.Prompt.Text := "Capture timed out. Click Capture to try again."
        return
    }
    sc := GetKeySC(hook.EndKey)
    vk := GetKeyVK(hook.EndKey)
    source := Format("sc{:03x}", sc)
    target := Format("vk{:02x}sc{:03x}", vk, sc)
    ; Do not accept mouse events, unmappable keys or keys with no scan code.
    if !sc || !vk || RegExMatch(hook.EndKey, "i)^(LButton|RButton|MButton|XButton[12]|Wheel)") {
        state.Prompt.Text := "That key is unsupported. Capture a keyboard key."
        return
    }
    if state.Stage = "source" {
        if gProfiles[state.Exe].Remaps.Has(source) {
            state.Prompt.Text := "That source key already has a remap in this profile."
            return
        }
        state.Source := source
        state.SourceLabel.Text := "From: " KeyLabel(source)
        state.Stage := "target"
        state.CaptureButton.Text := "Capture target"
        state.Prompt.Text := "Release the source key, then capture the target key."
    } else {
        state.Target := target
        state.TargetLabel.Text := "To: " KeyLabel(target)
        state.Prompt.Text := "Ready to save. You can capture a different target if needed."
        state.SaveButton.Enabled := true
    }
}

SaveCapturedRemap(state, *) {
    global gProfiles
    if state.Source = "" || state.Target = ""
        return
    if gProfiles[state.Exe].Remaps.Has(state.Source) {
        MsgBox("That source key already has a remap.", "JoSwitcher", "Icon!")
        return
    }
    gProfiles[state.Exe].Remaps[state.Source] := state.Target
    CloseDialog()
    SaveAndReload(state.Exe)
}
