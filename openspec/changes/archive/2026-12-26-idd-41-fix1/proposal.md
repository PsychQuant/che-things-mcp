## Problem

A finding of the verify rounds of #41. After a part of the changes, an error -1743 gives the text with the steps for the permission. `item-changes` does not say so, and `item-creation` asks for the opposite after an item was created.

## Root Cause

The behaviour was added in a verify round, with a test and a code comment, but not in the spec.

## Proposed Solution

The requirement names the text for -1743 and the reason for the difference; the example has a row for it.

## Non-Goals

- Any change of behaviour.

## Success Criteria

- A reader of both specs knows why the two texts differ.

## Impact

- Affected specs: item-changes
- Affected code: (none)
