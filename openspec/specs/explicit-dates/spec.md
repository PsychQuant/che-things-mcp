# explicit-dates Specification

## Purpose

Makes an explicit `due_date` or `when` mean the same day on every Mac, whatever its region and time zone, and refuses input whose day is not certain.

## Requirements

### Requirement: AppleScript gets a date as numbers

The system SHALL build an explicit date in AppleScript from its year, month and day, with the time set to midnight, and SHALL NOT pass date text to AppleScript. It SHALL set the day to 1 before the year and the month, so that a short month does not roll over when today is the 31st.

#### Scenario: A to-do gets an explicit date

- **WHEN** `add_todo`, `update_todo` or `add_project` receives an explicit date
- **THEN** the script sets day 1, year, month, day and time 0 on a date value, and uses that value for the due date or the schedule

##### Example: the script for 2027-04-12

- **GIVEN** any region
- **WHEN** a to-do is updated with `due_date` `2027-04-12` and `when` `2027-04-05`
- **THEN** the script sets the year 2027, the month 4 and the days 12 and 5 as numbers, and contains no `date "`

---
### Requirement: A date in digits has one reading everywhere

The system SHALL read a date that is written with digits by the order of its parts and never by the region. Year first is year, month, day. Dots with the year last are day, month, year. Slashes or dashes with the year last SHALL be accepted only when one reading is a real date or both readings are the same day. A time after a year-first date is ignored. The system SHALL refuse any other form, a day that does not exist, and a year outside 1900 to 2200.

#### Scenario: Digits in different forms

- **WHEN** a date in digits is read in any region or time zone
- **THEN** the result is the same day, or the same refusal

##### Example: forms in digits

| Input | Read as |
| ----- | ------- |
| 2027-04-12 | 2027, 4, 12 |
| 2027/4/2 | 2027, 4, 2 |
| 20270412 | 2027, 4, 12 |
| 2027-04-12T23:00:00Z | 2027, 4, 12 |
| 2027年4月12日 | 2027, 4, 12 |
| 12.04.2027 | 2027, 4, 12 |
| 13/04/2027 | 2027, 4, 13 |
| 04/13/2027 | 2027, 4, 13 |
| 04/04/2027 | 2027, 4, 4 |
| 04/12/2027 | refused |
| 12-04-2027 | refused |
| 4/12/27 | refused |
| 12/4 | refused |
| 2027-02-30 | refused |
| 2027-13-45 | refused |
| 0027-04-12 | refused |

---
### Requirement: A date in words keeps the numbers that were written

The system SHALL accept dates in words, such as `12. April 2027` or `next friday`. When the text holds a year or a day number, the result SHALL have that year and that day, or be the current day plus that number of days, weeks, months or years; otherwise the text is refused.

#### Scenario: Words with and without numbers

- **WHEN** a date in words is read
- **THEN** a written day and year are kept, and a day that does not exist is refused

##### Example: forms in words

| Input | Read as |
| ----- | ------- |
| 12. April 2027 | 2027, 4, 12 |
| April 12, 2027 | 2027, 4, 12 |
| Monday, April 12, 2027 | 2027, 4, 12 |
| February 30, 2027 | refused |
| in 3 days | the third day after today |

---
### Requirement: Input that is not a date is refused before any script runs

The system SHALL return an error that names the value and asks for YYYY-MM-DD, and SHALL NOT run any script for that call.

#### Scenario: The value cannot be read

- **WHEN** `due_date` or `when` of any tool that accepts it is not a date and not one of the keywords
- **THEN** the call fails, and nothing is created or changed

##### Example: text and an empty string

- **GIVEN** a server whose script runner records every script
- **WHEN** `add_todo`, `add_project` or `update_todo` receives `soonish` or an empty string as a date
- **THEN** the error is an invalid parameter that contains `YYYY-MM-DD`, and no script was recorded
