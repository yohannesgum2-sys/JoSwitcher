[CmdletBinding()]
param(
    [string]$Compiler = "$env:ProgramFiles\AutoHotkey\Compiler\Ahk2Exe.exe",
    [string]$Base = "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe",
    [string]$RuntimeLicense = ''
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'src\main.ahk'
$dist = Join-Path $PSScriptRoot 'dist'
$output = Join-Path $dist 'JoSwitcher.exe'

foreach ($tool in @($Compiler, $Base)) {
    if (-not (Test-Path -LiteralPath $tool -PathType Leaf)) {
        throw "Tool not found: $tool. Install AutoHotkey v2 and Ahk2Exe, or pass -Compiler and -Base."
    }
}
if (-not $RuntimeLicense) {
    $baseDirectory = Split-Path -Parent $Base
    foreach ($candidate in @((Join-Path $baseDirectory 'license.txt'), (Join-Path (Split-Path -Parent $baseDirectory) 'license.txt'))) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            $RuntimeLicense = $candidate
            break
        }
    }
}
if (-not $RuntimeLicense -or -not (Test-Path -LiteralPath $RuntimeLicense -PathType Leaf)) {
    throw 'AutoHotkey license.txt not found. Pass -RuntimeLicense with the license from your runtime distribution.'
}
if (-not (Test-Path -LiteralPath $PSScriptRoot -PathType Container)) {
    throw 'The project directory does not exist.'
}
if (-not (Test-Path -LiteralPath $dist)) {
    New-Item -ItemType Directory -Path $dist | Out-Null
}

# Compile to a fresh path so a failed build cannot be mistaken for an old binary.
$temporary = Join-Path $dist 'JoSwitcher.build.exe'
if (Test-Path -LiteralPath $temporary) {
    Remove-Item -LiteralPath $temporary
}
$arguments = '/in "{0}" /out "{1}" /base "{2}" /compress 0 /silent verbose' -f $source, $temporary, $Base
$process = Start-Process -FilePath $Compiler -ArgumentList $arguments -Wait -PassThru -NoNewWindow
if ($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $temporary)) {
    throw "Compilation failed (exit code $($process.ExitCode))."
}
Move-Item -LiteralPath $temporary -Destination $output -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'LICENSE') -Destination (Join-Path $dist 'LICENSE.txt') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'THIRD_PARTY_NOTICES.md') -Destination $dist -Force
Copy-Item -LiteralPath $RuntimeLicense -Destination (Join-Path $dist 'AutoHotkey-LICENSE.txt') -Force
Write-Output "Built $output"
