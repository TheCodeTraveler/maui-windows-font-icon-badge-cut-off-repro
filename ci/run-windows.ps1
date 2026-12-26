# Runs the cases of one leg, measures the badge on a picture of the screen and checks it against what is expected
param(
    [Parameter(Mandatory)][ValidateSet('bug', 'control', 'workaround')][string]$Leg,
    # Older .NET MAUI versions draw some of these differently, so the regression check says what it expects
    [ValidateSet('cut off', 'whole')][string]$Expect
)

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
        $expected = if ($Expect) { $Expect } else { $legs[$Leg][$case] }
        # Before 11.0.10 the dot on an unregistered font's icon gets no size at all, which is neither whole nor cut off
        if ($Expect -eq 'whole' -and $case -eq 'font-dot') { $expected = 'no size' }
        $log = "$results/$name.log"
        $app = Start-Repro $case $log
        $screen = Get-Screen
        $screen.Save("$results/$name-screen.png", [System.Drawing.Imaging.ImageFormat]::Png)
        $origin = New-Object Native+Point
        [Native]::ClientToScreen($app.MainWindowHandle, [ref]$origin) | Out-Null
        $box = Find-Magenta $screen $origin.X $origin.Y ([int](700 * $scale / 100)) ([int](450 * $scale / 100))

        $text = Get-Content $log -Raw
        if ($text -notmatch 'scale=([\d.]+) badges=1') { throw "$name : expected one badge: $text" }
        $rasterization = [double]::Parse($Matches[1], $culture)
        if ($rasterization -ne $scale / 100) { throw "$name : the screen is at $rasterization, not at $scale%" }
        # The size on screen: a file icon's badge is scaled down with the icon
        if ($text -notmatch 'BADGE .* bounds=x:-?[\d.]+,y:-?[\d.]+,w:([\d.]+),h:([\d.]+)') { throw "$name : no badge bounds" }
        $fullWidth = [Math]::Round([double]::Parse($Matches[1], $culture) * $rasterization, 1)
        $fullHeight = [Math]::Round([double]::Parse($Matches[2], $culture) * $rasterization, 1)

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

        $actual = if ($fullHeight -eq 0) { 'no size' }
        elseif ($height -le $fullHeight - 2) { 'cut off' }
        elseif ([Math]::Abs($height - $fullHeight) -le 1.5 -and [Math]::Abs($width - $fullWidth) -le 1.5) { 'whole' }
        else { 'something else' }

        Write-Host "--- $name"
        Write-Host $text
        "RESULT case=$case scale=$scale% badge=$($fullWidth.ToString($culture))x$($fullHeight.ToString($culture))px visible=${width}x${height}px visibleTopInWindow=$visibleTop $actual, expected $($expected)" |
            Tee-Object -FilePath "$results/results.txt" -Append
        if ($actual -ne $expected) { $failed = $true }
    }
}

Set-Scale 100
if ($failed) { exit 1 }
