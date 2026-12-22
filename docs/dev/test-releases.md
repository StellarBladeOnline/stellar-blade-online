# Test releases

A test release is one build of `test-prs` that every tester installs. `test-prs` is `dev` with the open pull request
branches merged in. It never gets a pull request. Work goes on there while a test release stays as it was built.

Each one has:

- a tag on the commit it was built from: `test-2026-12-12`, then `test-2026-12-12-2` for the second one that day. A test
  tag is never moved or used twice;
- a draft GitHub release on that tag. Only people with write access see a draft. The tag and the code are public;
- one zip on the release: the mod, its DLL, and every pak of `assets/` (SBO's and Survival Protocol's). It is not a
  player release;
- the tag as the mod's version. Find a session lists only sessions of the same version.

A draft starts no workflow. `nexus-upload.yml` also skips every tag that does not start with `v`.

## Install one

You need Python 3.11 or newer, the [GitHub CLI](https://cli.github.com) signed in (`gh auth login`) with write access to this
repository, and SBO's UE4SS in the game (see [INSTALL.md](../../INSTALL.md)). Close the game first.

```
python3 tools/test_release.py install                      lists the test releases
python3 tools/test_release.py install test-2026-12-12 [--game <Stellar Blade folder>] [--dry-run]
```

On Windows: `tools\install-test.bat test-2026-12-12`. Without `--game` it takes Steam's default folder.

It downloads the zip into `build/test-releases`, checks its SHA-256 with GitHub's and installs it. Nothing is built. It
backs up the files it replaces into `~/SBO-install-backups`. Saves, settings, SP's progress and `mods.txt` stay. An older
tag goes back to that build.

Compare three things of its output with the other testers:

- the last line: the tag and the zip's SHA-256;
- the SHA-256 of `UE4SS.dll`, which the zip does not hold;
- any line `Not part of`: a pak of another SBO build that is still in `~mods`. Move it away.

## Cut one

1. Merge the branches to test into `test-prs` and push it. Your checkout must be at `origin/test-prs`, clean, with the
   paks pulled (`git lfs pull`).
2. Run `python3 tools/test_release.py cut --test "What to test"`, or `tools\cut-test.bat --test "What to test"` on
   Windows. With `--dry-run` it stops after the zip and sends nothing.

It runs the tests, builds the DLL, writes the zip, pushes the tag, makes the draft release and checks the uploaded zip.
The notes name the commit and the open pull requests in it. The Linux toolchain is the one of
[building.md](building.md#toolchain). `cut-test.bat` finds Visual Studio's C++ and CMake parts itself and needs LLVM in
`C:\Program Files\LLVM` and Lua 5.4 on the PATH. On Windows the tests in `LINUX_ONLY` of `tools/install.py` do not run:
it prints their names.

If the push or the upload fails, run the cut again: it makes the next free tag of that day.
