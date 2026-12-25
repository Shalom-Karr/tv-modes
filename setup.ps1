# Installs PowerToys if missing, adds the TV layouts, and creates the shortcuts, hotkeys and sign-in start.
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { throw 'Please run this with PowerShell 7 (pwsh).' }
if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js is missing. Install it with: winget install OpenJS.NodeJS.LTS' }
if (-not (Test-Path "$PSScriptRoot\config.json")) {
    $screens = @(& "$PSScriptRoot\tv-mode.ps1" screens)
    $screens | Format-Table | Out-Host
    $c = Get-Content "$PSScriptRoot\config.example.json" -Raw | ConvertFrom-Json
    $outside = @($screens | Where-Object Main -ne 'main')
    # With one extra screen it is clear which one is the TV. With more, you choose
    $c.tvId = if ($outside.Count -eq 1) { $outside[0].Id } else { '' }
    $c.sideId = ''
    [IO.File]::WriteAllText("$PSScriptRoot\config.json", ($c | ConvertTo-Json -Depth 5), [Text.UTF8Encoding]::new($false))
}
if (-not (Get-Content "$PSScriptRoot\config.json" -Raw | ConvertFrom-Json).tvId) { 'Put the Id of your TV (and of a side screen, if you have one) in config.json, then run setup.ps1 again. Nothing else was changed.'; return }
$pt = "$env:LOCALAPPDATA\Microsoft\PowerToys"
$fz = "$pt\FancyZones"
$exe = "$env:LOCALAPPDATA\PowerToys\PowerToys.exe"
function Save($path, $data) { [IO.File]::WriteAllText($path, ($data | ConvertTo-Json -Depth 20 -Compress), [Text.UTF8Encoding]::new($false)) }
function Load($path) { Get-Content $path -Raw | ConvertFrom-Json -AsHashtable }

$fresh = -not (Test-Path "$fz\settings.json")
if (-not (Test-Path $exe)) { winget install --id Microsoft.PowerToys -e --source winget --scope user --silent --accept-package-agreements --accept-source-agreements }
if (-not (Test-Path $exe)) { throw "PowerToys is not at $exe" }
if ($fresh) {
    Start-Process $exe
    for ($i = 0; $i -lt 60 -and -not (Test-Path "$fz\settings.json"); $i++) { Start-Sleep -Milliseconds 500 }
    if (-not (Test-Path "$fz\settings.json")) { throw 'PowerToys did not create its settings.' }
    Start-Sleep 2
}
$wasOn = [bool](Get-Process PowerToys.FancyZones -ErrorAction SilentlyContinue)
Stop-Process -Name PowerToys -Force -ErrorAction SilentlyContinue
for ($i = 0; $i -lt 25 -and (Get-Process PowerToys.FancyZones -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 200 }

$general = Load "$pt\settings.json"
if ($fresh) { foreach ($k in @($general.enabled.Keys)) { $general.enabled[$k] = $false } }
$general.enabled.FancyZones = $true
Save "$pt\settings.json" $general
$s = Load "$fz\settings.json"
$s.properties.fancyzones_shiftDrag.value = $false
$s.properties.fancyzones_zoneSetChange_moveWindows.value = $true
$s.properties.fancyzones_flashZonesOnQuickSwitch.value = $false
$s.properties.fancyzones_layoutNameLabelEnabled.value = $false
$s.properties.fancyzones_disableRoundCornersOnSnap.value = $true
Save "$fz\settings.json" $s

$mine = (Load "$PSScriptRoot\layouts.json").'custom-layouts'
$have = if (Test-Path "$fz\custom-layouts.json") { @((Load "$fz\custom-layouts.json").'custom-layouts') } else { @() }
$add = @($mine | Where-Object { $_.uuid -notin @($have | ForEach-Object { $_.uuid }) })
Save "$fz\custom-layouts.json" @{ 'custom-layouts' = @($have) + $add }

$shell = New-Object -ComObject WScript.Shell
$menu = Join-Path ([Environment]::GetFolderPath('Programs')) 'TV modes'
[void][IO.Directory]::CreateDirectory($menu)
$startup = [Environment]::GetFolderPath('Startup')
foreach ($x in @(
    @{ Path = "$menu\TV Zones.lnk"; Mode = 'zones'; Key = 'Ctrl+Alt+1' }
    @{ Path = "$menu\Dashboard or Meeting.lnk"; Mode = 'dashboard'; Key = 'Ctrl+Alt+2' }
    @{ Path = "$menu\Regular Screens.lnk"; Mode = 'regular'; Key = 'Ctrl+Alt+0' }
    @{ Path = "$menu\Edit TV Layouts.lnk"; Mode = 'edit' }
    @{ Path = "$startup\TV modes.lnk"; Mode = 'start' }
    @{ Path = "$startup\TV modes menu.lnk"; Script = 'tv-tray.ps1' }
    @{ Path = "$menu\TV Modes Menu.lnk"; Script = 'tv-tray.ps1' }
)) {
    $l = $shell.CreateShortcut($x.Path)
    $l.TargetPath = "$env:WINDIR\System32\conhost.exe"
    $l.Arguments = "--headless pwsh.exe -NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\$(if ($x.Script) { $x.Script } else { 'tv-mode.ps1' })`" $($x.Mode)"
    $l.WorkingDirectory = $PSScriptRoot
    if ($x.Key) { $l.Hotkey = $x.Key }
    $l.Save()
}
Start-Process "$menu\TV Modes Menu.lnk"
if ($wasOn -and -not $fresh) { Start-Process $exe }
"Done. Added $($add.Count) layouts. Press Ctrl+Alt+1 for zones, Ctrl+Alt+2 for the dashboard."
