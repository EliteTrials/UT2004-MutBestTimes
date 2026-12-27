@echo off
setlocal
set "bt_project_dir=%~dp0"
for %%I in ("%bt_project_dir%..") do set "bt_ut2004_dir=%%~fI"

if not exist "%bt_ut2004_dir%\System\ucc.exe" (
    echo UT2004 Windows compiler missing: "%bt_ut2004_dir%\System\ucc.exe" >&2
    exit /b 1
)
for %%P in (Core Engine TrialGroup) do (
    if not exist "%bt_ut2004_dir%\System\%%P.u" (
        echo Required package missing: "%bt_ut2004_dir%\System\%%P.u" >&2
        exit /b 1
    )
)

fc /b "%bt_project_dir%Scripts\Textures\TextureBTimes.utx" "%bt_ut2004_dir%\Textures\TextureBTimes.utx" >nul 2>&1
if errorlevel 1 (
    echo Development texture is missing or outdated. Run: >&2
    echo "%bt_project_dir%Scripts\Install-dev.bat" >&2
    exit /b 1
)

if not exist "%bt_ut2004_dir%\System\MutBestTimes.ini" (
    if not exist "%bt_project_dir%Scripts\System\MutBestTimes.ini" (
        echo Default server config missing: "%bt_project_dir%Scripts\System\MutBestTimes.ini" >&2
        exit /b 1
    )
    copy /y "%bt_project_dir%Scripts\System\MutBestTimes.ini" "%bt_ut2004_dir%\System\MutBestTimes.ini" >nul
    if errorlevel 1 (
        echo Failed to install default server config to "%bt_ut2004_dir%\System\MutBestTimes.ini" >&2
        exit /b 1
    )
    echo Installed default server config.
)

echo Installation validated. Building BTPlayerRepresentationContract...
pushd "%bt_project_dir%BTPlayerRepresentationContract" || exit /b 1
call Make.bat
if errorlevel 1 goto build_failed
popd

echo Building BTPlayerRepresentationVX...
pushd "%bt_project_dir%BTPlayerRepresentationVX" || exit /b 1
call Make.bat
if errorlevel 1 goto build_failed
popd

echo Building ClientBTimes...
pushd "%bt_project_dir%ClientBTimes" || exit /b 1
call Make.bat
if errorlevel 1 goto build_failed
popd

echo Building ServerBTimes...
pushd "%bt_project_dir%ServerBTimes" || exit /b 1
call Make.bat
if errorlevel 1 goto build_failed
popd

if not exist "%bt_ut2004_dir%\System\ServerBTimes.u" (
    echo Server build did not produce "%bt_ut2004_dir%\System\ServerBTimes.u" >&2
    exit /b 1
)
set "bt_representation_version="
for /f "usebackq delims=" %%V in ("%bt_project_dir%BTPlayerRepresentationVX\PackageVersion.txt") do if not defined bt_representation_version set "bt_representation_version=%%V"
for %%F in (BTPlayerRepresentationContract.u BTPlayerRepresentation%bt_representation_version%.u) do (
    if not exist "%bt_ut2004_dir%\System\%%~F" (
        echo Required rendering package missing: "%bt_ut2004_dir%\System\%%~F" >&2
        exit /b 1
    )
)
echo Client and server builds completed.
exit /b 0

:build_failed
set "bt_build_status=%errorlevel%"
popd
exit /b %bt_build_status%
