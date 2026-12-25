#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ut2004_dir=$(CDPATH= cd -- "$project_dir/../.." && pwd)
package_name=$(basename -- "$project_dir")
build_dir=$ut2004_dir/$package_name
system_dir=$ut2004_dir/System

if [ ! -x "$system_dir/ucc-bin" ]; then
    echo "UT2004 Linux compiler not found or not executable: $system_dir/ucc-bin" >&2
    exit 1
fi

client_version_file=$project_dir/../ClientBTimes/PackageVersion.txt
if [ ! -f "$client_version_file" ]; then
    echo "Client package version file missing: $client_version_file" >&2
    exit 1
fi
client_version=$(awk 'NR == 1 { sub(/\r$/, ""); print; exit }' "$client_version_file")
if [ -z "$client_version" ] || ! printf '%s\n' "$client_version" | grep -Eq '^[[:alnum:]]+$'; then
    echo "Invalid client package version in $client_version_file" >&2
    exit 1
fi

version_file=$project_dir/Classes/MutBestTimes.uc
sh "$project_dir/../Scripts/Bump-BuildRevision.sh" "$version_file" BTServerBuildRevision

mkdir -p "$ut2004_dir/BTAPI/Classes"
cp -f "$project_dir/../BTAPI/Classes/BTService.uc" "$ut2004_dir/BTAPI/Classes/"
rm -f "$system_dir/BTAPI.u" "$system_dir/$package_name.u"
mkdir -p "$build_dir/System" "$build_dir/Classes"
cp -R "$project_dir/System/." "$build_dir/System/"
rm -f "$build_dir/Classes/"*.uc "$build_dir/Classes/"*.uci
find "$project_dir/Classes" -type f \( -name '*.uc' -o -name '*.uci' \) \
    -exec cp -f {} "$build_dir/Classes/" \;
for staged_source in "$build_dir/Classes/"*.uc "$build_dir/Classes/"*.uci; do
    [ -f "$staged_source" ] || continue
    if grep -q '@CLIENT_PACKAGE_VERSION@' "$staged_source"; then
        sed -i "s/@CLIENT_PACKAGE_VERSION@/$client_version/g" "$staged_source"
    fi
done

cd "$system_dir"
./ucc-bin editor.MakeCommandlet -SILENTBUILD -AUTO "-ini=$project_dir/make.ini"
