# explicit-dates Specification

## Purpose

Makes an explicit `due_date` or `when` mean the same day on every Mac, whatever its region and time zone, and refuses input whose day is not certain.

## Requirements

### Requirement: AppleScript gets a date as numbers

The system SHALL build an explicit date in AppleScript from its year, month and day, with the time set to midnight, and SHALL NOT pass date text to AppleScript. Where the clocks of the time zone skip midnight on that day, the time SHALL be a later hour of the same day. It SHALL set the day to 1 before the year and the month, so that a short month does not roll over when today is the 31st.

#### Scenario: A to-do gets an explicit date

- **WHEN** `add_todo`, `update_todo` or `add_project` receives an explicit date
- **THEN** the script sets noon, day 1, year, month, day and time 0 on a date value, in this order, and uses that value for the due date or the schedule

##### Example: the script for 2027-04-12

- **GIVEN** any region
- **WHEN** a to-do is updated with `due_date` `2027-04-12` and `when` `2027-04-05`
- **THEN** the script sets the year 2027, the month 4 and the days 12 and 5 as numbers, and contains no `date "`

#### Scenario: Clocks skip midnight on the day

- **WHEN** the time zone of the Mac has no midnight on the day, because clocks go forward at that hour
- **THEN** the date value is on that day, not on the day before

##### Example: six time zones

| Time zone | Day |
| --------- | --- |
| America/Santiago | 2027-09-05 |
| America/Havana | 2026-03-08 |
| Atlantic/Azores | 2027-03-28 |
| Asia/Beirut | 2027-03-28 |
| Africa/Cairo | 2027-04-30 |
| America/Asuncion | 2017-10-01 |

---
### Requirement: A date in digits has one reading everywhere

The system SHALL read a date that is written with digits by the order of its parts and never by the region. Year first is year, month, day. Dots with the year last are day, month, year. Slashes or dashes with the year last SHALL be accepted only when one reading is a real date or both readings are the same day. After a year-first date without spaces, a time SHALL be ignored when it is written as H:MM or H:MM:SS, with or without a fraction, and followed by nothing or by one of AM, PM and a zone (`Z`, `+HH:MM` or `+HHMM`); the day is the written one, whatever the zone. The system SHALL refuse any other form, apart from the one the read tools return, any other text around the date, a day that does not exist, and a year outside 1900 to 2200.

#### Scenario: Digits in different forms

- **WHEN** a date in digits is read in any region or time zone
- **THEN** the result is the same day, or the same refusal

##### Example: forms in digits

| Input | Read as |
| ----- | ------- |
| 2027-04-12 | 2027, 4, 12 |
| 2027/4/2 | 2027, 4, 2 |
| 20270412 | 2027, 4, 12 |
| 2027. 4. 12. | 2027, 4, 12 |
| 2027-04-12T23:00:00Z | 2027, 4, 12 |
| 20270412 15:00 | 2027, 4, 12 |
| 2027-04-12 3:00 PM | 2027, 4, 12 |
| 2027年4月12日 | 2027, 4, 12 |
| 2027年4月12日 10:00 | 2027, 4, 12 |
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
| 2027-04-12 3pm | refused |
| 2027-04-12 3:00 PM +08:00 | refused |
| 2027-04-12 10:00 to 2027-04-15 | refused |

---
### Requirement: Input that is not a date is refused before any script runs

When the text of `due_date` or `when` has none of the accepted forms, the system SHALL return an error that names the value and asks for YYYY-MM-DD, and SHALL NOT run any script for that call. A batch tool SHALL do so for each item by itself: it reports the item as failed and goes on with the others. The keywords of `when` are read without regard to capitals and to spaces around them.

#### Scenario: The value cannot be read

- **WHEN** the text of `due_date` or `when` of a tool for one item is not a date and not one of the keywords
- **THEN** the call fails, and nothing is created or changed

##### Example: text and an empty string

- **GIVEN** a server whose script runner records every script
- **WHEN** `add_todo`, `add_project` or `update_todo` receives `soonish` or an empty string as a date
- **THEN** the error is an invalid parameter that contains `YYYY-MM-DD`, and no script was recorded

#### Scenario: A keyword is written loosely

- **WHEN** `when` is a keyword with capitals or spaces around it
- **THEN** the item is scheduled as for the keyword itself

##### Example: spaces and capitals

- **WHEN** `update_todo` receives `when` ` anytime ` or `Tomorrow`
- **THEN** the script moves the to-do to Anytime, or schedules it for the day after the current date

#### Scenario: One item of a batch has an unreadable date

- **WHEN** a batch tool receives an item whose `due_date` or `when` cannot be read
- **THEN** that item is reported as failed and not created or changed, and the other items are handled

##### Example: two items

- **WHEN** `create_todos_batch` receives one item with `due_date` `soonish` and one with `2027-04-12`
- **THEN** the first is reported as failed with an error that contains `YYYY-MM-DD`, and one script runs, for the second

---
### Requirement: A date in words is read whole or refused

Apart from the form the read tools return, the system SHALL accept these forms in words, and no others: an English month name (whole, its first three letters, or `Sept`) with a day, also written as `12th`, and a four-digit year, in either order, or with the day as `12.` before the month, with or without a weekday; `today`; `tomorrow`; `in N days` and `in N weeks`. Every word and number of the text SHALL belong to the form. The system SHALL refuse a day that does not exist and a weekday that is not the weekday of the date.

#### Scenario: Words in and outside the list

- **WHEN** a text with words is read in any region
- **THEN** the result is the day that all its words and numbers name, or the text is refused

##### Example: forms in words

| Input (today is 24 December 2026) | Read as |
| ----- | ------- |
| 12. April 2027 | 2027, 4, 12 |
| April 12, 2027 | 2027, 4, 12 |
| Monday, April 12, 2027 | 2027, 4, 12 |
| today | 2026, 12, 24 |
| in 3 days | 2026, 12, 27 |
| in 2 weeks | 2027, 1, 7 |
| February 30, 2027 | refused |
| 二月三十日 | refused |
| Monday, April 13, 2027 | refused |
| April 12 | refused |
| April 12. 2027 | refused |
| 12. Mai 28 | refused |
| April 12 or 13, 2027 | refused |
| April 12 last year | refused |
| next friday | refused |
| not tomorrow | refused |

##### Example: 4000 random texts

- **GIVEN** texts put together at random, with a fixed seed, from month names, weekdays, numbers, dates, signs and other words
- **WHEN** `update_todo` receives each of them as `due_date`
- **THEN** it either sets a day whose year, month name or number, day and weekday are exactly the parts of the text, or refuses the text and runs no script

---
### Requirement: The form the read tools return is accepted

The read tools return a date in the full form of the region of the Mac, with the time. The system SHALL accept a date in this form when the region has its usual calendar. The text SHALL be exactly what macOS writes for the day it is read as, apart from the kind of its spaces. The system SHALL refuse the other forms that macOS writes in the region, unless they are among the forms in digits or in words above. When another calendar is chosen for the Mac, the system SHALL read the text as the day it was written for or refuse it, and SHALL refuse it when the calendar names a year by its place in a cycle of 60.

#### Scenario: A date is read and sent back

- **WHEN** a date from a read tool is given as `due_date` or `when` on the same Mac
- **THEN** it is read as the same day

##### Example: every region macOS knows

- **GIVEN** the full form with the time, written for three days in each region that macOS lists, as macOS writes it, with ordinary spaces, and with no-break spaces
- **WHEN** each text is read with that region
- **THEN** each is read as the day it was written for

#### Scenario: A date is written in another way than the read tools write it

- **WHEN** a date in the language of the region has no time, is in the long form, or holds anything else
- **THEN** it is refused

##### Example: a German Mac

| Input | Read as |
| ----- | ------- |
| Montag, 12. April 2027 um 00:00:00 | 2027, 4, 12 |
| Montag, 12. April 2027 | refused |
| 12. März 2027 | refused |
| 12. Mai 28 | refused |
| Dienstag, 12. April 2027 um 00:00:00 | refused |
| Montag, 12. April 2027 um 00:00:00 oder später | refused |

#### Scenario: Another calendar is chosen for the Mac

- **WHEN** a date is written in a calendar that is not the usual one of the region
- **THEN** it is read as the day it was written for, or refused

##### Example: every calendar macOS knows

- **GIVEN** the full form with the time and without it, and the long form, written for days from 1901 to 2199 in each calendar of macOS in four regions
- **WHEN** each text is read with that calendar
- **THEN** none is read as another day, and each text of the Chinese, Korean and Vietnamese lunar calendars is refused
