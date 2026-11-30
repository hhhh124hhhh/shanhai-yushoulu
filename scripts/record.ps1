param(
    [ValidateNotNullOrEmpty()]
    [string]$Output = "Shanhai-gameplay.mp4",
    [switch]$Showcase,
    [switch]$MenuShowcase,
    [switch]$Portrait,
    [switch]$Expansion,
    [switch]$Studies,
    [string]$Game
)

$ErrorActionPreference = "Stop"
if (-not $Game) {
    $Game = Join-Path $PSScriptRoot "..\Shanhai.exe"
    if (-not (Test-Path -LiteralPath $Game)) {
        $Game = Join-Path $PSScriptRoot "..\build\Shanhai\Shanhai.exe"
    }
}
$gamePath = (Resolve-Path -LiteralPath $Game).Path
$outputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Output)
if ([IO.Path]::GetExtension($outputPath) -ne ".mp4") {
    throw "Output must have an .mp4 extension."
}
if (Test-Path -LiteralPath $outputPath) {
    throw "Choose an unused output path."
}
$ffmpegCommand = Get-Command ffmpeg.exe -ErrorAction SilentlyContinue
$ffmpeg = if ($ffmpegCommand) { $ffmpegCommand.Source } else { Join-Path $env:USERPROFILE "scoop\apps\ffmpeg\current\bin\ffmpeg.exe" }
if (-not (Test-Path -LiteralPath $ffmpeg)) { throw "FFmpeg was not found on PATH or in the user Scoop installation." }
$tempRecording = Join-Path ([IO.Path]::GetDirectoryName($outputPath)) ("shanhai-" + [Guid]::NewGuid().ToString("N") + ".avi")
$options = @()
$portraitDir = $null
if ($Portrait) {
    $options += "--portrait"
    $portraitDir = (New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetDirectoryName($outputPath)) ("shanhai-" + [Guid]::NewGuid().ToString("N")))).FullName
    $gamePath = Join-Path $portraitDir "Shanhai.exe"
    try {
        $originalGame = (Resolve-Path -LiteralPath $Game).Path
        Copy-Item -LiteralPath $originalGame -Destination $gamePath
        @"
[display]
window/size/viewport_width=540
window/size/viewport_height=960
window/size/window_width_override=432
window/size/window_height_override=768
window/stretch/mode="viewport"
"@ | Set-Content -LiteralPath (Join-Path $portraitDir "override.cfg") -Encoding Ascii
    } catch {
        if (Test-Path -LiteralPath $gamePath) {
            Remove-Item -LiteralPath $gamePath
        }
        Remove-Item -LiteralPath $portraitDir
        throw
    }
}
if ($Studies) {
    $options += "--expansion-showcase", "--study-showcase"
} elseif ($Expansion) {
    $options += "--expansion-showcase"
} elseif ($MenuShowcase) {
    $options += "--menu-showcase"
} elseif ($Showcase) {
    $options += "--showcase"
}
$gameArgs = @("--write-movie", ('"{0}"' -f $tempRecording), "--fixed-fps", "30", "--disable-vsync", "--") + $options
try {
    $process = Start-Process -FilePath $gamePath -ArgumentList $gameArgs -Wait -PassThru
} finally {
    if ($portraitDir) {
        Remove-Item -LiteralPath $gamePath,(Join-Path $portraitDir "override.cfg")
        Remove-Item -LiteralPath $portraitDir
    }
}
if ($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $tempRecording)) {
    throw "The game did not finish the capture. Check $tempRecording."
}
$filter = "format=yuv420p"
if ($Portrait) {
    $filter = "scale=1080:1920:flags=lanczos,format=yuv420p"
}
& $ffmpeg -n -hide_banner -loglevel warning -i $tempRecording -vf $filter -c:v libx264 -preset fast -crf 18 -c:a aac -b:a 160k -movflags +faststart $outputPath
if ($LASTEXITCODE -ne 0) {
    throw "Encoding failed. The original recording is at $tempRecording."
}
Remove-Item -LiteralPath $tempRecording
Write-Output $outputPath
