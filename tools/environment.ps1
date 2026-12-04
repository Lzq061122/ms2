param([switch]$Print)
$ErrorActionPreference = 'Stop'

function Resolve-RegzTool([string]$Name, [string]$Override, [string[]]$LocalPaths) {
    if ($Override) {
        return (Get-Item -LiteralPath $Override -ErrorAction Stop).FullName
    }
    $command = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Source }
    foreach ($candidate in $LocalPaths) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    throw "Missing tool $Name. Set REGZ_V2_$($Name.ToUpperInvariant().Split('.')[0]) to its executable."
}

function Get-RegzTools {
    $steam = 'E:\SteamLibrary\steamapps\common'
    $ffmpegDir = 'E:\Agent\dify\resource video\Video data analysis\tools\ffmpeg\bin'
    return @{
        Godot = Resolve-RegzTool 'godot.exe' $env:REGZ_V2_GODOT @("$steam\Godot Engine\godot.windows.opt.tools.64.exe")
        Blender = Resolve-RegzTool 'blender.exe' $env:REGZ_V2_BLENDER @("$steam\Blender\blender.exe")
        Python = Resolve-RegzTool 'python.exe' $env:REGZ_V2_PYTHON @()
        FFmpeg = Resolve-RegzTool 'ffmpeg.exe' $env:REGZ_V2_FFMPEG @("$ffmpegDir\ffmpeg.exe")
        FFprobe = Resolve-RegzTool 'ffprobe.exe' $env:REGZ_V2_FFPROBE @("$ffmpegDir\ffprobe.exe")
        Git = Resolve-RegzTool 'git.exe' $env:REGZ_V2_GIT @()
    }
}

function Invoke-RegzNative([string]$File, [string[]]$Arguments) {
    & $File @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Exit $LASTEXITCODE from $File" }
}

function Start-RegzGodot([string]$File, [string[]]$Arguments, [switch]$Wait, [switch]$Hidden) {
    $commandLine = ($Arguments | ForEach-Object {
        if ($_ -match '"') { throw 'A Godot argument contains a quote.' }
        if ($_ -match '\s') { '"{0}"' -f $_ } else { $_ }
    }) -join ' '
    $options = @{FilePath=$File; ArgumentList=$commandLine; PassThru=$true}
    if ($Wait) { $options.Wait = $true }
    if ($Hidden) { $options.WindowStyle = 'Hidden' }
    $process = Start-Process @options
    if ($Wait -and $process.ExitCode -ne 0) { throw "Godot exited $($process.ExitCode)" }
    return $process
}

if ($Print) {
    $versions = Get-RegzTools
    [ordered]@{
        paths = $versions
        godot = (& $versions.Godot --version | Select-Object -First 1)
        blender = (& $versions.Blender --version | Select-Object -First 1)
        python = (& $versions.Python --version)
        python_audio = (& $versions.Python -c 'import numpy, scipy; print(numpy.__version__, scipy.__version__)')
        ffmpeg = (& $versions.FFmpeg -version | Select-Object -First 1)
        ffprobe = (& $versions.FFprobe -version | Select-Object -First 1)
        git = (& $versions.Git --version)
        lfs = (& $versions.Git lfs version)
        os = (Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version)
        gpu = @(Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name)
        writable = (Test-Path -LiteralPath (Join-Path $PSScriptRoot '..\.git') -PathType Container)
    } | ConvertTo-Json -Depth 4
}
