## Problem

The spec says that AppleScript reads a text as it was given and names one exception. There is a second one: AppleScript leaves out a U+FEFF, an invisible character, that is the first of a text. Version 1.7.1 did the same.

## Root Cause

The sentence was written without trying each character at the start of a literal.

## Proposed Solution

Name the exception in the spec and pin it with a test.

## Non-Goals

- Keeping the character. It is invisible, and nobody asked for it.

## Success Criteria

- The spec names every character that AppleScript does not read as it was given.

## Impact

- Affected specs: script-text
- Affected code:
  - Modified: Tests/CheThingsMCPTests/AppleScriptTextTests.swift
  - New: (none)
  - Removed: (none)
