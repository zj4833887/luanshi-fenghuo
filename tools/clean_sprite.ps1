param(
    [Parameter(Mandatory = $true)][string]$Source,
    [Parameter(Mandatory = $true)][string]$Dest,
    [int]$EdgeTolerance = 28
)

Add-Type -AssemblyName System.Drawing

$src = [System.Drawing.Bitmap]::new((Resolve-Path $Source).Path)
$width = $src.Width
$height = $src.Height
$rect = [System.Drawing.Rectangle]::new(0, 0, $width, $height)
$data = $src.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$stride = $data.Stride
$pixels = [byte[]]::new($stride * $height)
[System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)

$candidate = [bool[]]::new($width * $height)
$removed = [bool[]]::new($width * $height)

for ($y = 0; $y -lt $height; $y++) {
    for ($x = 0; $x -lt $width; $x++) {
        $o = $y * $stride + $x * 4
        $a = [int]$pixels[$o + 3]
        if ($a -eq 0) { continue }
        $b = [int]$pixels[$o]
        $g = [int]$pixels[$o + 1]
        $r = [int]$pixels[$o + 2]
        $max = [math]::Max($r, [math]::Max($g, $b))
        $min = [math]::Min($r, [math]::Min($g, $b))
        $sat = $max - $min
        # The AI concept sheet baked its "transparent" backdrop as an achromatic
        # black/white hex lattice. Key out only near-grey pixels so the navy
        # armor, green robe, gold trim and skin all survive.
        if ($sat -le 4) { $candidate[$y * $width + $x] = $true }
    }
}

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
    if ($removed[$p]) { continue }
    if (-not $candidate[$p]) { continue }
    $removed[$p] = $true
    $x = $p % $width
    $y = [math]::Floor($p / $width)
    if ($x -gt 0) { $queue.Enqueue($p - 1) }
    if ($x -lt $width - 1) { $queue.Enqueue($p + 1) }
    if ($y -gt 0) { $queue.Enqueue($p - $width) }
    if ($y -lt $height - 1) { $queue.Enqueue($p + $width) }
}

$minX = $width
$minY = $height
$maxX = -1
$maxY = -1
for ($y = 0; $y -lt $height; $y++) {
    for ($x = 0; $x -lt $width; $x++) {
        $index = $y * $width + $x
        if ($removed[$index]) {
            $pixels[$y * $stride + $x * 4 + 3] = 0
            continue
        }
        $o = $y * $stride + $x * 4
        if ([int]$pixels[$o + 3] -eq 0) { continue }
        if ($x -lt $minX) { $minX = $x }
        if ($y -lt $minY) { $minY = $y }
        if ($x -gt $maxX) { $maxX = $x }
        if ($y -gt $maxY) { $maxY = $y }
    }
}

$src.UnlockBits($data)

if ($maxX -lt $minX -or $maxY -lt $minY) {
    $src.Save($Dest, [System.Drawing.Imaging.ImageFormat]::Png)
    $src.Dispose()
    Write-Output "No opaque pixels found"
    exit 1
}

$pad = 8
$cropRect = [System.Drawing.Rectangle]::new(
    [math]::Max(0, $minX - $pad),
    [math]::Max(0, $minY - $pad),
    [math]::Min($width - [math]::Max(0, $minX - $pad), $maxX - $minX + 1 + $pad * 2),
    [math]::Min($height - [math]::Max(0, $minY - $pad), $maxY - $minY + 1 + $pad * 2)
)

$out = $src.Clone($cropRect, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$out.Save($Dest, [System.Drawing.Imaging.ImageFormat]::Png)
Write-Output "Saved $($out.Width)x$($out.Height) -> $Dest"
$out.Dispose()
$src.Dispose()
