[CmdletBinding()]
param(
    [string]$AutoHotkey = "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe",
    [switch]$Compiled
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $AutoHotkey -PathType Leaf)) {
    throw "AutoHotkey v2 not found: $AutoHotkey. Pass -AutoHotkey with the interpreter path."
}
$testScript = 'tests\run.ahk'
if ($Compiled) {
    if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'dist\JoSwitcher.exe'))) {
        throw 'Build the executable before running compiled-app tests.'
    }
    $testScript = 'tests\compiled.ahk'
}
$arguments = '/ErrorStdOut "{0}" --background' -f (Join-Path $PSScriptRoot $testScript)
$process = Start-Process -FilePath $AutoHotkey -ArgumentList $arguments -Wait -PassThru -NoNewWindow
if ($process.ExitCode -ne 0) {
    throw "Tests failed (exit code $($process.ExitCode))."
}
