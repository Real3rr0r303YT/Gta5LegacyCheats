# GTA5 Legacy Cheats - Windows installer
# Made by 3rr0r303YT on TikTok - GPL-3.0-or-later
# Usage:
#   .\install.ps1
#   .\install.ps1 -GtaDir "D:\Games\Grand Theft Auto V" -SdkZip "C:\path\ScriptHookV_SDK.zip"
#   .\install.ps1 -Uninstall
param(
    [string]$GtaDir,
    [string]$SdkZip,
    [switch]$Uninstall
)
$ErrorActionPreference = 'Stop'
$RepoZip = 'https://github.com/Real3rr0r303YT/Gta5LegacyCheats/archive/HEAD.zip'
$ShvPage = 'https://www.dev-c.com/gtav/scripthookv/'

function Info($m) { Write-Host "[+] $m" -ForegroundColor Green }
function Warn($m) { Write-Host "[i] $m" -ForegroundColor Yellow }
function Fail($m) { Write-Host "[!] $m" -ForegroundColor Red; exit 1 }

function Test-Gta($d) { $d -and (Test-Path -LiteralPath ([IO.Path]::Combine($d, 'GTA5.exe'))) }

function Find-Gta {
    $c = @()
    # Steam (all library folders)
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if ($steam) {
        $libs = @($steam)
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            Select-String -LiteralPath $vdf -Pattern '"path"\s+"([^"]+)"' |
                ForEach-Object { $libs += $_.Matches[0].Groups[1].Value.Replace('\\', '\') }
        }
        foreach ($l in $libs) { $c += "$l\steamapps\common\Grand Theft Auto V" }
    }
    # Rockstar Launcher
    $r = Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Rockstar Games\Grand Theft Auto V' -ErrorAction SilentlyContinue
    if ($r) { $c += $r.InstallFolder; $c += $r.InstallFolderSteam; $c += $r.InstallFolderEpic }
    # Default paths (Rockstar / Epic)
    $c += "$env:ProgramFiles\Rockstar Games\Grand Theft Auto V"
    $c += "$env:ProgramFiles\Epic Games\GTAV"
    foreach ($d in $c) { if (Test-Gta $d) { return (Resolve-Path -LiteralPath $d).Path } }
    return $null
}

# ---------------------------------------------------------- GTA folder
if (-not $GtaDir) { $GtaDir = Find-Gta }
if (-not (Test-Gta $GtaDir)) {
    Warn 'GTA V Legacy folder not found automatically.'
    $GtaDir = (Read-Host 'Path to the folder containing GTA5.exe').Trim('"', ' ')
    if (-not (Test-Gta $GtaDir)) { Fail 'GTA5.exe not found there. (Enhanced Edition is not supported.)' }
}
Info "GTA V: $GtaDir"

if (Get-Process -Name 'GTA5' -ErrorAction SilentlyContinue) { Fail 'Close GTA V first.' }

try {
    $probe = Join-Path $GtaDir '.write-test'
    [IO.File]::WriteAllText($probe, 'x')
    Remove-Item -LiteralPath $probe -Force
} catch {
    Fail 'No write access to the GTA folder. Run PowerShell as Administrator and try again.'
}

if ($Uninstall) {
    $asi = Join-Path $GtaDir '3rr0rClient.asi'
    if (Test-Path -LiteralPath $asi) { Remove-Item -LiteralPath $asi -Force; Info 'Removed 3rr0rClient.asi' }
    else { Warn '3rr0rClient.asi is not installed.' }
    exit 0
}

# ---------------------------------------------------------- downloads folder
$Downloads = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction SilentlyContinue).'{374DE290-123F-4565-9164-39C4925E467B}'
if ($Downloads) { $Downloads = [Environment]::ExpandEnvironmentVariables($Downloads) }
else { $Downloads = Join-Path $env:USERPROFILE 'Downloads' }

# ---------------------------------------------------------- ScriptHookV downloads
function Find-Zip([bool]$Sdk) {
    Get-ChildItem -Path $Downloads -Filter 'ScriptHookV*.zip' -ErrorAction SilentlyContinue |
        Where-Object { ($_.Name -like '*SDK*') -eq $Sdk } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
}

# true once the browser has finished writing the file
function Test-Zip($f) {
    if (-not $f) { return $false }
    try {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead($f)
        $n = $z.Entries.Count
        $z.Dispose()
        return $n -gt 0
    } catch { return $false }
}

function Test-InGta($f) { Test-Path -LiteralPath (Join-Path $GtaDir $f) }
function Test-Runtime { (Test-InGta 'ScriptHookV.dll') -and ((Test-InGta 'dinput8.dll') -or (Test-InGta 'xinput1_4.dll')) }

$needShv = -not (Test-Runtime)
if (-not $SdkZip) { $SdkZip = Find-Zip $true }
$shvZip = Find-Zip $false

if (-not (Test-Zip $SdkZip) -or ($needShv -and -not (Test-Zip $shvZip))) {
    Start-Process $ShvPage
    Warn 'Browser opened. Please download:'
    if (-not (Test-Zip $SdkZip)) { Warn '  - the SDK (ScriptHookV_SDK_*.zip)' }
    if ($needShv -and -not (Test-Zip $shvZip)) { Warn '  - Script Hook V (ScriptHookV_*.zip)' }
    Warn "Save to: $Downloads"
    Warn 'Waiting for the files (max. 10 minutes, Ctrl+C to abort)...'
    $end = (Get-Date).AddMinutes(10)
    while ((Get-Date) -lt $end) {
        Start-Sleep -Seconds 2
        if (-not (Test-Zip $SdkZip)) { $SdkZip = Find-Zip $true }
        if (-not (Test-Zip $shvZip)) { $shvZip = Find-Zip $false }
        if ((Test-Zip $SdkZip) -and (-not $needShv -or (Test-Zip $shvZip))) { break }
    }
}
if (-not (Test-Zip $SdkZip)) { Fail "ScriptHookV SDK not found in $Downloads." }
Info "SDK: $SdkZip"

if ($needShv) {
    if (-not (Test-Zip $shvZip)) { Fail "Script Hook V zip not found in $Downloads." }
    $out = Join-Path $env:TEMP '3rr0r-shv'
    if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Recurse -Force }
    Expand-Archive -LiteralPath $shvZip -DestinationPath $out -Force
    Get-ChildItem $out -Recurse -File |
        Where-Object { @('ScriptHookV.dll', 'dinput8.dll', 'xinput1_4.dll') -contains $_.Name } |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $GtaDir -Force; Info "Copied $($_.Name)" }
    Remove-Item -LiteralPath $out -Recurse -Force
    if (-not (Test-Runtime)) { Fail "ScriptHookV DLLs missing in $shvZip" }
} else {
    Info 'ScriptHookV already installed.'
}

# ---------------------------------------------------------- sources
$work = Join-Path $env:TEMP '3rr0r-build'
if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
New-Item -ItemType Directory -Path $work | Out-Null

if ($PSScriptRoot -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'src\main.cpp'))) {
    $src = $PSScriptRoot
} else {
    Info 'Downloading sources from GitHub...'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $zip = Join-Path $work 'repo.zip'
    Invoke-WebRequest -Uri $RepoZip -OutFile $zip -UseBasicParsing
    Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $work 'repo') -Force
    $src = (Get-ChildItem (Join-Path $work 'repo') -Directory | Select-Object -First 1).FullName
}

# ---------------------------------------------------------- compiler
$msys = 'C:\msys64'
$gxx = "$msys\ucrt64\bin\g++.exe"
if (-not (Test-Path $gxx)) {
    if (-not (Test-Path "$msys\usr\bin\bash.exe")) {
        if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
            Fail 'winget missing. Install MSYS2 manually from https://www.msys2.org and run again.'
        }
        Info 'Installing MSYS2...'
        winget install --id MSYS2.MSYS2 -e --accept-source-agreements --accept-package-agreements
        if (-not (Test-Path "$msys\usr\bin\bash.exe")) { Fail 'MSYS2 installation failed (expected in C:\msys64).' }
    }
    Info 'Installing MinGW-w64 g++ (can take a few minutes)...'
    & "$msys\usr\bin\bash.exe" -lc 'pacman -Sy --noconfirm --needed mingw-w64-ucrt-x86_64-gcc'
    if (-not (Test-Path $gxx)) { Fail 'g++ installation failed. Open "MSYS2 UCRT64", run "pacman -Syu", then run this script again.' }
}
$env:Path = "$msys\ucrt64\bin;$env:Path"
Info "Compiler: $gxx"

# ---------------------------------------------------------- build
Expand-Archive -LiteralPath $SdkZip -DestinationPath (Join-Path $work 'sdk') -Force
$natives = Get-ChildItem (Join-Path $work 'sdk') -Recurse -Filter 'natives.h' | Select-Object -First 1
if (-not $natives) { Fail 'natives.h not found - is this really the SDK zip?' }
$inc = Join-Path $work 'inc'
Copy-Item -LiteralPath $natives.DirectoryName -Destination $inc -Recurse
Copy-Item -LiteralPath (Join-Path $src 'shim\main.h') -Destination (Join-Path $inc 'main.h') -Force
Copy-Item -LiteralPath (Join-Path $src 'src\main.cpp') -Destination (Join-Path $work 'main.cpp')

Info 'Compiling...'
Push-Location $work
try {
    & $gxx -shared -O2 -std=gnu++17 -fpermissive -w -Iinc main.cpp -static -static-libgcc -static-libstdc++ -o 3rr0rClient.asi
    $code = $LASTEXITCODE
} finally { Pop-Location }
$asi = Join-Path $work '3rr0rClient.asi'
if ($code -ne 0 -or -not (Test-Path -LiteralPath $asi)) { Fail 'Compilation failed (see errors above).' }

Copy-Item -LiteralPath $asi -Destination $GtaDir -Force
Info "Installed: $GtaDir\3rr0rClient.asi"

Write-Host ''
Info 'Done. Disable BattlEye in the Rockstar Launcher and start STORY MODE (never GTA Online).'
Info 'Open the menu with F4.'
