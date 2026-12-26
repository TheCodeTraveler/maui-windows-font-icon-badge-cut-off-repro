Add-Type -AssemblyName System.Drawing, System.Windows.Forms, UIAutomationClient, UIAutomationTypes, WindowsBase
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Native {
    [StructLayout(LayoutKind.Sequential)] public struct Point { public int X, Y; }
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr window, ref Point point);
    [DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint action, int param, IntPtr value, uint flags);

    // Bounding box of the magenta pixels of a 32-bit picture: left, top, right, bottom, count
    public static int[] FindMagenta(IntPtr scan0, int width, int height, int fromX, int fromY, int toX, int toY) {
        var pixels = new int[width * height];
        Marshal.Copy(scan0, pixels, 0, pixels.Length);
        int left = int.MaxValue, top = int.MaxValue, right = -1, bottom = -1, count = 0;
        for (var i = 0; i < pixels.Length; i++) {
            int r = (pixels[i] >> 16) & 255, g = (pixels[i] >> 8) & 255, b = pixels[i] & 255;
            // Red and blue well above green keeps the soft edge of a small circle
            if (r - g < 80 || b - g < 80 || Math.Abs(r - b) > 40) continue;
            int x = i % width, y = i / width;
            if (x < fromX || x >= toX || y < fromY || y >= toY) continue;
            left = Math.Min(left, x); right = Math.Max(right, x); top = Math.Min(top, y); bottom = Math.Max(bottom, y); count++;
        }
        return new[] { left, top, right, bottom, count };
    }
}
'@
# Per monitor, so that screen coordinates stay real pixels after the scale changes
[Native]::SetProcessDpiAwarenessContext([IntPtr]::new(-4)) | Out-Null
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force } catch { Write-Host "Set-DisplayResolution failed: $_" }
Start-Sleep 3
New-Item -ItemType Directory -Force results | Out-Null
$results = (Resolve-Path results).Path
$exe = (Get-ChildItem -Recurse -Filter Repro.exe bin/Release | Select-Object -First 1).FullName
$culture = [System.Globalization.CultureInfo]::InvariantCulture

function Set-Scale($percent) {
    # SPI_SETLOGICALDPIOVERRIDE counts steps of 25% from the runner's recommended 100%
    [Native]::SystemParametersInfo(0x009F, ($percent - 100) / 25, [IntPtr]::Zero, 1) | Out-Null
    Start-Sleep 5
}

function Start-Repro($case, $log) {
    Remove-Item $log -ErrorAction SilentlyContinue
    $env:REPRO_CASE = $case
    $env:REPRO_LOG = $log
    $app = Start-Process $exe -PassThru
    foreach ($attempt in 1..90) {
        Start-Sleep -Seconds 1
        $app.Refresh()
        if ($app.HasExited) { throw "$case : the app exited with $('0x{0:X8}' -f $app.ExitCode)" }
        if ((Test-Path $log) -and (Select-String -Path $log -CaseSensitive -Pattern '^READY' -Quiet)) { break }
        if ($attempt -eq 90) { throw "$case : the app never got ready" }
    }
    [Native]::SetForegroundWindow($app.MainWindowHandle) | Out-Null
    # Out of the way, so that no hover state or tooltip is in the picture
    [Native]::SetCursorPos(5, 500) | Out-Null
    Start-Sleep 2
    $app
}

function Get-Screen {
    $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bitmap = [System.Drawing.Bitmap]::new($bounds.Width, $bounds.Height)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.CopyFromScreen(0, 0, 0, 0, $bitmap.Size)
    $graphics.Dispose()
    $bitmap
}

# Enlarges the toolbar of the app's window, so the picture can be read at a glance
function Save-Crop($bitmap, $x, $y, $width, $height, $path) {
    $crop = [System.Drawing.Bitmap]::new($width * 4, $height * 4)
    $graphics = [System.Drawing.Graphics]::FromImage($crop)
    $graphics.InterpolationMode = 'NearestNeighbor'
    $graphics.PixelOffsetMode = 'Half'
    $graphics.DrawImage($bitmap, [System.Drawing.Rectangle]::new(0, 0, $crop.Width, $crop.Height), [System.Drawing.Rectangle]::new($x, $y, $width, $height), 'Pixel')
    $graphics.Dispose()
    $crop.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $crop.Dispose()
}

# Looks only inside the app's window
function Find-Magenta($bitmap, $x, $y, $width, $height) {
    $data = $bitmap.LockBits([System.Drawing.Rectangle]::new(0, 0, $bitmap.Width, $bitmap.Height), 'ReadOnly', 'Format32bppArgb')
    $box = [Native]::FindMagenta($data.Scan0, $bitmap.Width, $bitmap.Height, $x, $y, $x + $width, $y + $height)
    $bitmap.UnlockBits($data)
    $box
}
