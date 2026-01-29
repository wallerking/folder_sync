# Install-Autostart.ps1
# Erstellt eine Aufgabe in der Windows-Aufgabenplanung,
# damit die Ueberwachung bei Anmeldung automatisch startet.

$taskName = "ScanOrdner-Sync"
$scriptPath = Join-Path $PSScriptRoot "Watch-And-Move.ps1"

$action = New-ScheduledTaskAction `
    -Execute "powershell.exe" `
    -Argument "-ExecutionPolicy Bypass -WindowStyle Hidden -File `"$scriptPath`""

$trigger = New-ScheduledTaskTrigger -AtLogon

$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1)

Register-ScheduledTask `
    -TaskName $taskName `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Description "Verschiebt Dateien aus C:\Scan nach Google Drive ScanOCR" `
    -RunLevel Highest `
    -Force

Write-Host ""
Write-Host "Aufgabe '$taskName' wurde erstellt."
Write-Host "Die Ueberwachung startet automatisch bei der naechsten Anmeldung."
Write-Host ""
Write-Host "Zum Entfernen: Unregister-ScheduledTask -TaskName '$taskName'"
