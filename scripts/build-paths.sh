#!/bin/bash
# Keep the paths of the build machine out of a released binary (issue 53).
#
# `swift build -c release` leaves absolute paths in two places: the debug entries of the symbol table
# (the source and object files, for a debugger) and the runtime search paths (LC_RPATH) of the Swift
# toolchains. They show the account name and the folders of whoever built the binary.
#
# Usage:
#   scripts/build-paths.sh remove <path/to/binary>   take both out, then sign ad-hoc
#   scripts/build-paths.sh check  <path/to/binary>   look for what is left
#
# Exit codes: 0 done, or nothing found; 1 `check` found a path; 2 it could not be done.
#
# `remove` changes the file, so it has to run before the real signature. The names of functions stay, so
# a crash report still shows them. The script needs only the Xcode command line tools and knows nothing
# about this project: it can be copied to another repository, into a folder below the project folder.

set -euo pipefail
export LC_ALL=C

fail() { echo "Error: $*" >&2; exit 2; }

[[ $# -eq 2 ]] || fail "usage: $0 remove|check <path/to/binary>"
COMMAND="$1"
BINARY="$2"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ -f "$BINARY" ]] || fail "binary not found at $BINARY"
lipo -archs "$BINARY" >/dev/null 2>&1 || fail "$BINARY is not a Mach-O binary"

# The search paths that a user's machine cannot have: all but those in /usr/lib and those that are
# relative to the binary (@loader_path, @executable_path).
foreign_search_paths() {
    local commands
    commands="$(otool -l "$BINARY")" || return 1
    sed -nE '/cmd LC_RPATH$/,/ path /s/^ *path (.*) \(offset [0-9]+\)$/\1/p' <<< "$commands" \
        | awk '!/^@/ && !/^\/usr\/lib(\/|$)/ && !seen[$0]++'
}

# Everything printable that begins with one of the folders below, read from the raw bytes: `strings`
# leaves out the symbol table.
left_paths() {
    local folder status
    for folder in /Users/ /var/folders/ "${HOME:-}" "$PROJECT_DIR"; do
        [[ "$folder" == /?* ]] || continue
        folder="$(sed 's/[][\.*^$+?(){}|]/\\&/g' <<< "$folder")"
        status=0
        grep -aoE "${folder}[ -~]*" "$BINARY" || status=$?
        [[ $status -le 1 ]] || return 1
    done
}

case "$COMMAND" in
remove)
    strip -S "$BINARY" || fail "strip could not change $BINARY"
    PATHS="$(foreign_search_paths)" || fail "could not read the search paths of $BINARY"
    while IFS= read -r path; do
        [[ -n "$path" ]] || continue
        install_name_tool -delete_rpath "$path" "$BINARY" || fail "could not take out the search path $path"
    done <<< "$PATHS"
    # The changes break the signature of the linker, and arm64 does not run a binary without a valid one.
    codesign --force --sign - "$BINARY" || fail "could not sign $BINARY ad-hoc"
    ;;
check)
    TEXTS="$(left_paths)" || fail "could not read $BINARY"
    PATHS="$(foreign_search_paths)" || fail "could not read the search paths of $BINARY"
    FOUND="$(printf '%s\n%s\n' "$TEXTS" "$PATHS" | awk 'NF && !seen[$0]++')"
    if [[ -n "$FOUND" ]]; then
        echo "Error: $BINARY holds paths of this machine ($(wc -l <<< "$FOUND" | tr -d ' ') different). The first ones:" >&2
        sed -n '1,5s/^/         /p' <<< "$FOUND" >&2
        echo "       It must not be signed or published like this. \`$0 remove\` takes out debug entries and" >&2
        echo "       search paths; a path that is still there after it comes from the code or a dependency" >&2
        echo "       (for example #filePath)." >&2
        exit 1
    fi
    echo "  ✓ no path of the build machine in $(basename "$BINARY")"
    ;;
*)
    fail "usage: $0 remove|check <path/to/binary>"
    ;;
esac
