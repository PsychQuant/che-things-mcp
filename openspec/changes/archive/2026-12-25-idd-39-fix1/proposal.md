## Problem

A finding of the third verify round of #39, #40 and #36. In `script-turns`, the example of a question before something is created stands under the scenario of a started script without an answer. That scenario asks for the error for a started request; the example, the requirement and the code give `Not started, and nothing was done`.

## Root Cause

The exception was added to the requirement and as an example, but the scenario was not changed.

## Proposed Solution

The question has a scenario of its own, and the first scenario leaves it out.

## Non-Goals

- Any change of behaviour.

## Success Criteria

- No scenario of `script-turns` contradicts one of its examples.

## Impact

- Affected specs: script-turns
- Affected code: (none)
