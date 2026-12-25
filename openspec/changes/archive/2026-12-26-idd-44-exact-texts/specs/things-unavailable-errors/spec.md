## MODIFIED Requirements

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
