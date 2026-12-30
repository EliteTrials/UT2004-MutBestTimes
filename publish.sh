#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ut2004_dir=$(CDPATH= cd -- "$project_dir/.." && pwd)

client_version_file=$project_dir/ClientBTimes/PackageVersion.txt
client_version_backup=$(mktemp)
if ! cp -p "$client_version_file" "$client_version_backup"; then
    rm -f "$client_version_backup"
    echo "Cannot back up client package version file: $client_version_file" >&2
    exit 1
fi
publish_succeeded=0
cleanup_publish() {
    status=$?
    trap - EXIT HUP INT TERM
    if [ "$publish_succeeded" -eq 0 ]; then
        if ! cp -p "$client_version_backup" "$client_version_file"; then
            echo "Failed to restore client package version file: $client_version_file" >&2
        fi
    fi
    rm -f "$client_version_backup"
    exit "$status"
}
trap cleanup_publish EXIT
trap 'exit 1' HUP INT TERM

sh "$project_dir/Scripts/Bump-PackageVersion.sh" "$client_version_file"
sh "$project_dir/Make.sh"

client_version=$(awk 'NR == 1 { sub(/\r$/, ""); print; exit }' "$client_version_file")
if [ -z "$client_version" ] || ! printf '%s\n' "$client_version" | grep -Eq '^V[[:alnum:]]+$'; then
    echo "Cannot read a valid client package version from $client_version_file" >&2
    exit 1
fi
client_package=ClientBTimes$client_version
for file in "$client_package.u" BTAPI.u ServerBTimes.u ServerBTimes.ucl; do
    if [ ! -f "$ut2004_dir/System/$file" ]; then
        echo "Required build output missing: $ut2004_dir/System/$file" >&2
        exit 1
    fi
done

out_dir=$project_dir/out
mkdir -p "$out_dir/System" "$out_dir/Textures" "$out_dir/Web"
rm -f "$out_dir/System/BTPlayerRepresentationContract.u" \
    "$out_dir"/System/BTPlayerRepresentationV*.u
cp -f "$ut2004_dir/System/$client_package.u" \
    "$ut2004_dir/System/BTAPI.u" \
    "$ut2004_dir/System/ServerBTimes.u" \
    "$ut2004_dir/System/ServerBTimes.ucl" \
    "$project_dir/ServerBTimes/System/BTAchievements.ini" "$out_dir/System/"
cp -f "$project_dir/ClientBTimes/Resources/CountryFlags/LICENSE" \
    "$out_dir/System/BTClientCountryFlags.LICENSE"
if [ -f "$ut2004_dir/System/ServerBTimes.int" ]; then
    cp -f "$ut2004_dir/System/ServerBTimes.int" "$out_dir/System/"
fi
cp -R "$project_dir/Scripts/Textures/." "$out_dir/Textures/"
cp -R "$project_dir/ServerBTimes/Web/." "$out_dir/Web/"
publish_succeeded=1
printf 'Published build to %s\n' "$out_dir"
