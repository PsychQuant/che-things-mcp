## MODIFIED Requirements

### Requirement: Waiting for a turn is limited

The scripts of one tool call SHALL wait at most 120 seconds for their turns, all together. When the time is over, the call SHALL fail with an error that says that it was not started and nothing was done, also while the main thread is still busy, and the script SHALL never run. Every tool that changes something SHALL do it in its last script, so that the error is true for the call, and for one item of a batch.

#### Scenario: A script gets no turn in time

- **WHEN** the main thread is busy until the waiting time is over
- **THEN** the waiting call fails, and its script does not run later

##### Example: a call behind a slow one

- **GIVEN** a script that keeps the main thread busy, and a call with a waiting time of 0.2 seconds
- **WHEN** the time is over
- **THEN** the call fails with `Not started, and nothing was done` before the slow script ends, and its own script does not run after that

##### Example: the scripts of one call wait together

- **GIVEN** a call with a waiting time of 10 seconds
- **WHEN** its first script waits for one second
- **THEN** less than 9.8 seconds are left for its other scripts

##### Example: a later script has only the time that is left

- **GIVEN** a call with a waiting time of 30 seconds, whose scripts have waited for 29.8 seconds, and a script of another call that keeps the main thread busy
- **WHEN** the call asks for its next script
- **THEN** it fails as not started long before 30 seconds have passed again, and that script never runs

---
### Requirement: A started script is never reported as not done

When a script that has started gives no result within 300 seconds, or fails because an Apple Event timed out (-1712), the call SHALL fail with an error that says that the request had started, that its change may have been made or may still be made, and that the user should check before trying again. The error SHALL NOT say that nothing was done. The script itself goes on, and the scripts behind it wait for it.

There is one exception: a script that only asks for a project, an area or a list before something is created there (`things-unavailable-errors`, `item-creation`). When it gets no answer, the script that creates has not started, so the call SHALL fail with the error for a call that was not started. That error SHALL name as its cause that Things 3 was busy or did not answer in time, because it does not tell the two apart.

#### Scenario: A started script gets no answer in time

- **WHEN** a script runs longer than the limit, or Things 3 does not answer one of its Apple Events
- **THEN** the call fails with the error for a request that had started

##### Example: a change that is made later

- **GIVEN** a script that runs longer than a limit of 0.2 seconds
- **WHEN** the limit is over
- **THEN** the call fails with the error for a started request while the script still runs, and the script ends later

##### Example: an Apple Event that times out

- **GIVEN** a script that fails with number -1712
- **WHEN** it runs
- **THEN** the error is the one for a started request, not a script error

##### Example: a question before something is created

- **GIVEN** `add_todo` with an area
- **WHEN** the question for the area gets no answer in time
- **THEN** the error begins with `Not started, and nothing was done`
