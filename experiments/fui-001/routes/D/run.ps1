param([switch]$Export,[switch]$Bench,[switch]$Verify,[switch]$Stress,[string]$Destination,[string]$Engine,[string]$Movie)
$ErrorActionPreference='Stop'
$source=(Resolve-Path "$PSScriptRoot/../..").Path
if(-not $Engine){$Engine=$env:REGZ_V2_GODOT}
if(-not $Engine){$Engine=(Get-Command godot -ErrorAction SilentlyContinue).Source}
if(-not $Engine){$Engine="E:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"}
if(-not(Test-Path -LiteralPath $Engine)){throw 'Provide a Godot 4.7 executable using -Engine.'}
if(-not $Destination){$Destination=Join-Path $env:LOCALAPPDATA 'Regz-FUI-001/Native'}
[IO.Directory]::CreateDirectory($Destination) | Out-Null
# Isolate the Godot resource scan from external-route projects, captures and source models.
$stage=Join-Path $Destination "project"
foreach($dir in @('routes/D','shared/art','shared/fonts')){
    [IO.Directory]::CreateDirectory((Join-Path $stage $dir)) | Out-Null
}
Copy-Item "$source/project.godot","$source/export_presets.cfg" $stage
if($Movie){
    # Godot's movie writer reads the project window override before --resolution.
    $config=Join-Path $stage 'project.godot'
    $current=[IO.File]::ReadAllText($config)
    $current=$current.Replace('window_width_override=960','window_width_override=1280').Replace('window_height_override=768','window_height_override=1024')
    [IO.File]::WriteAllText($config,$current)
}
Get-ChildItem "$PSScriptRoot/*" -Include '*.gd','*.gdshader','*.tscn' | Copy-Item -Destination "$stage/routes/D"
Copy-Item "$source/shared/fixture.json" "$stage/shared"
Get-ChildItem "$source/shared/art/*" -Include '*.png','regions.json' | Copy-Item -Destination "$stage/shared/art"
Get-ChildItem "$source/shared/fonts/*" -Include '*.ttf' | Copy-Item -Destination "$stage/shared/fonts"
function Invoke-Engine([string]$EnginePath,[string[]]$ArgsList){
    $quoted=($ArgsList | ForEach-Object {'"'+$_+'"'}) -join ' '
    $p=Start-Process -FilePath $EnginePath -ArgumentList $quoted -PassThru -Wait -WindowStyle Hidden
    if($p.ExitCode -ne 0){throw "Godot exited $($p.ExitCode). Check the run log in $Destination."}
}
$common=@('--path',$stage)
Invoke-Engine $Engine ($common+@('--headless','--editor','--import','--log-file',(Join-Path $Destination 'import.log')))
if($Export){
    $app=Join-Path $Destination 'FlightTest01.exe'
    Invoke-Engine $Engine ($common+@('--headless','--export-release','Windows Desktop',$app,'--log-file',(Join-Path $Destination 'export.log')))
    $notice=Join-Path $Destination 'licenses'
    [IO.Directory]::CreateDirectory($notice) | Out-Null
    Copy-Item "$source/shared/fonts/OFL*.txt" $notice
    $engineDir=Split-Path -Parent $Engine
    foreach($name in @('LICENSE.txt','COPYRIGHT.txt')){
        $file=Join-Path $engineDir $name
        if(Test-Path -LiteralPath $file){Copy-Item -LiteralPath $file -Destination (Join-Path $notice ("Godot-"+$name))}
    }
    $Engine=$app
    $common=@()
}
$user=@()
if($Bench){$user+='--bench'}
if($Stress){$user+='--stress'}
if($Verify){
    $out=Join-Path $Destination 'observations'
    $user+="--observe=$out"
    $common+=@('--resolution','1280x1024','--log-file',(Join-Path $Destination 'verification.log'))
    if($Movie){$common+=@('--write-movie',$Movie,'--fixed-fps','30')}
    Invoke-Engine $Engine ($common+@('--')+$user)
}else{
    if($user){$common+=@('--')+$user}
    $argsLine=($common | ForEach-Object {'"'+$_+'"'}) -join ' '
    if($argsLine){Start-Process -FilePath $Engine -ArgumentList $argsLine}
    else{Start-Process -FilePath $Engine}
}
