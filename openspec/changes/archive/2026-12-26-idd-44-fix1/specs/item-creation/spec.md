## MODIFIED Requirements

### Requirement: An error says what was created

When `add_todo`, `add_project` or an item of `create_todos_batch` fails, the error SHALL say which of these three holds: nothing was created; the item was created, with its id; or it is not known whether it was created. The error for a request that was not started and the error for a started request without an answer say this already, and SHALL stay as they are. Every other error SHALL begin with it:

- Nothing was created: the error came before the script that creates the item, or that script was refused because of the missing Automation permission or because Things 3 is not installed.
- Created, with the id: an error other than -1712 came after the item was made. The error SHALL say not to create it again, and SHALL then name the cause. When this server has a text of its own for the number of the error, such as for -600, that text is the cause; for every other number, such as -1728 while Things 3 is installed, the message of the system is. For -1743 there is a text, but the message of the system SHALL be given all the same, because the text for a missing permission asks to retry the call. When the id could not be read, the error SHALL say so.
- Not known: making the item failed with any other error.

When the error of an item of a batch gives an id, the field `id` of that item SHALL hold it as well. An argument of the wrong type, and a call of `add_todo` or `add_project` without a `name`, are refused before the tool begins, with errors of their own.

No error for an item that was created, or for which that is not known, SHALL ask to call the tool again without a look at Things 3 first.

#### Scenario: An argument cannot be used

- **WHEN** a date cannot be read, or the name of a tag holds a comma
- **THEN** the error says that nothing was created

##### Example: a date and a tag

- **WHEN** `add_todo` and `add_project` are called with `when` as `soonish`, and with the tag `a, b`
- **THEN** each error begins with `Nothing was created. Invalid parameter`, and no script runs that creates something

#### Scenario: A later step fails

- **WHEN** the item was made, and a later step such as the move to the area ends with an error
- **THEN** the error says that the item was created and must not be created again

##### Example: errors after the item was made

- **GIVEN** an item that got the id `NEW1`
- **WHEN** the move to its area or list fails with -1728, -600 or -1743
- **THEN** the error begins with `Created with the id NEW1, but not finished. Do not create it again`, for -600 it says that Things 3 is not running, for -1728 and -1743 it ends with the message of the system, and none of them speaks of trying again; with -1712 it is the error for a started request

##### Example: the id cannot be read

- **GIVEN** an item that was made, and whose id cannot be read
- **WHEN** the script ends
- **THEN** the error begins with `Created, but not finished, and its id could not be read. Do not create it again`

#### Scenario: Making the item fails

- **WHEN** the command that makes the item ends with an error
- **THEN** the error says that nothing was created only when macOS refused the request or Things 3 is not installed

##### Example: errors of make

- **WHEN** making the item fails with -1728, -600 or -609, and with -1743
- **THEN** the first three begin with `It is not known whether the item was created`, and the last with `Nothing was created`

#### Scenario: Items of a batch fail in different ways

- **WHEN** items of one batch fail before, after and without the creation of a to-do
- **THEN** each result says for its item what was created

##### Example: five items

- **GIVEN** a batch with a missing area, an item without a place, an item whose move fails after it got the id `NEW2`, an unreadable due date, and an item without a name
- **WHEN** the batch is called
- **THEN** the second succeeds, the third has the id `NEW2` and an error that begins with `Created with the id NEW2`, and the other errors begin with `Nothing was created`
