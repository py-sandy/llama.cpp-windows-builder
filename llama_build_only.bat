@echo off
setlocal EnableExtensions

rem ==========================================================
rem  Llama.cpp Community Build Script (Windows 10/11)
rem  Checks prerequisites, installs if needed, and builds llama.cpp
rem  developed by SAmedia / py-sandy / Sandra Weidmann 
rem  license: GPLv3
rem ==========================================================

pushd "%~dp0"

set "VSPATH="
if exist "%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" (
    for /f "usebackq tokens=*" %%i in (`
        "%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" ^
            -latest -products * ^
            -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 ^
            -property installationPath
    `) do set "VSPATH=%%i"
)

echo [INFO] Visual Studio found at: %VSPATH%

rem --- trying first vcvars64.bat ---
if exist "%VSPATH%\VC\Auxiliary\Build\vcvars64.bat" (
    call "%VSPATH%\VC\Auxiliary\Build\vcvars64.bat" || goto :err
) else (
    rem --- then try VsDevCmd.bat ---
    if exist "%VSPATH%\Common7\Tools\VsDevCmd.bat" (
        call "%VSPATH%\Common7\Tools\VsDevCmd.bat" -arch=x64 -host_arch=x64 || goto :err
    ) else (
        echo [ERROR] Even vcvars64.bat nor VsDevCmd.bat was found!
        goto :err
    )
)

rem --- change to script folder ---
pushd "%~dp0" || goto :err

rem --- clone llama.cpp repo  ---
if not exist "llama.cpp\.git" (
    git clone https://github.com/ggml-org/llama.cpp.git || goto :err
)

rem --- change to llama.cpp ---
pushd "llama.cpp" || goto :err

rem --- prepare vcpkg ---
set "VCPKG_ROOT=%CD%\vcpkg"
if not exist "%VCPKG_ROOT%\." (
    git clone https://github.com/microsoft/vcpkg.git "%VCPKG_ROOT%" || goto :err
    call "%VCPKG_ROOT%\bootstrap-vcpkg.bat" || goto :err
)

"%VCPKG_ROOT%\vcpkg.exe" install curl:x64-windows || goto :err

set "BUILD_DIR=%CD%\build"
set "LOGFILE=%CD%\build_log.txt"

echo [BUILD] %DATE% %TIME% :: Configure + Build (Ninja) > "%LOGFILE%"
echo [INFO] CMake configure is starting ...
rem --- CMake Build ---
cmake -S . -B "%BUILD_DIR%" -G Ninja ^
  -DGGML_CUDA=ON ^
  -DGGML_CUDA_GRAPHS=ON ^
  -DGGML_CUDA_FA_ALL_QUANTS=ON ^
  -DLLAMA_CURL=ON ^
  -DCMAKE_CUDA_ARCHITECTURES=native ^
  -DCMAKE_BUILD_TYPE=Release ^
  -DCMAKE_TOOLCHAIN_FILE="%VCPKG_ROOT%\scripts\buildsystems\vcpkg.cmake" ^
  -DVCPKG_TARGET_TRIPLET=x64-windows ^
  -DCMAKE_CXX_FLAGS="/W0" >> "%LOGFILE%" 2>&1 || goto :err
  
echo [INFO] Build is starting...please wait...it can take some minutes... 

cmake --build "%BUILD_DIR%" -j %NUMBER_OF_PROCESSORS% >> "%LOGFILE%" 2>&1 || goto :err

rem --- finished ---
popd
popd
echo.
echo [INFO] Build done successfully!
echo [LOG] Details: "%LOGFILE%"
pause
exit /b 0

:err
echo.
echo [ERROR] Error at build or dependencies. See log: "%LOGFILE%"
pause
exit /b 1