# script-text Specification

## Purpose

Keeps text that a tool receives from being read as part of an AppleScript program or as part of a `things:///` URL.

## Requirements

### Requirement: Text stays inside its string literal

The system SHALL write text from tool arguments into AppleScript only inside string literals, with every quote and backslash escaped, whatever Unicode scalar follows it. AppleScript SHALL read the literal as the text that was given, except that U+001F and U+001E, which separate the fields and records of script output, SHALL be replaced by spaces.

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
