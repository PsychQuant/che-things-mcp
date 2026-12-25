## Problem

Findings of the first verify round of #53. The check looked at the search paths of one architecture only when the file held exactly the one of the Mac, so it could report that nothing was found although a path was there. Search paths that differ between the architectures, or stand twice, could not be taken out. A project that was reached through a link was looked for under the path of the link only.

## Root Cause

`otool` shows one architecture in that case unless it is told to show all, `install_name_tool` works on all architectures at once, and `pwd` gives the path that was used to get there.

## Proposed Solution

Each architecture is treated by itself, all of them are checked, and both paths of the project are looked for. The file is replaced only when everything has worked.

## Non-Goals

- Any change for a binary whose architectures have the same search paths, as the one of this project.

## Success Criteria

- The new Examples hold.

## Impact

- Affected specs: release-binaries
- Affected code: scripts/build-paths.sh
