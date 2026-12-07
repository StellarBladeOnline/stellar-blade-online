# Survival Protocol assets

`online/modes/sp` reads Survival Protocol (SP) assets from the game folder: four paks, the menu icons and the
menu backgrounds. The audio, music and outfit paks are in this repository under `assets/sp/SB/` through Git LFS
(`tools/install.py --assets` installs them). The condition pak, the icons and the backgrounds are not. Each release
carries all of them in one archive beside the mod's zip, `SBO-SP-Assets-<version>.7z`, on GitHub and on Nexus Mods.
Its `SB/` folder has the game's own paths: unpacked into the Stellar Blade folder, every file lands where SBO reads it.

- Game: Stellar Blade on Steam, build 26123051, version 1.5.0, with SBO installed.
- 178 files: 177 assets and the stamp `sbo-assets.lua`, which names the assets version and each asset's size and
  sha256.
- `SBO-SP-Assets-<version>.7z.sha256` holds the archive's own sha256.
- `tools/sp/assets/pack.py` writes the archive. `tools/install.py --sp-assets` installs it (see
  [Building and installing](../../docs/dev/building.md)).

The steps below are for people and for AI coding agents. An agent follows them in order and stops at the first step
that fails. It reports what failed and changes nothing more.

## What goes where

All paths are under the Stellar Blade folder.

| Path | What it is |
|---|---|
| `SB\Content\Paks\~mods\SurvivalProtocolAudio\zSBO_SPAudio_P.*` | Voice, effects and run music |
| `SB\Content\Paks\~mods\SurvivalProtocolMusic\SurvivalProtocolMusic_P.*` | The camp jukebox's full tracks |
| `SB\Content\Paks\~mods\SurvivalProtocolOutfits\SurvivalProtocolOutfits_P.*` | SP's reward outfits, every version |
| `SB\Content\Paks\~mods\SurvivalProtocolConditions\zSBO_SPConditions_P.*` | SP's 39 condition assets |
| `SB\Binaries\Win64\ue4ss\Mods\StellarBladeOnline\SurvivalProtocol\Icons\*.png` | 159 menu icons |
| `SB\Binaries\Win64\ue4ss\Mods\StellarBladeOnline\SurvivalProtocol\Backgrounds\<tier>\*.png` | 6 menu backgrounds |
| `SB\Binaries\Win64\ue4ss\Mods\StellarBladeOnline\SurvivalProtocol\sbo-assets.lua` | Version, size and sha256 of every file above |

The paks are IoStore containers compressed with Oodle, like the base game's own paks.

The archive has no `survival_protocol_outfits.dekcns.json`. SBO writes that file at each start from the player's
unlocked outfits. Never delete or overwrite an existing one: it is the player's data.

## RoguelikeMode_P is not in the archive

SP's old game tables pak `SB\Content\Paks\~mods\RoguelikeMode_P.pak/.ucas/.utoc` holds the arena waves, items and
strings. It is made of 14 full SB tables, which must not ship as they are. SBO adds SP's rows at run time instead
(`native/src/online/modes/sp/sp_rows.h`).

- The archive leaves it out. `tools/install.py --sp-assets` leaves it out too and says so. With `--sp-tables` it copies
  the pak from a local assets folder that holds it, for tests on this PC. Runs and raids then refuse to start.
- Runs and raids still need SP's 39 condition assets (`SP_MobAlive`, `SP_Phase_c02` and the like). They are now in
  SBO's own condition pak `zSBO_SPConditions_P`, no table. `tools/sp/conditions/build.py` builds it into
  `build/sp-conditions` from SP v0.1.8's pak. `tools/install.py --sp-pak <folder>` installs it alone into
  `~mods\SurvivalProtocolConditions`. Without it every Survival Protocol run and raid refuses to start. The refusal
  names the missing files and goes to `UE4SS.log`
  (see [Survival Protocol](../../docs/online/modes/sp.md#sps-rows-and-its-condition-pak)).
- The condition pak is not in git yet. It goes under `assets/sp/` with its line in `assets/manifest.json` only after a
  game test passed and MotherSphere said yes. Until then the SP assets archive and `--sp-pak` carry it.
- An older `--sp-pak` installed a condition-only `RoguelikeMode_P` (its `.ucas` 253,514 bytes). `--sp-pak` backs it up
  and removes it when it installs `zSBO_SPConditions_P`. It does so only when all three files have the bytes it pins.
- SP's own full `RoguelikeMode_P` (from SP's install, its `.ucas` several MB) stays where it is. SBO never moves or
  deletes it. The player sets it aside, for example in a folder outside `~mods`. Its 14 full tables already hold SP's
  rows. SBO refuses rows a table already holds. While it is in `~mods` every run and raid refuses to start
  with `SP's old tables pak RoguelikeMode_P is in ~mods: set it aside`. `tools/install.py` prints the same advice.

## With the repository

```
python3 tools/install.py --sp-assets <archive or folder> [--sp-tables] [--dry-run]
```

It installs the mod first, then the assets. Each file is checked against the stamp before the tests run. A file
already in the game folder with the same sha256 stays as it is. The files it replaces are backed up into
`~/SBO-install-backups/<UTC time>/SP`. An archive is unpacked into `build/sp-assets` first. `--uninstall`
leaves the SP assets. The paks share their paths with SP's own install. The icons, the backgrounds and the stamp are
in `Mods\StellarBladeOnline\SurvivalProtocol` beside the player's SP progress: `--uninstall` keeps that folder.

## By hand (PowerShell)

### 1. Set the paths

```powershell
# The Stellar Blade folder. Ask the player if it is elsewhere.
$G = 'C:\Program Files (x86)\Steam\steamapps\common\StellarBlade'
$G = $G.TrimEnd('\')
# The downloaded archive. Its .sha256 file sits next to it.
$A = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads\SBO-SP-Assets-<version>.7z'
$S = $A -replace '\.7z$', ''                                        # the folder the archive is unpacked into
$stampB = 'sbo-sp-assets-backup-' + (Get-Date -Format yyyyMMdd-HHmmss)
$B = Join-Path ([Environment]::GetFolderPath('MyDocuments')) $stampB
Test-Path -LiteralPath "$G\SB\Binaries\Win64\SB-Win64-Shipping.exe"  # must print True
Test-Path -LiteralPath $A                                           # must print True
```

If the first line prints False, ask the player where Stellar Blade is installed. If the second prints False, ask
where the archive was saved.

### 2. Check and unpack the archive

```powershell
$want = (Get-Content -LiteralPath "$A.sha256").Split(' ')[0]
(Get-FileHash -LiteralPath $A -Algorithm SHA256).Hash.ToLower() -eq $want   # must print True
& 'C:\Program Files\7-Zip\7z.exe' x $A "-o$S" -y                    # must end with: Everything is Ok
```

If the hash check prints False, download the archive again. 7-Zip is at https://www.7-zip.org/.

### 3. Check that the game is closed

```powershell
Get-Process SB-Win64-Shipping -ErrorAction SilentlyContinue         # must print nothing
```

If it prints a process, stop. Ask the player to close Stellar Blade. After the player closes it, run step 3 again.

### 4. Check the unpacked files against the stamp

```powershell
function Test-SpAssets($root) {
    $file = "$root\SB\Binaries\Win64\ue4ss\Mods\StellarBladeOnline\SurvivalProtocol\sbo-assets.lua"
    $stamp = Get-Content -LiteralPath $file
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
Test-SpAssets $S                                                    # must print: 177 files checked, 0 bad
```

If a file is BAD or MISSING here, the unpack failed. Delete `$S` and run step 2 again.

### 5. Back up the files that get replaced

```powershell
$list = Get-ChildItem -LiteralPath "$S\SB" -Recurse -File | ForEach-Object { $_.FullName.Substring($S.Length + 1) }
$list.Count                                                         # must print 178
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

### 6. Look for stale files (report only)

```powershell
$known = $list | ForEach-Object { $_.ToLower() }
@(
    @('SB\Content\Paks\~mods\SurvivalProtocolAudio', '*'),
    @('SB\Content\Paks\~mods\SurvivalProtocolMusic', '*'),
    @('SB\Content\Paks\~mods\SurvivalProtocolOutfits', '*'),
    @('SB\Content\Paks\~mods\SurvivalProtocolConditions', '*')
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

The scan covers the four SP pak folders. A pak there that is not in the archive (for example an older outfit pak
under another name) loads next to the new one. List what this prints to the player. Delete nothing without the
player's yes.

### 7. Copy into the game folder

```powershell
Copy-Item -LiteralPath "$S\SB" -Destination $G -Recurse -Force
```

### 8. Check every installed file

```powershell
Test-SpAssets $G                                                    # must print: 177 files checked, 0 bad
```

### 9. Report

Tell the player the assets version (the first line of `sbo-assets.lua`), the backup folder, the stale files from
step 6 if any and the result of step 8. Say that Survival Protocol runs and raids do not start without SP's condition
pak `zSBO_SPConditions_P` (see above). The assets load at the next start of Stellar Blade.

## Undo

In a new PowerShell window, set `$G`, `$A` and `$S` again (step 1). Set `$B` by hand to the backup folder from step 5.
Then get the file list again:

```powershell
$list = Get-ChildItem -LiteralPath "$S\SB" -Recurse -File | ForEach-Object { $_.FullName.Substring($S.Length + 1) }
```

With the game closed, copy the backup back over the game folder (skip this if step 5 made no backup):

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
