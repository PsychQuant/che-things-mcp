# tool-arguments Specification

## Purpose

Keeps an argument that a tool cannot use from being ignored without an error.

## Requirements

### Requirement: An argument of the wrong type is refused

Before a tool runs, the system SHALL compare every argument that the tool defines with the type in the `inputSchema` of the tool, and the elements of lists and the fields of batch items with theirs. When a value has another type, the call SHALL fail with an error that names the place of the value and says that the whole call was refused and nothing was done, and no script SHALL run and no URL SHALL be opened. For a batch tool this SHALL hold for the whole call: one value of the wrong type refuses every item. The description of `create_todos_batch`, which promises a result for each item, SHALL say so. This check comes first: where another spec fails only the item of a batch that has a bad id, date or tag name, it speaks of values that passed this check. A text that the MCP library hands over as binary data SHALL be refused too: the library does this with most texts that begin with `data:` and have a comma. An argument that the tool does not define SHALL be ignored.

#### Scenario: A value has another type than the schema

- **WHEN** a tool is called with a value of another type than its schema gives
- **THEN** the call fails with an error that names the place of the value and says that nothing was done, and nothing is created or changed

##### Example: values of the wrong type

- **GIVEN** the calls in the table
- **WHEN** each is made
- **THEN** it fails with an error whose message starts with the text in the last column and ends with `The whole call was refused; nothing was done.`

| Tool | Argument | Error starts with |
| ---- | -------- | ----------------- |
| `add_todo` | `due_date`: 20270412 | `Invalid parameter: due_date must be text, not a number` |
| `add_todo` | `when`: 5 | `Invalid parameter: when must be text, not a number` |
| `update_todo` | `tags`: [1] | `Invalid parameter: tags[0] must be text, not a number` |
| `update_todo` | `tags`: "a" | `Invalid parameter: tags must be a list, not text` |
| `complete_todo` | `completed`: "false" | `Invalid parameter: completed must be true or false, not text` |
| `set_checklist_items` | `items`: [{"title": "a"}] | `Invalid parameter: items[0] must be text, not an object` |

##### Example: one wrong value in a batch

- **GIVEN** `create_todos_batch` with two items, the second with `due_date`: 20270412
- **WHEN** it is called
- **THEN** it fails with an error that names `items[1].due_date` and ends with `The whole call was refused; nothing was done.`, and the first item is not created

##### Example: the description of the tool

- **GIVEN** the list of tools
- **WHEN** a client reads the description of `create_todos_batch`
- **THEN** it says that a value of the wrong type refuses the whole call

##### Example: a text that the library takes for a data URL

- **GIVEN** `update_todo` with `notes`: "data:text/plain,hello" or "data: age, sex and income"
- **WHEN** it is called
- **THEN** it fails with an error that names `notes`, says that most text that begins with `data:` and has a comma arrives as binary data, and says to begin it in another way

---
### Requirement: null counts as not given

The value `null` for an argument, or for a field of a batch item, SHALL count as not given. As an element of a list it SHALL count as a value of the wrong type.

#### Scenario: An argument is null

- **WHEN** a tool is called with `null` for an argument
- **THEN** the call does what it does without that argument

##### Example: null for a due date and for a name

- **GIVEN** `add_todo` with a name and `due_date`: null, `add_todo` with `name`: null, and `update_todo` with `tags`: [null]
- **WHEN** each is called
- **THEN** the first creates a to-do without a deadline, the second fails because `name` is required, and the third fails with an error that names `tags[0]`
