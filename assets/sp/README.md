# Survival Protocol assets

This folder holds the Survival Protocol (SP) assets that `online/modes/sp` reads from the game folder. `SB/` has the
game's own paths: copied into the Stellar Blade folder, every file lands where SBO reads it.

- Assets version: `2026.12.05.3`, written in `SB/Binaries/Win64/ue4ss/Mods/RoguelikeMode/sbo-assets.lua`.
- Game: Stellar Blade on Steam, build 26123051, version 1.5.0, with SBO installed.
- 177 files: 176 assets and the stamp `sbo-assets.lua`, which lists each asset's size and sha256.
- `tools/sp/assets/pack.py` packs the same files from a game folder into one 7z archive.

The steps below are for people and for AI coding agents. An agent follows them in order and stops at the first step
that fails. It reports what failed and changes nothing more.

## What goes where

All paths are under the Stellar Blade folder.

| Path | What it is |
|---|---|
| `SB\Content\Paks\~mods\RoguelikeMode_P.pak/.ucas/.utoc` | SP's game tables (arena waves, items, strings) |
| `SB\Content\Paks\~mods\SurvivalProtocolAudio\zSBO_SPAudio_P.*` | Voice, effects and run music |
| `SB\Content\Paks\~mods\SurvivalProtocolMusic\SurvivalProtocolMusic_P.*` | The camp jukebox's full tracks |
| `SB\Content\Paks\~mods\SurvivalProtocolOutfits\SurvivalProtocolOutfits_P.*` | SP's reward outfits, every version |
| `SB\Binaries\Win64\ue4ss\Mods\RoguelikeMode\Icons\*.png` | 158 menu icons |
| `SB\Binaries\Win64\ue4ss\Mods\RoguelikeMode\Backgrounds\<tier>\*.png` | 6 menu backgrounds |
| `SB\Binaries\Win64\ue4ss\Mods\RoguelikeMode\sbo-assets.lua` | Version, size and sha256 of every file above |

The paks are IoStore containers compressed with Oodle, like the base game's own paks.

This folder has no `survival_protocol_outfits.dekcns.json`. SBO writes that file at each start from the player's
unlocked outfits. Never delete or overwrite an existing one: it is the player's data.

## Rules

- Never change files in the game folder while Stellar Blade runs.
- Back up every file you replace (step 4) before you copy.
- Delete nothing in the game folder. Report files that look stale (step 5) and let the player decide.

## Steps (PowerShell)

### 1. Set the paths

```powershell
# The Stellar Blade folder. Ask the player if it is elsewhere.
$G = 'C:\Program Files (x86)\Steam\steamapps\common\StellarBlade'
$G = $G.TrimEnd('\')
$S = (Resolve-Path 'assets\sp').Path                                # run from the repository's top folder
$stampB = 'sbo-sp-assets-backup-' + (Get-Date -Format yyyyMMdd-HHmmss)
$B = Join-Path ([Environment]::GetFolderPath('MyDocuments')) $stampB
Test-Path -LiteralPath "$G\SB\Binaries\Win64\SB-Win64-Shipping.exe"  # must print True
Test-Path -LiteralPath "$S\SB\Binaries\Win64\ue4ss\Mods\RoguelikeMode\sbo-assets.lua"  # must print True
```

If the first line prints False, ask the player where Stellar Blade is installed. If the second prints False, run the
steps from the repository's top folder.

### 2. Check that the game is closed

```powershell
Get-Process SB-Win64-Shipping -ErrorAction SilentlyContinue         # must print nothing
```

If it prints a process, stop. Ask the player to close Stellar Blade. After the player closes it, run step 2 again.

### 3. Check this folder against the stamp

```powershell
function Test-SpAssets($root) {
    $stamp = Get-Content -LiteralPath "$root\SB\Binaries\Win64\ue4ss\Mods\RoguelikeMode\sbo-assets.lua"
    $n = 0; $bad = 0
    foreach ($line in $stamp) {
        if ($line -match "\['([^']+)'\] = \{size = (\d+), sha256 = '([0-9a-f]{64})'\}") {
            $n++
            $p = Join-Path $root ($Matches[1] -replace '/', '\')
            $size = [int64]$Matches[2]; $sha = $Matches[3]
            if (-not (Test-Path -LiteralPath $p)) { "MISSING $p"; $bad++; continue }
            $len = (Get-Item -LiteralPath $p).Length
            $h = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower()
            if ($len -ne $size -or $h -ne $sha) { "BAD $p"; $bad++ }
        }
    }
    "$n files checked, $bad bad"
}
Test-SpAssets $S                                                    # must print: 176 files checked, 0 bad
```

If a file is BAD here, the checkout changed it. Run `git checkout -- assets/sp` and check again.

### 4. Back up the files that get replaced

```powershell
$list = Get-ChildItem -LiteralPath "$S\SB" -Recurse -File | ForEach-Object { $_.FullName.Substring($S.Length + 1) }
$list.Count                                                         # must print 177
foreach ($rel in $list) {
    $src = Join-Path $G $rel
    if (Test-Path -LiteralPath $src) {
        $dst = Join-Path $B $rel
        New-Item -ItemType Directory -Force -Path (Split-Path $dst -Parent) | Out-Null
        Copy-Item -LiteralPath $src -Destination $dst
    }
}
"Backup: $B"
Test-Path -LiteralPath $B      # True: the backup exists. False: nothing was replaced.
```

Tell the player the backup folder, or that there is none.

### 5. Look for stale files (report only)

```powershell
$known = $list | ForEach-Object { $_.ToLower() }
@(
    @('SB\Content\Paks\~mods', 'Roguelike*'),
    @('SB\Content\Paks\~mods\SurvivalProtocolAudio', '*'),
    @('SB\Content\Paks\~mods\SurvivalProtocolMusic', '*'),
    @('SB\Content\Paks\~mods\SurvivalProtocolOutfits', '*')
) | ForEach-Object {
    $dir = Join-Path $G $_[0]
    if (Test-Path -LiteralPath $dir) {
        Get-ChildItem -LiteralPath $dir -File -Filter $_[1] | Where-Object {
            $_.Name -notlike '*.dekcns.json' -and
            ($known -notcontains $_.FullName.Substring($G.Length + 1).ToLower())
        } | ForEach-Object { "STALE $($_.FullName) ($($_.Length) bytes)" }
    }
}
```

The scan covers `RoguelikeMode*` files directly in `~mods` and the three SP folders. A pak there that is not in this
folder (for example an older outfit pak under another name) loads next to the new one. List what this prints to the
player. Delete nothing without the player's yes.

### 6. Copy into the game folder

```powershell
Copy-Item -LiteralPath "$S\SB" -Destination $G -Recurse -Force
```

### 7. Check every installed file

```powershell
Test-SpAssets $G                                                    # must print: 176 files checked, 0 bad
```

### 8. Report

Tell the player the assets version (`2026.12.05.3`), the backup folder, the stale files from step 5 if any and the
result of step 7. The assets load at the next start of Stellar Blade.

## Undo

In a new PowerShell window, set `$G` and `$S` again (step 1). Set `$B` by hand to the backup folder from step 4. Then
get the file list again:

```powershell
$list = Get-ChildItem -LiteralPath "$S\SB" -Recurse -File | ForEach-Object { $_.FullName.Substring($S.Length + 1) }
```

With the game closed, copy the backup back over the game folder (skip this if step 4 made no backup):

```powershell
Copy-Item -LiteralPath "$B\SB" -Destination $G -Recurse -Force
```

Then list the files the install added (they are not in the backup):

```powershell
foreach ($rel in $list) { if (-not (Test-Path -LiteralPath (Join-Path $B $rel))) { Join-Path $G $rel } }
```

A .pak must never stay with a .ucas or .utoc from another version: the game can crash. Where a container's .pak came
back from the backup, its added .ucas and .utoc must go too. Show the list to the player and delete those files only
with the player's yes.
