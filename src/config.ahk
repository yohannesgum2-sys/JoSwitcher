; INI files use only scan-code source keys and VK/SC target values.
NewProfiles() {
    profiles := Map()
    profiles.CaseSense := "Off"
    return profiles
}

ValidExeName(name) {
    return RegExMatch(name, "i)^[^\\/:*?`"<>|\[\]`r`n]+\.exe$")
        && name = Trim(name)
}

ValidSource(source) {
    return RegExMatch(source, "i)^sc[0-9a-f]{3}$") && Integer("0x" SubStr(source, 3)) > 0
}

ValidTarget(target) {
    return RegExMatch(target, "i)^vk[0-9a-f]{2}sc[0-9a-f]{3}$")
        && Integer("0x" SubStr(target, 3, 2)) > 0
        && Integer("0x" SubStr(target, 7)) > 0
}

ConfigLoad(path) {
    profiles := NewProfiles()
    if !FileExist(path)
        return profiles
    sections := IniRead(path)
    for name in StrSplit(sections, "`n", "`r") {
        if !ValidExeName(name)
            throw Error("Invalid application section: " name)
        if profiles.Has(name)
            throw Error("Duplicate application section: " name)
        enabled := IniRead(path, name, "enabled", "1")
        if enabled != "0" && enabled != "1"
            throw Error("Invalid enabled value for " name ". Use 0 or 1.")
        remaps := Map()
        remaps.CaseSense := "Off"
        for line in StrSplit(IniRead(path, name), "`n", "`r") {
            pos := InStr(line, "=")
            if !pos
                throw Error("Invalid setting in " name ": " line)
            source := Trim(SubStr(line, 1, pos - 1))
            target := Trim(SubStr(line, pos + 1))
            if StrLower(source) = "enabled"
                continue
            if !ValidSource(source) || !ValidTarget(target)
                throw Error("Invalid remap in " name ": " line)
            source := StrLower(source)
            target := StrLower(target)
            if remaps.Has(source)
                throw Error("Duplicate source key in " name ": " source)
            remaps[source] := target
        }
        profiles[name] := {Enabled: enabled = "1", Remaps: remaps}
    }
    return profiles
}

ConfigSave(path, profiles) {
    ; Build and validate the replacement before touching the existing config.
    text := "; JoSwitcher settings - source scan code = target virtual key + scan code`r`n"
    for name, profile in profiles {
        if !ValidExeName(name)
            throw Error("Invalid executable name: " name)
        text .= "`r`n[" name "]`r`nenabled=" (profile.Enabled ? "1" : "0") "`r`n"
        for source, target in profile.Remaps {
            if !ValidSource(source) || !ValidTarget(target)
                throw Error("Invalid remap for " name)
            text .= StrLower(source) "=" StrLower(target) "`r`n"
        }
    }
    temporary := path ".tmp"
    try {
        file := FileOpen(temporary, "w", "UTF-16")
        file.Write(text)
        file.Close()
        FileMove(temporary, path, true)
    } catch as err {
        if FileExist(temporary)
            FileDelete(temporary)
        throw err
    }
}

KeyLabel(code) {
    name := GetKeyName(code)
    return name != "" ? name : code
}
