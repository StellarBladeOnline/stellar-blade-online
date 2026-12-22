@echo off
rem Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
rem SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
rem SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
rem Cuts a test release of test-prs on Windows. Needs Visual Studio with its C++ and CMake parts, LLVM, Lua 5.4 and gh.
rem tools\cut-test.bat --dry-run builds the zip and sends nothing. See docs/dev/test-releases.md.
setlocal
set PYTHONUTF8=1
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
set "VS="
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VS=%%i"
if not defined VS (echo No Visual Studio with the C++ tools& goto failed)
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" >nul || goto failed
set "CMAKE=%VS%\Common7\IDE\CommonExtensions\Microsoft\CMake"
rem The tests call Lua lua5.4. Its Windows packages name it lua.exe.
set "HOST=%~dp0..\build\host-bin"
if not exist "%HOST%" mkdir "%HOST%"
set "LUA="
for /f "delims=" %%i in ('where lua5.4 2^>nul ^|^| where lua 2^>nul') do if not defined LUA set "LUA=%%i"
if not defined LUA (echo No Lua 5.4 on the PATH& goto failed)
copy /y "%LUA%" "%HOST%\lua5.4.exe" >nul || goto failed
rem Some tests list files with Unix's find. Git for Windows has it; Windows has another find.
set "UNIX="
for /f "delims=" %%i in ('git --exec-path') do set "UNIX=%%~fi\..\..\..\usr\bin"
if not exist "%UNIX%\find.exe" (echo No Git for Windows on the PATH& goto failed)
set "PATH=%HOST%;%UNIX%;%ProgramFiles%\LLVM\bin;%CMAKE%\CMake\bin;%CMAKE%\Ninja;%PATH%"
set "STELLAR_WINDOWS_TOOLCHAIN=%~dp0windows-clang-cl.cmake"
py -3 "%~dp0test_release.py" cut %*
set CODE=%ERRORLEVEL%
pause
exit /b %CODE%
:failed
pause
exit /b 1
