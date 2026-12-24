# Alle Testreihen (Details: tools/alle_tests.py, docs/tests.md). Beispiele:
#   powershell -File tools/alle_tests.ps1               alle Reihen, 3 zugleich
#   powershell -File tools/alle_tests.ps1 --schnell     rasche Reihen für jeden PR
#   powershell -File tools/alle_tests.ps1 -j 6 --nur=logik,save
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
foreach ($py in @("python", "py", "python3")) {
    if (Get-Command $py -ErrorAction SilentlyContinue) {
        & $py tools/alle_tests.py @args
        exit $LASTEXITCODE
    }
}
Write-Error "Python 3.8 oder neuer fehlt."
exit 2
