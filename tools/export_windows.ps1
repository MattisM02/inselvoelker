<#
.SYNOPSIS
  Baut Inselvölker für Windows: builds/windows/Inselvoelker.exe (eine Datei, Daten eingebettet).

.DESCRIPTION
  Nach jedem Merge im Repo-Hauptordner ausführen:
    powershell -ExecutionPolicy Bypass -File tools\export_windows.ps1
  Fehlen die Godot-Exportvorlagen, lädt -InstallTemplates sie vom offiziellen GitHub-Release
  (godotengine/godot), prüft die SHA-512-Prüfsumme und installiert nur die Windows-Vorlagen.
  Vor dem Export laufen die Logiktests (run_tests.gd); -SkipTests überspringt sie.

.PARAMETER Godot
  Pfad zur Godot-Konsolen-Exe (Standard: C:\Users\<du>\Godot\Godot_v4.8-stable_win64_console.exe).
#>
param(
    [string]$Godot = "$env:USERPROFILE\Godot\Godot_v4.8-stable_win64_console.exe",
    [switch]$InstallTemplates,
    [switch]$SkipTests
)

$ErrorActionPreference = "Stop"
$Version = "4.8-stable"           # GitHub-Release-Tag
$TemplateDirName = "4.8.stable"   # Ordnername, den Godot erwartet
$Repo = Split-Path -Parent $PSScriptRoot
$Out = Join-Path $Repo "builds\windows\Inselvoelker.exe"
$TemplateDir = Join-Path $env:APPDATA "Godot\export_templates\$TemplateDirName"
$Needed = @("windows_release_x86_64.exe", "windows_debug_x86_64.exe")

if (-not (Test-Path $Godot)) { throw "Godot nicht gefunden: $Godot (mit -Godot <Pfad> angeben)" }

function Install-Templates {
    $base = "https://github.com/godotengine/godot/releases/download/$Version"
    $file = "Godot_v$Version" + "_export_templates.tpz"
    $tmp = Join-Path $env:TEMP "godot_templates_$Version"
    New-Item -ItemType Directory -Force $tmp | Out-Null
    $tpz = Join-Path $tmp $file
    $sums = Join-Path $tmp "SHA512-SUMS.txt"
    Write-Host "Lade Prüfsummen und Vorlagen ($Version, ca. 1,3 GB) ..."
    Invoke-WebRequest "$base/SHA512-SUMS.txt" -OutFile $sums -UseBasicParsing
    if (-not (Test-Path $tpz)) { Invoke-WebRequest "$base/$file" -OutFile $tpz -UseBasicParsing }
    $line = Select-String -Path $sums -Pattern ([regex]::Escape($file) + '$') | Select-Object -First 1
    if ($null -eq $line) { throw "Keine Prüfsumme für $file in SHA512-SUMS.txt" }
    $want = ($line.Line -split '\s+')[0].ToLower()
    $have = (Get-FileHash $tpz -Algorithm SHA512).Hash.ToLower()
    if ($want -ne $have) {
        Remove-Item $tpz -Force
        throw "Prüfsumme falsch – Download gelöscht. Erwartet $want, erhalten $have"
    }
    Write-Host "Prüfsumme ok. Installiere Windows-Vorlagen nach $TemplateDir"
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    New-Item -ItemType Directory -Force $TemplateDir | Out-Null
    $zip = [System.IO.Compression.ZipFile]::OpenRead($tpz)
    try {
        foreach ($name in $Needed + @("version.txt")) {
            $entry = $zip.Entries | Where-Object { $_.FullName -eq "templates/$name" } | Select-Object -First 1
            if ($null -eq $entry) { throw "templates/$name fehlt im Archiv" }
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $TemplateDir $name), $true)
        }
    } finally { $zip.Dispose() }
    Remove-Item $tmp -Recurse -Force
}

$missing = $Needed | Where-Object { -not (Test-Path (Join-Path $TemplateDir $_)) }
if ($missing) {
    if ($InstallTemplates) { Install-Templates }
    else { throw "Exportvorlagen fehlen in $TemplateDir ($($missing -join ', ')). Mit -InstallTemplates erneut starten." }
}

# Godot schreibt Warnungen (z. B. Lecks beim Beenden) nach stderr. Unter $ErrorActionPreference = "Stop"
# würde PowerShell das als Fehler werten und abbrechen. Maßgeblich ist nur der Exit-Code: Godot daher mit
# "Continue" starten, stderr als Text mitnehmen und danach $LASTEXITCODE prüfen.
function Invoke-Godot {
    param([string[]]$GodotArgs)
    $old = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $lines = & $Godot @GodotArgs 2>&1 | ForEach-Object { "$_" }
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $old }
    return [pscustomobject]@{ Code = $code; Lines = @($lines) }
}

Push-Location $Repo
try {
    # Importieren (legt .godot/ an, falls neu ausgecheckt).
    $r = Invoke-Godot @("--headless", "--path", ".", "--import")
    if ($r.Code -ne 0) { Write-Warning "Import endete mit Exit-Code $($r.Code) – Export wird trotzdem versucht." }
    if (-not $SkipTests) {
        Write-Host "Logiktests ..."
        $r = Invoke-Godot @("--headless", "--path", ".", "--script", "res://tests/run_tests.gd")
        $r.Lines | Where-Object { $_ -match "Ergebnis|FAIL|^  - " } | ForEach-Object { Write-Host $_ }
        if ($r.Code -ne 0) { throw "run_tests.gd fehlgeschlagen (Exit-Code $($r.Code)) – kein Export." }
    }
    New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
    if (Test-Path $Out) { Remove-Item $Out -Force }
    Write-Host "Exportiere nach $Out ..."
    # Nicht headless: Nur mit Grafikgerät übersetzt der Shader Baker (export_presets.cfg) die Shader vorab, das spart
    # beim allerersten Start ~0,6 s. Das Editorfenster geht dafür kurz auf dem Zweitbildschirm auf (--screen 1).
    $r = Invoke-Godot @("--path", ".", "--screen", "1", "--audio-driver", "Dummy", "--export-release", "Windows Desktop", $Out)
    if ($r.Code -ne 0 -or -not (Test-Path $Out)) {
        $r.Lines | Select-Object -Last 20 | ForEach-Object { Write-Host $_ }
        throw "Export fehlgeschlagen (Exit-Code $($r.Code))."
    }
    $mb = [math]::Round((Get-Item $Out).Length / 1MB, 1)
    Write-Host "Fertig: $Out ($mb MB)"
} finally { Pop-Location }
