# things-unavailable-errors Specification

## Purpose

Tells the user that Things 3 is missing or not running, instead of passing on an AppleScript error that does not name the cause.

## Requirements

### Requirement: A missing or stopped Things 3 is recognised by the error number

The system SHALL decide from the AppleScript error number whether Things 3 is unavailable, and SHALL NOT use the language of the message for that decision. Error -600 means that the application is not running. Errors -1728, -2740, -2741 and -10814 mean that Things 3 is not installed only when macOS finds no application with the Things 3 bundle id; otherwise the error SHALL stay a script error with its own message. The English message text SHALL be read only when the error has no number.

#### Scenario: The message is in another language

- **WHEN** a script fails and the message is localized
- **THEN** the reported error depends on the number and on whether Things 3 is installed

##### Example: numbers with a localized message

| Error number | Things 3 installed | Reported as |
| ------------ | ------------------ | ----------- |
| -600 | yes | not running |
| -600 | no | not installed |
| -1728 | no | not installed |
| -2740 | no | not installed |
| -2741 | no | not installed |
| -10814 | no | not installed |
| -1728 | yes | script error with its message |
| -2741 | yes | script error with its message |
| -1700 | no | script error with its message |

#### Scenario: A script error quotes the English text

- **WHEN** an error has a number that does not concern a missing application and its message contains the text "Application isn't running"
- **THEN** it stays a script error

##### Example: a project with that name

- **GIVEN** Things 3 is installed
- **WHEN** a script fails with number -1728 and the message `Can't get project "Application isn't running".`
- **THEN** the error is a script error with that message

#### Scenario: The error has no number

- **WHEN** an error carries only an English message that says that the application is not running or cannot be found
- **THEN** it is mapped by the text, with a straight or a typographic apostrophe

##### Example: both apostrophes

- **GIVEN** Things 3 is installed
- **WHEN** the message is `Application isn't running.` or `Application isn’t running.` and there is no number
- **THEN** the error is "not running"

---
### Requirement: The message fits the cause

The system SHALL tell a user whose Things 3 is not running to open it, and SHALL NOT say that it is not installed.

#### Scenario: Things 3 is installed but not running

- **WHEN** the error is "not running"
- **THEN** the message asks the user to open Things 3 and does not contain "not installed"

##### Example: the text for a stopped application

- **GIVEN** Things 3 is installed and not running
- **WHEN** the error text is shown
- **THEN** it contains "Open Things 3" and does not contain "not installed"

---
### Requirement: A project is reported as not found only when there is none

Before `add_todo` or `create_todos_batch` creates a to-do in a project, the system SHALL ask Things 3 how many projects have that name. It SHALL report the project as not found when the answer is none, or error -1728 while macOS finds Things 3. For error -1728 without Things 3 it SHALL report that Things 3 is not installed. When the question gets no answer in time, the call SHALL fail as not started, because the script that creates the to-do has not started. Every other error SHALL be reported as for any other script, after the words that nothing was created. In all these cases the to-do SHALL NOT be created.

#### Scenario: The question fails

- **WHEN** the script that looks for the project ends with an error
- **THEN** the project is reported as not found only for error -1728, and only when Things 3 is installed

##### Example: counts and error numbers

| Answer | Reported as |
| ------ | ----------- |
| 0 projects | project not found |
| 1 project | the to-do is created |
| 2 projects | the to-do is created |
| error -1728 | project not found |
| error -1728, and there is no Things 3 | not installed |
| error -600 | not running |
| error -1743 | not authorized |
| error -1712 | not started, nothing was done |
