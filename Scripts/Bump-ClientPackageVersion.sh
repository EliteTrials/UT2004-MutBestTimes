#!/bin/sh
set -eu

if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
    echo "Usage: Bump-ClientPackageVersion.sh <version-file>" >&2
    exit 1
fi

version_file=$1
version_tmp=$version_file.tmp.$$
cleanup() {
    status=$?
    trap - EXIT HUP INT TERM
    rm -f "$version_tmp"
    exit "$status"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

if ! awk '
NR == 1 {
    line = $0
    had_cr = sub(/\r$/, "", line)
    if (line !~ /^V[0-9]+[a-z]$/) {
        invalid = 1
    } else {
        letter = substr(line, length(line), 1)
        generation = substr(line, 2, length(line) - 2)
        if (letter == "z") {
            generation += 1
            letter = "a"
        } else {
            letter = sprintf("%c", index("abcdefghijklmnopqrstuvwxyz", letter) + 96)
        }
        next_version = "V" generation letter
    }
}
NR > 1 { invalid = 1 }
END {
    if (NR != 1 || invalid) {
        exit 1
    }
    printf "%s%s\n", next_version, had_cr ? "\r" : ""
}
' "$version_file" > "$version_tmp"; then
    echo "Could not increment package version in $version_file" >&2
    exit 1
fi

old_version=$(sed -n '1{s/\r$//;p;}' "$version_file")
new_version=$(sed -n '1{s/\r$//;p;}' "$version_tmp")
mv -f "$version_tmp" "$version_file"
trap - EXIT HUP INT TERM
printf 'Client package version %s -> %s\n' "$old_version" "$new_version"
