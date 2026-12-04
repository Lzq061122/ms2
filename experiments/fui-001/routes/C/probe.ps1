param([Parameter(Mandatory=$true)][string]$Cavalry)
$ErrorActionPreference = 'Stop'
$app = Get-Item -LiteralPath $Cavalry
if ($app.Name -ne 'Cavalry.exe') { throw 'Pass the installed Cavalry.exe.' }
$cli = Join-Path $app.DirectoryName 'cavalry-cli.exe'
Write-Output ("Standalone authoring CLI present: " + (Test-Path -LiteralPath $cli))
if (Test-Path -LiteralPath $cli) { & $cli --help }
Start-Process -FilePath $app.FullName -WorkingDirectory $app.DirectoryName

