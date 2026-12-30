#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ut2004_dir=$(CDPATH= cd -- "$project_dir/../.." && pwd)
package_name=$(basename -- "$project_dir")
version_file=$project_dir/PackageVersion.txt
if [ ! -f "$version_file" ]; then
    echo "Client package version file missing: $version_file" >&2
    exit 1
fi
version=$(awk 'NR == 1 { sub(/\r$/, ""); print; exit }' "$version_file")
if [ -z "$version" ] || ! printf '%s\n' "$version" | grep -Eq '^[[:alnum:]]+$'; then
    echo "Invalid client package version in $version_file" >&2
    exit 1
fi
sh "$project_dir/../Scripts/Bump-BuildRevision.sh" "$project_dir/Classes/BTClient_Interaction.uc" BTClientBuildRevision
# DO NOT CHANGE VX: make.ini and source references use this package name.
compiled_package_name=${package_name}VX
build_dir=$ut2004_dir/$compiled_package_name
system_dir=$ut2004_dir/System

if [ ! -f "$system_dir/BTPlayerRepresentationContract.u" ]; then
    echo "Build BTPlayerRepresentationContract before ClientBTimes." >&2
    exit 1
fi

if [ ! -x "$system_dir/ucc-bin" ]; then
    echo "UT2004 Linux compiler not found or not executable: $system_dir/ucc-bin" >&2
    exit 1
fi

rm -f "$system_dir/$compiled_package_name.u" \
    "$system_dir/$compiled_package_name.ucl" \
    "$system_dir/$compiled_package_name.int"

if [ ! -d "$build_dir/Resources" ]; then
    mkdir -p "$build_dir"
    cp -R "$project_dir/Resources" "$build_dir/Resources"
    cp -R "$project_dir/Textures" "$build_dir/Textures"
fi

mkdir -p "$build_dir/Resources/CountryFlags"
rm -f "$build_dir/Resources/CountryFlags/"*.tga
cp -f "$project_dir/Resources/CountryFlags/README.md" "$build_dir/Resources/CountryFlags/README.md"
cp -f "$project_dir/Resources/CountryFlags/LICENSE" "$build_dir/Resources/CountryFlags/LICENSE"
mkdir -p "$build_dir/Textures"
sh "$project_dir/../Scripts/Build-CountryFlagTexturePackage.sh" \
    "$project_dir/Resources/CountryFlags" "$system_dir" \
    "$build_dir/Textures/BTClientCountryFlags.utx"

cp -f "$project_dir/Resources/SpeedIcon.tga" "$build_dir/Resources/SpeedIcon.tga"
cp -f "$project_dir/Resources/WeaponCooldownBracket.tga" "$build_dir/Resources/WeaponCooldownBracket.tga"
cp -f "$project_dir/Resources/SpeedRunnerIcon.tga" "$build_dir/Resources/SpeedRunnerIcon.tga"
cp -f "$project_dir/Resources/SpeedActionIcons.tga" "$build_dir/Resources/SpeedActionIcons.tga"
cp -f "$project_dir/Resources/CheckpointDiscIcon.tga" "$build_dir/Resources/CheckpointDiscIcon.tga"
cp -f "$project_dir/Resources/TimerBackdropGradient.tga" "$build_dir/Resources/TimerBackdropGradient.tga"
cp -f "$project_dir/Resources/BentoFeaturedGradient.tga" "$build_dir/Resources/BentoFeaturedGradient.tga"
cp -f "$project_dir/Resources/BentoFeaturedGradientHover.tga" "$build_dir/Resources/BentoFeaturedGradientHover.tga"
cp -f "$project_dir/Resources/ButtonFade.tga" "$build_dir/Resources/ButtonFade.tga"
cp -f "$project_dir/Resources/BlackRoundedBackground.tga" "$build_dir/Resources/BlackRoundedBackground.tga"
cp -f "$project_dir/Resources/BlackRoundedBackgroundBorder.tga" "$build_dir/Resources/BlackRoundedBackgroundBorder.tga"
cp -f "$project_dir/Resources/TabButtonFade.tga" "$build_dir/Resources/TabButtonFade.tga"
cp -f "$project_dir/Resources/TabButtonFadeInverted.tga" "$build_dir/Resources/TabButtonFadeInverted.tga"
cp -f "$project_dir/Resources/VerticalTabGradient.tga" "$build_dir/Resources/VerticalTabGradient.tga"
cp -f "$project_dir/Resources/TrialActionButton.tga" "$build_dir/Resources/TrialActionButton.tga"
cp -f "$project_dir/Resources/PersonalRecordIcon.tga" "$build_dir/Resources/PersonalRecordIcon.tga"
cp -f "$project_dir/Resources/RecordGhostIcon.tga" "$build_dir/Resources/RecordGhostIcon.tga"
cp -f "$project_dir/Resources/DossierRatingIcon.tga" "$build_dir/Resources/DossierRatingIcon.tga"
cp -f "$project_dir/Resources/DossierExperienceIcon.tga" "$build_dir/Resources/DossierExperienceIcon.tga"
cp -f "$project_dir/Resources/DossierHoursIcon.tga" "$build_dir/Resources/DossierHoursIcon.tga"
cp -f "$project_dir/Resources/DossierSoloFinishIcon.tga" "$build_dir/Resources/DossierSoloFinishIcon.tga"
cp -f "$project_dir/Resources/DossierTrophiesIcon.tga" "$build_dir/Resources/DossierTrophiesIcon.tga"
cp -f "$project_dir/Resources/DossierAccoladesIcon.tga" "$build_dir/Resources/DossierAccoladesIcon.tga"
cp -f "$project_dir/Resources/MedalsEarnedIcon.tga" "$build_dir/Resources/MedalsEarnedIcon.tga"
cp -f "$project_dir/Resources/AchievementUnlocked.wav" "$build_dir/Resources/AchievementUnlocked.wav"
for sound_name in checkpoint LadderClosedRemastered RecordFailed RecordTied RecordMedalGold RecordMedalSapphire RecordMedalIron RecordMedalCopper RecordMedalBronze RecordMedalSilver TrophyEarned; do
    cp -f "$project_dir/Resources/$sound_name.wav" "$build_dir/Resources/$sound_name.wav"
done
for texture_name in RatingChangeUp RatingChangeDown; do
    cp -f "$project_dir/Resources/$texture_name.tga" "$build_dir/Resources/$texture_name.tga"
done
for texture_name in BTSpinnerIdle BTSpinnerHover BTSpinnerPressed BTSpinnerDisabled; do
    cp -f "$project_dir/Resources/$texture_name.tga" "$build_dir/Resources/$texture_name.tga"
done
cp -f "$project_dir/Resources/InventoryCheckedIcon.tga" "$build_dir/Resources/InventoryCheckedIcon.tga"
cp -f "$project_dir/Resources/InventoryInactiveIcon.tga" "$build_dir/Resources/InventoryInactiveIcon.tga"
cp -f "$project_dir/Resources/LiandriCreditsIcon.tga" "$build_dir/Resources/LiandriCreditsIcon.tga"
cp -f "$project_dir/Resources/AccoladePointsIcon.tga" "$build_dir/Resources/AccoladePointsIcon.tga"
for texture_name in BTTimerFont8 BTTimerFont10 BTTimerFont12 BTTimerFont14 BTTimerFont17 BTTimerFont21 BTTimerFont24 BTTimerFont29 BTTimerFont37; do
    cp -f "$project_dir/Resources/$texture_name.bmp" "$build_dir/Resources/$texture_name.bmp"
done
for texture_name in BTTimerFontBold8 BTTimerFontBold10 BTTimerFontBold12 BTTimerFontBold14 BTTimerFontBold17 BTTimerFontBold21 BTTimerFontBold24 BTTimerFontBold29 BTTimerFontBold37; do
    cp -f "$project_dir/Resources/$texture_name.bmp" "$build_dir/Resources/$texture_name.bmp"
done
for texture_name in MedalSapphire MedalIron MedalCopper MedalBronze MedalSilver MedalGold MedalArchitect MedalTAS MedalGleamSweep TopRecordIcon; do
    cp -f "$project_dir/Resources/$texture_name.tga" "$build_dir/Resources/$texture_name.tga"
done
for texture_name in AchievementCategoryTrials AchievementCategoryRecords AchievementCategoryMapChallenges AchievementCategoryDailyTrophies AchievementCategoryServer AchievementCategoryCollection AchievementCategoryExploration AchievementCategoryMastery AchievementCategorySeasonal AchievementCategoryTeam AchievementCategoryDefault; do
    cp -f "$project_dir/Resources/$texture_name.tga" "$build_dir/Resources/$texture_name.tga"
done
for texture_name in CompetitorDossierIcon CompetitorSettingsIcon CompetitorTrophyIcon CompetitorAccoladesIcon CompetitorLockerIcon MedalChallengesIcon TrialActionIcon TrialActionIcons MapVoteTierIcon; do
    cp -f "$project_dir/Resources/$texture_name.tga" "$build_dir/Resources/$texture_name.tga"
done
mkdir -p "$build_dir/Resources/Ghost"
for texture_name in Face01235_Black Face4_BillyDotOutline; do
    cp -f "$project_dir/Resources/Ghost/$texture_name.tga" "$build_dir/Resources/Ghost/$texture_name.tga"
done

mkdir -p "$build_dir/Classes"
rm -f "$build_dir/Classes/"*.uc "$build_dir/Classes/"*.uci
find "$project_dir/Classes" -type f \( -name '*.uc' -o -name '*.uci' \) \
    -exec cp -f {} "$build_dir/Classes/" \;

cd "$system_dir"
./ucc-bin MakeCommandlet "-ini=$project_dir/make.ini"
mv -f "$compiled_package_name.u" "$package_name$version.u"
rm -f "$compiled_package_name.ucl"
