# tool-replies Specification

## Purpose

States what the text that a tool returns must be, apart from the items that the read tools list.

## Requirements

### Requirement: Replies that quote a name are valid JSON

When `move_todo`, `move_project` or `show_list` succeeds, its reply SHALL be valid JSON for every name, and the message SHALL hold the name as it was given.

#### Scenario: A name has characters that JSON escapes

- **WHEN** one of the three tools succeeds with a name that holds a quote, a backslash or a line break
- **THEN** the reply can be read as JSON, and its message holds that name

##### Example: names with a quote, a backslash and a line break

- **GIVEN** the names `The "big" one`, `a\b` and `a`, line break, `b`
- **WHEN** `move_todo` moves a to-do to a project or a list with that name, `move_project` moves a project to such an area, and `show_list` shows such a list
- **THEN** each reply has `success` true and a `message` that holds the name
