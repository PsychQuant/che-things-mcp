## Problem

A tag name with a comma, such as `a, b`, is written as several tags.

## Root Cause

Things 3 takes the tags of an item as one text, "Tag names separated by comma" in its scripting dictionary. Six places join the names with a comma and a space.

## Proposed Solution

One function joins the names, and refuses a name with a comma before a script runs.

## Non-Goals

- The read tools. They get the same one text from Things 3, so they list a tag whose name has a comma and a space as several.
- `add_tag` and `update_tag`, which write the name of one tag and no list.

## Success Criteria

- No tool that sets tags writes a tag list with a name that holds a comma.

## Impact

- Affected specs: tag-names (new)
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Things/ThingsManager.swift, CHANGELOG.md
  - New: Tests/CheThingsMCPTests/TagNamesTests.swift
  - Removed: (none)
