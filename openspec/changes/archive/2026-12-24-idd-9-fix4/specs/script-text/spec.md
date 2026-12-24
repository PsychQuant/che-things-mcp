## MODIFIED Requirements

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
