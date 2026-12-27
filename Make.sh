#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ut2004_dir=$(CDPATH= cd -- "$project_dir/.." && pwd)

if [ ! -x "$ut2004_dir/System/ucc-bin" ]; then
    echo "UT2004 Linux compiler not found or not executable: $ut2004_dir/System/ucc-bin" >&2
    exit 1
fi

for package in Core Engine TrialGroup; do
    if [ ! -f "$ut2004_dir/System/$package.u" ]; then
        echo "Required package missing: $ut2004_dir/System/$package.u" >&2
        exit 1
    fi
done

if ! cmp -s "$project_dir/Scripts/Textures/TextureBTimes.utx" \
    "$ut2004_dir/Textures/TextureBTimes.utx"; then
    echo "Development texture is missing or outdated. Run:" >&2
    printf 'sh "%s/Scripts/Install-dev.sh"\n' "$project_dir" >&2
    exit 1
fi

config_template="$project_dir/Scripts/System/MutBestTimes.ini"
config_target="$ut2004_dir/System/MutBestTimes.ini"
if [ ! -e "$config_target" ]; then
    if [ ! -f "$config_template" ]; then
        echo "Default server config missing: $config_template" >&2
        exit 1
    fi
    cp -- "$config_template" "$config_target"
    echo "Installed default server config."
fi

echo "Installation validated. Building BTPlayerRepresentationContract..."
sh "$project_dir/BTPlayerRepresentationContract/Make.sh"
echo "Building BTPlayerRepresentationVX..."
sh "$project_dir/BTPlayerRepresentationVX/Make.sh"
echo "Building ClientBTimes..."
sh "$project_dir/ClientBTimes/Make.sh"
echo "Building ServerBTimes..."
sh "$project_dir/ServerBTimes/Make.sh"

if [ ! -f "$ut2004_dir/System/ServerBTimes.u" ]; then
    echo "Server build did not produce $ut2004_dir/System/ServerBTimes.u" >&2
    exit 1
fi
representation_version=$(awk 'NR == 1 { sub(/\r$/, ""); print; exit }' "$project_dir/BTPlayerRepresentationVX/PackageVersion.txt")
for package in BTPlayerRepresentationContract "BTPlayerRepresentation$representation_version"; do
    if [ ! -f "$ut2004_dir/System/$package.u" ]; then
        echo "Rendering package build missing: $ut2004_dir/System/$package.u" >&2
        exit 1
    fi
done

echo "Client and server builds completed."
