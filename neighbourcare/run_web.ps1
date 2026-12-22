$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $scriptDir

$argsList = @('run', '-d', 'web-server', '--web-port', '8080')
if (Test-Path (Join-Path $scriptDir 'env.json')) {
  $argsList += '--dart-define-from-file=env.json'
}

flutter @argsList
