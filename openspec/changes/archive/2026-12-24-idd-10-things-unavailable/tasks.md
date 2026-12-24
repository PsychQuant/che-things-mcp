## 1. Tests

- [x] 1.1 Test of the Example "numbers with a localized message" in `Tests/CheThingsMCPTests/ThingsUnavailableErrorTests.swift`
- [x] 1.2 Test of the Example "a project with that name"
- [x] 1.3 Test of the Example "both apostrophes"
- [x] 1.4 Test of the Example "the text for a stopped application"
- [x] 1.5 Tests that `AppleScriptRunner.run` passes the number of a real AppleScript error on to the mapping, in `Tests/CheThingsMCPTests/AppleScriptRunnerTests.swift`

## 2. Implementation

- [x] 2.1 "A missing or stopped Things 3 is recognised by the error number": `ThingsError.unavailableError` maps the number. "The message fits the cause": a new case `thingsNotRunning` has its own text
- [x] 2.2 `AutomationProbe.isInstalled` looks up the bundle id, and `AppleScriptRunner.run` takes the lookup as a parameter so that tests replace it
- [x] 2.3 CHANGELOG entry
