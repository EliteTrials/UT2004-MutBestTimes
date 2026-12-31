@echo off
setlocal
cd /d "%~dp0" || exit /b 1

for %%* in (.) do set packageName=%%~n*
set project_dir=%~dp0
set inin=MutBestTimes

title %packageName%
color 0F

if not exist "..\..\BTAPI\Classes" mkdir "..\..\BTAPI\Classes"
copy /y "..\BTAPI\Classes\BTService.uc" "..\..\BTAPI\Classes\BTService.uc" >nul || exit /b 1

cd ..\..\System
if exist BTAPI.u del /q BTAPI.u
if exist BTAPI.u exit /b 1

if exist %packageName%.u (
    del %packageName%.u /q
)

cd ..
cd "MutBestTimes\%packageName%"

xcopy System "..\..\%packageName%\System" /i /y /s /e /q /b >NUL

if not exist "..\..\%packageName%\Classes" (
    mkdir "..\..\%packageName%\Classes"
) else (
    del "..\..\%packageName%\Classes\*.uc"
)

cd Classes
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%project_dir%..\Scripts\Bump-BuildRevision.ps1" "%project_dir%Classes\MutBestTimes.uc" "BTServerBuildRevision"
if errorlevel 1 exit /b %errorlevel%

for /r %%i in (*.uc, *.uci) do (
    copy /y "%%~fi" "..\..\..\%packageName%\Classes\%%~nxi" >NUL
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%project_dir%..\Scripts\Resolve-ClientPackageVersion.ps1" "%project_dir%..\ClientBTimes\PackageVersion.txt" "%project_dir%..\..\%packageName%\Classes"
if errorlevel 1 exit /b %errorlevel%

cd ..\..\..\System

ucc.exe editor.MakeCommandlet -SILENTBUILD -AUTO -ini="%project_dir%\make.ini"
exit /b %errorlevel%
