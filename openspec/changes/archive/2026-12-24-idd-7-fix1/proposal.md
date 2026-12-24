## Problem

A date in words can be stored as a day nobody wrote: "二月三十日" (30 February) as 2 March, "April 12 or 13" as 12 April, "April 12, 30" as the next 12 April. Text after the time of a year-first date is ignored ("2027-04-12 10:00 to 2027-04-15").

## Root Cause

Words are read by the date detector of macOS. It finds a date inside a text, ignores the rest, and rolls a day that does not exist over to the next month. Checking its answer against the digits of the text does not see number words, second dates and words such as "last year".

## Proposed Solution

Replace the detector by a closed list of forms that have to match the whole text. Everything else is refused with an error that asks for YYYY-MM-DD.

## Non-Goals

- Natural language in general. "next friday" is refused: it means this week's Friday to some and next week's to others.
- Arguments that are not text (a JSON number as a date): they are ignored, as in 1.7.1.

## Success Criteria

- Random combinations of date words, numbers and signs are either read with every part accounted for, or refused.
- The form the read tools return can be sent back in every region macOS knows.

## Impact

- Affected specs: explicit-dates
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/AppleScriptDate.swift, Tests/CheThingsMCPTests/AppleScriptDateTests.swift, README.md, CHANGELOG.md
  - New: Tests/CheThingsMCPTests/SeededGenerator.swift
  - Removed: (none)
