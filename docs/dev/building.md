# Building from source

Stellar Blade Online is developed on Linux. The Lua scripts need no build, and the Windows DLL is cross-compiled with
clang-cl. For the design, see [README.md](../README.md#how-stellar-blade-online-works). The tests are listed in
[tests.md](tests.md).

## Toolchain

- Python 3 with numpy. Git. The tests of the character tools also need Pillow. Three tests of the closet tools need
  Blender's Python (`mathutils`). Without them these tests print a `not tested` line.
- Lua 5.4 (`lua5.4`), the version the game's UE4SS embeds, for the Lua tests.
- `prlimit` (util-linux), which caps each Lua test's memory in `tools/install.py`. Without it, as on Windows, the Lua
  tests run with no cap.
- A host C++17 compiler (`c++`) for the native tests. If it can build and run binaries with AddressSanitizer and
  UndefinedBehaviorSanitizer, the native tests use both.
- CMake 3.20 or newer and Ninja.
- clang-cl with [xwin](https://github.com/Jake-Shadle/xwin)'s Windows SDK and MSVC CRT, through a CMake toolchain file:
  `~/.local/share/xwin/clang-cl-msvc.cmake` by default, or the path in the `STELLAR_WINDOWS_TOOLCHAIN` environment
  variable.
- `wine` from a Proton build, for the Wine smoke test only.
- For SBO's `UE4SS.dll` only: what [UE4SS.dll](#ue4ssdll) lists.

The CMake project in `native/` builds one target, `StellarBladeOnline.dll`, with the C++ runtime linked statically, so
there is no runtime DLL to ship.

## tools/install.py

`tools/install.py` runs every check, builds the DLL and copies the mod into
`<game>/SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline`. It refuses while the game runs.

```
python3 tools/install.py [--game <Stellar Blade folder>] [--dry-run] [--ue4ss] [--zip [PATH] | --uninstall | --pak <folder>] [--assets] [--realm-pak <folder>] [--sp-assets <archive or folder> [--sp-tables]] [--sp-pak <folder>]
python3 tools/install.py --auth-local [--game <Stellar Blade folder>] [--dry-run] [--ue4ss] [--pak <folder>]
```

| Option | What it does |
| --- | --- |
| (none) | Runs the tests, builds the DLL and installs the mod |
| `--game <folder>` | The Stellar Blade folder (the default points at one particular Steam library; see `--help`) |
| `--dry-run` | Runs the tests and the build, then says what an install would back up, remove and write, and changes nothing |
| `--zip [PATH]` | Runs the tests and the build, then writes a release zip (by default `build/StellarBladeOnline-<version>.zip`) instead of installing. The zip carries the paks of `assets/sbo` at their game paths (see [Paks in the repository](#paks-in-the-repository)). Needs a clean tree and the paks pulled from Git LFS; no game folder needed |
| `--uninstall` | Backs up SBO's pak files (those of `assets/sbo`, the hall lobby's in `~mods` and the realm's in `~mods/SBORealm`) and the installed folder, then removes them. The SP paks stay. No tests and no build; with `--dry-run` it changes nothing |
| `--assets` | Installs the mod, then copies the paks of `assets/` (SBO's and SP's) to their paths in the game folder, each checked against `assets/manifest.json` (see [Paks in the repository](#paks-in-the-repository)). Not with `--zip` or `--uninstall`. With `--dry-run` it changes nothing |
| `--pak <folder>` | Installs the mod, then copies the hall lobby pak `zSBO_Lobby.pak`, `.ucas` and `.utoc` from the folder into `<game>/SB/Content/Paks/~mods`. With `--dry-run` it changes nothing |
| `--realm-pak <folder>` | Installs the mod, then copies the realm pak `zSBO_Realm_P.pak`, `.ucas` and `.utoc` (built by `tools/realm/realm_pak_build.py`) from the folder into `<game>/SB/Content/Paks/~mods/SBORealm`. A folder without one of the three files is refused before the tests. Not with `--zip` (the zip takes the realm pak of `assets/sbo`) or `--uninstall`. With `--dry-run` it changes nothing |
| `--sp-assets <archive or folder>` | Installs the mod, then the Survival Protocol assets from the archive `tools/sp/assets/pack.py` writes or from a folder with the game's paths (see [Survival Protocol assets](#survival-protocol-assets)). Not with `--zip` or `--uninstall`. With `--dry-run` it changes nothing in the game folder |
| `--sp-tables` | With `--sp-assets`, also copies SP's old game tables pak `RoguelikeMode_P` (14 full SB tables) from a folder that holds it. Left out by default: SBO adds SP's rows itself and refuses rows a table already holds |
| `--sp-pak <folder>` | Installs the mod, then copies SP's condition pak (`zSBO_SPConditions_P.pak`, `.ucas` and `.utoc`: its 39 condition assets, no table, built by `tools/sp/conditions/build.py` into `build/sp-conditions`) from the folder into `<game>/SB/Content/Paks/~mods/SurvivalProtocolConditions`, backing up the files it replaces. Each file must have the sha256 `SP_PAK_SHA256` in `tools/install.py` pins. It backs up and removes the condition-only `RoguelikeMode_P` an older `--sp-pak` put in `~mods` (all three files with the bytes of `SP_OLD_PAK_SHA256`). Any other `RoguelikeMode_P` there stays: it prints that SP's own tables pak must be set aside. Not with `--zip`, `--uninstall` or `--sp-tables`. With `--dry-run` it changes nothing |
| `--auth-local` | Builds the owner's test DLL, whose SBO sign-in goes to `http://127.0.0.1:8787` (see [Local sign-in test build](#local-sign-in-test-build)). Not with `--zip` |
| `--ue4ss` | Installs the mod, then SBO's UE4SS package for the game's build into `<game>/SB/Binaries/Win64` (see [UE4SS](#ue4ss)). Not with `--zip` or `--uninstall`. With `--dry-run` it changes nothing |

Except with `--zip` or `--ue4ss`, the game's UE4SS `Mods` folder must exist. `--assets`, `--pak` and `--realm-pak`
also need `<game>/SB/Content/Paks`. `--ue4ss` needs `<game>/SB/Binaries/Win64/SB-Win64-Shipping.exe`.

A run does these steps in order:

1. runs the Lua tests (`tests/lua/**/*_test.lua`, each with 1 GiB of address space: `LUA_MEMORY`), the Python
   tests (`tests/tools/*_test.py`) and the native tests (`tests/native/**/*_test.cpp`, built and run on this machine
   as `build/host/<its path with _>_test`:
   `tests/native/online/lobby/loading_test.cpp` builds `online_lobby_loading_test` there). It builds
   `tests/native/online/auth/endpoint_test.cpp` a second time with `-DSBO_AUTH_LOCAL`, as
   `online_auth_endpoint_test_SBO_AUTH_LOCAL` (`TWICE` in `install.py`). On Windows it prints the names of the tests in
   `LINUX_ONLY` and leaves them out;
2. configures and builds the DLL in `build/windows` with the clang-cl toolchain, and writes the version
   (`git describe`) into it. It passes `-DSBO_AUTH_LOCAL=OFF`, or `ON` with `--auth-local`, which builds in
   `build/windows-auth-local`;
3. installs, writes a dry-run report, or writes the zip.

An install puts into the mod folder the scripts, `enabled.txt`, `StellarBladeOnline.dll`, `Scripts/version.lua` (the
version) and `install-manifest.txt` (the list of installed files). Before that, it backs up the files it replaces or
removes into `~/SBO-install-backups/<UTC time>/StellarBladeOnline`. The backups go outside the game folder because
UE4SS would load a copy under `Mods`. Backups are never pruned. Files that the previous install shipped and this one
does not are removed. Files the mod writes in game (its logs, status files and settings) are never removed.

`--uninstall` backs up the whole folder (logs and `sbo-settings.txt` included) into the same backup folder, then
removes it. It does not touch a folder without `install-manifest.txt` (one copied from the zip) or a symbolic link. It
never touches saves, `StellarCoopSlot.txt` or `mods.txt`, and it reports a `mods.txt` line that still names
StellarBladeOnline.

`--pak` and `--realm-pak` install a pak built on this PC, for a try before it goes into `assets/`. They run after
`--assets`, so their files replace the repository's. `--pak` refuses a folder that lacks one of its three files before
the tests run. After the mod install, it backs up the `zSBO_Lobby` files it replaces into
`~/SBO-install-backups/<UTC time>/Paks`, creates `~mods` if it is missing, copies the three files, and stops
on the first copy whose SHA-256 differs from its source's. `--uninstall` handles these three files before the mod
folder: it backs them up into their own `Paks` backup folder and removes them. No other file in `~mods` or `LogicMods`
is read, backed up or removed, so other mods' files stay. The Matrix XIII pak `zMXIII_P` is in assets/sbo: `--assets`
installs it, `--uninstall` removes it and the release zip leaves it out. The same goes for Aria's voice
(`zSBO_AriaVoice_P`), Adam's voice (`zSBO_AdamVoice_P`), Lily's voice (`zSBO_LilyVoice_P`), the title music
(`zSBO_Title_P`) and the title movie (`SBO_Title.bk2`) until their origin is written down (`ZIP_LEFT_OUT` in
`install.py`). Without them the talks and Lily's lines show as text and the game's own title plays.

### Paks in the repository

The paks that SBO ships are in `assets/`, stored by Git LFS (see Git LFS in [CONTRIBUTING.md](../../CONTRIBUTING.md)).
`assets/<set>/` holds the game's own paths, so `assets/sbo/SB/Content/Paks/~mods/zSBO_Xion.pak` goes to
`<game>/SB/Content/Paks/~mods/zSBO_Xion.pak`.

| Set | Paks |
| --- | --- |
| `assets/sbo` | `zSBO_Characters_P`, `zSBO_Xion`, `zSBO_Online`, `zSBO_Lobby`, `SBORealm/zSBO_Realm_P`, `SBOAriaVoice/zSBO_AriaVoice_P`, `SBOAdamVoice/zSBO_AdamVoice_P`, `SBOLilyVoice/zSBO_LilyVoice_P`, `zSBO_BikeKit_P` |
| `assets/sp` | `SurvivalProtocolAudio/zSBO_SPAudio_P`, `SurvivalProtocolMusic/SurvivalProtocolMusic_P`, `SurvivalProtocolOutfits/SurvivalProtocolOutfits_P` |

`assets/manifest.json` gives each file's sha256, size and version: the day of the build for SBO's paks, the SP assets
version for SP's. Before it copies or zips anything, `install.py` checks every pak against its line. A file that is
still a Git LFS pointer (a clone without `git lfs pull`) stops it with `run git lfs install then git lfs pull`.
`tests/tools/assets_test.py` checks that every pak under `assets/` has a line and matches it, pulled or not.

`--assets` copies both sets. A file already in the game folder with the same sha256 stays as it is. The files it
replaces are backed up into `~/SBO-install-backups/<UTC time>/Paks`. `--zip` puts the `assets/sbo` set into the
zip at the same paths. `SHA256SUMS.txt` lists them after the mod folder's files, each by its path from the mod folder. `assets/sp` also holds SP's menu icons and
backgrounds, so `--assets` installs every SP asset. Players get the same files from the SP assets archive. SP's `RoguelikeMode_P` is not in `assets/`: SBO adds SP's rows
at run time. SP's condition pak `zSBO_SPConditions_P` is in `assets/sp` (the build that passed the game test of 2026-12-06).
The SP assets archive holds it too. `--sp-pak` copies it alone from a local folder (see
[SP's condition pak](#sps-condition-pak)).

### Survival Protocol assets

The Survival Protocol assets (SP's audio, music, outfit and condition paks, its menu icons and backgrounds) never go
into the release zip. `tools/sp/assets/pack.py` packs them from a local folder with the game's paths into
`build/SBO-SP-Assets-<version>.7z` and its `.sha256`:

```
python3 -I tools/sp/assets/pack.py --version <assets version> --source <folder> [--out <file>]
```

`--source` is required. `assets/sp`, pulled through Git LFS, holds every file the archive needs. A missing folder stops
it with its path. The archive is
the same bytes for the same files. It leaves out SP's old game tables pak `RoguelikeMode_P`: SBO adds SP's rows at
run time. [assets/sp/README.md](../../assets/sp/README.md) says what the archive holds and
how a player installs it by hand.

`--sp-assets` checks the source before the tests run. An archive is unpacked into `build/sp-assets` with 7-Zip first.
Every file under `SB/` must be listed in the stamp `sbo-assets.lua` with its size and sha256. Every listed file must
be there. It prints one line that `RoguelikeMode_P` is left out, unless `--sp-tables` is given. After the mod
install it copies each file whose sha256 differs from the game folder's copy, backs up the files it replaces into
`~/SBO-install-backups/<UTC time>/SP` and checks each copy's sha256. A player's
`survival_protocol_outfits.dekcns.json` is never in the source, so it stays. The icons, the backgrounds and the stamp
go to `Mods/StellarBladeOnline/SurvivalProtocol`, SP's folder beside its progress. `--uninstall` leaves the SP assets.
It keeps that folder and says so. The paks share their paths with SP's own install.

The release zip from `--zip` holds the mod folder with `INSTALL.md`, `LICENSE`, `NOTICE`, `EXCLUDED-PARTIES.md`, a
`CHANGELOG.md` and a `SHA256SUMS.txt` over every other file and the paks. It never holds `sbo-settings.txt`, and it leaves out
`Assets/MotherSphere.png`, which is not covered by the SBO License (an install still copies it). The zip's
`CHANGELOG.md` is generated when the zip is built, from the commits after `051ab509`, the last commit under
GPL-3.0-or-later; the repository's own `CHANGELOG.md` is the one Release Please writes (see [Releases](#releases)).
Commit subjects follow Conventional Commits. The zip's changelog lists the `feat` and `fix` subjects only, newest first,
with their scope; a `!` marks a breaking change.

### SP's condition pak

SP's effect rows load 39 condition assets (`SP_MobAlive`, `SP_Phase_c02` and the like). SBO's own pak
`zSBO_SPConditions_P` holds them, no table. `tools/sp/conditions/build.py` builds it with
[retoc](https://github.com/trumank/retoc):

```
python3 -I tools/sp/conditions/build.py --source <RoguelikeMode_P.utoc> --global <global.utoc>
    [--retoc <retoc.exe>] [--out <folder>] [--work <folder>]
```

- `--source` is SP v0.1.8's `RoguelikeMode_P.utoc`, the condition-only one or SP's full one. Only the 39 assets
  `native/src/online/modes/sp/sp_rows.h` names are taken out of it.
- `--global` is a copy of the game's `global.utoc` with its `.ucas` beside it. It reads no path of the game folder.
- `--retoc` defaults to `retoc` on the PATH. retoc runs from its own folder, where it finds the game's Oodle.
- `--out` defaults to `build/sp-conditions`, `--work` to `build/sp-conditions-work`. Both are git-ignored.

It refuses a source without one of the 39 assets. It checks retoc's listing of the new container, runs `retoc verify`
and reads the container back byte for byte. It prints each file's size and sha256.

retoc writes the chunks in another order on each run. A rebuild therefore gives other `.ucas` and `.utoc` bytes with
the same 39 assets. `SP_PAK_SHA256` in `tools/install.py` pins the one build that passed the game test of 2026-12-06
(made with build 26123051's own `global.utoc`, sha256 `cd59d813...`). `--sp-pak` refuses any other bytes. A new build
needs its own game test and new pins. Then:

```
python3 tools/install.py --sp-pak build/sp-conditions [--dry-run]
```

copies the three files into `<game>/SB/Content/Paks/~mods/SurvivalProtocolConditions` (see `--sp-pak` above). The tested
pak is in git under `assets/sp/` with its lines in `assets/manifest.json`. A new build replaces it only after its own
game test and MotherSphere's yes.

### Local sign-in test build

Every build signs in (`kSignIn` in `native/src/link/protocol.h`). The SBO sign-in of a release talks TLS to
`auth.stellarbladeonline.com` on port 443 (see [SBO sign-in](../online/auth.md)). No setting, file, environment
variable or console command changes that at run time. To test the sign-in against the SBO server running on the
builder's own PC, the CMake option `SBO_AUTH_LOCAL` (off by default) builds a DLL whose sign-in goes to
`http://127.0.0.1:8787`, the port `sbo-api` listens on. Both endpoints are in `kEndpoint` in
`native/src/online/auth/login.h`; `native/src/glue/auth.h` reads nothing else.

```
python3 tools/install.py --auth-local --dry-run
python3 tools/install.py --auth-local
```

The first runs the tests and builds the test DLL in `build/windows-auth-local`. The second also installs it, like any
other build. The test DLL:

- connects to `127.0.0.1` on port 8787 over plain HTTP, without Windows' proxy settings, so the Steam ticket stays on
  this PC;
- adds `X-Forwarded-Proto: https` to each request. The proxy in front of the server sets that header in production;
  without it `sbo-api` answers 400 `https_required`;
- writes `auth: LOCAL TEST BUILD: the SBO sign-in goes to http://127.0.0.1:8787, never to the SBO server` into
  `sbo-link.log` when it loads. `sbo report` lists the line too;
- writes `auth=local <state> ...` in place of `auth=<state> ...` into `sbo-status.txt`, so `sbo status` shows the
  word. `online/auth/auth.lua` reads the line after the word, so the sign-in's notices are those of a release.

The mod checks that a proof's issuer is `https://auth.stellarbladeonline.com`, which `sbo-api` writes wherever it runs.
A released mod checks proofs against the SBO server's keys. It refuses a proof from the local server unless that server
signs with the same key.

The test build never ships. `--zip` refuses `--auth-local`. `tools/release.py` builds a release only through
`install.py --zip`. `tests/tools/auth_local_scan_test.py` fails when a file under `.github/`, a file under `tools/`
other than `install.py` or a file at the repository's root names the option. clang-cl also reads the `CL` and `_CL_`
environment variables. CMake reads `CXXFLAGS` at a first configure. Any of them can define `SBO_AUTH_LOCAL` behind
the option. So every run without `--auth-local`, `--zip` included, reads the built DLL. When it holds
`LOCAL TEST BUILD` or `127.0.0.1` the run stops before the install or the zip. Reinstall without `--auth-local`
before playing with others.

## UE4SS

SBO runs on the official UE4SS v4.0.0 release (https://github.com/UE4SS-RE/RE-UE4SS, tag `v4.0.0`, MIT) with its own
build of `UE4SS.dll`, its own settings and the files of the player's Stellar Blade build. `tools/ue4ss_build.py` builds
the DLL. `tools/ue4ss.py` builds the package:

```
python3 tools/ue4ss_build.py [<work folder>]
python3 tools/ue4ss.py fetch
python3 tools/ue4ss.py zip <SB-Win64-Shipping.exe> <out.zip> [<UE4SS.dll>]
```

`fetch` downloads `UE4SS_v4.0.0.zip` once into `~/.cache/sbo-ue4ss/official-v4.0.0/` and checks its SHA-256 against
the pin in the script. It refuses any other bytes, from the cache or from the download. Nothing in the zip runs on the
build machine: the tool reads it as data.

`zip` writes the package for one executable, with paths under `SB/Binaries/Win64/` to unpack into the Stellar Blade
folder. The package holds:

- SBO's `UE4SS.dll` (see [UE4SS.dll](#ue4ssdll)), from the path given after `<out.zip>` or else from the default
  output of `tools/ue4ss_build.py`;
- the release's `dwmapi.dll` and `ue4ss/` folder, without its `UE4SS.dll`, without its settings file and without the
  three example mods that change the game (CheatManagerEnablerMod, ConsoleCommandsMod and SplitScreenMod). Their
  lines leave `Mods/mods.txt` too. The release's ConsoleEnablerMod stays: it adds F10 and Tilde to the game's console
  keys, where players type the `sbo` commands;
- `ue4ss/UE4SS-settings.ini` from this repository;
- the files of `ue4ss/builds/<TimeDateStamp>-<SizeOfImage>/` for the executable's PE header, without the set's
  `README.md`;
- this repository's `NOTICE` and `LICENSE` as `ue4ss/SBO-NOTICE` and `ue4ss/SBO-LICENSE`.

The zip leaves `Mods/mods.txt` out. Unpacked over a UE4SS install, it would replace the player's list of mods. The
mods that the release's `mods.txt` turns on (BPML_GenericFunctions, BPModLoaderMod, ConsoleEnablerMod and Keybinds)
get an `enabled.txt` instead, so they also start on a game that never had UE4SS.
BPModLoaderMod is the one that loads Blueprint mods from `Content/Paks/LogicMods`.

An executable with no set gets nothing. The tool names the build it read and the builds SBO has files for, then
stops. UE4SS v4.0.0 without the set's `MemberVariableLayout.ini` would write past the end of the game's
FUObjectArray. A missing `UE4SS.dll` or one whose SHA-256 is not the pin also stops it, before the download.

`tools/install.py --ue4ss` installs the same package, with the `UE4SS.dll` at the default output of
`tools/ue4ss_build.py`. Before the tests run, it reads the executable's header, checks that DLL and checks the release
zip, which it downloads when the cache lacks it. An unknown build, a missing or refused DLL or a refused zip stops it
there.
After the mod install, it backs up every file it replaces or removes into
`~/SBO-install-backups/<UTC time>/Win64`. It removes the signature scripts in `ue4ss/UE4SS_Signatures/` that
the package lacks (the 1.3 package's `FText_Constructor.lua`, another build's scripts) and the 1.3 package's
`ue4ss/Changelog.md`. It keeps an existing `Mods/mods.txt` and never touches a mod folder that the package lacks.
`--uninstall` leaves UE4SS in place. An install without `--ue4ss` writes no UE4SS file.

[SBO UE4SS](ue4ss.md) says where each file of the package comes from, its license and how to add the set of a new
Stellar Blade build.

### UE4SS.dll

`tools/ue4ss_build.py` builds SBO's `UE4SS.dll` on Linux: UE4SS tag `v4.0.0` with the patches in `ue4ss/patches/`,
for Windows x64 in the `Game__Shipping__Win64` configuration ([SBO UE4SS](ue4ss.md#ue4ssdll) says what each patch
fixes).
Git does not hold the DLL. The build needs:

- a GitHub login that can read UE4SS-RE's private UEPseudo repository, the `deps/first/Unreal` submodule. The clone
  reads it over https: `gh auth login` sets the credential helper it uses;
- CMake, Ninja, `clang-cl`, `lld-link` and `llvm-ml` from LLVM;
- Rust through rustup, with the `x86_64-pc-windows-msvc` target (`rustup target add x86_64-pc-windows-msvc`);
- the MSVC CRT and Windows SDK that xwin unpacks, in `~/.local/share/xwin` or the folder in `XWIN_DIR`;
- no space in the work folder's path.

The work folder (default `~/.cache/sbo-ue4ss/ue4ss-build`) must be missing or empty. The tool clones the tag with its
submodules into `src/`, stops unless the tag is commit `30afe5ff`, applies the patches in file name order with `git am`,
stops unless that gives commit `95e99202`, then configures and builds the `UE4SS` target into `build-rel/` with the repository's
`cmake/toolchains/xwin-clang-cl-toolchain.cmake`. UE4SS's `CMakeLists.txt` compiles the short hash of that commit into
the DLL: its version information, the first line of its log and the titles of its debugging windows hold it. `git am`
runs without the user's and the system's Git config, with the first patch's author as committer and the author's date as
commit date. A signing key (`commit.gpgsign`) or `am.messageid` would give another commit. Cargo keeps its downloads in
`cargo-home/`. The compiler and Rust flags map the local folders to `src`, `build`, `cargo`, `rustup` and `xwin`.
`/PDBALTPATH:UE4SS.pdb` keeps the PDB's local path out of the DLL. `/Brepro` puts a hash of the DLL in its PE header in
place of the link time. The tool passes these flags through `CFLAGS`, `CXXFLAGS`, `RUSTFLAGS` and `LDFLAGS`: the
toolchain file adds its include flags to them, which `-DCMAKE_CXX_FLAGS` would replace. The build takes about 14
minutes with 5 jobs, the clone included. It ends with the DLL's path and SHA-256 and says whether that is the pin of
`tools/ue4ss.py`. Today it is not: [SBO UE4SS](ue4ss.md#ue4ssdll) says why.

Only the `UE4SS` target is built. The `proxy` target (`dwmapi.dll`) would run `proxy_generator.exe` on the build
machine. No Windows program runs: the package keeps the release's `dwmapi.dll`.

## tools/wine_smoke.py

`tools/wine_smoke.py` builds `StellarBladeOnline.dll` exactly as the installer does, builds `tests/wine/smoke.cpp`, and
loads the DLL under Proton's `wine` in a scratch prefix with no `steam_api64.dll` present. It checks that the DLL
attaches, waits for Steam, answers `sbo_tick` and `sbo_pad` (no pad event, with no window of its own in front),
answers `sbo_pause_close` with 3 (off, as on any exe that is not the game), refuses the
engine, the Night Operation poller, the save name's probe, `saves coop` and same-place enemies (`pilot=refused` in
`sbo-status.txt`, and a refused `sbo fight pilot test`) on an exe that is not the game, takes `sbo fight pilot off`
there, logs `save name: saves=off` once, and logs a clean process exit. It also checks that `ReadProcessMemory` behaves
as the poller needs, that an earlier run's `sbo-status.txt` with `sbo off` in it is gone before Lua can read it, that
the chat files an earlier run left are deleted at start, that a typed line is taken and never
logged, that a request file the worker cannot delete is never run twice, and that the `copy` request's clipboard call
puts a code on the clipboard that another program reads back. It runs wine with no display, so that clipboard stays
inside wine and the desktop's clipboard is never touched.

```
python3 tools/wine_smoke.py [--wine <wine binary>] [--prefix <scratch WINEPREFIX>]
```

It does not touch the game folder or the game's prefix, and it refuses any prefix under a Steam `compatdata` folder.
It keeps the run folder `build/wine/run` afterwards, so you can read its `sbo-link.log`.

## tools/contained.py

`tools/contained.py` is a tester tool. It starts Stellar Blade with SBO and few other mods, so a tester can tell an
SBO bug from another mod's. It is not the SBO launcher. A plain Steam launch stays as it was, with SBO installed as
`tools/install.py` leaves it.

A contained run starts the game on Windows only. On any other system it refuses before it changes anything. On
Windows it does this:

1. It moves every entry of `SB/Content/Paks/~mods` and `SB/Content/Paks/LogicMods` into
   `<game>/SBO-contained/stash`. It leaves the files SBO and SP ship (the paths of `assets/manifest.json`, by exact
   name), Vortex's `vortex.deployment.*.json` and the entries that match a `--keep` pattern. A folder that holds some
   of SBO's or SP's files stays: its other entries move. SP's old tables pak `RoguelikeMode_P` moves too.
2. It saves `ue4ss/Mods/mods.txt` and `mods.json`, then turns off every UE4SS mod but SBO, the UE4SS built-ins and
   `--keep-mod`. The `enabled.txt` of each mod it turns off moves into the stash. It never turns a mod on: a built-in
   such as `ConsoleCommandsMod` stays on or off as the player set it.
3. It starts the game with `steam://rungameid/3489700`, waits until the game exits, then puts everything back.

It leaves `SB/Binaries/Win64` alone (UE4SS and any dll loader of another mod), as well as paks placed directly in
`SB/Content/Paks` and `Engine.ini`. Those are not contained.

```
python tools/contained.py [--game FOLDER] [--keep PATTERN]... [--keep-mod NAME]... [--dry-run]
python tools/contained.py --restore [--game FOLDER] [--dry-run]
```

`--game` defaults to `C:\Program Files (x86)\Steam\steamapps\common\StellarBlade` on Windows. Elsewhere there is no
default: `--dry-run` and `--restore` run there with `--game` only. Started with `pythonw`, the tool adds its output to
`~/SBO-contained.log` under a dated line and shows a message box only when the tester has something to do. A game
that does not start within 300 s ends the run with the setup back. A game Steam starts after that is not contained.

### Restore

The tool puts everything back when the game exits. After an error it does the same at once if the game does not run.
After Ctrl+C, a kill or a crash, close the game, then run the command the tool printed. It has this form:

```
"<python>" "<repository>/tools/contained.py" --restore --game "<game folder>"
```

A restore never replaces an entry that is back in place, for example a mod that Vortex deployed again during the
run. The stashed copy stays in the stash. The tool lists both copies with their full paths under "Both exist". A
`mods.txt` or `mods.json` changed during the run is moved to `SBO-contained/changed`. Keep the copy you want, delete
the other, then run `--restore` again. An entry that cannot be moved back, such as a file another program holds
open, stays in the stash under "Could not move back". The other entries still go back. Close that program, then run
`--restore` again. Until everything is back, `SBO-contained/state.json` stays, `--restore` exits
with an error and a new contained run refuses to start.

`SBO-contained.lock`, beside `SBO-contained`, lets one run or `--restore` go on at a time. It holds the process id
and the start time of its run, which the tool shows when it refuses. A run that was killed leaves it behind. When no
run is going on, delete it, then run `--restore`.

`tests/tools/contained_test.py` checks the tool on a fake game folder ([Tests](tests.md#python-tests)).

## Reproducible build

The same commit, built through `tools/install.py` with clang-cl 23.1.3 and xwin's Windows SDK 10.0.26100 and MSVC CRT
14.44.35220 (linked statically), gives the same `StellarBladeOnline.dll` bytes from any checkout. The build uses
`/Brepro` and maps the checkout path to a fixed prefix. `tools/install.py` writes the `git describe` output into the
DLL; a plain CMake build writes `dev`.

The release zip is reproducible too: the same commit gives the same zip, with every entry dated from the commit and in
sorted order. Anyone with the repository can rebuild a release and compare its `SHA256SUMS.txt` (see
[INSTALL.md: Check the files](../../INSTALL.md#check-the-files)).

## Releases

`.github/workflows/release-please.yml` runs [Release Please](https://github.com/googleapis/release-please) on each
push to `main`. It keeps a release pull request open that bumps `version.txt` and `.release-please-manifest.json`
and adds the `feat`, `fix`, `perf` and `revert` commits since the last release to `CHANGELOG.md`. A `feat` commit
raises the minor version and a `fix` the patch version. On 0.x a `!` raises the minor version too, set by
`bump-minor-pre-major` in `release-please-config.json`. For 1.0.0, push a commit to `main` whose message ends with
the footer `Release-As: 1.0.0`.

Before step 1, copy the SBO server's current key into the mod (see [SBO sign-in](../online/auth.md)). Read
`https://auth.stellarbladeonline.com/.well-known/jwks.json`: the first key of `keys` is the current one. During a key
change the previous key follows it. Copy that key's `kid`, `x` and `y` into `kFallbackKid`, `kFallbackX` and
`kFallbackY` in `native/src/online/auth/keys.h`, then commit it to `dev`. These are public values. The mod checks proofs
with the keys of the JWKS it fetches at each sign-in. It uses this built-in key only while no JWKS fetch of that game
run gave a key, so a leaked key the server took out of its JWKS stops working at each player's next sign-in. While the
slot is empty, a sign-in whose JWKS fetch fails cannot check its own proof: it counts as no answer from the server, so
public play stays closed.

A release goes through these steps, in order:

1. Merge `dev` into `main` and push `main`. Release Please opens or updates the release pull request.
2. Read the release pull request. Its body becomes the GitHub release notes, and so the Nexus changelog. Its
   `CHANGELOG.md` entry only goes into the file in the repository. Each push to `main` rebuilds the pull request and its
   branch, which drops any edit made to them, so make edits last, right before step 3. Edit the body, keeping the two
   `---` lines and the `## [<version>]` heading: Release Please reads the notes back from between them at the merge.
   Then push a commit to the `release-please--branches--main` branch that changes `CHANGELOG.md` the same way. In the
   same commit, update these lines, which Release Please does not change: the version in `README.md` (Install, Status
   and Requirements) and `docs/features.md` (Status), and the game build in `INSTALL.md` (Update) when it changes.
3. Merge the release pull request. Release Please tags the merge commit `v<version>` and creates the GitHub release.
   The workflow turns that release back into a draft at once and names it `Stellar Blade Online <version>`, because
   its zip does not exist yet: the DLL needs the local clang-cl and xwin toolchain.
4. On the build machine, fetch the tag (`git fetch --tags`) and run `python3 tools/release.py v0.8.0`. It builds the
   zip at that tag in a temporary worktree, uploads it to the draft release, checks the uploaded file and publishes
   the release. `--help` lists the options that run one step alone or reuse a zip, and `--dry-run` prints what each
   step would do and calls nothing. The zip (and Nexus) carries the paks of `assets/sbo` at the tag, so this clone
   needs them pulled from Git LFS (`git lfs pull`). The script never contacts Nexus Mods. Notes written by hand can
   also go on the draft at this point, before the script publishes it: `gh release edit v0.8.0 --notes-file notes.md`.
   Each release carries the SP assets archive too, so run `tools/release.py v0.8.0 --only build upload` instead. Pack
   the archive again when the SP assets changed (see [Survival Protocol assets](#survival-protocol-assets)), else
   take the last one. Put it on the draft with
   `gh release upload v0.8.0 build/SBO-SP-Assets-<assets version>.7z build/SBO-SP-Assets-<assets version>.7z.sha256`.
   Then run `tools/release.py v0.8.0 --only publish`.
5. Publishing the release starts `.github/workflows/nexus-upload.yml`. Its job runs for `v*` tags only, so a
   [test release](test-releases.md) never goes to Nexus. It downloads `StellarBladeOnline-<tag>.zip` from
   the release and sends it to Nexus Mods as a new version of the mod's main file: the release title becomes the file's
   name, the notes its changelog and the tag without its `v` the version. The previous version is archived and the
   mod page takes the new version number. The workflow sends the zip only. Upload the SP assets archive on Nexus
   Mods by hand, as an optional file of the mod, when it changed. `tools/release.py` publishes with the `gh` login's
   own token, which is what starts the workflow. A release published with the workflow's `GITHUB_TOKEN` starts no
   workflow, so Release Please's own release in step 3 sends nothing.
6. Merge `main` back into `dev`, so `dev` gets the new `version.txt`, `CHANGELOG.md` and manifest and has the tag in
   its history.

`nexus-upload.yml` reads three settings. The API key is a secret of the `release` environment (Settings,
Environments), not of the repository. Only the `v*` tags and `main` may run a job in that environment. Each run waits
for MotherSphere's approval before it can read the key, so a collaborator's workflow cannot read it. The two IDs are
repository variables (Settings, Secrets and variables, Actions).

| Setting | Kind | Value |
|---|---|---|
| `NEXUSMODS_API_KEY` | secret of the `release` environment | an API key from nexusmods.com/settings/api-keys |
| `NEXUS_MOD_ID` | variable | `33517924781995`, the mod's API ID |
| `NEXUS_FILE_ID` | variable | `8255901`, the main file's API ID |

The two Nexus IDs are API IDs: neither is the number in the mod page's URL, and the file's `uid` on the page is not
its API ID either. Both were checked on 2026-11-03 with `GET /v3/mod-files/8255901` and
`GET /v3/mods/33517924781995/files`.

Release Please opens its pull request with the workflow's `GITHUB_TOKEN`. In Settings, Actions, General, Workflow
permissions, tick "Allow GitHub Actions to create and approve pull requests". The default permission can stay
read-only: `release-please.yml` asks for `contents: write` and `pull-requests: write` itself.

To send a release to Nexus again (a key set later, a run that failed before the upload), run "Nexus Mods upload" from
the Actions tab with the release's tag. Check Nexus first: each run adds a new version of the file and archives the
previous one. If the version is already there and only the changelog failed, add the changelog by hand instead.

### Commit order

Release Please reads the history of `main` newest first, in commit date order, and stops at the last release commit.
A commit that is not in that release but has an older commit date is skipped: it reaches neither the changelog nor
the version bump. Two cases lead there:

- a branch whose commits were made before the last release and merged after it. Rebase it with
  `git rebase --force-rebase dev` right before merging it, which gives its commits new commit dates even when `dev`
  has not moved;
- commits merged into `dev` while a release pull request is open. Merge nothing into `dev` between steps 1 and 3.

A commit already on `dev` cannot be fixed this way. Write its entry by hand in step 2.

The first release after `v0.7.5` has this problem: 43 of the 65 `feat` and `fix` commits in `v0.7.5..dev` have commit
dates before the `v0.7.5` commit (`bef1a8d`), so its pull request leaves them out. Later `feat` commits still make
it 0.8.0, but write its notes by hand in step 2.

## Repository layout

```
mod/StellarBladeOnline/            the UE4SS mod folder
  enabled.txt               makes UE4SS start the mod
  Assets/                   MotherSphere.png, the guide's art by timediffer24 (not covered by the SBO License)
  Scripts/                  the Lua side (see dev/architecture.md); category folders group the modules
    main.lua                the entry UE4SS runs: the state table M, the module list, the runtime's steps in order
    main/                   the runtime every module plugs into: boot, base, the module loader, sbo ui and sbo off,
                            the UI's build order, input, the frame loop, the 250 ms loop, the key binds
    core/                   helpers that read no module: the files shared with the native part, settings, keys,
                            UE4SS helpers, EVE and her world, the display actors, text lines, the row batches' flow
    ui/kit/                 the on-screen kit, the SBO menu and its model, the guide, notices, the pause menu's
                            Online tab, sbo guide and sbo keys
    ui/text.lua             the text tables' entry: each language's words from ui/text/<language>.lua
    ui/text/                one file per language, the guide's words, the game language's culture pick
    online/                 what the link shares or runs between players:
      session/              hosting and joining, the chat, the code box, the camp booths, the Sessions and Create a
                            session screens
      lobby/                the SBO lobby, its hall maps' rows, the arrival's hold, its screens, sbo match and sbo
      partner/              the ghost: capture, the drawn model, its HUD marker, the crash sentinel
      group/                group play: the revive, the follow, the teleport screen's tabs
      saves/                the coop saves and their question, sbo shortcut
      photo/                the synced photo mode's pause setting
      modes/nightop/        Night Operation: the probe, the run, its waves, shop and challenges, the recruiter
      modes/race/           Doro races: the run, the track model, the Doro look, the driving, its HUD in ui/, races
                            in a match in match/ (the round, its model, the official tracks)
    fight/
      enemies/              shared enemies: sbo fight and their notices
      bosses/               the cut model viewer (sbo leviathan and six more); sbo lion, gardener fight, tendril
                            fight; lion_rows.lua, the Lua list of the lion, gardener, tendril, bolt and shop rows
      gunmode/              gun mode: the NIKKE rifle in EVE's hands, sbo gun (parked while it is rebuilt)
    world/
      maps/matrix13/        the cut Matrix XIII area, by place then quest: level/ (sbo mxiii's travel, rows,
                            boss_rows.lua, ladders, bosses, drone light), quest/ ("On Time" and its words, the talk
                            player subtitles.lua), talks/ (the talks' lines, one file per talk or zone), culture.lua,
                            words.lua and text/ (the words in the 21 languages past English and French, generated)
      objects/              shared world: sbo world
      daynight/             the day and night cycle
    story/
      together/             story together's sbo scenes, the story dump (snapshot.lua, see story-dump.md)
      quests/               shared quests: sbo quests
      scenes/               sbo scene and sbo lines
    vehicles/bike/          the bike: the ride, its riding model and its own copy of the races' drive, the parked
                            bike, the fetch, the other players' bikes
    eve/                    sbo chainspin, wear, emote, fly, slowmo and glide; chainspin_rows.lua
    cutmenus/               the cut menus: sbo devmenu, devinfo and gift (the cut mailbox)
    closet/                 Stellar Closet: sbo closet, its menu and the CNS pack catalogue
native/                     the DLL (CMake)
  CMakeLists.txt
  src/                      platform-free headers, tested on the build machine; glue/ is the Windows side
    glue/                   steam.cpp, version.rc and tick.cpp, the one translation unit that includes every part
    glue/tick/              worker.inc and status.inc; <part>_shared.inc, what other modules' parts read of a part
    game/                   memory.h and the headers that more than one module reads
    link/                   the Steam link: core.h with its member functions in core/, protocol.h and the rest
    rows/                   the row engine every batch shares, the batch flow and the Shock Bolt's list grower
    ui/                     the controller's events and the pause menu's Online tab
    <module path>/          one folder per module with native code, at its Lua path (online/lobby/, eve/...): the
                            headers no other module reads, its row tables, its <part>_game.inc and <part>_worker.inc
tests/
  lua/                      Lua tests, in the scripts' folders, with each module's off_test.lua
  native/                   C++ tests of the platform-free headers, in their folders
  tools/                    Python tests of tools/; modules_test.py, the rules that keep the modules apart
  wine/smoke.cpp            the Wine smoke test's program
data/
  mxiii-climb.json          the editor's ladders, ledges and ropes of Matrix XIII, read by tools/mxiii_climb.py
  mxiii-world.json          Matrix XIII's world rows, the one source of tools/mxiii_rows.py
  sbo-lobby.json            the five hall lobby maps, the one source of tools/sbo_lobby_rows.py
  teamshop/                 one file per team member: their ID ranges and team shop items, the one source of
                            tools/teamshop_rows.py
tools/
  compat/                   cns_coop_saves.py lets the CNS outfit mod see the unlocks on the coop saves (see
                            tools/compat/README.md)
  contained.py              a tester tool: a Windows run of the game with SBO and few other mods, then the setup
                            back (see tools/contained.py)
  gunmode/                  the Blender and Unreal scripts that made an earlier gun mode build's standing rifle set;
                            rebuild/ holds the Windows scripts that build the rifle layer's test pak and send test input
  install.py                checks, build, install, uninstall, release zip
  mxiii_climb.py            places Matrix XIII's ladders on the editor's in data/mxiii-world.json, and checks them
  mxiii_rows.py             writes native/src/world/maps/matrix13/mxiii_rows.h and world/maps/matrix13/level/rows.lua
                            from data/mxiii-world.json
  online_items.py           writes the server's items file of the Online save (SBO_ONLINE_ITEMS) from SB's own
                            ItemTable in this PC's paks, to ~/.config/sbo/online-items.txt (never committed): row
                            name, MaxAmount and the Id the relay shows in an outfit
  port/                     addresses.py lists the game addresses native/src uses; make_signatures.py writes a
                            byte signature for each into signatures.json (one entry per address with what Ghidra
                            shows there) and for UE4SS's signature targets into ue4ss.json; find.py finds them in
                            another build and prints the UE4SS signature scripts (see porting.md, ue4ss.md)
  release.py                builds a tagged release's zip, attaches it and publishes the release (see Releases)
  save_guard.py             save backups and the manual coop slot
  save_read.py              every value of a .sav file, and the values two saves differ in (see story-dump.md)
  sbo_lobby_rows.py         writes online/lobby/sbo_maps.lua and native/src/online/lobby/halls_rows.h from
                            data/sbo-lobby.json
  story_lines.py            a save's story lines, their digest, and a save against an in-game dump (see story-dump.md)
  test_release.py           cuts and installs test releases of test-prs (see test-releases.md); cut-test.bat and
                            install-test.bat start it on Windows
  teamshop_rows.py          writes native/src/world/teamshop/teamshop_rows.h and world/teamshop/rows.lua from
                            data/teamshop/
  ue4ss.py                  fetches the pinned UE4SS v4.0.0 release zip and assembles SBO's UE4SS package for one
                            Stellar Blade build (see UE4SS)
  ue4ss_build.py            builds SBO's UE4SS.dll: tag v4.0.0 with the patches in ue4ss/patches/ (see UE4SS.dll)
  windows-clang-cl.cmake    the CMake toolchain of a build on Windows, set by cut-test.bat
  wine_smoke.py             loads the DLL under Wine
ue4ss/
  UE4SS-settings.ini        SBO's UE4SS settings, the v4.0.0 release file with SBO's values
  builds/<stamp>-<size>/    the UE4SS files of one Stellar Blade build, named after its executable's PE header
  patches/                  the patches that tools/ue4ss_build.py applies to UE4SS v4.0.0 for SBO's UE4SS.dll
.github/workflows/
  release-please.yml        the release pull request, the tag and the draft release (see Releases)
  nexus-upload.yml          sends a published release's zip to Nexus Mods
docs/                       this documentation
INSTALL.md                  the player install guide (shipped in the release zip)
LICENSE                     SBO License 1.0 (shipped in the release zip)
NOTICE                      credits and the parts under other terms (shipped in the release zip)
EXCLUDED-PARTIES.md         the parties the SBO License excludes, version by version (shipped in the release zip)
CONTRIBUTING.md             the license of contributions
release-please-config.json  Release Please's settings
.release-please-manifest.json
                            the last released version, read and bumped by Release Please
version.txt                 the last released version, bumped by Release Please
```

[Structure](structure.md) gives the rules that keep the modules apart and the steps to add one. Forks that change files
from before the November 2026 restructure find each old path in the migration note, [Migration](migration.md).

### Native sources

Platform-free headers, tested on the build machine:

| File | Contents |
| --- | --- |
| `link/core.h` | The Steam link's logic: lobby, invites, join codes, members, the host's approval, handshake, liveness, status, channels 1 and 2, chat and vitals. The class `Link` keeps its tuning constants, its data members and `join_refusal` there; its member functions are in `link/core/`, one file per concern (`tick.inc`, `members.inc`, `match.inc`, `channels.inc`, `lines.inc`, `status.inc`, `approvals.inc`, `messages.inc`, `lobby.inc`, `list.inc`, `requests.inc`), included inside the class |
| `link/steam.h`, `link/journal.h`, `link/pose_cap.h`, `link/peer.h` | What the link reads of Steamworks 1.59 and its flat API loader; the link's numbered events; the adaptive pose rate (`PoseCap`); a member as the link holds her |
| `link/protocol.h` | The link's text protocol, the join code's encoding and the requests Lua sends |
| `game/core.h` | The pose path's limits, one part, one effect slot, hex addresses |
| `game/table.h` | The component table, the mesh path rule and the display file |
| `game/partner/engine.h` | Engine memory reads and writes, and the build pin |
| `game/codec.h` | The pose's wire format: keyframes and deltas |
| `game/stream.h` | The loopback's delay line, the receiving clock and interpolation |
| `game/events.h` | When the ghost's features may call the game, a pose's events, the sender's `Outbox` and asset keys, the SBA lines |
| `online/partner/record.h` | The recording, its check and its replay |
| `online/modes/nightop/probe.h` | The `sbo no` poller's reads, lines and verdict |
| `online/modes/nightop/roxanne.h` | Roxanne's Night Operation choices and Lily's signal choice: a choice list's entry in SB's select cache pointed at rows of ours followed by the list's own, and put back; the checks and the `roxanne=` and `lily=` lines |
| `online/modes/nightop/shop_ui.h` | The Night Operation shop in SB's own shop screen: the guard, the answer word, the `nightshop=` line and the log lines |
| `world/teamshop/shop_ui.h` | The team shop in SB's own shop screen, open only: the guard, the answer word, the `teamshopui=` line and the log lines |
| `rows/rows.h` | The row engine of the sixteen batches: the tables they write (`kTables`, its first 25 described by a generator outside the repository), the build of each row and its AddRow call, the read-back, the answer word, the `lion=`, `gardener=`, `tendril=`, `bolt=`, `mxiii=`, `shop=`, `signal=`, `mxspawn=`, `mxenv=`, `mxupper=`, `mxmiddle=`, `mxlower=`, `mxnames=`, `mxlily=`, `mxrecords=` and `halls=` lines and the log lines; one line per batch word naming the header that holds it |
| `fight/bosses/lion_rows.h`, `eve/bolt_rows.h`, `online/modes/nightop/shop_rows.h` | Batches written by that generator: `sbo lion`'s 237 (the Lion's 222, the cut stimpacks' 4 and the cut Tachy ChainSpin's 11), `sbo gardener fight`'s 13, `sbo tendril fight`'s 107; the cut Shock Bolt's 4; the Night Operation shop screen's 6 |
| `world/maps/matrix13/signal_rows.h` | Lily's signal's 24 quest rows and 1 shipped choice row patched in place, written by hand |
| `world/maps/matrix13/mxiii_rows.h` | Matrix XIII's nine batches (`mxiii` 75 rows, `mxspawn` 51, `mxenv` 172, `mxupper` 168, `mxmiddle` 106, `mxlower` 105, `mxlily` 6, `mxnames` 11, `mxrecords` 100), written by `tools/mxiii_rows.py` from `data/mxiii-world.json`: do not edit it by hand |
| `online/lobby/halls_rows.h` | The SBO hall lobbies' `halls` batch: 5 WorldTable rows, 5 ZoneTable rows, then 171 ZoneEnvSpawnTable rows, one per kept seat but the 2 camp seats, written by `tools/sbo_lobby_rows.py` from `data/sbo-lobby.json`: do not edit it by hand |
| `world/teamshop/teamshop_rows.h` | The team shop's `teamshop` batch: one ItemTable row per team item, one ShopItemTable row `<alias>_Buy` that sells it for gold, then the ShopTable row `SBOTeam_Shop` that lists them, written by `tools/teamshop_rows.py` from `data/teamshop/`: do not edit it by hand |
| `rows/shock.h` | The Shock Bolt's two lists grown in place once its bolt rows are in: the fire commands at the end of EVE's two gun stances' `CommandArray` and `Bullet_Shock` at the end of the const ammo list and the slot manager's list; the checks, the answer word, the `shock=` line and the log line |
| `online/saves/watch.h` | The save watcher |
| `game/slot.h` | The entered slot's read, the marker's grammar, the save file name's lookup and switch, the probe and the `slot=` line |
| `game/twins.h` | The coop save copies, their manifest and backup, the export to a save of the player's with its scan for the mod's items and Matrix XIII, and the `saves` requests |
| `game/shortcut.h` | `sbo shortcut`: the cut Load Shortcut menu's 16 paths, the read of each save's map, camp and date, and the lines |
| `game/rotation.h` | The SBO lobby's copies before each save: the rotation folder's names, the keep-10 drop, the save queue's fall |
| `game/sbo_record.h` | The SBO session record beside each coop save: its text, its write with backup and read-back, `NewGameCreateTime` |
| `game/shortcut_load.h` | `sbo shortcut load`: the 15 files' CRC-32 pin, the GVAS walk that drops `SBAchievement` and six gears, the EVAS wrap, the check and the log line |
| `game/fight/sync.h` | The shared enemies' host and guest rules, and channel 2's text |
| `fight/enemies/engine.h` | The shared enemies' side inside the game (`Engine`), and the vitals read for the partner card. The class holds the declarations; the bodies are in `fight/enemies/engine_run.h` (settings, arming, the turn), `engine_read.h` (reads of the game), `engine_write.h` (stat writes, crowd controls, captures), `engine_pilot.h` (same-place enemies), `engine_spawns.h` (same spawns, extra enemies), `engine_bosses.h` (shared bosses), `engine_trial.h` (the solo boss trial) and `engine_lines.h` (her lines) |
| `game/types.h` | The types around `Engine`: the pair table, the job, its counts and snapshot, the logic actors, the ring queues |
| `fight/enemies/worker.h` | `Mail` between the logic thread, the game thread and the worker, and the worker's side of the shared fight |
| `game/quests/sync.h` | The shared quests' line format, the quest table built from the game's tables, and the host's and the guest's rules |
| `game/quests/engine.h` | The shared quests' side on the game's quest data (reads, guards and calls), and the worker's side |
| `story/quests/own.h` | Lily's signal's two quests in the quest unit: the read, the request words, the acquire by ID, a fixed group's first task's Complete, the answer word and the `signalquest=` line |
| `fight/enemies/push.h` | Enemies at her ghost: SB's step out of a shown ghost's body, the ghost's body from the drawn root, the frame's gates and SB's rule of who moves |
| `game/pilot.h` | Same-place enemies: `SBE` and the show lines, an enemy's samples, the drawn copy's states, the owner's capture and the drawn side's writes and Show replay |
| `game/spawn_sync.h` | Same spawns: the rows that take part, each side's epoch, the host's and the guest's rounds, extra enemies' keys, and the spawn filter's blocked keys and table |
| `online/photo/photo_freeze.h` | The synced photo mode's pause |
| `online/photo/pose_hair.h` | A pack ponytail in a photo mode pose: its cloth points counted against SB's stored ones, SB's own switch that draws it without cloth |
| `eve/debug_keys.h` | `sbo fly` and `sbo slowmo`: the lookup of SB's two developer gates in its settings map and the passes that set them and put them back; the level flight's hold of the flight key |
| `cutmenus/items.h` | `sbo gift`'s inventory read: how many of one item EVE carries, through `ReadProcessMemory` along SB's item bucket manager and its hash sets |
| `online/modes/fishing/fishing.h` | The fishing tournament's read of SB's fishing log book: each fish's catch count, through `ReadProcessMemory` along SB's logic actor map and the book's hash set |
| `ui/pad.h` | The controller's events for the SBO menu, the game's controller key events as one read (`PadKeys`), Slate's handler slots and which XInput slots each read asks |
| `game/memory.h` | The game image's base and globals block, `plausible()` and `get()` |
| `game/travel.h` | The follow's fast travel request, its guard, its calls and the warp watch |
| `online/group/region_tabs.h` | The teleport screen's extra tabs: the slot, the calls and offsets, the record list's layout and append |
| `online/lobby/loading.h` | The SBO lobby arrival's black: the game's UI manager and its list of timed loading screens, and the lift that sets their lifetime to 0 |
| `game/sbo.h` | The SBO lobby: the Join slot and the action's offsets, SB's save manager and its queue, the Join match, the session record's states, the why words and the `sbo=` line |
| `game/camp_text.h` | Matrix XIII's camp names: the 12 entries added to the live `StringTable_UI`, the calls and offsets, the language pick, when a pass is due and the `camptext=` and `recordtext=` status lines |
| `game/record_text.h` | The 25 records' words for the `mxrecords` batch: the 50 entries added to the live `StringTable_Records` |
| `game/camps.h` | The camps the save has activated, as SB's own camp list builds them, and the camp EVE respawns at: the calls and offsets, the guard, when to read and the `activated=` status line |
| `game/dev_panels.h` | `sbo devinfo`: the guard, the plan that opens one of SB's two read-only developer panels (the quest debugger, the player info) and closes the other, and their logic types and names |
| `game/anim.h` | `sbo emote`'s native clips: which clip paths pass, the path as the game's string, the call's arguments, the custom animation slot as read, our EVE and the check that she is still the object played on, what each frame does, and the track of the last play (its answer, the watch, the stop) with its log lines |
| `game/keep.h` | The keep: the object paths Lua lists in `sbo-keep.txt` (at most 512, each under `/Game/`, `/Engine/` or `/SkyCreatorPlugin/`), each asked once of SB's async loader, and the `keep=` status word |
| `game/theater.h` | SB's theater for Lua: whether SB's theater manager plays a theater and the name of its sequence, read every 100 ms the way SB's widgets read them, and the `theater=` status word |
| `link/pak_list.h` | The `.pak` mods a game loads beyond the base game, as a count and a hash and as mod containers by name; the CNS packs, their outfits and the assets they declare; the assets a mod's `.utoc` indexes and those of the mods both players have |

The Windows side:

| File | Contents |
| --- | --- |
| `glue/steam.cpp` | Steam callbacks, the worker thread, files and fault containment |
| `glue/version.rc` | The DLL's version resource: the release (`git describe`) and "SBO License 1.0 or later" |
| `glue/tick.cpp`, `glue/tick.h` | `sbo_tick`, and the worker's side of the pose path: what is sent and received, the files shared with Lua; `sbo_pad` and its XInput reads; the spawn filter's slot swap and hook; the Lion's, the Gardener's and the Tendril's rows through the game's AddRow (`rows/rows_game.inc`); SB's developer gates and the level flight's slot swap and hook in the player controller's input pass (`eve/debug_game.inc`); `sbo emote`'s clips through SB's custom animation play and stop (`eve/anim_game.inc`); `sbo shortcut`'s reads through the game's file manager, and the one file a load keeps (`online/saves/shortcut_game.inc`); `sbo gift`'s inventory read on the worker (`cutmenus/items_worker.inc`); the read of the camps the save has activated (`online/group/camps_game.inc`); Matrix XIII's camp names (`world/maps/matrix13/camp_text_game.inc`); the teleport screen's slot swap and hook (`online/group/region_tabs_worker.inc`); the SBO lobby's Join slot swap and hook, and the copies of the coop saves before each game save, from SB's save queue to the rotation folder (`online/lobby/sbo_game.inc`, `online/lobby/sbo_worker.inc`); the lift of the SBO lobby arrival's black (`online/lobby/loading_game.inc`, `online/lobby/loading_worker.inc`). `tick.cpp` is one translation unit made of the parts, in order: each module's `<part>_game.inc` and `<part>_worker.inc` in its own folder, `glue/tick/worker.inc` and `glue/tick/status.inc`. `*_game.inc` run on the game thread (or SB's logic thread), `*_worker.inc` on our worker. What another module's part reads of a part is in `glue/tick/<part>_shared.inc`, which `tick.cpp` includes right before that part. The DLL has no load isolation like the Lua modules' (see [Structure](structure.md)): a part's game calls run under its own SEH latch (64 `__try` blocks, 36 `*_faulted` flags): a fault there turns that feature off for the run |
| `glue/clipboard.h` | The `copy` request's clipboard call, also built into the Wine smoke test |
