## MODIFIED Requirements

### Requirement: An error after the first change says so

`update_tag`, `update_todo`, `update_project`, `update_area` and each item of `update_todos_batch` make their changes one after the other. When a change fails after another one was made, the error SHALL begin with the words that a part of the changes may have been made, and SHALL then name the cause with the text that any other script gives for it. That holds for a missing permission (-1743) too, whose text asks to retry the call: unlike a creation (`item-creation`), the same change can be made again without harm. The error for a started request without an answer (-1712) says this already, and SHALL stay as it is. When the first change fails, the error SHALL be the one of any other script.

#### Scenario: A later change fails

- **WHEN** the first change of a call was made and the second one ends with an error
- **THEN** the error says that a part of the changes may have been made

##### Example: each tool

- **GIVEN** a call of each of the four tools with two changes

| Which change fails | Number | The error |
| ------------------ | ------ | --------- |
| none | - | there is none |
| the first | -10000 | a script error |
| the second | -10000 | begins with `A part of the changes may have been made` and ends with the script error |
| the second | -600 | begins with the same words and says that Things 3 is not running |
| the second | -1743 | begins with the same words and gives the steps for the missing permission |
| the second | -1712 | the error for a started request without an answer |

##### Example: an item of a batch

- **GIVEN** `update_todos_batch` with an item that has two changes, of which the second fails, and an item with one change
- **WHEN** the batch is called
- **THEN** the first item fails with an error that begins with `A part of the changes may have been made`, and the second succeeds
