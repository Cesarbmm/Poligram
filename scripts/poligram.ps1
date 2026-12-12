$ErrorActionPreference = 'Stop'
& node (Join-Path $PSScriptRoot 'poligram.mjs') @args
exit $LASTEXITCODE
