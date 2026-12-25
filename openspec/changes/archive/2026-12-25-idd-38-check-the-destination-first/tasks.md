## 1. Tests

- [x] 1.1 Tests of the Examples of "A missing area or list is found before anything is created" in `Tests/CheThingsMCPTests/ItemCreationTests.swift`, with handlers that stand in for Things 3
- [x] 1.2 Tests of the Examples of "An error says what was created", in the same file
- [x] 1.3 "A project is reported as not found only when there is none": the texts in `Tests/CheThingsMCPTests/ThingsUnavailableErrorTests.swift`

## 2. Implementation

- [x] 2.1 "A missing area or list is found before anything is created": `addTodo` and `addProject` in `Sources/CheThingsMCPCore/Things/ThingsManager.swift`
- [x] 2.2 "An error says what was created": `ThingsError`, the scripts that create, and `createTodosBatch` in the same file
- [x] 2.3 The description of `create_todos_batch` in `Sources/CheThingsMCPCore/Server.swift`, `README.md` and `CHANGELOG.md`
