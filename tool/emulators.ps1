$ErrorActionPreference = "Stop"
Set-Location "$PSScriptRoot\.."
if (-not (Get-Command java -ErrorAction SilentlyContinue)) {
    $java = Get-ChildItem "$env:TEMP\opencode\koskita-jre" -Filter java.exe -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $java) { throw "Jalankan dengan Java 21 atau lebih baru di PATH." }
    $env:PATH = "$($java.DirectoryName);$env:PATH"
}
$options = @("--project", "demo-koskita", "--only", "auth,firestore", "--export-on-exit=.emulator-data")
if (Test-Path ".emulator-data/firebase-export-metadata.json") { $options += "--import=.emulator-data" }
npx.cmd --yes firebase-tools@15.40.0 emulators:start @options
exit $LASTEXITCODE
