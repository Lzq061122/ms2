[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$Godot,
    [Parameter(Mandatory)] [string]$Ffmpeg,
    [string]$Python = 'python'
)

$ErrorActionPreference = 'Stop'
$repository = Split-Path -Parent $PSScriptRoot
$project = Join-Path $repository '.local/audio-check'
$evidence = Join-Path $repository 'evidence/audio/check'

New-Item -ItemType Directory -Force -Path "$project/content/audio", $evidence | Out-Null
Copy-Item -LiteralPath "$repository/game/sound.gd", "$repository/tests/audio_smoke.gd" -Destination $project -Force
Copy-Item -Path "$repository/game/content/audio/*.wav" -Destination "$project/content/audio" -Force
@'
config_version=5
[application]
config/name="Regz V2 Audio path tests"
[display]
window/size/viewport_width=640
window/size/viewport_height=360
[audio]
driver/mix_rate=48000
[rendering]
renderer/rendering_method="gl_compatibility"
[editor]
movie_writer/mix_rate=48000
'@ | Set-Content -LiteralPath "$project/project.godot" -Encoding utf8

& $Godot --headless --editor --path $project --import *>&1 | Set-Content -LiteralPath "$evidence/import.log"
if ($LASTEXITCODE) { throw 'Godot audio import failed. See import.log.' }

$clip = Join-Path $project 'capture.avi'
$runtimeLog = Join-Path $evidence 'runtime.log'
& $Godot --path $project --script audio_smoke.gd --write-movie $clip --fixed-fps 60 --position 40,40 --resolution 640x360 --log-file $runtimeLog *>&1 | Set-Content -LiteralPath "$evidence/console.log"
if ($LASTEXITCODE) { throw 'Godot audio replay failed. See runtime.log and console.log.' }
if (-not (Select-String -LiteralPath $runtimeLog -SimpleMatch 'AUDIO_SMOKE_RESULT')) {
    throw 'Godot audio replay produced no assertion result.'
}

$waveform = Join-Path $project 'capture.wav'
& $Ffmpeg -nostdin -y -v error -i $clip -vn -c:a pcm_s16le $waveform
if ($LASTEXITCODE) { throw 'FFmpeg could not extract the runtime PCM audio.' }
& $Ffmpeg -nostdin -y -v error -i $clip -c:v libx264 -preset fast -crf 21 -pix_fmt yuv420p -c:a aac -b:a 160k -movflags '+faststart' "$evidence/capture.mp4"
if ($LASTEXITCODE) { throw 'FFmpeg could not encode the preview video.' }
& $Python "$repository/tests/verify_audio.py" $waveform | Tee-Object -FilePath "$evidence/metrics.json"
if ($LASTEXITCODE) { throw 'The captured runtime waveform failed verification.' }
