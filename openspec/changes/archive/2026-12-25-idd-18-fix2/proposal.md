## Problem

The second review of the change for #18 and #15 found that `--store-auth-token` stores the first line of a text with several lines when it asks in a terminal, although the specification said that such a text is refused.

## Root Cause

A terminal hands over one line at a time, and `readpassphrase` stops at the first line break. The program never sees the rest. The check for a line that was cut off compared with a buffer of 4096 bytes, but the terminal keeps at most 1024 of a line.

## Proposed Solution

The specification says what the text is in a terminal. The buffer has the size of the limit of the terminal, so a line that may be cut off is refused.

## Non-Goals

- A question that reads several lines.

## Success Criteria

- In a terminal, a line of 1022 bytes is read whole and one of 1023 bytes is refused.

## Impact

- Affected specs: auth-token
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Auth/AuthTokens.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
