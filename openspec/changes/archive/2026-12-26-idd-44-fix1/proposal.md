## Problem

A finding of the first verify round of #44 and #45. In `item-creation`, the cause of an error after the item was made is named "by the number of the error, with one exception", -1743. That is not exact: a number without a text of its own, such as -1728 while Things 3 is installed, gives the message of the system as well, and the example of the same requirement says so.

## Root Cause

The exception was added for the one number that has a text and does not use it. The numbers without a text were not named.

## Proposed Solution

The requirement says when the server's own text is used, when the message of the system is, and why -1743 belongs to the second group.

## Non-Goals

- Any change of behaviour.

## Success Criteria

- The requirement and its example say the same for -1728, -600 and -1743.

## Impact

- Affected specs: item-creation
- Affected code: (none)
