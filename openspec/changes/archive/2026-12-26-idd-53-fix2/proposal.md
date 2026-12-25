## Problem

Small findings of the second verify round of #53, about uses that this project does not have but a copy of the script in another repository may have. A link given as the binary was replaced, and the real file kept its paths. A binary for one architecture came out as another kind of file. Some failures ended with the exit code for a path that was found. A file that is cut off could pass the check.

## Root Cause

The script was written for the one universal binary of this project.

## Proposed Solution

A link is refused. A binary for one architecture and the permissions stay as they are. Every failure ends with exit code 2. A file that is cut off is one that cannot be read.

## Non-Goals

- Any change for the binary of this project.

## Success Criteria

- The new Examples hold.

## Impact

- Affected specs: release-binaries
- Affected code: scripts/build-paths.sh
