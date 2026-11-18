@echo off
setlocal
cd /d "%~dp0" || exit /b 1

for %%* in (.) do set packageName=%%~n*
set project_dir=%~dp0
set "version="
for /f "usebackq delims=" %%V in ("%project_dir%PackageVersion.txt") do if not defined version set "version=%%V"
if not defined version (
    echo Client package version missing from "%project_dir%PackageVersion.txt" >&2
    exit /b 1
)
:: DO NOT CHANGE VX
set compiledPackageName=%packageName%VX

title %packageName%
color 0F

cd ..\..\System

if exist %compiledPackageName%.u (
    del %compiledPackageName%.u /q
    del %compiledPackageName%.ucl /q
    del %compiledPackageName%.int /q
)

cd ..
cd "MutBestTimes\%packageName%"

if not exist "..\..\%compiledPackageName%\Resources" (
    xcopy Resources "..\..\%compiledPackageName%\Resources" /i /y /s /e /q /b >NUL
    xcopy Textures "..\..\%compiledPackageName%\Textures" /i /y /s /e /q /b >NUL
)

copy /Y "Resources\SpeedIcon.tga" "..\..\%compiledPackageName%\Resources\SpeedIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\SpeedRunnerIcon.tga" "..\..\%compiledPackageName%\Resources\SpeedRunnerIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\CheckpointDiscIcon.tga" "..\..\%compiledPackageName%\Resources\CheckpointDiscIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\PersonalRecordIcon.tga" "..\..\%compiledPackageName%\Resources\PersonalRecordIcon.tga" >NUL
if errorlevel 1 exit /b 1
for %%T in (RatingChangeUp RatingChangeDown) do (
    copy /Y "Resources\%%T.tga" "..\..\%compiledPackageName%\Resources\%%T.tga" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (BTScrollArrowUp BTScrollArrowDown) do (
    copy /Y "Resources\%%T.tga" "..\..\%compiledPackageName%\Resources\%%T.tga" >NUL
    if errorlevel 1 exit /b 1
)
copy /Y "Resources\InventoryCheckedIcon.tga" "..\..\%compiledPackageName%\Resources\InventoryCheckedIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\InventoryInactiveIcon.tga" "..\..\%compiledPackageName%\Resources\InventoryInactiveIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\LiandriCreditsIcon.tga" "..\..\%compiledPackageName%\Resources\LiandriCreditsIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\AccoladePointsIcon.tga" "..\..\%compiledPackageName%\Resources\AccoladePointsIcon.tga" >NUL
if errorlevel 1 exit /b 1
for %%T in (BTTimerFontTiny BTTimerFont8 BTTimerFont10 BTTimerFont12 BTTimerFont14) do (
    copy /Y "Resources\%%T.bmp" "..\..\%compiledPackageName%\Resources\%%T.bmp" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (MedalSapphire MedalIron MedalCopper MedalBronze MedalSilver MedalGold MedalDev TopRecordIcon) do (
    copy /Y "Resources\%%T.tga" "..\..\%compiledPackageName%\Resources\%%T.tga" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (AchievementCategoryTrials AchievementCategoryRecords AchievementCategoryMapChallenges AchievementCategoryDailyTrophies AchievementCategoryServer AchievementCategoryCollection AchievementCategoryExploration AchievementCategoryMastery AchievementCategorySeasonal AchievementCategoryTeam AchievementCategoryDefault) do (
    copy /Y "Resources\%%T.tga" "..\..\%compiledPackageName%\Resources\%%T.tga" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (CompetitorDossierIcon CompetitorSettingsIcon CompetitorTrophyIcon CompetitorAccoladesIcon CompetitorLockerIcon) do (
    copy /Y "Resources\%%T.tga" "..\..\%compiledPackageName%\Resources\%%T.tga" >NUL
    if errorlevel 1 exit /b 1
)

if not exist "..\..\%compiledPackageName%\Classes" (
    mkdir "..\..\%compiledPackageName%\Classes"
) else (
    del "..\..\%compiledPackageName%\Classes\*.uc"
    del "..\..\%compiledPackageName%\Classes\*.uci"
)

cd Classes
for /r %%i in (*.uc, *.uci) do (
    copy /Y "%%~fi" "..\..\..\%compiledPackageName%\Classes\%%~nxi" >NUL
)

cd ..\..\..\System

ucc.exe MakeCommandlet -ini="%project_dir%\make.ini"
if errorlevel 1 exit /b %errorlevel%
move /y "%compiledPackageName%.u" "%packageName%%version%.u" >nul
if errorlevel 1 exit /b %errorlevel%
if exist "%compiledPackageName%.ucl" del "%compiledPackageName%.ucl"

cd /d "%project_dir%"
exit /b 0
