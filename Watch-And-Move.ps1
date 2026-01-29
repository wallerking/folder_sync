# Watch-And-Move.ps1
# Ueberwacht C:\Scan und verschiebt neue Dateien nach Google Drive

$sourcePath = "C:\Scan"
$destinationPath = "G:\Geteilte Ablagen\ScanOCR"
$logFile = Join-Path $PSScriptRoot "sync.log"

function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $entry = "[$timestamp] $Message"
    Write-Host $entry
    Add-Content -Path $logFile -Value $entry
}

# Ordner erstellen falls nicht vorhanden
if (-not (Test-Path $sourcePath)) {
    New-Item -ItemType Directory -Path $sourcePath -Force | Out-Null
    Write-Log "Quellordner erstellt: $sourcePath"
}

if (-not (Test-Path $destinationPath)) {
    Write-Log "WARNUNG: Zielordner nicht erreichbar: $destinationPath"
    Write-Log "Stelle sicher, dass Google Drive verbunden ist."
}

# Funktion: Warten bis Datei nicht mehr gesperrt ist (z.B. Scan-Vorgang laeuft noch)
function Wait-FileReady {
    param([string]$FilePath, [int]$MaxWaitSeconds = 30)
    $waited = 0
    while ($waited -lt $MaxWaitSeconds) {
        try {
            $stream = [System.IO.File]::Open($FilePath, 'Open', 'Read', 'None')
            $stream.Close()
            return $true
        }
        catch {
            Start-Sleep -Seconds 1
            $waited++
        }
    }
    return $false
}

# Funktion: Datei verschieben
function Move-ScannedFile {
    param([string]$FilePath)

    if (-not (Test-Path $FilePath)) { return }

    $fileName = [System.IO.Path]::GetFileName($FilePath)

    # Zieldatei-Pfad
    $destFile = Join-Path $destinationPath $fileName

    # Bei Namenskollision: Dateiname mit Zeitstempel ergaenzen
    if (Test-Path $destFile) {
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($fileName)
        $ext = [System.IO.Path]::GetExtension($fileName)
        $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
        $destFile = Join-Path $destinationPath "${baseName}_${timestamp}${ext}"
    }

    # Warten bis Datei fertig geschrieben ist
    if (-not (Wait-FileReady -FilePath $FilePath)) {
        Write-Log "FEHLER: Datei noch gesperrt nach Timeout: $fileName"
        return
    }

    try {
        Move-Item -Path $FilePath -Destination $destFile -Force
        Write-Log "Verschoben: $fileName -> $destFile"
    }
    catch {
        Write-Log "FEHLER beim Verschieben von ${fileName}: $_"
    }
}

# Bereits vorhandene Dateien im Quellordner verarbeiten
$existingFiles = Get-ChildItem -Path $sourcePath -File -ErrorAction SilentlyContinue
if ($existingFiles) {
    Write-Log "Verarbeite $($existingFiles.Count) vorhandene Datei(en)..."
    foreach ($file in $existingFiles) {
        Move-ScannedFile -FilePath $file.FullName
    }
}

# FileSystemWatcher einrichten
$watcher = New-Object System.IO.FileSystemWatcher
$watcher.Path = $sourcePath
$watcher.Filter = "*.*"
$watcher.IncludeSubdirectories = $false
$watcher.EnableRaisingEvents = $true

# Event-Handler fuer neue und umbenannte Dateien
$action = {
    $filePath = $Event.SourceEventArgs.FullPath
    $changeType = $Event.SourceEventArgs.ChangeType

    # Kurz warten damit die Datei vollstaendig geschrieben wird
    Start-Sleep -Seconds 2

    Move-ScannedFile -FilePath $filePath
}

$created = Register-ObjectEvent $watcher "Created" -Action $action
$renamed = Register-ObjectEvent $watcher "Renamed" -Action $action

Write-Log "=== Ueberwachung gestartet ==="
Write-Log "Quelle:  $sourcePath"
Write-Log "Ziel:    $destinationPath"
Write-Log "Druecke Ctrl+C zum Beenden."
Write-Log ""

# Endlosschleife - haelt das Script am Laufen
try {
    while ($true) {
        Start-Sleep -Seconds 1
    }
}
finally {
    # Aufraeumen bei Beendigung
    Unregister-Event -SourceIdentifier $created.Name
    Unregister-Event -SourceIdentifier $renamed.Name
    $watcher.EnableRaisingEvents = $false
    $watcher.Dispose()
    Write-Log "=== Ueberwachung beendet ==="
}
