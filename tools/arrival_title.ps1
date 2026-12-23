# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# Draws the pictures of the arrival movie's title (online/arrival/ui/title/): one for each letter of STELLAR BLADE and
# the whole line cut along its slant in two, upper.png and lower.png. White with a blue glow, on alpha. The font is
# the one of the logo in the game's title menu, FZShangYiTiS, which the game ships as Art/Font/English/FZSHANGYTJW. Its
# file is not in this repository: give it with -Font. The sizes and places of the letters are those of the logo,
# measured on its picture on 23 December 2026: STELLAR is smaller than BLADE and both stand on one line. A letter that
# is in both words has a picture for each size: L and L2. Prints the size of the line, then each letter with its width
# and the centre of its shape in the line: the numbers of online/arrival/ui/title/motion.lua. The pictures go through
# Git LFS: after a change, renew their lines in assets/manifest.json. Installs nothing. Needs Windows.
#   powershell -ExecutionPolicy Bypass -File tools/arrival_title.ps1 -Font <file> [-Out <folder>]
param([string]$Font = $(throw 'Give the font file with -Font'),
    [string]$Out = (Join-Path $PSScriptRoot ('..\assets\sbo\SB\Binaries\Win64\ue4ss\Mods\StellarBladeOnline\' +
    'Scripts\online\arrival\ui\title')))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$Scale, $Pad = 3.4, 44  # px for one unit of the shapes, px around a picture for the glow.
$Left, $Right = 0.74, 0.28  # The cut's height at each end of the line, as a part of the picture's.
$Tall, $Small = 42.1, 0.665  # Units: a letter of BLADE. The size of STELLAR beside it.
# Picture, letter, its size, its left edge in the line (units).
$Line = @(@('S', 'S', $Small, 0), @('T', 'T', $Small, 52.4), @('E', 'E', $Small, 104.3), @('L', 'L', $Small, 158.6),
    @('L', 'L', $Small, 212.4), @('A', 'A', $Small, 263.8), @('R', 'R', $Small, 316.2), @('B', 'B', 1, 399.0),
    @('L2', 'L', 1, 481.6), @('A2', 'A', 1, 558.3), @('D', 'D', 1, 636.4), @('E2', 'E', 1, 718.1))
$Broad = 67.4  # Units: the width of every letter of BLADE.
$fonts = New-Object System.Drawing.Text.PrivateFontCollection
$fonts.AddFontFile((Resolve-Path $Font).Path)
$family = $fonts.Families[0]
if ($family.GetName(0x409) -ne 'FZShangYiTiS') { throw "This is $($family.GetName(0x409)), not FZShangYiTiS" }
# The letter as a path in px. Its left edge is at x, its foot stands on the line of all letters.
function New-Shape([string]$letter, [double]$size, [double]$x) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath([System.Drawing.Drawing2D.FillMode]::Winding)
    $path.AddString($letter, $family, 0, 400, (New-Object System.Drawing.PointF(0, 0)),
        [System.Drawing.StringFormat]::GenericTypographic)
    $k = $Scale * $size
    $box = $path.GetBounds()
    $fit = New-Object System.Drawing.Drawing2D.Matrix
    $fit.Translate([single]$x, [single]($Pad + $Scale * $Tall * (1 - $size)))
    $fit.Scale([single]($k * $Broad / $box.Width), [single]($k * $Tall / $box.Height))
    $fit.Translate(-$box.X, -$box.Y)
    $path.Transform($fit)
    , $path
}
$High = [int][math]::Ceiling($Scale * $Tall + 2 * $Pad)
$Out = (New-Item -ItemType Directory -Force $Out).FullName
function Save-Shape($path, [int]$width, [string]$name, $clip) {
    $picture = New-Object System.Drawing.Bitmap($width, $High, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($picture)
    $g.SmoothingMode = 'AntiAlias'
    if ($clip) { $g.SetClip($clip, [System.Drawing.Drawing2D.CombineMode]::Replace) }
    for ($r = 40; $r -ge 2; $r -= 2) {  # The glow: strokes laid over each other, faint far out.
        $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb([int](4 + 34 * [math]::Pow(1 - $r / 42, 2)),
                20, 110, 255), [single](2 * $r))
        $pen.LineJoin = 'Round'
        $g.DrawPath($pen, $path)
        $pen.Dispose()
    }
    $g.FillPath([System.Drawing.Brushes]::White, $path)
    $g.Dispose()
    $picture.Save((Join-Path $Out "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $picture.Dispose()
}
# One side of the cut: the picture's corners at edge y and the slant's two ends.
function New-Side([single]$y) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddPolygon([System.Drawing.PointF[]]@((New-Object System.Drawing.PointF(0, $y)),
        (New-Object System.Drawing.PointF($Wide, $y)), (New-Object System.Drawing.PointF($Wide, ($High * $Right))),
        (New-Object System.Drawing.PointF(0, ($High * $Left)))))
    , (New-Object System.Drawing.Region($path))
}
$all = New-Object System.Drawing.Drawing2D.GraphicsPath([System.Drawing.Drawing2D.FillMode]::Winding)
$rows, $drawn, $end = @(), @{}, 0
foreach ($l in $Line) {
    $name, $letter, $size, $x = $l
    $wide1 = $Scale * $size * $Broad
    $width = [int][math]::Ceiling($wide1 + 2 * $Pad)
    if (-not $drawn[$name]) { Save-Shape (New-Shape $letter $size $Pad) $width $name $null; $drawn[$name] = $true }
    $all.AddPath((New-Shape $letter $size ($Pad + $Scale * $x)), $false)
    $end = $Pad + $Scale * $x + $wide1
    $rows += [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0} {1} {2:0.0}', $name, $width,
        ($Scale * $x + $width / 2))
}
$Wide = [int][math]::Ceiling($end + $Pad)
Save-Shape $all $Wide 'upper' (New-Side 0)
Save-Shape $all $Wide 'lower' (New-Side $High)
"line $Wide x $High"
$rows
