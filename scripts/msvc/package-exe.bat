@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "package_version=%~1"
set "clean_mode=light"
if /i "%~1"=="-Clean" (
    if "%~2"=="" goto usage
    if not "%~3"=="" goto usage
    set "package_version="
    set "clean_mode=%~2"
) else if /i "%~2"=="-Clean" (
    if "%~3"=="" goto usage
    if not "%~4"=="" goto usage
    set "clean_mode=%~3"
) else (
    if not "%~3"=="" goto usage
    if not "%~2"=="" set "clean_mode=%~2"
)
if /i not "%clean_mode%"=="none" if /i not "%clean_mode%"=="light" if /i not "%clean_mode%"=="full" goto usage
set "archive=dist\autocraft-x64.zip"
if defined package_version (
    set package_version | "%SystemRoot%\System32\findstr.exe" /i /r /x /c:"package_version=[a-z0-9][a-z0-9._+-]*" >nul || goto usage
    set "archive=dist\autocraft-%package_version%-x64.zip"
)

set "zip_tool=%SystemRoot%\System32\tar.exe"
if not exist "%zip_tool%" (
    echo ERROR: Windows tar.exe is required to create the ZIP. 1>&2
    exit /b 1
)
pushd "%~dp0..\.." || goto fail
set "target_dir=target\package"
set "target_triple=x86_64-pc-windows-msvc"
set "release_exe=%target_dir%\%target_triple%\release\autocraft.exe"

echo [1/2] Building autocraft for Windows x64...
call "%~dp0cargo-msvc.bat" build --locked --release -p autocraft --target %target_triple% --target-dir %target_dir% || goto fail_root
if not exist "%release_exe%" goto fail_root
if exist "%release_exe%\" goto fail_root

echo [2/2] Creating the portable release...
if not exist "dist\autocraft\" mkdir "dist\autocraft" || goto fail_root
if exist "%archive%\" goto fail_root
set "stage=dist\.autocraft-%RANDOM%-%RANDOM%"
mkdir "%stage%" || goto fail_root
copy /y "%release_exe%" "dist\autocraft\autocraft.exe" >nul || goto fail_stage
"%zip_tool%" -a -c -f "%stage%\release.zip" -C dist autocraft/autocraft.exe || goto fail_stage
move /y "%stage%\release.zip" "%archive%" >nul || goto fail_stage
rd "%stage%" || goto fail_root

echo EXE: dist\autocraft\autocraft.exe
echo ZIP: %archive%
if /i not "%clean_mode%"=="none" (
    echo [post-clean] Cleaning build artifacts ^(%clean_mode%^)...
    call "%~dp0..\clean.bat" %clean_mode% || goto cleanup_failed
)
popd
exit /b 0

:usage
echo Usage: %~nx0 [version] [none^|light^|full] or %~nx0 [-Clean none^|light^|full] 1>&2
exit /b 2

:cleanup_failed
popd
echo ERROR: Release is available in dist, but post-package cleanup failed. 1>&2
exit /b 1

:fail_stage
rd /s /q "%stage%"
:fail_root
popd
:fail
echo ERROR: Packaging failed. Review the output and close any running dist executable. 1>&2
exit /b 1
