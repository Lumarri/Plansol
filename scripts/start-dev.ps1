param(
    [string]$Python = 'python',
    [string]$Adb = 'adb',
    [string]$Device = ''
)
$ErrorActionPreference = 'Stop'
$workspace = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$serverScript = Join-Path $workspace 'server\app.py'
$dataDirectory = Join-Path $workspace 'server\data'
New-Item -ItemType Directory -Force -Path $dataDirectory | Out-Null
$alreadyRunning = $false
try {
    $health = Invoke-RestMethod 'http://127.0.0.1:8765/api/health' -TimeoutSec 2
    $alreadyRunning = $health.ok -and $health.market -eq 'Lima'
} catch { }
if (-not $alreadyRunning) {
    $pythonCommand = (Get-Command $Python -ErrorAction Stop).Source
    $process = Start-Process -FilePath $pythonCommand -ArgumentList @('-X', 'utf8', ('"' + $serverScript + '"'), '--seed') -WorkingDirectory $workspace -WindowStyle Hidden -RedirectStandardOutput (Join-Path $dataDirectory 'server.log') -RedirectStandardError (Join-Path $dataDirectory 'server-error.log') -PassThru
    $process.Id | Set-Content (Join-Path $dataDirectory 'server.pid')
    Write-Output "Servidor iniciado: PID $($process.Id). Datos en $dataDirectory"
} else {
    Write-Output 'El servidor local de Plansol ya está disponible.'
}
if ($Device) {
    & $Adb -s $Device reverse tcp:8765 tcp:8765
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo conectar el Android al servidor local.' }
}
Write-Output 'API: http://127.0.0.1:8765/api/health'
