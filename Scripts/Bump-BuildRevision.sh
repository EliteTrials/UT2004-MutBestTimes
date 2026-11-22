#!/bin/sh
set -eu

if [ "$#" -ne 2 ] || [ ! -f "$1" ]; then
    echo "Usage: Bump-BuildRevision.sh <source-file> <revision-constant>" >&2
    exit 1
fi

source_file=$1
revision_constant=$2
case $revision_constant in
    ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*)
        echo "Invalid UnrealScript revision constant name: $revision_constant" >&2
        exit 1
        ;;
esac

revision_tmp=$source_file.tmp.$$
cleanup() {
    status=$?
    trap - EXIT HUP INT TERM
    rm -f "$revision_tmp"
    exit "$status"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

if ! awk -v constant_name="$revision_constant" '
{
    line = $0
    had_cr = sub(/\r$/, "", line)
    const_pattern = "^[ \t]*const " constant_name "[ \t]*=[ \t]*[0-9]+;[ \t]*$"
    number_pattern = "=[ \t]*[0-9]+;"

    if (line ~ "^[ \t]*const " constant_name "[ \t]*=") {
        ++count
        if (!(line ~ const_pattern) || !match(line, number_pattern)) {
            invalid = 1
        } else {
            revision_text = substr(line, RSTART, RLENGTH)
            sub(/^=[ \t]*/, "", revision_text)
            sub(/;$/, "", revision_text)
            revision = revision_text + 0
            if (revision >= 2147483647) {
                invalid = 1
            } else {
                next_revision = revision + 1
                sub(number_pattern, "= " next_revision ";", line)
            }
        }
    }

    printf "%s%s\n", line, had_cr ? "\r" : ""
}
END {
    if (count != 1 || invalid) {
        exit 1
    }
}
' "$source_file" > "$revision_tmp"; then
    echo "Could not increment one $revision_constant constant in $source_file" >&2
    exit 1
fi

mv -f "$revision_tmp" "$source_file"
trap - EXIT HUP INT TERM
printf '%s incremented in %s\n' "$revision_constant" "$source_file"
