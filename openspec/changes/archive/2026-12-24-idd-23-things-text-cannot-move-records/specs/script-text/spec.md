## MODIFIED Requirements

### Requirement: Script output is read by its field count

The scripts that read items from Things 3 SHALL return a list of records, each a list of texts, so that no character in a text marks where a field or a record ends. The system SHALL take each value out of that result, replace every U+001F and U+001E in it by a space, whatever Unicode scalar follows it, and read any other text as it is. A name, a note or a tag SHALL NOT be able to hide a record, to add one or to move a field. When a value is not text, or a record does not have exactly the fields of its kind, the call SHALL fail with an error; the system SHALL NOT leave the record out without a word.

#### Scenario: A text in Things 3 holds a separator

- **WHEN** a name, a note or a tag holds U+001F or U+001E
- **THEN** the result has the same records and fields as without it, and the text has a space in its place

##### Example: a name that would hide its record

- **GIVEN** a script returns two tags, the first with the name `a`, U+001F, `b`
- **WHEN** the tags are read
- **THEN** the result is both tags, the first with the name `a b`

##### Example: a name that would forge a record

- **GIVEN** a script returns one tag with the name `a`, U+001F, U+001E, `T9`, U+001F, `forged`, U+001F
- **WHEN** the tags are read
- **THEN** the result is one tag

##### Example: a separator with a combining accent

- **GIVEN** a script returns one tag with the name `a`, U+001F, U+0301, `b`
- **WHEN** the tags are read
- **THEN** the result is one tag with the name `a`, space, U+0301, `b`

#### Scenario: A record cannot be read

- **WHEN** a script returns a record with more or fewer fields than its kind, or with a value that is not text
- **THEN** the call fails with an error

##### Example: a record with one field too many

- **GIVEN** the output has a to-do with 11 fields followed by a to-do with 10
- **WHEN** it is read
- **THEN** the call fails with a script error

##### Example: a value that is not text

- **GIVEN** a script returns a record that holds `missing value`
- **WHEN** it is run
- **THEN** the call fails with a script error

#### Scenario: A text holds the separators of earlier versions

- **WHEN** a name, a note or a tag holds `|||` or `###`
- **THEN** it is read as it is

##### Example: a name with both

- **GIVEN** a to-do with the name `a|||b###c`
- **WHEN** it is read
- **THEN** its name is `a|||b###c`, and its other fields are its own
