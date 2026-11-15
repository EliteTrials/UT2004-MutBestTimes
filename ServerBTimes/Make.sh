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
if ! next_version=$(awk -F '"' '
    /^const BTVersion[[:space:]]*=/ {
        ++version_count
        gsub(/\r$/, "", $3)

        if ($1 !~ /^const BTVersion[[:space:]]*=[[:space:]]*$/ ||
            $3 !~ /^[[:space:]]*;[[:space:]]*$/ ||
            split($2, components, /\./) != 4) {
            invalid_version = 1
            next
        }

        for (i = 1; i <= 4; ++i) {
            if (components[i] !~ /^[0-9]+$/) {
                invalid_version = 1
            }
        }

        if (!invalid_version) {
            ++components[4]
            next_version = components[1] "." components[2] "." components[3] "." components[4]
        }
    }

    END {
        if (version_count != 1 || invalid_version) {
            exit 1
        }
        print next_version
    }
' "$version_file"); then
    echo "Could not parse one four-part BTVersion in $version_file" >&2
    exit 1
fi

version_tmp=$version_file.tmp.$$
trap 'rm -f "$version_tmp"' EXIT HUP INT TERM
cp -p "$version_file" "$version_tmp"
awk -F '"' -v next_version="$next_version" '
    /^const BTVersion[[:space:]]*=/ {
        sub(/"[^"]*"/, "\"" next_version "\"")
    }
    { print }
' "$version_file" > "$version_tmp"
mv -f "$version_tmp" "$version_file"
trap - 0 HUP INT TERM
printf 'BTVersion bumped to %s\n' "$next_version"

rm -f "$system_dir/$package_name.u"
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
