## MODIFIED Requirements

### Requirement: Text stays inside its string literal

The system SHALL write text from tool arguments into AppleScript only inside string literals, with every quote and backslash escaped, whatever Unicode scalar follows it. AppleScript SHALL read the literal as the text that was given, with two exceptions. U+001F and U+001E, which the system puts between the fields and records that it reads from a script, SHALL be replaced by spaces. A U+FEFF that is the first character of the text is left out by AppleScript.

#### Scenario: Text with characters that AppleScript reads

- **WHEN** a tool receives text that holds quotes, backslashes, line breaks, separators or combining characters
- **THEN** the script has the same structure as for a plain word, and one of its literals holds the text

##### Example: a combining character after a quote

- **GIVEN** the text `a"` followed by U+0301
- **WHEN** it is escaped
- **THEN** the result is `a\"` followed by U+0301

##### Example: 300 random texts in every tool

- **GIVEN** texts put together at random, with a fixed seed, from those characters
- **WHEN** each tool that writes text into a script receives them
- **THEN** outside its literals each script is the same as for a plain word, and a literal holds the text

#### Scenario: The first character of a text is U+FEFF

- **WHEN** AppleScript reads the literal of a text that begins with U+FEFF
- **THEN** it reads the text without that character, and keeps a U+FEFF anywhere else

##### Example: at the start and in the middle

| Text | Read as |
| ---- | ------- |
| U+FEFF, `ab` | `ab` |
| `a`, U+FEFF, `b` | `a`, U+FEFF, `b` |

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
