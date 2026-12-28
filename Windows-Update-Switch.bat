@echo off
setlocal
title Windows Update Switch
set "SELF=%~f0"

rem  Windows Update Switch 1.0, by Manish Ter
rem  Turns Windows 10 updates off and frees the space they use, or turns them back on.
rem  https://github.com/manishter/windows-update-switch  (MIT licence)

rem  Already running as administrator? Then go straight to the menu.
fltmc >nul 2>&1
if not errorlevel 1 goto :run
echo Windows will now ask for permission. Click Yes.
powershell.exe -NoProfile -Command "$q = [string][char]34; try { Start-Process -FilePath $env:ComSpec -ArgumentList ('/c ' + $q + $q + $env:SELF + $q + $q) -Verb RunAs -ErrorAction Stop } catch { exit 1 }"
if not errorlevel 1 exit /b
echo.
echo Permission was not given, so nothing was changed.
pause
exit /b

:run
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$t = [IO.File]::ReadAllText($env:SELF); & ([ScriptBlock]::Create($t.Substring($t.LastIndexOf('#POWERSHELL#'))))"
if errorlevel 1 pause
exit /b

#POWERSHELL#
$ErrorActionPreference = 'Stop'

$notes    = 'HKLM:\SOFTWARE\WindowsUpdateSwitch'   # remembers the old settings, so ON can put them back
$services = 'HKLM:\SYSTEM\CurrentControlSet\Services'
$policy   = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
$pause    = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'

# ---------------------------------------------------------------- helpers

function Set-Reg($Path, $Name, $Value, $Type = 'DWord') {
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
}

function Get-FreeGB {
    [math]::Round(([IO.DriveInfo]$env:SystemDrive).AvailableFreeSpace / 1GB, 1)
}

function Get-ServicesOn {
    # The update services that are not disabled (4 = disabled).
    foreach ($name in 'wuauserv', 'UsoSvc', 'WaaSMedicSvc', 'uhssvc') {
        if ((Test-Path "$services\$name") -and (Get-ItemProperty "$services\$name").Start -ne 4) { $name }
    }
}

function Read-Key {
    # Ignore keys that were pressed while the script was busy, then wait for a new one.
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    [string][Console]::ReadKey($true).KeyChar
}

function Invoke-AsSystem($Code) {
    # Windows protects parts of its updater even from administrators, so this runs
    # $Code once as SYSTEM through a temporary scheduled task, then removes the task.
    $id   = 'WindowsUpdateSwitch-' + [guid]::NewGuid().ToString('N')
    $file = "$env:SystemRoot\Temp\$id.ps1"
    [IO.File]::WriteAllText($file, "$Code`r`nRemove-Item -LiteralPath '$file' -Force")

    $action   = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$file`"" -ErrorAction Stop
    $account  = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest -ErrorAction Stop
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ErrorAction Stop
    Register-ScheduledTask -TaskName $id -Action $action -Principal $account -Settings $settings -ErrorAction Stop | Out-Null
    try {
        Start-ScheduledTask -TaskName $id -ErrorAction Stop
        # The helper deletes its own file when it has finished.
        $timer = [Diagnostics.Stopwatch]::StartNew()
        while ((Test-Path -LiteralPath $file) -and $timer.Elapsed.TotalSeconds -lt 120) { Start-Sleep -Milliseconds 500 }
    } finally {
        Unregister-ScheduledTask -TaskName $id -Confirm:$false -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
    }
}

# ---------------------------------------------------------------- option 1: OFF

function Disable-Updates {
    # If one step fails, say so and carry on, so the check at the end always runs.
    trap { Write-Host "       Skipped: $($_.Exception.Message)" -ForegroundColor Yellow; continue }
    $freeBefore = Get-FreeGB

    Write-Host '  1/3  Turning Windows Update off...' -ForegroundColor Cyan

    # The update services, and the "Medic" service that would switch them back on.
    # The scheduled tasks that wake them up are switched off too. The old settings are saved for option 2.
    $turnOff = @'
$ErrorActionPreference = 'SilentlyContinue'
$notes = 'HKLM:\SOFTWARE\WindowsUpdateSwitch'
if (-not (Test-Path $notes)) { New-Item -Path $notes -Force | Out-Null }

foreach ($name in 'WaaSMedicSvc', 'UsoSvc', 'wuauserv', 'uhssvc') {
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
    if (Test-Path $key) {
        $was = (Get-ItemProperty $key).Start
        if ($was -ne 4) { New-ItemProperty -Path $notes -Name "Start_$name" -Value $was -PropertyType DWord -Force | Out-Null }
        sc.exe config $name start= disabled | Out-Null
        Set-ItemProperty -Path $key -Name Start -Value 4 -Type DWord
        sc.exe stop $name | Out-Null
    }
}

$off = foreach ($folder in 'UpdateOrchestrator', 'WaaSMedic', 'WindowsUpdate') {
    foreach ($task in Get-ScheduledTask -TaskPath "\Microsoft\Windows\$folder\*") {
        if ("$($task.State)" -ne 'Disabled' -and (Disable-ScheduledTask -InputObject $task)) {
            $task.TaskPath + $task.TaskName
        }
    }
}
if ($off) {
    $all = @((Get-ItemProperty $notes).Tasks) + @($off) | Where-Object { $_ } | Select-Object -Unique
    New-ItemProperty -Path $notes -Name Tasks -Value ([string[]]$all) -PropertyType MultiString -Force | Out-Null
}
'@
    Invoke-AsSystem $turnOff

    # A second lock: even if something starts the services again, Windows is told
    # not to update automatically and that updates are paused until 2099.
    Set-Reg $policy 'NoAutoUpdate' 1
    $now = [DateTime]::UtcNow.ToString('s') + 'Z'
    foreach ($name in 'PauseUpdatesStartTime', 'PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime') { Set-Reg $pause $name $now 'String' }
    foreach ($name in 'PauseUpdatesExpiryTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime') { Set-Reg $pause $name '2099-12-31T00:00:00Z' 'String' }

    Write-Host '  2/3  Keeping antivirus updates working...' -ForegroundColor Cyan

    # Microsoft Defender normally gets its virus list through Windows Update.
    # This makes it download the list straight from Microsoft instead.
    $defenderOk = $false
    try {
        Set-MpPreference -SignatureFallbackOrder 'MMPC|MicrosoftUpdateServer' -ErrorAction Stop
        $defenderOk = (Get-MpPreference -ErrorAction Stop).SignatureFallbackOrder -like 'MMPC*'
    } catch { }

    Write-Host '  3/3  Freeing space (can take a few minutes)...' -ForegroundColor Cyan

    # Update files that were downloaded but are no longer needed.
    try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop | Out-Null } catch { }
    sc.exe stop bits | Out-Null
    foreach ($name in 'bits', 'wuauserv') {
        try { (Get-Service $name).WaitForStatus('Stopped', [TimeSpan]::FromSeconds(30)) } catch { }
    }
    $cache = "$env:SystemRoot\SoftwareDistribution\Download"
    if (Test-Path $cache) {
        cmd.exe /c "rd /s /q $cache >nul 2>&1"
        if (-not (Test-Path $cache)) { New-Item -Path $cache -ItemType Directory -Force | Out-Null }
    }

    # Windows can keep about 7 GB aside only for updates ("reserved storage").
    $reserveBusy = $false
    if (Get-Command Set-WindowsReservedStorageState -ErrorAction SilentlyContinue) {
        try {
            if ((Get-WindowsReservedStorageState -ErrorAction Stop | Out-String) -match 'Enabled') {
                Set-WindowsReservedStorageState -State Disabled -ErrorAction Stop | Out-Null
                Set-Reg $notes 'ReservedStorage' 1
            }
        } catch { $reserveBusy = $true }
    }

    # Check the result instead of assuming it worked.
    $stillOn = @(Get-ServicesOn)
    Write-Host ''
    if ($stillOn) {
        Write-Host "  NOT FINISHED. Still on: $($stillOn -join ', ')" -ForegroundColor Red
        Write-Host '  Restart the PC and choose 1 again. If it still says this, please report it at:'
        Write-Host '  github.com/manishter/windows-update-switch/issues'
    } else {
        Write-Host '  DONE. Windows Update is OFF.' -ForegroundColor Green
        Write-Host '  Restart the PC once to finish (option 3 in the menu).'
        Write-Host '  If an update was already half installed, Windows may complete it on this restart.'
    }
    Write-Host "  Free space on ${env:SystemDrive}  $freeBefore GB before, $(Get-FreeGB) GB now."
    if ($reserveBusy) { Write-Host '  Windows would not release its reserved update space yet. Restart, then choose 1 again to get it back.' -ForegroundColor Yellow }
    if (-not $defenderOk) { Write-Host '  Microsoft Defender was not changed (normal if you use another antivirus).' -ForegroundColor Yellow }
}

# ---------------------------------------------------------------- option 2: ON

function Enable-Updates {
    trap { Write-Host "       Skipped: $($_.Exception.Message)" -ForegroundColor Yellow; continue }

    Write-Host '  Turning Windows Update back on...' -ForegroundColor Cyan

    # Remove the "do not update" setting and the pause.
    Remove-ItemProperty -Path $policy -Name NoAutoUpdate -ErrorAction SilentlyContinue
    foreach ($key in $policy, (Split-Path $policy)) {
        $item = Get-Item $key -ErrorAction SilentlyContinue
        if ($item -and $item.ValueCount -eq 0 -and $item.SubKeyCount -eq 0) { Remove-Item $key }
    }
    foreach ($name in 'PauseUpdatesStartTime', 'PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime',
                      'PauseUpdatesExpiryTime', 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime') {
        Remove-ItemProperty -Path $pause -Name $name -ErrorAction SilentlyContinue
    }

    # Put the services and scheduled tasks back the way they were.
    $turnOn = @'
$ErrorActionPreference = 'SilentlyContinue'
$saved    = Get-ItemProperty 'HKLM:\SOFTWARE\WindowsUpdateSwitch'
$defaults = @{ wuauserv = 3; UsoSvc = 2; WaaSMedicSvc = 3 }   # Windows 10 defaults, used if nothing was saved

foreach ($name in 'wuauserv', 'UsoSvc', 'WaaSMedicSvc', 'uhssvc') {
    $key   = "HKLM:\SYSTEM\CurrentControlSet\Services\$name"
    $start = if ($saved."Start_$name") { $saved."Start_$name" } else { $defaults[$name] }
    if ($start -and (Test-Path $key)) {
        $mode = if ($start -eq 2) { 'delayed-auto' } else { 'demand' }
        sc.exe config $name start= $mode | Out-Null
        Set-ItemProperty -Path $key -Name Start -Value $start -Type DWord
    }
}

foreach ($task in Get-ScheduledTask -TaskPath '\Microsoft\Windows\*') {
    if ($saved.Tasks -contains ($task.TaskPath + $task.TaskName)) { Enable-ScheduledTask -InputObject $task | Out-Null }
}
'@
    Invoke-AsSystem $turnOn

    # Microsoft Defender goes back to its normal update source.
    try { Set-MpPreference -SignatureFallbackOrder 'MicrosoftUpdateServer|MMPC' -ErrorAction Stop } catch { }

    # Give Windows its reserved update space back, if option 1 took it away.
    $saved = Get-ItemProperty $notes -ErrorAction SilentlyContinue
    if ($saved -and $saved.ReservedStorage -eq 1) {
        try { Set-WindowsReservedStorageState -State Enabled -ErrorAction Stop | Out-Null }
        catch { Write-Host '       The reserved update space could not be switched back on. Updates still work without it.' -ForegroundColor Yellow }
    }

    # Check the result instead of assuming it worked.
    $stillOff = foreach ($name in 'wuauserv', 'UsoSvc', 'WaaSMedicSvc') {
        if ((Test-Path "$services\$name") -and (Get-ItemProperty "$services\$name").Start -eq 4) { $name }
    }
    Write-Host ''
    if ($stillOff) {
        Write-Host "  NOT FINISHED. Still off: $($stillOff -join ', ')" -ForegroundColor Red
        Write-Host '  Restart the PC and choose 2 again. If it still says this, please report it at:'
        Write-Host '  github.com/manishter/windows-update-switch/issues'
    } else {
        Remove-Item $notes -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host '  DONE. Windows Update is ON again.' -ForegroundColor Green
        Write-Host '  Restart the PC (option 3 in the menu), then open Settings, Update & Security,'
        Write-Host '  Windows Update and click Check for updates.'
    }
}

# ---------------------------------------------------------------- the menu

$restartNeeded = $false
while ($true) {
    Clear-Host
    $on = @(Get-ServicesOn)
    Write-Host ''
    Write-Host '  WINDOWS UPDATE SWITCH'
    Write-Host '  ====================='
    Write-Host ''
    Write-Host '  Updates are now:  ' -NoNewline
    if (-not $on)                      { Write-Host 'OFF' -ForegroundColor Green }
    elseif ($on -contains 'wuauserv')  { Write-Host 'ON' -ForegroundColor Yellow }
    else                               { Write-Host 'ONLY PARTLY OFF, choose 1' -ForegroundColor Yellow }
    Write-Host "  Free space on ${env:SystemDrive} $(Get-FreeGB) GB"
    Write-Host ''
    Write-Host '  1  Turn updates OFF and free up space'
    Write-Host '  2  Turn updates back ON'
    if ($restartNeeded) { Write-Host '  3  Restart this PC   <-- do this now to finish' -ForegroundColor Cyan }
    else                { Write-Host '  3  Restart this PC   (needed once after 1 or 2)' }
    Write-Host '  4  Exit'
    Write-Host ''
    Write-Host '  Press 1, 2, 3 or 4: ' -NoNewline

    do { $choice = Read-Key } until ($choice -in '1', '2', '3', '4')
    Write-Host $choice
    Write-Host ''

    switch ($choice) {
        '1' { Disable-Updates; $restartNeeded = $true }
        '2' { Enable-Updates;  $restartNeeded = $true }
        '3' { Write-Host '  Restarting...'; shutdown.exe /r /t 0; exit 0 }
        '4' { exit 0 }
    }

    Write-Host ''
    Write-Host '  Press any key to go back to the menu.' -NoNewline
    [void](Read-Key)
}
