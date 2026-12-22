@echo off
rem Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
rem SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
rem SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
rem Installs a test release into the game: tools\install-test.bat test-2026-12-12. Without a tag it lists them.
rem See docs/dev/test-releases.md.
setlocal
set PYTHONUTF8=1
py -3 "%~dp0test_release.py" install %*
set CODE=%ERRORLEVEL%
pause
exit /b %CODE%
