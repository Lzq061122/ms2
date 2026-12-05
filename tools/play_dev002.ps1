param([switch]$FromSource)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$zip = Join-Path $root 'deliverables/FT01-Windows-x64.zip'
if ((Test-Path -LiteralPath $zip) -and -not $FromSource) {
    $id = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.Substring(0,16)
    $parent = Join-Path $root '.local/players'
    $directory = Join-Path $parent $id
    $program = Join-Path $directory 'Regz-FT01.exe'
    if (-not (Test-Path -LiteralPath $program)) {
        New-Item -ItemType Directory -Force $parent | Out-Null
        $staging = Join-Path $parent ([guid]::NewGuid().ToString('N'))
        Expand-Archive -LiteralPath $zip -DestinationPath $staging
        if (-not (Test-Path -LiteralPath (Join-Path $staging 'Regz-FT01.exe'))) { throw 'Incomplete training package' }
        if (-not (Test-Path -LiteralPath $directory)) { Rename-Item -LiteralPath $staging -NewName $id }
    }
    Start-Process -FilePath $program -WorkingDirectory $directory
    return
}
. (Join-Path $PSScriptRoot 'environment.ps1')
$engine = Resolve-RegzTool 'godot.exe' $env:REGZ_V2_GODOT @('E:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe')
$project = Join-Path $root 'game'
$null = Start-RegzGodot $engine @('--headless','--path',$project,'--import') -Wait -Hidden
$null = Start-RegzGodot $engine @('--path',$project)
