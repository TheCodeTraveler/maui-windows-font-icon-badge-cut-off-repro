# Runs the cases of one leg, measures the badge on a picture of the screen and checks it against what is expected
param([Parameter(Mandatory)][ValidateSet('bug', 'control', 'workaround')][string]$Leg)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/common.ps1"

$legs = @{
    'bug'        = @{ 'font' = 'cut off'; 'registered-font' = 'cut off'; 'font-dot' = 'cut off'; 'registered-font-dot' = 'cut off' }
    'control'    = @{ 'file' = 'whole'; 'file-dot' = 'whole' }
    'workaround' = @{ 'font-workaround' = 'whole' }
}
$failed = $false

foreach ($scale in 100, 150) {
    Set-Scale $scale
    foreach ($case in $legs[$Leg].Keys | Sort-Object) {
        $name = "$case-$scale"
        $log = "$results/$name.log"
        $app = Start-Repro $case $log
        $screen = Get-Screen
        $screen.Save("$results/$name-screen.png", [System.Drawing.Imaging.ImageFormat]::Png)
        $origin = New-Object Native+Point
        [Native]::ClientToScreen($app.MainWindowHandle, [ref]$origin) | Out-Null
        $box = Find-Magenta $screen

        $text = Get-Content $log -Raw
        if ($text -notmatch 'scale=([\d.]+) badges=1') { throw "$name : expected one badge: $text" }
        $rasterization = [double]::Parse($Matches[1], $culture)
        if ($rasterization -ne $scale / 100) { throw "$name : the screen is at $rasterization, not at $scale%" }
        if ($text -notmatch 'BADGE width=([\d.]+) height=([\d.]+)') { throw "$name : no badge size" }
        $fullWidth = [double]::Parse($Matches[1], $culture) * $rasterization
        $fullHeight = [double]::Parse($Matches[2], $culture) * $rasterization

        $width, $height, $visibleTop = 0, 0, 'none'
        if ($box[4] -gt 0) {
            $width = $box[2] - $box[0] + 1
            $height = $box[3] - $box[1] + 1
            $visibleTop = [string]::Format($culture, '{0:0.##}', ($box[1] - $origin.Y) / $rasterization)
        }

        Save-Crop $screen ($origin.X + [int](350 * $rasterization)) ($origin.Y) ([int](350 * $rasterization)) ([int](100 * $rasterization)) "$results/$name-toolbar.png"
        $screen.Dispose()
        Stop-Process -Id $app.Id -Force
        Start-Sleep 2

        $actual = if ($height -le $fullHeight - 2) { 'cut off' }
        elseif ([Math]::Abs($height - $fullHeight) -le 1 -and [Math]::Abs($width - $fullWidth) -le 1) { 'whole' }
        else { 'something else' }

        Write-Host "--- $name"
        Write-Host $text
        "RESULT case=$case scale=$scale% badge=${fullWidth}x${fullHeight}px visible=${width}x${height}px visibleTopInWindow=$visibleTop $actual, expected $($legs[$Leg][$case])" |
            Tee-Object -FilePath "$results/results.txt" -Append
        if ($actual -ne $legs[$Leg][$case]) { $failed = $true }
    }
}

Set-Scale 100
if ($failed) { exit 1 }
