param([switch]$NoBrowser)
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot\.."

function Listening([int]$Port) {
    return [bool](Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)
}

if (-not (Test-Path 'build\web\main.dart.js')) {
    dart pub get
    if ($LASTEXITCODE) { throw 'Gagal mengunduh dependensi.' }
    flutter build web --no-pub --no-web-resources-cdn
    if ($LASTEXITCODE) { throw 'Build web gagal.' }
}

if (-not (Listening 9099) -and -not (Listening 8080)) {
    Start-Process powershell.exe -WorkingDirectory $PWD.Path -ArgumentList @(
        '-NoProfile', '-NoExit', '-ExecutionPolicy', 'Bypass', '-Command',
        '$Host.UI.RawUI.WindowTitle = ''KostKita - Firebase''; & .\tool\emulators.ps1'
    )
}
if (-not (Listening 5190)) {
    Start-Process python.exe -WorkingDirectory $PWD.Path -ArgumentList @(
        '-m','http.server','5190','--bind','127.0.0.1','--directory','build/web'
    )
}

Write-Host 'Menyiapkan KostKita. Biarkan jendela Firebase dan server web terbuka.'
$deadline = (Get-Date).AddMinutes(3)
do {
    if ((Get-Date) -gt $deadline) { throw 'Layanan lokal belum siap. Periksa jendela Firebase dan server web.' }
    Start-Sleep -Milliseconds 500
} until ((Listening 9099) -and (Listening 8080) -and (Listening 5190))

$hub = Invoke-RestMethod 'http://127.0.0.1:4400/emulators'
if ($hub.auth.port -ne 9099 -or $hub.firestore.port -ne 8080) { throw 'Port Firebase sedang digunakan layanan lain.' }
node tool/seed.mjs
if ($LASTEXITCODE) { throw 'Profil uji gagal dimuat.' }
$url = 'http://127.0.0.1:5190/'
if ((Invoke-WebRequest -UseBasicParsing $url).Content -notmatch '<title>KostKita</title>') {
    throw 'Port 5190 digunakan aplikasi lain.'
}
Write-Host "KostKita siap: $url"
if (-not $NoBrowser) { Start-Process $url }
