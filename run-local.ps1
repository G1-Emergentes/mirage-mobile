param([string]$Device = 'windows', [string]$ApiBaseUrl = '', [switch]$UseGateway)
$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    if ($UseGateway) {
        if (-not $ApiBaseUrl) {
            $gatewayHost = if ($Device -match '^emulator-') { '10.0.2.2' } else { '127.0.0.1' }
            $ApiBaseUrl = "http://${gatewayHost}:8088"
        }
        $defines = @()
        if ($Device -eq 'windows' -and (Test-Path -LiteralPath 'config/local.json')) {
            $defines += '--dart-define-from-file=config/local.json'
        }
        flutter run -d $Device @defines "--dart-define=API_BASE_URL=$ApiBaseUrl" '--dart-define=USE_API_GATEWAY=true'
    } elseif ($ApiBaseUrl) {
        flutter run -d $Device "--dart-define=API_BASE_URL=$ApiBaseUrl"
    } elseif ($Device -eq 'windows') {
        flutter run -d $Device --dart-define-from-file=config/local.json
    } else {
        flutter run -d $Device
    }
    if ($LASTEXITCODE -ne 0) { throw 'Flutter exited with an error.' }
} finally { Pop-Location }
