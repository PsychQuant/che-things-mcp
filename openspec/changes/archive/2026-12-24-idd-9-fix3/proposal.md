## Problem

The spec says that a call with a malformed id fails. The four batch tools that take ids refuse only that item and go on with the others. The tests for malformed ids and for random text do not cover the batch tools, and the guard test does not see a raw value that is added to most of the variables that hold parts of a script.

## Root Cause

The requirement was written from the tools for one item.

## Proposed Solution

Say in the spec what a batch tool does. Add the batch tools to both tests, and the names of the other variables to the guard test.

## Non-Goals

- Changing what the batch tools do.

## Success Criteria

- Each batch tool that takes ids is tested with a malformed one next to a good one.

## Impact

- Affected specs: script-text
- Affected code:
  - Modified: Tests/CheThingsMCPTests/IDValidationTests.swift, Tests/CheThingsMCPTests/ScriptLiteralTests.swift, Tests/CheThingsMCPTests/ScriptInterpolationGuardTests.swift
  - New: (none)
  - Removed: (none)
