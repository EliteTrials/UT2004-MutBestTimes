#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ut2004_dir=$(CDPATH= cd -- "$project_dir/../.." && pwd)
package_name=BTPlayerRepresentationVX
version=$(awk 'NR == 1 { sub(/\r$/, ""); print; exit }' "$project_dir/PackageVersion.txt")
if [ -z "$version" ] || ! printf '%s\n' "$version" | grep -Eq '^V[[:alnum:]]+$'; then
    echo "Invalid package version in $project_dir/PackageVersion.txt" >&2
    exit 1
fi
output_package_name=BTPlayerRepresentation$version
staging_dir=$ut2004_dir/$package_name
system_dir=$ut2004_dir/System

if [ ! -x "$system_dir/ucc-bin" ]; then
    echo "UT2004 Linux compiler not found or not executable: $system_dir/ucc-bin" >&2
    exit 1
fi
if [ ! -f "$system_dir/BTPlayerRepresentationContract.u" ]; then
    echo "Build BTPlayerRepresentationContract before this package." >&2
    exit 1
fi
mkdir -p "$staging_dir/Classes"
rm -f "$staging_dir/Classes/"*.uc
cp -f "$project_dir/Classes/"*.uc "$staging_dir/Classes/"
rm -f "$system_dir/$package_name.u" "$system_dir/$package_name.ucl"
rm -f "$system_dir/$output_package_name.u" "$system_dir/$output_package_name.ucl"
cd "$system_dir"
./ucc-bin MakeCommandlet -ini="$project_dir/make.ini"
mv -f "$package_name.u" "$output_package_name.u"
rm -f "$package_name.ucl"
