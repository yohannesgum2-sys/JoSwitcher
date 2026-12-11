; Held sources outlive their window's focus, so their up events always get caught.
gHeld := Map()
gTargetCounts := Map()
gPaused := false
gCapturing := false
gSendTarget := SendEvent
gHotkeyContexts := []

RemapRegister(profiles) {
    global gHotkeyContexts
    sources := Map()
    try {
        for exe, profile in profiles {
            if !profile.Enabled
                continue
            condition := RemapWindowActive.Bind(exe)
            gHotkeyContexts.Push(condition) ; Keep HotIf function objects alive.
            HotIf(condition)
            for source, target in profile.Remaps {
                Hotkey("$*" source, RemapDown.Bind(exe, source, target), "On I0")
                sources[source] := true
            }
        }
        ; Unlike key-down, key-up depends on ownership, never the foreground app.
        for source in sources {
            condition := RemapSourceHeld.Bind(source)
            gHotkeyContexts.Push(condition)
            HotIf(condition)
            Hotkey("$*" source " up", RemapUp.Bind(source), "On I0")
        }
    } finally {
        HotIf()
    }
    SetTimer(RemapCheckFocus, 20)
}

RemapWindowActive(exe, *) {
    global gPaused, gCapturing
    return !gPaused && !gCapturing && WinActive("ahk_exe " exe)
}

RemapSourceHeld(source, *) {
    global gHeld
    return gHeld.Has(source)
}

RemapDown(exe, source, target, *) {
    global gHeld, gTargetCounts, gSendTarget
    previousCritical := A_IsCritical
    Critical("On")
    try {
        hwnd := RemapWindowActive(exe)
        if !hwnd
            return
        if gHeld.Has(source) {
            held := gHeld[source]
            ; Never transfer a still-pressed source to another profile or window.
            if held.Active && held.Window = hwnd && held.Exe = exe
                gSendTarget("{Blind}{" held.Target " DownR}")
            return
        }
        gHeld[source] := {Exe: exe, Target: target, Window: hwnd, Active: true}
        gTargetCounts[target] := gTargetCounts.Has(target) ? gTargetCounts[target] + 1 : 1
        gSendTarget("{Blind}{" target " DownR}")
    } finally {
        Critical(previousCritical)
    }
}

RemapReleaseTarget(held) {
    global gTargetCounts, gSendTarget
    if !held.Active
        return
    held.Active := false
    target := held.Target
    if gTargetCounts.Has(target) {
        gTargetCounts[target] -= 1
        if gTargetCounts[target] > 0
            return
        gTargetCounts.Delete(target)
    }
    gSendTarget("{Blind}{" target " Up}")
}

RemapUp(source, *) {
    global gHeld
    previousCritical := A_IsCritical
    Critical("On")
    try {
        if !gHeld.Has(source)
            return
        RemapReleaseTarget(gHeld[source])
        gHeld.Delete(source)
    } finally {
        Critical(previousCritical)
    }
}

RemapCheckFocus(*) {
    global gHeld, gPaused, gCapturing
    previousCritical := A_IsCritical
    Critical("On")
    try {
        active := WinExist("A")
        for source, held in gHeld {
            if held.Active && (gPaused || gCapturing || held.Window != active)
                RemapReleaseTarget(held)
        }
    } finally {
        Critical(previousCritical)
    }
}

RemapReleaseAll(*) {
    global gHeld
    previousCritical := A_IsCritical
    Critical("On")
    try {
        for source, held in gHeld
            RemapReleaseTarget(held)
    } finally {
        Critical(previousCritical)
    }
}
