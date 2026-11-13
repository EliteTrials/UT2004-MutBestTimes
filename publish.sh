#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ut2004_dir=$(CDPATH= cd -- "$project_dir/.." && pwd)

sh "$project_dir/Make.sh"

version=$(sed -n 's/^version=//p' "$project_dir/ClientBTimes/Make.sh")
if [ -z "$version" ]; then
    echo "Cannot determine client version from ClientBTimes/Make.sh" >&2
    exit 1
fi
client_package=ClientBTimes$version
for file in "$client_package.u" ServerBTimes.u ServerBTimes.ucl; do
    if [ ! -f "$ut2004_dir/System/$file" ]; then
        echo "Required build output missing: $ut2004_dir/System/$file" >&2
        exit 1
    fi
done

out_dir=$project_dir/out
mkdir -p "$out_dir/System" "$out_dir/Textures" "$out_dir/Web"
cp -f "$ut2004_dir/System/$client_package.u" \
    "$ut2004_dir/System/ServerBTimes.u" \
    "$ut2004_dir/System/ServerBTimes.ucl" \
    "$project_dir/ServerBTimes/System/BTAchievements.ini" "$out_dir/System/"
if [ -f "$ut2004_dir/System/ServerBTimes.int" ]; then
    cp -f "$ut2004_dir/System/ServerBTimes.int" "$out_dir/System/"
fi
cp -R "$project_dir/Scripts/Textures/." "$out_dir/Textures/"
cp -R "$project_dir/ServerBTimes/Web/." "$out_dir/Web/"
printf 'Published build to %s\n' "$out_dir"
