#!/bin/sh
set -eu

source_dir=$(CDPATH= cd -- "$1" && pwd)
system_dir=$(CDPATH= cd -- "$2" && pwd)
output_package_path=$3
package_name=BTClientCountryFlags
package_source_dir=$(dirname -- "$system_dir")/$package_name
build_resources_dir=$package_source_dir/Resources/CountryFlags
build_classes_dir=$package_source_dir/Classes
build_ini_path=$package_source_dir/make.ini
license_path=$source_dir/LICENSE
system_package_path=$system_dir/$package_name.u
fingerprint_path=$output_package_path.sha256
temporary_package_path=$output_package_path.$$
temporary_fingerprint_path=$fingerprint_path.$$

output_directory=$(dirname -- "$output_package_path")
mkdir -p "$output_directory"

set -- "$source_dir"/*.tga
if [ ! -f "$1" ]; then
    echo "No country flag TGA files found in $source_dir." >&2
    exit 1
fi
if [ ! -f "$license_path" ]; then
    echo "Country flag license file not found: $license_path" >&2
    exit 1
fi

fingerprint=$(
    {
        printf '%s\n' 'BTClientCountryFlags import format 3'
        license_hash=$(sha256sum -- "$license_path" | awk '{ print $1 }')
        printf 'LICENSE=%s\n' "$license_hash"
        for source_file in "$source_dir"/*.tga; do
            file_name=${source_file##*/}
            file_hash=$(sha256sum -- "$source_file" | awk '{ print $1 }')
            printf '%s=%s\n' "$file_name" "$file_hash"
        done
    } | sha256sum | awk '{ print $1 }'
)

if [ -f "$output_package_path" ] && [ -f "$fingerprint_path" ] \
    && [ "$(cat "$fingerprint_path")" = "$fingerprint" ]; then
    printf 'Country flag texture package is unchanged; reusing %s.\n' "$output_package_path"
    exit 0
fi

ucc_path=$system_dir/ucc-bin
if [ ! -x "$ucc_path" ]; then
    echo "UT2004 Linux compiler not found or not executable: $ucc_path" >&2
    exit 1
fi

printf 'Country flag textures changed; rebuilding %s.utx.\n' "$package_name"
mkdir -p "$build_resources_dir" "$build_classes_dir"
rm -f "$build_resources_dir/"*.tga
flag_count=0
for source_file in "$source_dir"/*.tga; do
    cp -f "$source_file" "$build_resources_dir/${source_file##*/}"
    flag_count=$((flag_count + 1))
done

class_source_path=$build_classes_dir/BTClientCountryFlagResources.uc
{
    printf '%s\n' '// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.' '/*'
    printf '%s\n' 'Third-party flag assets from lipis/flag-icons 7.6.0' \
        'Copyright (c) 2013 Panayiotis Lipiridis' ''
    cat "$license_path"
    printf '\n*/\n\n'
    printf '%s\n' 'class BTClientCountryFlagResources extends Engine.Resource;' ''
    for source_file in "$source_dir"/*.tga; do
        file_name=${source_file##*/}
        texture_name=${file_name%.*}
        printf '#exec texture import name=%s file="Resources/CountryFlags/%s" mips=off DXT=1 LODSet=5\n' \
            "$texture_name" "$file_name"
    done
    printf '\ndefaultproperties\n{\n}\n'
} > "$class_source_path"

cat > "$build_ini_path" <<EOF
[Engine.Engine]
EditorEngine=Editor.EditorEngine

[Core.System]
CacheRecordPath=../System/*.ucl
Paths=../System/*.u
Paths=../Textures/*.utx
Paths=../Sounds/*.uax
Paths=../Music/*.umx
Paths=../StaticMeshes/*.usx
Paths=../Animations/*.ukx

[Editor.EditorEngine]
EditPackages=Core
EditPackages=Engine
EditPackages=$package_name
EOF

rm -f "$system_package_path" "$temporary_package_path" "$temporary_fingerprint_path"
cleanup() {
    rm -f "$temporary_package_path" "$temporary_fingerprint_path"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

(cd "$system_dir" && ./ucc-bin MakeCommandlet "-ini=$build_ini_path")
if [ ! -f "$system_package_path" ]; then
    echo "UCC did not produce $system_package_path." >&2
    exit 1
fi

cp -f "$system_package_path" "$temporary_package_path"
mv -f "$temporary_package_path" "$output_package_path"
printf '%s\n' "$fingerprint" > "$temporary_fingerprint_path"
mv -f "$temporary_fingerprint_path" "$fingerprint_path"
rm -f "$system_package_path" "$system_dir/$package_name.ucl" "$system_dir/$package_name.int"
printf 'Built %s compressed country flag textures into %s.\n' "$flag_count" "$output_package_path"
