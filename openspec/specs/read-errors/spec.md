# read-errors Specification

## Purpose

Keeps a read tool from returning names that are missing as if they were empty when Things 3 does not answer.

## Requirements

### Requirement: A read without an answer is an error

These reads can find nothing: the project and the area of a to-do in a list or in the selection, the number of projects with an area and the area of a project, and the parent of a tag. When one of them ends with an error, the system SHALL go by its number. For -1712 (no answer in time), -600 (not running), -609 (connection lost) and -1743 (no permission), and for no other number, the script SHALL end with that error, and the tool SHALL report it as for every other script. Every other number SHALL count as empty. Things 3.25 gives -1728 for one to-do without a project or area and for one project without an area; what it gives for a tag without a parent, for a whole list and in other versions has not been measured, so a number that was not expected must not make the whole list fail. A number of projects with an area that cannot be read counts as 0. An area that counts as empty leaves the project out of `get_projects_in_area`, as before.

#### Scenario: Things 3 does not answer a question

- **WHEN** one of these reads ends with -1712, -600, -609 or -1743
- **THEN** the tool fails with the error for that number, and returns no items

##### Example: each question and each number

- **GIVEN** each question of `get_today`, `get_selected_todos`, `get_projects`, `get_projects_in_area` and `get_tags` that can find nothing, for the whole list and for one item

| Error number | Result |
| ------------ | ------ |
| -1712 | the error for a started request without an answer |
| -600 | not running |
| -609 | a script error with its message |
| -1743 | not authorized |

#### Scenario: The question finds nothing

- **WHEN** one of these reads ends with any other error
- **THEN** names or parents that were asked for the whole list are asked for item by item, a question for one item leaves its name empty, and only `get_projects_in_area` can leave out an item

##### Example: each question

- **GIVEN** the same questions
- **WHEN** one of them ends with -1728, -1700 or -10000
- **THEN** only the name that was asked for in a question for one item is empty, and only `get_projects_in_area` leaves out the project whose area was asked for
