#!/bin/sh
set -eu

package_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
project_dir=$(CDPATH= cd -- "$package_dir/.." && pwd)
ut2004_dir=$(CDPATH= cd -- "$project_dir/.." && pwd)
version_file=$package_dir/PackageVersion.txt
version_backup=$(mktemp)
if ! cp -p "$version_file" "$version_backup"; then
    rm -f "$version_backup"
    echo "Cannot back up BTPresentation package version file: $version_file" >&2
    exit 1
fi
publish_succeeded=0
cleanup_publish() {
    status=$?
    trap - EXIT HUP INT TERM
    if [ "$publish_succeeded" -eq 0 ]; then
        if ! cp -p "$version_backup" "$version_file"; then
            echo "Failed to restore BTPresentation package version file: $version_file" >&2
        fi
    fi
    rm -f "$version_backup"
    exit "$status"
}
trap cleanup_publish EXIT
trap 'exit 1' HUP INT TERM

sh "$project_dir/Scripts/Bump-PackageVersion.sh" "$version_file"
sh "$project_dir/BTPlayerRepresentationContract/Make.sh"
sh "$package_dir/Make.sh"

version=$(awk 'NR == 1 { sub(/\r$/, ""); print; exit }' "$version_file")
if [ -z "$version" ] || ! printf '%s\n' "$version" | grep -Eq '^V[[:alnum:]]+$'; then
    echo "Cannot read a valid BTPresentation package version from $version_file" >&2
    exit 1
fi
provider_package=BTPlayerRepresentation$version
for file in BTPlayerRepresentationContract.u "$provider_package.u"; do
    if [ ! -f "$ut2004_dir/System/$file" ]; then
        echo "Required BTPresentation build output missing: $ut2004_dir/System/$file" >&2
        exit 1
    fi
done

out_dir=$project_dir/out/BTPresentation
mkdir -p "$out_dir/System"
cp -f "$ut2004_dir/System/BTPlayerRepresentationContract.u" \
    "$ut2004_dir/System/$provider_package.u" "$out_dir/System/"
cp -f "$package_dir/README.md" "$out_dir/README.md"
cp -f "$project_dir/BTPlayerRepresentationContract/README.md" "$out_dir/Contract-README.md"
publish_succeeded=1
printf 'Published BTPresentation to %s\n' "$out_dir"
