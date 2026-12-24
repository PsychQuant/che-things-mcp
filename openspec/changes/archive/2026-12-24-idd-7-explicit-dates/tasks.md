## 1. Tests

- [x] 1.1 Test of the Example "forms in digits" in `Tests/CheThingsMCPTests/AppleScriptDateTests.swift`, in several regions and time zones
- [x] 1.2 Test of the Example "forms in words"
- [x] 1.3 Test of the Example "the script for 2027-04-12"
- [x] 1.4 Test of the Example "text and an empty string"
- [x] 1.5 The date statements give the right day when AppleScript runs them; they address no application
- [x] 1.6 Source guard: no date text and no unescaped value in the files that generate scripts

## 2. Implementation

- [x] 2.1 `AppleScriptDate.swift` reads the input into year, month and day and writes the statements
- [x] 2.2 `ThingsManager` uses it for `due_date` and `when`, before the first script of the call
- [x] 2.3 Tool descriptions name the form to use
- [x] 2.4 `docs/applescript-reference.md` no longer recommends date text; CHANGELOG entry
