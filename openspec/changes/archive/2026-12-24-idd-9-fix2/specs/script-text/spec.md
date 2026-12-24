## ADDED Requirements

### Requirement: An id is checked before it is used

The system SHALL accept as the id of a to-do, project, area or tag only 1 to 64 characters of `A`–`Z`, `a`–`z`, `0`–`9` and `-`. For any other id the call SHALL fail with an invalid-parameter error before a script is run or a URL is opened.

#### Scenario: An id with other characters

- **WHEN** a tool receives an id with a character outside this set, an empty id, or one that is longer
- **THEN** the call fails, no script is run and no URL is opened

##### Example: an id that closes the literal

- **GIVEN** the id `x" & y`
- **WHEN** each tool that takes an id receives it
- **THEN** each call fails with an invalid-parameter error, and neither a script nor a URL was produced

### Requirement: Script output is read by its field count

The system SHALL separate the fields of a record in script output with U+001F and records with U+001E, and SHALL read any other text in a field as it is. A record that does not have exactly the fields of its kind, because a text in Things 3 holds one of the two characters, SHALL be left out of the result; the records around it SHALL be read.

#### Scenario: A text in Things 3 holds a separator

- **WHEN** a record of script output has more or fewer fields than its kind
- **THEN** the result does not have that record, and has every other one

##### Example: a record with one field too many

- **GIVEN** the output has a to-do with 11 fields followed by a to-do with 10
- **WHEN** it is read
- **THEN** the result is the second to-do only

#### Scenario: A text holds the separators of earlier versions

- **WHEN** a name, a note or a tag holds `|||` or `###`
- **THEN** it is read as it is

##### Example: a name with both

- **GIVEN** a to-do with the name `a|||b###c`
- **WHEN** it is read
- **THEN** its name is `a|||b###c`, and its other fields are its own
