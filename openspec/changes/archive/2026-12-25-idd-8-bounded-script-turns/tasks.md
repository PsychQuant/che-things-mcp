## 1. Tests

- [x] 1.1 Tests of the Examples of "Scripts run one at a time on the main thread" and "Waiting for a turn is limited" in `Tests/CheThingsMCPTests/ScriptQueueTests.swift`, with work that stands in for a script
- [x] 1.2 Tests of the Examples of "A started script is never reported as not done", in the same file and in `Tests/CheThingsMCPTests/AppleScriptRunnerTests.swift`
- [x] 1.3 Tests of the Examples of "A call starts nothing more after a lost turn" and "A cancelled call is dropped", in `Tests/CheThingsMCPTests/ScriptQueueTests.swift`

- [x] 1.4 "A project is reported as not found only when there is none": the number -1712 in `Tests/CheThingsMCPTests/ThingsUnavailableErrorTests.swift`

## 2. Implementation

- [x] 2.1 `Sources/CheThingsMCPCore/Things/ScriptQueue.swift`, and `AppleScriptRunner.run` goes through it
- [x] 2.2 The two errors in `Sources/CheThingsMCPCore/Things/ThingsManager.swift`, and -1712 in `Sources/CheThingsMCPCore/Things/AppleScriptRunner.swift`
- [x] 2.3 One waiting time for each tool call, and no reply to a cancelled one, in `Sources/CheThingsMCPCore/Server.swift`
- [x] 2.4 "A project is reported as not found only when there is none": `add_todo` in `Sources/CheThingsMCPCore/Things/ThingsManager.swift`
- [x] 2.5 `README.md`, `CHANGELOG.md` and `docs/applescript-reference.md`
