## Problem

In time zones that skip midnight when clocks go forward, a date on that day is stored as the day before. On such a day the full and long forms without a time are refused, although the spec accepts them. With another calendar chosen for the Mac, some forms that macOS writes are refused, and one can be read 60 years off.

## Root Cause

`set time of d to 0` goes back to 23:00 of the day before when the day has no midnight. The parser takes three forms that macOS writes, while the read tools return only one of them, and the calendars that count years in cycles of 60 write a year that is not certain.

## Proposed Solution

Set the date at noon and midnight last, and go 12 hours forward when that has left the day. Accept only the form that the read tools return, and refuse it in a calendar that counts years in cycles.

## Non-Goals

- Reading every date in every calendar that can be chosen for a Mac.

## Success Criteria

- AppleScript builds the given day in six time zones that skip midnight on it.
- No text in any calendar of macOS is read as another day.

## Impact

- Affected specs: explicit-dates
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/AppleScriptDate.swift, Tests/CheThingsMCPTests/AppleScriptDateTests.swift, docs/applescript-reference.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
