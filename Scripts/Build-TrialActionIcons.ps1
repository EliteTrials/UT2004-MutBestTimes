Add-Type -AssemblyName System.Drawing

$resourceDir = Join-Path $PSScriptRoot '..\ClientBTimes\Resources'
$width = 512
$height = 64
$scale = 4
$bitmap = [System.Drawing.Bitmap]::new(
    $width*$scale,
    $height*$scale,
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
)
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
$graphics.Clear([System.Drawing.Color]::Transparent)
$graphics.ScaleTransform($scale, $scale)

$shadow = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255, 9, 40, 59), 9)
$line = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255, 125, 222, 233), 5)
foreach ($pen in @($shadow, $line)) {
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
}

function Draw-Path($g, $coordinates, $dark, $bright, [switch]$closed)
{
    $points = [System.Drawing.PointF[]]::new($coordinates.Count / 2)
    for ($i = 0; $i -lt $coordinates.Count; $i += 2) {
        $points[$i / 2] = [System.Drawing.PointF]::new($coordinates[$i], $coordinates[$i + 1])
    }
    $path = [System.Drawing.Drawing2D.GraphicsPath]::new()
    if ($closed) {
        $path.AddPolygon($points)
    } else {
        $path.AddLines($points)
    }
    $g.DrawPath($dark, $path)
    $g.DrawPath($bright, $path)
    $path.Dispose()
}

function Draw-Circle($g, $x, $y, $size, $dark, $bright)
{
    $g.DrawEllipse($dark, $x, $y, $size, $size)
    $g.DrawEllipse($bright, $x, $y, $size, $size)
}

function Draw-Arc($g, $x, $y, $w, $h, $start, $sweep, $dark, $bright)
{
    $g.DrawArc($dark, $x, $y, $w, $h, $start, $sweep)
    $g.DrawArc($bright, $x, $y, $w, $h, $start, $sweep)
}

function Draw-Icon($index, $draw)
{
    $state = $graphics.Save()
    $graphics.TranslateTransform($index*64, 0)
    & $draw $graphics $shadow $line
    $graphics.Restore($state)
}

Draw-Icon 0 {
    param($g, $dark, $bright)
    Draw-Arc $g 13 13 38 38 48 300 $dark $bright
    Draw-Path $g @(35, 13, 47, 13, 46, 25) $dark $bright
}

Draw-Icon 1 {
    param($g, $dark, $bright)
    Draw-Path $g @(18, 53, 18, 12) $dark $bright
    Draw-Path $g @(12, 53, 37, 53) $dark $bright
    Draw-Path $g @(18, 15, 46, 23, 18, 32) $dark $bright -closed
    Draw-Circle $g 38 38 12 $dark $bright
    Draw-Path $g @(44, 40, 44, 48) $dark $bright
    Draw-Path $g @(40, 44, 48, 44) $dark $bright
}

Draw-Icon 2 {
    param($g, $dark, $bright)
    Draw-Path $g @(18, 53, 18, 12) $dark $bright
    Draw-Path $g @(12, 53, 37, 53) $dark $bright
    Draw-Path $g @(18, 15, 46, 23, 18, 32) $dark $bright -closed
    Draw-Circle $g 38 38 12 $dark $bright
    Draw-Path $g @(41, 41, 47, 47) $dark $bright
    Draw-Path $g @(47, 41, 41, 47) $dark $bright
}

Draw-Icon 3 {
    param($g, $dark, $bright)
    Draw-Path $g @(45, 17, 53, 17, 53, 50, 45, 50) $dark $bright -closed
    Draw-Path $g @(11, 32, 37, 32) $dark $bright
    Draw-Path $g @(27, 22, 38, 32, 27, 42) $dark $bright
}

Draw-Icon 4 {
    param($g, $dark, $bright)
    Draw-Path $g @(11, 29, 32, 11, 53, 29) $dark $bright
    Draw-Path $g @(17, 26, 17, 52, 47, 52, 47, 26) $dark $bright -closed
    Draw-Path $g @(28, 52, 28, 38, 37, 38, 37, 52) $dark $bright -closed
    Draw-Path $g @(53, 42, 45, 42) $dark $bright
    Draw-Path $g @(49, 38, 45, 42, 49, 46) $dark $bright
}

Draw-Icon 5 {
    param($g, $dark, $bright)
    Draw-Path $g @(14, 12, 50, 12, 50, 52, 14, 52) $dark $bright -closed
    Draw-Circle $g 17 19 3 $dark $bright
    Draw-Circle $g 17 28 3 $dark $bright
    Draw-Circle $g 17 37 3 $dark $bright
    Draw-Path $g @(25, 23, 42, 23) $dark $bright
    Draw-Path $g @(25, 32, 42, 32) $dark $bright
    Draw-Path $g @(25, 41, 42, 41) $dark $bright
}

$smallBitmap = [System.Drawing.Bitmap]::new(
    $width,
    $height,
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
)
$smallGraphics = [System.Drawing.Graphics]::FromImage($smallBitmap)
$smallGraphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$smallGraphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$smallGraphics.DrawImage($bitmap, 0, 0, $width, $height)

$pngPath = Join-Path $resourceDir 'TrialActionIcons.png'
$tgaPath = Join-Path $resourceDir 'TrialActionIcons.tga'
$smallBitmap.Save($pngPath, [System.Drawing.Imaging.ImageFormat]::Png)

$tga = [System.IO.File]::Create($tgaPath)
$writer = [System.IO.BinaryWriter]::new($tga)
$header = [byte[]]::new(18)
$header[2] = 2
[System.BitConverter]::GetBytes([uint16]$width).CopyTo($header, 12)
[System.BitConverter]::GetBytes([uint16]$height).CopyTo($header, 14)
$header[16] = 32
$header[17] = 8
$writer.Write($header)
for ($y = $height - 1; $y -ge 0; --$y) {
    for ($x = 0; $x -lt $width; ++$x) {
        $pixel = $smallBitmap.GetPixel($x, $y)
        $writer.Write($pixel.B)
        $writer.Write($pixel.G)
        $writer.Write($pixel.R)
        $writer.Write($pixel.A)
    }
}
$writer.Dispose()
$tga.Dispose()
$smallGraphics.Dispose()
$smallBitmap.Dispose()
$graphics.Dispose()
$bitmap.Dispose()
$shadow.Dispose()
$line.Dispose()
