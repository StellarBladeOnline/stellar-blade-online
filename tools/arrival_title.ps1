# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# Draws the pictures of the arrival movie's title (online/arrival/ui/title/): one for each letter of STELLAR BLADE
# (S.png, T.png and so on) and the whole line cut along its slant in two, upper.png and lower.png. White on alpha with
# a light band. Prints the size of the line, then each letter with its width and the centre of its shape in the line:
# the numbers of online/arrival/ui/title/motion.lua. The font is Rajdhani Bold, the one of the game's own menus
# (/Game/Art/Font/Bold). Indian Type Foundry gives it under the SIL Open Font License 1.1. -Font is its file: this
# repository has no copy. The pictures go through Git LFS: after a change, renew their lines in assets/manifest.json.
# Installs nothing. Needs Windows.
#   powershell -ExecutionPolicy Bypass -File tools/arrival_title.ps1 -Font <Rajdhani-Bold.ttf> [-Out <folder>]
param([Parameter(Mandatory = $true)][string]$Font, [string]$Out = (Join-Path $PSScriptRoot ('..\assets\sbo\SB\Binaries\Win64\ue4ss\Mods\StellarBladeOnline\' +
    'Scripts\online\arrival\ui\title')))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$Size, $Pad, $Gap, $Space = 420.0, 12, 26.0, 110  # px: the font, around a picture, between letters, between words.
$Left, $Right = 0.74, 0.28  # The cut's height at each end of the line, as a part of the picture's.
$fonts = New-Object System.Drawing.Text.PrivateFontCollection
$fonts.AddFontFile((Resolve-Path $Font).Path)
$family = $fonts.Families[0]
if ($family.Name -ne 'Rajdhani Bold') { throw "$Font is $($family.Name), not Rajdhani Bold" }
$Out = (New-Item -ItemType Directory -Force $Out).FullName

function New-Shape([string]$text) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddString($text, $family, 0, $Size, (New-Object System.Drawing.PointF(0, 0)),
        [System.Drawing.StringFormat]::GenericTypographic)
    , $path
}
function Move-Shape($path, [single]$x, [single]$y) {
    $m = New-Object System.Drawing.Drawing2D.Matrix
    $m.Translate($x, $y)
    $path.Transform($m)
}
$cap = (New-Shape 'E').GetBounds()
$High = [int][math]::Ceiling($cap.Height + 2 * $Pad)

function Save-Shape($path, [int]$width, [string]$name, $clip) {
    $picture = New-Object System.Drawing.Bitmap($width, $High, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($picture)
    $g.SmoothingMode = 'AntiAlias'
    if ($clip) { $g.SetClip($clip, [System.Drawing.Drawing2D.CombineMode]::Replace) }
    $all = New-Object System.Drawing.RectangleF(0, 0, $width, $High)
    $white = [System.Drawing.Color]::White
    $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($all, $white, $white, 90)
    $blend = New-Object System.Drawing.Drawing2D.ColorBlend
    $blend.Positions = [single[]](0, 0.47, 0.5, 1)
    $blend.Colors = @([System.Drawing.Color]::FromArgb(255, 255, 255, 255),
        [System.Drawing.Color]::FromArgb(255, 214, 226, 240), [System.Drawing.Color]::FromArgb(255, 150, 168, 190),
        [System.Drawing.Color]::FromArgb(255, 244, 248, 255))
    $brush.InterpolationColors = $blend
    $g.FillPath($brush, $path)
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

$line = New-Object System.Drawing.Drawing2D.GraphicsPath
$x, $rows, $drawn = 0.0, @(), @{}
foreach ($letter in 'STELLAR BLADE'.ToCharArray()) {
    if ($letter -eq ' ') { $x += $Space; continue }
    $shape = New-Shape ([string]$letter)
    $box = $shape.GetBounds()
    Move-Shape $shape ($Pad - $box.X) ($Pad - $cap.Y)
    $width = [int][math]::Ceiling($box.Width + 2 * $Pad)
    if (-not $drawn[$letter]) { Save-Shape $shape $width $letter $null; $drawn[$letter] = $true }
    $rows += '{0} {1} {2:0.0}' -f $letter, $width, ($x + $box.Width / 2)
    Move-Shape $shape $x 0
    $line.AddPath($shape, $false)
    $x += $box.Width + $Gap
}
$Wide = [int][math]::Ceiling($x - $Gap + 2 * $Pad)
Save-Shape $line $Wide 'upper' (New-Side 0)
Save-Shape $line $Wide 'lower' (New-Side $High)
"line $Wide x $High"
$rows
