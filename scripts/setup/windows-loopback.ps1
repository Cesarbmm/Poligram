$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'DockerLoopback.cs'
$folder = Join-Path $PSScriptRoot '../../.local/docker-loopback'
New-Item -ItemType Directory -Force -Path $folder | Out-Null
$hash = (Get-FileHash -LiteralPath $source).Hash.Substring(0, 12)
$target = Join-Path $folder $hash
New-Item -ItemType Directory -Force -Path $target | Out-Null
$exe = Join-Path $target 'docker.exe'
if (!(Test-Path -LiteralPath $exe)) {
    Add-Type -Path $source -OutputAssembly $exe -OutputType ConsoleApplication
}
(Resolve-Path -LiteralPath $target).Path
