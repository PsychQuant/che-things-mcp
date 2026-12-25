## Problem

The released binary of 1.8.0 holds 400 absolute paths of the machine that built it, with the name of the local account and of working folders. The binary is public.

## Root Cause

The build script signs what the linker wrote. The linker leaves the source and object files in the debug entries of the symbol table, and the folders of the Swift toolchains in the runtime search paths.

## Proposed Solution

One script takes both out and looks for what is left. The build script runs it before it signs, and the signing script checks once more. A path that is left stops the build.

## Non-Goals

- Binaries that are published already.
- `make install` and `make install-signed`: their binaries stay on the machine that built them.

## Success Criteria

- A universal build holds no path of the machine that built it, and runs.
- A binary with such a path is refused before anything is signed or sent to Apple.

## Impact

- Affected specs: release-binaries (new)
- Affected code: scripts/build-paths.sh, scripts/build-mcpb.sh, scripts/sign-and-notarize.sh, README.md, CHANGELOG.md
