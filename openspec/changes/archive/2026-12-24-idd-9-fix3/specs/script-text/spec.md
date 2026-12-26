## MODIFIED Requirements

### Requirement: An id is checked before it is used

The system SHALL accept as the id of a to-do, project, area or tag only 1 to 64 characters of `A`–`Z`, `a`–`z`, `0`–`9` and `-`. For any other id the call SHALL fail with an invalid-parameter error before a script is run or a URL is opened. A batch tool SHALL do so for each item by itself: it reports the item as failed and goes on with the others.

#### Scenario: An id with other characters

- **WHEN** a tool for one item receives an id with a character outside this set, an empty id, or one that is longer
- **THEN** the call fails, no script is run and no URL is opened

##### Example: an id that closes the literal

- **GIVEN** the id `x" & y`
- **WHEN** each tool that takes one id receives it
- **THEN** each call fails with an invalid-parameter error, and neither a script nor a URL was produced

#### Scenario: One item of a batch has an id with other characters

- **WHEN** a batch tool receives an item whose id is not accepted
- **THEN** that item is reported as failed and no script holds its id, and the other items are handled

##### Example: two items

- **GIVEN** the ids `x" & y` and `ExampleToDoId000000001`
- **WHEN** each batch tool that takes ids receives both
- **THEN** the first item is reported as failed with an invalid-parameter error, and scripts run for the second only
