## 1. Tests

- [x] 1.1 Tests of the Examples "the sources in their order", "the keychain is not read before it is needed" and "a keychain that cannot be read", in `Tests/CheThingsMCPTests/AuthTokenTests.swift`
- [x] 1.2 Tests of the Examples "the first token", "there is a token already", "another server stores one at the same time", "the keychain cannot be read" and "a text that is not a token", in the same file
- [x] 1.3 Tests of the Examples "with and without an older token" and "input that cannot be used", in the same file

## 2. Implementation

- [x] 2.1 "The auth token comes from the environment or the keychain": `Sources/CheThingsMCPCore/Auth/AuthTokens.swift`, `Sources/CheThingsMCPCore/Auth/KeychainAuthTokenItem.swift`, `Sources/CheThingsMCPCore/Things/ThingsManager.swift` and `check_auth_status` in `Sources/CheThingsMCPCore/Server.swift`
- [x] 2.2 "No tool replaces an auth token": `set_auth_token` in `Sources/CheThingsMCPCore/Server.swift`
- [x] 2.3 "The user stores or replaces the token with a command": `--store-auth-token` in `Sources/CheThingsMCP/main.swift` and the help text in `Sources/CheThingsMCPCore/Version.swift`
- [x] 2.4 `README.md` (plugin first, update of a registered binary, token), `PRIVACY.md`, `mcpb/PRIVACY.md`, `mcpb/manifest.json`, `CHANGELOG.md`
