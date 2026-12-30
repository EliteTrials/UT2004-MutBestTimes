@echo off
setlocal
set "project_dir=%~dp0"
for %%I in ("%project_dir%..\..") do set "ut2004_dir=%%~fI"
set "package_name=BTPlayerRepresentationVX"
set "package_base_name=BTPlayerRepresentation"
set "version="
for /f "usebackq delims=" %%V in ("%project_dir%PackageVersion.txt") do if not defined version set "version=%%V"
if not defined version (
    echo Package version missing from "%project_dir%PackageVersion.txt" >&2
    exit /b 1
)
set "output_package_name=%package_base_name%%version%"
set "staging_dir=%ut2004_dir%\%package_name%"

if not exist "%ut2004_dir%\System\ucc.exe" (
    echo UT2004 Windows compiler missing: "%ut2004_dir%\System\ucc.exe" >&2
    exit /b 1
)
if not exist "%ut2004_dir%\System\BTPlayerRepresentationContract.u" (
    echo Build BTPlayerRepresentationContract before this package. >&2
    exit /b 1
)
if not exist "%staging_dir%\Classes" mkdir "%staging_dir%\Classes"
del /q "%staging_dir%\Classes\*.uc" 2>nul
for %%F in ("%project_dir%Classes\*.uc") do copy /y "%%~fF" "%staging_dir%\Classes\%%~nxF" >nul
if errorlevel 1 exit /b 1

pushd "%ut2004_dir%\System" || exit /b 1
if exist "%package_name%.u" del /q "%package_name%.u"
if exist "%package_name%.ucl" del /q "%package_name%.ucl"
if exist "%output_package_name%.u" del /q "%output_package_name%.u"
if exist "%output_package_name%.ucl" del /q "%output_package_name%.ucl"
ucc.exe MakeCommandlet -ini="%project_dir%make.ini"
set "build_status=%errorlevel%"
if "%build_status%"=="0" (
    move /y "%package_name%.u" "%output_package_name%.u" >nul
    if errorlevel 1 set "build_status=1"
)
if exist "%package_name%.ucl" del /q "%package_name%.ucl"
popd
exit /b %build_status%
