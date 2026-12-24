# area-to-dos Specification

## Purpose

States what `get_todos_in_area` lists, because Things 3 counts a project as a to-do of its area.

## Requirements

### Requirement: The to-dos of an area do not include its projects

`get_todos_in_area` SHALL leave out every item whose id is the id of a project. When the ids of the projects cannot be read, the call SHALL fail with that error, and SHALL NOT return the projects as to-dos.

#### Scenario: An area holds a project

- **WHEN** `get_todos_in_area` is called for an area with to-dos and projects
- **THEN** the result holds the to-dos only

##### Example: one to-do and one project

- **GIVEN** Things 3 lists the items `T1` and `P1` for the area, and `P1` is among the ids of the projects
- **WHEN** the tool is called
- **THEN** the result is `T1`

#### Scenario: The ids of the projects cannot be read

- **WHEN** the script that reads them ends with an error
- **THEN** the call fails with that error

##### Example: an error for the projects

- **GIVEN** Things 3 lists the items `T1` and `P1` for the area, and the script for the ids of the projects fails
- **WHEN** the tool is called
- **THEN** the call fails with the error of that script
