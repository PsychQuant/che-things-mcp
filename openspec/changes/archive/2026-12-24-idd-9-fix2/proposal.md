## Problem

Two things that the tools do since issue 9 are in the changelog and in tests, but in no requirement: an id without the shape of a Things id is refused, and a record of script output with the wrong number of fields is left out.

## Root Cause

The change was made before this repository kept specs.

## Proposed Solution

Write both down as requirements. The guard test for raw values also says what it does not see, and catches a value that is added to a script afterwards.

## Non-Goals

- Keeping or reporting a record that holds a separator (issue 23).

## Success Criteria

- Each of the two has a requirement with an example that a test runs.

## Impact

- Affected specs: script-text
- Affected code:
  - Modified: Tests/CheThingsMCPTests/IDValidationTests.swift, Tests/CheThingsMCPTests/OutputSeparatorTests.swift, Tests/CheThingsMCPTests/ScriptInterpolationGuardTests.swift
  - New: (none)
  - Removed: (none)
