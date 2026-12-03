param(
    [Parameter(Mandatory = $true)][string]$Source,
    [Parameter(Mandatory = $true)][string]$Dest,
    [int]$Tolerance = 24
)

Add-Type -AssemblyName System.Drawing

$srcImage = [System.Drawing.Bitmap]::new((Resolve-Path $Source).Path)
$width = $srcImage.Width
$height = $srcImage.Height

$out = [System.Drawing.Bitmap]::new(
    $width,
    $height,
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
)

$rect = [System.Drawing.Rectangle]::new(0, 0, $width, $height)
$data = $out.LockBits(
    $rect,
    [System.Drawing.Imaging.ImageLockMode]::WriteOnly,
    [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
)

$stride = $data.Stride
$pixels = [byte[]]::new($stride * $height)

for ($y = 0; $y -lt $height; $y++) {
    for ($x = 0; $x -lt $width; $x++) {
        $c = $srcImage.GetPixel($x, $y)
        $o = $y * $stride + $x * 4
        $pixels[$o] = $c.B
        $pixels[$o + 1] = $c.G
        $pixels[$o + 2] = $c.R
        $pixels[$o + 3] = 255
    }
}

$ref = $srcImage.GetPixel(2, 2)
$seen = [bool[]]::new($width * $height)
$queue = [System.Collections.Generic.Queue[int]]::new()

for ($x = 0; $x -lt $width; $x++) {
    $queue.Enqueue($x)
    $queue.Enqueue(($height - 1) * $width + $x)
}
for ($y = 0; $y -lt $height; $y++) {
    $queue.Enqueue($y * $width)
    $queue.Enqueue($y * $width + $width - 1)
}

while ($queue.Count -gt 0) {
    $p = $queue.Dequeue()
    if ($seen[$p]) { continue }
    $seen[$p] = $true

    $x = $p % $width
    $y = [math]::Floor($p / $width)
    $o = $y * $stride + $x * 4
    $dr = [math]::Abs([int]$pixels[$o + 2] - $ref.R)
    $dg = [math]::Abs([int]$pixels[$o + 1] - $ref.G)
    $db = [math]::Abs([int]$pixels[$o] - $ref.B)
    if ([math]::Max($dr, [math]::Max($dg, $db)) -gt $Tolerance) { continue }

    $pixels[$o + 3] = 0
    if ($x -gt 0) { $queue.Enqueue($p - 1) }
    if ($x -lt $width - 1) { $queue.Enqueue($p + 1) }
    if ($y -gt 0) { $queue.Enqueue($p - $width) }
    if ($y -lt $height - 1) { $queue.Enqueue($p + $width) }
}

[System.Runtime.InteropServices.Marshal]::Copy(
    $pixels,
    0,
    $data.Scan0,
    $pixels.Length
)
$out.UnlockBits($data)
$out.Save($Dest, [System.Drawing.Imaging.ImageFormat]::Png)

$srcImage.Dispose()
$out.Dispose()
