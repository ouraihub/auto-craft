@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "clean_mode=%~1"
if not defined clean_mode set "clean_mode=light"
if not "%~2"=="" goto usage
if /i "%clean_mode%"=="none" exit /b 0
if /i not "%clean_mode%"=="light" if /i not "%clean_mode%"=="full" goto usage
pushd "%~dp0.." || goto fail

call :check_directory "target" || goto fail_root
if /i "%clean_mode%"=="full" (
    call :remove_directory "target" || goto fail_root
) else (
    call :remove_directory "target\package" || goto fail_root
)
echo Cleanup complete (%clean_mode%). dist and runtime data were kept.
popd
exit /b 0

:remove_directory
call :check_directory "%~1" || exit /b 1
if not exist "%~1\" exit /b 0
echo Removing "%~1"...
rd /s /q "%~1" || exit /b 1
if exist "%~1\" exit /b 1
exit /b 0

:check_directory
for %%I in ("%~1") do set "attributes=%%~aI"
if not defined attributes exit /b 0
if /i not "%attributes:l=%"=="%attributes%" goto unsafe_path
if /i not "%attributes:~0,1%"=="d" goto unsafe_path
exit /b 0

:unsafe_path
echo ERROR: Cleanup requires a regular build directory at "%~1". 1>&2
exit /b 1

:usage
echo Usage: %~nx0 [none^|light^|full] 1>&2
exit /b 2

:fail_root
popd
:fail
echo ERROR: Cleanup stopped. Check permissions and close active builds or executables. 1>&2
exit /b 1
