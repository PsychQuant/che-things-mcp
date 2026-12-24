# script-text Specification

## Purpose

Keeps text that a tool receives from being read as part of an AppleScript program or as part of a `things:///` URL.

## Requirements

### Requirement: Text stays inside its string literal

The system SHALL write text from tool arguments into AppleScript only inside string literals, with every quote and backslash escaped, whatever Unicode scalar follows it. AppleScript SHALL read the literal as the text that was given, with two exceptions. U+001F and U+001E, which separate the fields and records of script output, SHALL be replaced by spaces. A U+FEFF that is the first character of the text is left out by AppleScript.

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

---
### Requirement: Checklist URLs carry encoded values

The system SHALL percent-encode the checklist text and the auth token in `things:///` URLs, `&`, `=`, `+`, `?` and `#` included, so that neither can add a parameter.

#### Scenario: Checklist text and the token go into a URL

- **WHEN** `add_checklist_items` or `set_checklist_items` is called with a token set
- **THEN** the URL has only the parameters the tool writes

##### Example: a token with an ampersand

- **GIVEN** the token `a&b=c+d`
- **WHEN** a checklist item is added
- **THEN** the URL carries the token as `a%26b%3Dc%2Bd`

---
### Requirement: An id is checked before it is used

The system SHALL accept as the id of a to-do, project, area or tag only 1 to 64 characters of `A`–`Z`, `a`–`z`, `0`–`9` and `-`. For any other id the call SHALL fail with an invalid-parameter error before a script is run or a URL is opened. A batch tool SHALL do so for each item by itself: it reports the item as failed and goes on with the others.

#### Scenario: An id with other characters

- **WHEN** a tool for one item receives an id with a character outside this set, an empty id, or one that is longer
- **THEN** the call fails, no script is run and no URL is opened

##### Example: an id that closes the literal

- **GIVEN** the id `x" & y`
- **WHEN** each tool that takes one id receives it
- **THEN** each call fails with an invalid-parameter error, and neither a script nor a URL was produced

#### Scenario: One item of a batch has an id with other characters

- **WHEN** a batch tool receives an item whose id is not accepted
- **THEN** that item is reported as failed and no script holds its id, and the other items are handled

##### Example: two items

- **GIVEN** the ids `x" & y` and `57BMhr9XYnzqypyo1uWFfY`
- **WHEN** each batch tool that takes ids receives both
- **THEN** the first item is reported as failed with an invalid-parameter error, and scripts run for the second only

---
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
