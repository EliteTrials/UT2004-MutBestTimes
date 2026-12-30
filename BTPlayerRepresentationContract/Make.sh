#!/bin/sh
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ut2004_dir=$(CDPATH= cd -- "$project_dir/../.." && pwd)
package_name=BTPlayerRepresentationContract
staging_dir=$ut2004_dir/$package_name
system_dir=$ut2004_dir/System

if [ ! -x "$system_dir/ucc-bin" ]; then
    echo "UT2004 Linux compiler not found or not executable: $system_dir/ucc-bin" >&2
    exit 1
fi

mkdir -p "$staging_dir/Classes"
rm -f "$staging_dir/Classes/"*.uc
cp -f "$project_dir/Classes/"*.uc "$staging_dir/Classes/"
rm -f "$system_dir/$package_name.u" "$system_dir/$package_name.ucl"
cd "$system_dir"
./ucc-bin MakeCommandlet -ini="$project_dir/make.ini"
