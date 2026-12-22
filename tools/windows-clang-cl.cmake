# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# CMake toolchain of a build on Windows: LLVM's clang-cl in a Visual Studio environment (tools/cut-test.bat sets both).
set(CMAKE_SYSTEM_NAME Windows)
set(LLVM_BIN "C:/Program Files/LLVM/bin")
set(CMAKE_C_COMPILER "${LLVM_BIN}/clang-cl.exe")
set(CMAKE_CXX_COMPILER "${LLVM_BIN}/clang-cl.exe")
set(CMAKE_LINKER "${LLVM_BIN}/lld-link.exe")
set(CMAKE_AR "${LLVM_BIN}/llvm-lib.exe")
set(CMAKE_RC_COMPILER "${LLVM_BIN}/llvm-rc.exe")
set(CMAKE_MT "${LLVM_BIN}/llvm-mt.exe")
