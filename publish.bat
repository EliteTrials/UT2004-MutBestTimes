@echo off
setlocal
set "bt_project_dir=%~dp0"
for %%I in ("%bt_project_dir%..") do set "bt_ut2004_dir=%%~fI"

call "%bt_project_dir%Make.bat"
if errorlevel 1 exit /b %errorlevel%

set "bt_version="
for /f "usebackq delims=" %%V in ("%bt_project_dir%ClientBTimes\PackageVersion.txt") do if not defined bt_version set "bt_version=%%V"
if not defined bt_version (
    echo Cannot read client package version from ClientBTimes\PackageVersion.txt >&2
    exit /b 1
)
set "bt_client_package=ClientBTimes%bt_version%"
for %%F in ("%bt_client_package%.u" "ServerBTimes.u" "ServerBTimes.ucl") do (
    if not exist "%bt_ut2004_dir%\System\%%~F" (
        echo Required build output missing: "%bt_ut2004_dir%\System\%%~F" >&2
        exit /b 1
    )
)

set "bt_out_dir=%bt_project_dir%out"
for %%D in (System Textures Web) do (
    if not exist "%bt_out_dir%\%%D" mkdir "%bt_out_dir%\%%D"
    if errorlevel 1 exit /b 1
)
for %%F in ("%bt_client_package%.u" "ServerBTimes.u" "ServerBTimes.ucl") do (
    copy /y "%bt_ut2004_dir%\System\%%~F" "%bt_out_dir%\System\" >nul
    if errorlevel 1 exit /b 1
)
copy /y "%bt_project_dir%ServerBTimes\System\BTAchievements.ini" "%bt_out_dir%\System\" >nul
if errorlevel 1 exit /b %errorlevel%
if exist "%bt_ut2004_dir%\System\ServerBTimes.int" (
    copy /y "%bt_ut2004_dir%\System\ServerBTimes.int" "%bt_out_dir%\System\" >nul
    if errorlevel 1 exit /b 1
)
xcopy "%bt_project_dir%Scripts\Textures\*" "%bt_out_dir%\Textures\" /i /e /y /q >nul
if errorlevel 1 exit /b %errorlevel%
xcopy "%bt_project_dir%ServerBTimes\Web\*" "%bt_out_dir%\Web\" /i /e /y /q >nul
if errorlevel 1 exit /b %errorlevel%
echo Published build to "%bt_out_dir%"
exit /b 0
