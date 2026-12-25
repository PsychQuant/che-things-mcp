## MODIFIED Requirements

### Requirement: A started script is never reported as not done

When a script that has started gives no result within 300 seconds, or fails because an Apple Event timed out (-1712), the call SHALL fail with an error that says that the request had started, that its change may have been made or may still be made, and that the user should check before trying again. The error SHALL NOT say that nothing was done. The script itself goes on, and the scripts behind it wait for it.

There is one exception: a script that only asks for a project, an area or a list before something is created there (`things-unavailable-errors`, `item-creation`). When it gets no answer, the script that creates has not started, so the call SHALL fail with the error for a call that was not started. That error SHALL name as its cause that Things 3 was busy or did not answer in time, because it does not tell the two apart.

#### Scenario: A started script gets no answer in time

- **WHEN** a script that is not a question before something is created runs longer than the limit, or Things 3 does not answer one of its Apple Events
- **THEN** the call fails with the error for a request that had started

##### Example: a change that is made later

- **GIVEN** a script that runs longer than a limit of 0.2 seconds
- **WHEN** the limit is over
- **THEN** the call fails with the error for a started request while the script still runs, and the script ends later

##### Example: an Apple Event that times out

- **GIVEN** a script that fails with number -1712
- **WHEN** it runs
- **THEN** the error is the one for a started request, not a script error

#### Scenario: A question before something is created gets no answer in time

- **WHEN** the script that asks for a project, an area or a list runs longer than the limit, or Things 3 does not answer its Apple Event
- **THEN** the call fails with the error for a call that was not started, and nothing is created

##### Example: an area

- **GIVEN** `add_todo` with an area
- **WHEN** the question for the area gets no answer in time
- **THEN** the error begins with `Not started, and nothing was done`
