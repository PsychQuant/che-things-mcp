# tag-names Specification

## Purpose

Keeps the tags that a tool sets on an item from becoming other tags.

## Requirements

### Requirement: A tag name with a comma is refused

Things 3 takes the tags of a to-do, a project or an area as one text with the names separated by commas. When a name in the `tags` of a tool holds a comma, the system SHALL refuse the item with an error that quotes the name, and SHALL NOT run a script for it.

#### Scenario: Tags are set

- **WHEN** a tool that creates or updates a to-do, a project or an area receives tags
- **THEN** a name with a comma is refused, and other names are written as they were given

##### Example: a name with a comma in every tool

- **GIVEN** the tags `ok` and one of `a, b`, `a,b`, and `a`, comma, U+0301, `b`
- **WHEN** `add_todo`, `update_todo`, `add_project`, `update_project`, `add_area`, `update_area` and the batch tools `create_todos_batch` and `update_todos_batch` receive them
- **THEN** each reports an error that quotes the name, and no script runs

##### Example: names without a comma

- **GIVEN** the tags `home`, `重要，急`
- **WHEN** `update_todo` receives them
- **THEN** the script sets `home, 重要，急`
