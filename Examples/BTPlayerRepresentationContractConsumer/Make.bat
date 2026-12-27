@echo off
setlocal
set "project_dir=%~dp0"
for %%I in ("%project_dir%..\..\..") do set "ut2004_dir=%%~fI"
set "staging_dir=%ut2004_dir%\BTPlayerRepresentationContractConsumer"
if not exist "%ut2004_dir%\System\ucc.exe" exit /b 1
if not exist "%ut2004_dir%\System\BTPlayerRepresentationContract.u" (
    echo Build BTPlayerRepresentationContract first. >&2
    exit /b 1
)
if not exist "%staging_dir%\Classes" mkdir "%staging_dir%\Classes"
del /q "%staging_dir%\Classes\*.uc" 2>nul
for %%F in ("%project_dir%Classes\*.uc") do copy /y "%%~fF" "%staging_dir%\Classes\%%~nxF" >nul
if errorlevel 1 exit /b 1
pushd "%ut2004_dir%\System" || exit /b 1
if exist BTPlayerRepresentationContractConsumer.u del /q BTPlayerRepresentationContractConsumer.u
ucc.exe MakeCommandlet -ini="%project_dir%make.ini"
set "build_status=%errorlevel%"
popd
exit /b %build_status%
