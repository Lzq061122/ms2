# Run from a clean checkout with Godot 4.7.2 stable and its Windows export templates.
# Optional: -SourceRevision <commit> writes the source identity into the extracted BUILD.txt.
[CmdletBinding()]
param(
    [string]$OutputPath,
    [ValidatePattern('^([a-fA-F0-9]{7,40})?$')][string]$SourceRevision = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'environment.ps1')

$projectRoot = Split-Path $PSScriptRoot -Parent
$game = Join-Path $projectRoot 'game'
$preset = Get-Content -Raw -LiteralPath (Join-Path $game 'export_presets.cfg')
if ($preset -notmatch 'name="Windows Desktop"' -or $preset -notmatch 'binary_format/embed_pck=true') {
    throw 'Expected the project Windows Desktop preset with an embedded PCK.'
}
$engine = Resolve-RegzTool 'godot.exe' $env:REGZ_V2_GODOT @('E:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe')
$version = (& $engine --version | Out-String).Trim()
if ($version -notmatch '^4\.7\.2\.stable') {
    throw "This player and its bundled Godot notices target 4.7.2 stable. Set REGZ_V2_GODOT to that editor. Found $version"
}
$relativeTemplate = 'export_templates/4.7.2.stable/windows_release_x86_64.exe'
$profiles = @((Join-Path (Split-Path $engine -Parent) 'editor_data'), (Join-Path $env:APPDATA 'Godot'))
$templates = @($profiles | ForEach-Object { Join-Path $_ $relativeTemplate } | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf })
if (-not $templates) { throw "Install Godot 4.7.2 stable export templates. Expected $relativeTemplate in the editor_data folder or the Godot user profile." }

if (-not $OutputPath) { $OutputPath = Join-Path $projectRoot 'deliverables/FT01-Windows-x64.zip' }
$archivePath = [IO.Path]::GetFullPath($OutputPath)
if ([IO.Path]::GetExtension($archivePath) -ne '.zip') { throw 'OutputPath must be a .zip file.' }
$archiveParent = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($archivePath)).FullName
$stageName = 'ft01-build-' + [Guid]::NewGuid().ToString('N')
$staging = [IO.Directory]::CreateDirectory((Join-Path $archiveParent $stageName)).FullName
$player = [IO.Directory]::CreateDirectory((Join-Path $staging 'player')).FullName
$notices = [IO.Directory]::CreateDirectory((Join-Path $player 'licenses')).FullName
$source = Join-Path $projectRoot 'communication docs/DEV-002/licenses'
$completed = $false

function Assert-GodotLog([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Godot did not produce $Path" }
    $errors = @(Select-String -LiteralPath $Path -Pattern 'SCRIPT ERROR|Parse Error|^ERROR:|ERROR:.*[Ee]xport')
    if ($errors.Count) { throw ($errors -join [Environment]::NewLine) }
}

try {
    $importLog = Join-Path $staging 'import.log'
    $exportLog = Join-Path $staging 'export.log'
    $program = Join-Path $player 'Regz-FT01.exe'
    $null = Start-RegzGodot $engine @('--headless','--path',$game,'--import','--log-file',$importLog) -Wait -Hidden
    Assert-GodotLog $importLog
    $null = Start-RegzGodot $engine @('--headless','--path',$game,'--export-release','Windows Desktop',$program,'--log-file',$exportLog) -Wait -Hidden
    Assert-GodotLog $exportLog
    if (-not (Test-Path -LiteralPath $program -PathType Leaf)) { throw 'Godot did not produce the expected player executable.' }

    foreach ($file in 'SOURCES.txt','Godot-LICENSE.txt','Godot-COPYRIGHT.txt','Godot-AUTHORS.md','Godot-LOGO_LICENSE.txt','CC-BY-4.0.txt','CC0-1.0.txt') {
        Copy-Item -LiteralPath (Join-Path $source $file) -Destination $notices
    }
    Copy-Item -LiteralPath (Join-Path $game 'integration/avionics/art/OFL-BarlowCondensed.txt') -Destination $notices
    Copy-Item -LiteralPath (Join-Path $projectRoot 'assets/source/audio/kenney/License.txt') -Destination (Join-Path $notices 'Kenney-Sci-Fi-Sounds.txt')
    Copy-Item -LiteralPath (Join-Path $projectRoot 'communication docs/FLIGHT-001/READ-ME-ZH.txt') -Destination $player
    $stamp = @("Engine: $version", 'Platform: Windows x86-64', 'Preset: Windows Desktop')
    if ($SourceRevision) { $stamp += "Source revision: $SourceRevision" }
    [IO.File]::WriteAllLines((Join-Path $player 'BUILD.txt'), [string[]]$stamp)

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $candidate = Join-Path $staging 'FT01-Windows-x64.zip'
    [IO.Compression.ZipFile]::CreateFromDirectory($player, $candidate, [IO.Compression.CompressionLevel]::Optimal, $false)
    if ((Get-Item -LiteralPath $candidate).Length -ge 100000000) {
        throw 'The ZIP is at or above the repository delivery limit of 100 MB.'
    }
    $extracted = Join-Path $staging 'extracted'
    [IO.Compression.ZipFile]::ExtractToDirectory($candidate, $extracted)
    $binary = Join-Path $extracted 'Regz-FT01.exe'
    $smoke = Join-Path $staging 'smoke'
    $smokeLog = Join-Path $staging 'player.log'
    $proofArg = '--proof=' + $smoke.Replace('\','/')
    Push-Location -LiteralPath $extracted
    try {
        $null = Start-RegzGodot $binary @('--headless','--quit-after','100','--log-file',$smokeLog,'--',$proofArg) -Wait -Hidden
    } finally {
        Pop-Location
    }
    Assert-GodotLog $smokeLog
    $samples = @(Get-Content -LiteralPath (Join-Path $smoke 'states.jsonl'))
    $last = $samples[-1] | ConvertFrom-Json
    if ($null -eq $last.cabin -or $null -eq $last.avionics -or $last.contacts.Count -ne 2 -or $last.sim_time -le 0) {
        throw 'The extracted player did not produce cockpit, avionics and two range contacts from the normal scene.'
    }

    if ([IO.File]::Exists($archivePath)) {
        [IO.File]::Replace($candidate, $archivePath, (Join-Path $staging 'previous.zip'))
    } else {
        [IO.File]::Move($candidate, $archivePath)
    }
    $completed = $true
    [PSCustomObject]@{
        Package = $archivePath
        Bytes = (Get-Item -LiteralPath $archivePath).Length
        SHA256 = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash
        Engine = $version
        Template = $templates[0]
        SmokeContacts = $last.contacts.Count
        SmokeSimSeconds = $last.sim_time
    }
} finally {
    if ($completed) {
        $actual = (Resolve-Path -LiteralPath $staging).Path
        if ([IO.Path]::GetDirectoryName($actual) -eq $archiveParent -and [IO.Path]::GetFileName($actual) -eq $stageName) {
            Remove-Item -LiteralPath $actual -Recurse -Force
        }
    } else {
        Write-Warning "Incomplete build; logs retained in $staging"
    }
}
