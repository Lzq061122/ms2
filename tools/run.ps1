param(
    [ValidateSet('A', 'B', 'C', 'All')][string]$Prototype = 'A',
    [ValidateSet('Play', 'Replay', 'Record', 'RealTime', 'Import')][string]$Mode = 'Play',
    [ValidateSet('mobile', 'gl_compatibility')][string]$Renderer = 'mobile',
    [ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Take = 'final'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'environment.ps1')
$project = Join-Path $PSScriptRoot '..\game' | Resolve-Path
$root = Join-Path $PSScriptRoot '..' | Resolve-Path
$native = Get-RegzTools
$result = Join-Path $root "evidence\$Take"
New-Item -ItemType Directory -Force -Path $result | Out-Null
$base = @('--path', $project.Path, '--rendering-method', $Renderer)

if ($Mode -eq 'Import' -or -not (Test-Path -LiteralPath (Join-Path $project.Path '.godot\imported'))) {
    $null = Start-RegzGodot $native.Godot ($base + @('--headless','--editor','--import','--log-file',(Join-Path $result 'import.log'))) -Wait -Hidden
    if (Select-String -Quiet -Pattern 'Parse Error|SCRIPT ERROR|^ERROR:' -Path (Join-Path $result 'import.log')) {
        throw "Import produced errors. See $result\import.log"
    }
    if ($Mode -eq 'Import') { exit 0 }
}

$views = if ($Prototype -eq 'All') { @('A','B','C') } else { @($Prototype) }
if ($Mode -eq 'Play' -and $Prototype -eq 'All') { throw 'Select one initial bench for interactive play.' }
foreach ($view in $views) {
    $tag = "$view-$($Mode.ToLowerInvariant())"
    $runtime = Join-Path $result "$tag.log"
    $data = Join-Path $result "$tag.json"
    $capture = Join-Path $result "$tag-frames"
    $scriptArgs = @("--prototype=$view")
    $gameArgs = @('--log-file', $runtime, '--resolution', '1280x720', '--max-fps', '120')
    if ($Mode -ne 'Play') {
        $scriptArgs += @('--replay', "--telemetry=$data")
    }
    if ($Mode -eq 'Replay') { $gameArgs += @('--headless', '--fixed-fps', '60') }
    if ($Mode -eq 'Record') {
        $avi = Join-Path $result "$view.avi"
        $mp4 = Join-Path $result "$view.mp4"
        New-Item -ItemType Directory -Force -Path $capture | Out-Null
        $scriptArgs += @("--capture-dir=$capture", '--fixed-capture')
        $gameArgs += @('--write-movie', $avi, '--fixed-fps', '60')
    }
    if ($Mode -eq 'RealTime') {
        $wav = (Join-Path $result "$view-live.wav").Replace('\','/')
        $scriptArgs += "--wav=$wav"
    }
    $nativeArgs = $base + $gameArgs + @('--') + $scriptArgs
    if ($Mode -eq 'Play') {
        $null = Start-RegzGodot $native.Godot $nativeArgs
        Write-Output "Interactive bench $view started. Log $runtime"
        continue
    }
    $null = Start-RegzGodot $native.Godot $nativeArgs -Wait -Hidden:($Mode -eq 'Replay')
    if (-not (Test-Path -LiteralPath $data) -or (Select-String -Quiet -Pattern 'Parse Error|SCRIPT ERROR|^ERROR:' -Path $runtime)) {
        throw "Runtime failed or telemetry missing. See $runtime"
    }
    if ($Mode -eq 'Record') {
        Invoke-RegzNative $native.FFmpeg @('-hide_banner', '-loglevel', 'error', '-y', '-i', $avi, '-c:v', 'libx264', '-preset', 'fast', '-crf', '17', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', $mp4)
        Invoke-RegzNative $native.FFprobe @('-v','error','-show_streams','-show_format','-of','json',$mp4) | Set-Content -Encoding utf8 (Join-Path $result "$view-media.json")
        Write-Output $mp4
    }
    Write-Output $data
}
