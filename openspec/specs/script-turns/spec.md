# script-turns Specification

## Purpose

Says how the scripts of the tools share the main thread, how long a tool call waits for them, and what it reports when it does not wait any longer.

## Requirements

### Requirement: Scripts run one at a time on the main thread

The system SHALL run every script on the main thread, one at a time, in the order in which they are asked for.

#### Scenario: Several scripts are waiting

- **WHEN** several calls ask for a script while another script runs
- **THEN** each one starts after the one before it has ended

##### Example: the order of the calls

- **GIVEN** a script that keeps the main thread busy
- **WHEN** five calls ask for a script one after the other, and the first script ends
- **THEN** the five run on the main thread in that order

---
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

---
### Requirement: A call starts nothing more after a lost turn

After a script of a call got no turn or no answer in time, the call SHALL start no other script. The items of a batch that are left SHALL each be reported as not started.

#### Scenario: A batch loses its turn

- **WHEN** one item of a batch gets no turn or no answer in time
- **THEN** the items after it are reported as not started, without another wait

##### Example: the first item gets no answer

- **GIVEN** a batch of three ids, and a first script that runs longer than the limit
- **WHEN** the batch is called
- **THEN** the first item has the error for a started request, the other two are not started, and one script has run

##### Example: no item gets a turn

- **GIVEN** a busy main thread, and a batch of three ids with a waiting time of one second
- **WHEN** the batch is called
- **THEN** it answers after about one second, not three, all three items are not started, and no script of it runs

---
### Requirement: A cancelled call is dropped

When the client cancels a tool call, a script of that call that has not started SHALL never run, and the call SHALL get no reply. A script that has started SHALL go on.

#### Scenario: The client cancels a call

- **WHEN** the client cancels a call that is waiting or running
- **THEN** no other script of the call starts

##### Example: before its script starts

- **GIVEN** a script that keeps the main thread busy, and a call that waits behind it
- **WHEN** the waiting call is cancelled
- **THEN** it ends at once, and its script does not run later

##### Example: after its script has started

- **GIVEN** a call whose script is running
- **WHEN** the call is cancelled
- **THEN** the script runs to its end

##### Example: a batch that is running

- **GIVEN** a batch of three ids whose first script is running
- **WHEN** the call is cancelled and the script ends
- **THEN** the other two scripts do not run, and the call gets no reply
