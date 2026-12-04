param([ValidateSet('All','Cockpit','Mech','Audio')][string]$Only = 'All')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'environment.ps1')
$native = Get-RegzTools
Push-Location (Join-Path $PSScriptRoot '..')
try {
    if ($Only -in @('All','Cockpit')) {
        Invoke-RegzNative $native.Blender @('--background','--factory-startup','--python-exit-code','1','--python','tools/build_cockpit.py')
    }
    if ($Only -in @('All','Mech')) {
        Invoke-RegzNative $native.Blender @('--background','--factory-startup','--python-exit-code','1','--python','tools/build_mech.py')
    }
    if ($Only -in @('All','Audio')) {
        Invoke-RegzNative $native.Python @('tools/build_audio.py','--ffmpeg',$native.FFmpeg)
    }
} finally {
    Pop-Location
}
