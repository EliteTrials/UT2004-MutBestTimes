@echo off
setlocal
set "bt_package_dir=%~dp0"
for %%I in ("%bt_package_dir%..") do set "bt_project_dir=%%~fI"
for %%I in ("%bt_project_dir%..") do set "bt_ut2004_dir=%%~fI"
set "bt_version_file=%bt_package_dir%PackageVersion.txt"
set "bt_version_backup=%TEMP%\BTPresentation-PackageVersion-%RANDOM%-%RANDOM%.bak"

copy /b "%bt_version_file%" "%bt_version_backup%" >nul
if errorlevel 1 (
    echo Cannot back up BTPresentation package version file. >&2
    exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%bt_project_dir%Scripts\Bump-PackageVersion.ps1" "%bt_version_file%"
if errorlevel 1 goto publish_failed_with_status

pushd "%bt_project_dir%BTPlayerRepresentationContract" || goto publish_failed_with_status
call Make.bat
if errorlevel 1 goto publish_failed_with_status
popd

pushd "%bt_package_dir%" || goto publish_failed_with_status
call Make.bat
if errorlevel 1 goto publish_failed_with_status
popd

set "bt_version="
for /f "usebackq delims=" %%V in ("%bt_version_file%") do if not defined bt_version set "bt_version=%%V"
if not defined bt_version (
    echo Cannot read BTPresentation package version. >&2
    set "bt_publish_status=1"
    goto publish_failed
)
set "bt_provider_package=BTPlayerRepresentation%bt_version%"
for %%F in ("BTPlayerRepresentationContract.u" "%bt_provider_package%.u") do (
    if not exist "%bt_ut2004_dir%\System\%%~F" (
        echo Required BTPresentation build output missing: "%bt_ut2004_dir%\System\%%~F" >&2
        set "bt_publish_status=1"
        goto publish_failed
    )
)

set "bt_out_dir=%bt_project_dir%out\BTPresentation"
if not exist "%bt_out_dir%\System" mkdir "%bt_out_dir%\System"
if errorlevel 1 goto publish_failed_with_status
copy /y "%bt_ut2004_dir%\System\BTPlayerRepresentationContract.u" "%bt_out_dir%\System\" >nul
if errorlevel 1 goto publish_failed_with_status
copy /y "%bt_ut2004_dir%\System\%bt_provider_package%.u" "%bt_out_dir%\System\" >nul
if errorlevel 1 goto publish_failed_with_status
copy /y "%bt_package_dir%README.md" "%bt_out_dir%\README.md" >nul
if errorlevel 1 goto publish_failed_with_status
copy /y "%bt_project_dir%BTPlayerRepresentationContract\README.md" "%bt_out_dir%\Contract-README.md" >nul
if errorlevel 1 goto publish_failed_with_status

del "%bt_version_backup%" >nul 2>&1
echo Published BTPresentation to "%bt_out_dir%"
exit /b 0

:publish_failed_with_status
set "bt_publish_status=%errorlevel%"
:publish_failed
if exist "%bt_version_backup%" (
    copy /b /y "%bt_version_backup%" "%bt_version_file%" >nul
    if errorlevel 1 echo Failed to restore BTPresentation package version file. >&2
    del "%bt_version_backup%" >nul 2>&1
)
if not defined bt_publish_status set "bt_publish_status=1"
exit /b %bt_publish_status%
