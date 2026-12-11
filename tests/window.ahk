#Requires AutoHotkey v2.0
#SingleInstance Off
window := Gui(, A_Args[1])
window.AddEdit("w280 h120", "")
window.OnEvent("Close", (*) => ExitApp())
window.Show()
