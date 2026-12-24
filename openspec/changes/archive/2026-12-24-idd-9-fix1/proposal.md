## Problem

A quote or backslash that a combining character follows (U+0301, U+FE0F and about 2200 others) reaches AppleScript source without its escape. The script does not compile, and the text is not written. The separators of the script output slip through in the same way, so a record with such a text is dropped when it is read.

## Root Cause

The escaping compares Swift characters. A quote with a combining character after it is one character, other than the quote, while the AppleScript compiler reads single Unicode scalars.

## Proposed Solution

Escape scalar by scalar. Write down, as requirements, what was already done for text in scripts and in checklist URLs.

## Non-Goals

- Tag names with a comma (issue 13).

## Success Criteria

- For random text in every tool that writes text, the script has the same structure as for a plain word, and the literal holds the text.

## Impact

- Affected specs: script-text
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/AppleScriptText.swift, Tests/CheThingsMCPTests/AppleScriptTextTests.swift, Tests/CheThingsMCPTests/ScriptLiteralTests.swift, Tests/CheThingsMCPTests/ScriptInterpolationGuardTests.swift, Tests/CheThingsMCPTests/IDValidationTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
