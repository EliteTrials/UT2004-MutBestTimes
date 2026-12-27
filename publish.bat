@echo off
setlocal
set "bt_project_dir=%~dp0"
for %%I in ("%bt_project_dir%..") do set "bt_ut2004_dir=%%~fI"

set "bt_client_version_file=%bt_project_dir%ClientBTimes\PackageVersion.txt"
set "bt_representation_version_file=%bt_project_dir%BTPlayerRepresentationVX\PackageVersion.txt"
set "bt_client_version_backup=%TEMP%\MutBestTimes-ClientPackageVersion-%RANDOM%-%RANDOM%.bak"
set "bt_representation_version_backup=%TEMP%\MutBestTimes-RepresentationPackageVersion-%RANDOM%-%RANDOM%.bak"
copy /b "%bt_client_version_file%" "%bt_client_version_backup%" >nul
if errorlevel 1 (
    echo Cannot back up client package version file. >&2
    exit /b 1
)
copy /b "%bt_representation_version_file%" "%bt_representation_version_backup%" >nul
if errorlevel 1 (
    del "%bt_client_version_backup%" >nul 2>&1
    echo Cannot back up player representation package version file. >&2
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%bt_project_dir%Scripts\Bump-PackageVersion.ps1" "%bt_client_version_file%"
if errorlevel 1 goto publish_failed_with_status
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%bt_project_dir%Scripts\Bump-PackageVersion.ps1" "%bt_representation_version_file%"
if errorlevel 1 goto publish_failed_with_status

call "%bt_project_dir%Make.bat"
if errorlevel 1 goto publish_failed_with_status

set "bt_client_version="
for /f "usebackq delims=" %%V in ("%bt_client_version_file%") do if not defined bt_client_version set "bt_client_version=%%V"
if not defined bt_client_version (
    echo Cannot read client package version from ClientBTimes\PackageVersion.txt >&2
    set "bt_publish_status=1"
    goto publish_failed
)
set "bt_representation_version="
for /f "usebackq delims=" %%V in ("%bt_representation_version_file%") do if not defined bt_representation_version set "bt_representation_version=%%V"
if not defined bt_representation_version (
    echo Cannot read player representation package version from BTPlayerRepresentationVX\PackageVersion.txt >&2
    set "bt_publish_status=1"
    goto publish_failed
)
set "bt_client_package=ClientBTimes%bt_client_version%"
set "bt_representation_package=BTPlayerRepresentation%bt_representation_version%"
for %%F in ("%bt_client_package%.u" "BTPlayerRepresentationContract.u" "%bt_representation_package%.u" "BTAPI.u" "ServerBTimes.u" "ServerBTimes.ucl") do (
    if not exist "%bt_ut2004_dir%\System\%%~F" (
        echo Required build output missing: "%bt_ut2004_dir%\System\%%~F" >&2
        set "bt_publish_status=1"
        goto publish_failed
    )
)

set "bt_out_dir=%bt_project_dir%out"
for %%D in (System Textures Web) do (
    if not exist "%bt_out_dir%\%%D" mkdir "%bt_out_dir%\%%D"
    if errorlevel 1 goto publish_failed_with_status
)
for %%F in ("%bt_client_package%.u" "BTPlayerRepresentationContract.u" "%bt_representation_package%.u" "BTAPI.u" "ServerBTimes.u" "ServerBTimes.ucl") do (
    copy /y "%bt_ut2004_dir%\System\%%~F" "%bt_out_dir%\System\" >nul
    if errorlevel 1 goto publish_failed_with_status
)
copy /y "%bt_project_dir%ClientBTimes\Resources\CountryFlags\LICENSE" "%bt_out_dir%\System\BTClientCountryFlags.LICENSE" >nul
if errorlevel 1 goto publish_failed_with_status
copy /y "%bt_project_dir%ServerBTimes\System\BTAchievements.ini" "%bt_out_dir%\System\" >nul
if errorlevel 1 goto publish_failed_with_status
if exist "%bt_ut2004_dir%\System\ServerBTimes.int" (
    copy /y "%bt_ut2004_dir%\System\ServerBTimes.int" "%bt_out_dir%\System\" >nul
    if errorlevel 1 goto publish_failed_with_status
)
xcopy "%bt_project_dir%Scripts\Textures\*" "%bt_out_dir%\Textures\" /i /e /y /q >nul
if errorlevel 1 goto publish_failed_with_status
xcopy "%bt_project_dir%ServerBTimes\Web\*" "%bt_out_dir%\Web\" /i /e /y /q >nul
if errorlevel 1 goto publish_failed_with_status
del "%bt_client_version_backup%" >nul 2>&1
del "%bt_representation_version_backup%" >nul 2>&1
echo Published build to "%bt_out_dir%"
exit /b 0

:publish_failed_with_status
set "bt_publish_status=%errorlevel%"
:publish_failed
if exist "%bt_client_version_backup%" (
    copy /b /y "%bt_client_version_backup%" "%bt_client_version_file%" >nul
    if errorlevel 1 echo Failed to restore ClientBTimes\PackageVersion.txt. >&2
    del "%bt_client_version_backup%" >nul 2>&1
)
if exist "%bt_representation_version_backup%" (
    copy /b /y "%bt_representation_version_backup%" "%bt_representation_version_file%" >nul
    if errorlevel 1 echo Failed to restore BTPlayerRepresentationVX\PackageVersion.txt. >&2
    del "%bt_representation_version_backup%" >nul 2>&1
)
if not defined bt_publish_status set "bt_publish_status=1"
exit /b %bt_publish_status%
