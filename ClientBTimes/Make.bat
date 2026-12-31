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
if not exist "%project_dir%..\..\System\BTPlayerRepresentationContract.u" (
    echo Build BTPlayerRepresentationContract before ClientBTimes. >&2
    exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%project_dir%..\Scripts\Bump-BuildRevision.ps1" "%project_dir%Classes\BTClient_Interaction.uc" "BTClientBuildRevision"
if errorlevel 1 exit /b %errorlevel%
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

if not exist "..\..\%compiledPackageName%\Resources\CountryFlags" mkdir "..\..\%compiledPackageName%\Resources\CountryFlags"
if exist "..\..\%compiledPackageName%\Resources\CountryFlags\*.tga" del /q "..\..\%compiledPackageName%\Resources\CountryFlags\*.tga"
copy /Y "Resources\CountryFlags\README.md" "..\..\%compiledPackageName%\Resources\CountryFlags\README.md" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\CountryFlags\LICENSE" "..\..\%compiledPackageName%\Resources\CountryFlags\LICENSE" >NUL
if errorlevel 1 exit /b 1
if not exist "..\..\%compiledPackageName%\Textures" mkdir "..\..\%compiledPackageName%\Textures"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%project_dir%..\Scripts\Build-CountryFlagTexturePackage.ps1" "%project_dir%Resources\CountryFlags" "%project_dir%..\..\System" "%project_dir%..\..\%compiledPackageName%\Textures\BTClientCountryFlags.utx"
if errorlevel 1 exit /b %errorlevel%

copy /Y "Resources\SpeedIcon.tga" "..\..\%compiledPackageName%\Resources\SpeedIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\WeaponCooldownBracket.tga" "..\..\%compiledPackageName%\Resources\WeaponCooldownBracket.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\SpeedRunnerIcon.tga" "..\..\%compiledPackageName%\Resources\SpeedRunnerIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\SpeedActionIcons.tga" "..\..\%compiledPackageName%\Resources\SpeedActionIcons.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\CheckpointDiscIcon.tga" "..\..\%compiledPackageName%\Resources\CheckpointDiscIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\TimerBackdropGradient.tga" "..\..\%compiledPackageName%\Resources\TimerBackdropGradient.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\BentoFeaturedGradient.tga" "..\..\%compiledPackageName%\Resources\BentoFeaturedGradient.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\BentoFeaturedGradientHover.tga" "..\..\%compiledPackageName%\Resources\BentoFeaturedGradientHover.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\ButtonFade.tga" "..\..\%compiledPackageName%\Resources\ButtonFade.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\BlackRoundedBackground.tga" "..\..\%compiledPackageName%\Resources\BlackRoundedBackground.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\BlackRoundedBackgroundBorder.tga" "..\..\%compiledPackageName%\Resources\BlackRoundedBackgroundBorder.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\TabButtonFade.tga" "..\..\%compiledPackageName%\Resources\TabButtonFade.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\TabButtonFadeInverted.tga" "..\..\%compiledPackageName%\Resources\TabButtonFadeInverted.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\VerticalTabGradient.tga" "..\..\%compiledPackageName%\Resources\VerticalTabGradient.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\TrialActionButton.tga" "..\..\%compiledPackageName%\Resources\TrialActionButton.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\PersonalRecordIcon.tga" "..\..\%compiledPackageName%\Resources\PersonalRecordIcon.tga" >NUL
copy /Y "Resources\RecordGhostIcon.tga" "..\..\%compiledPackageName%\Resources\RecordGhostIcon.tga" >NUL
copy /Y "Resources\DossierRatingIcon.tga" "..\..\%compiledPackageName%\Resources\DossierRatingIcon.tga" >NUL
copy /Y "Resources\DossierExperienceIcon.tga" "..\..\%compiledPackageName%\Resources\DossierExperienceIcon.tga" >NUL
copy /Y "Resources\DossierHoursIcon.tga" "..\..\%compiledPackageName%\Resources\DossierHoursIcon.tga" >NUL
copy /Y "Resources\DossierSoloFinishIcon.tga" "..\..\%compiledPackageName%\Resources\DossierSoloFinishIcon.tga" >NUL
copy /Y "Resources\DossierTrophiesIcon.tga" "..\..\%compiledPackageName%\Resources\DossierTrophiesIcon.tga" >NUL
copy /Y "Resources\DossierAccoladesIcon.tga" "..\..\%compiledPackageName%\Resources\DossierAccoladesIcon.tga" >NUL
copy /Y "Resources\MedalsEarnedIcon.tga" "..\..\%compiledPackageName%\Resources\MedalsEarnedIcon.tga" >NUL
if errorlevel 1 exit /b 1
copy /Y "Resources\AchievementUnlocked.wav" "..\..\%compiledPackageName%\Resources\AchievementUnlocked.wav" >NUL
if errorlevel 1 exit /b 1
for %%S in (checkpoint LadderClosedRemastered RecordFailed RecordTied RecordMedalGold RecordMedalSapphire RecordMedalIron RecordMedalCopper RecordMedalBronze RecordMedalSilver TrophyEarned) do (
    copy /Y "Resources\%%S.wav" "..\..\%compiledPackageName%\Resources\%%S.wav" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (RatingChangeUp RatingChangeDown) do (
    copy /Y "Resources\%%T.tga" "..\..\%compiledPackageName%\Resources\%%T.tga" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (BTScrollArrowUp BTScrollArrowDown BTSpinnerIdle BTSpinnerHover BTSpinnerPressed BTSpinnerDisabled) do (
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
for %%T in (BTTimerFont8 BTTimerFont10 BTTimerFont12 BTTimerFont14 BTTimerFont17 BTTimerFont21 BTTimerFont24 BTTimerFont29 BTTimerFont37) do (
    copy /Y "Resources\%%T.bmp" "..\..\%compiledPackageName%\Resources\%%T.bmp" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (BTTimerFontBold8 BTTimerFontBold10 BTTimerFontBold12 BTTimerFontBold14 BTTimerFontBold17 BTTimerFontBold21 BTTimerFontBold24 BTTimerFontBold29 BTTimerFontBold37) do (
    copy /Y "Resources\%%T.bmp" "..\..\%compiledPackageName%\Resources\%%T.bmp" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (MedalSapphire MedalIron MedalCopper MedalBronze MedalSilver MedalGold MedalArchitect MedalTAS MedalGleamSweep TopRecordIcon) do (
    copy /Y "Resources\%%T.tga" "..\..\%compiledPackageName%\Resources\%%T.tga" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (AchievementCategoryTrials AchievementCategoryRecords AchievementCategoryMapChallenges AchievementCategoryDailyTrophies AchievementCategoryServer AchievementCategoryCollection AchievementCategoryExploration AchievementCategoryMastery AchievementCategorySeasonal AchievementCategoryTeam AchievementCategoryDefault) do (
    copy /Y "Resources\%%T.tga" "..\..\%compiledPackageName%\Resources\%%T.tga" >NUL
    if errorlevel 1 exit /b 1
)
for %%T in (CompetitorDossierIcon CompetitorSettingsIcon CompetitorTrophyIcon CompetitorAccoladesIcon CompetitorLockerIcon MedalChallengesIcon TrialActionIcon TrialActionIcons MapVoteTierIcon) do (
    copy /Y "Resources\%%T.tga" "..\..\%compiledPackageName%\Resources\%%T.tga" >NUL
    if errorlevel 1 exit /b 1
)
if not exist "..\..\%compiledPackageName%\Resources\Ghost" mkdir "..\..\%compiledPackageName%\Resources\Ghost"
for %%T in (Face01235_Black Face4_BillyDotOutline) do (
    copy /Y "Resources\Ghost\%%T.tga" "..\..\%compiledPackageName%\Resources\Ghost\%%T.tga" >NUL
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
