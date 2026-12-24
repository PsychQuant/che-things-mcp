## Problem

The auth token of Things 3 could come only from the environment of the process that starts the server. What `set_auth_token` set was gone after a restart. Only the direct registration of the binary passes that variable, and a binary registered that way never updates, so everyone who needs the token was led to the installation without updates (#18). And `set_auth_token` replaced the token of the running server at any time, without a question (#15).

## Root Cause

`ThingsManager` read the variable once when it was created and kept the value in memory, where the tool overwrote it. There was no place to keep a token, and the README described only the direct registration.

## Proposed Solution

The token has two sources: the environment variable, which goes first, and one item in the macOS keychain. The keychain is read when a tool needs the token. `set_auth_token` stores a token in the keychain only while there is none from either source. The user replaces it with a new command, `CheThingsMCP --store-auth-token`, which reads it from standard input. `check_auth_status` says which source is used. The README recommends the plugin, which can update, and says how to update a binary that was registered directly.

## Non-Goals

- Replacing a token through a tool, with or without a question to the user.
- A check for newer releases by the server. It makes no network connections.
- Changes to the plugin in the marketplace.
- A guarantee about what macOS answers for the real keychain. The tests use a stand-in for the keychain item.

## Success Criteria

- A token that is stored once is used after a restart, however the server was installed, as far as macOS lets the server read it.
- No call of a tool changes a token that is there.

## Impact

- Affected specs: auth-token
- Affected code:
  - Modified: Sources/CheThingsMCP/main.swift, Sources/CheThingsMCPCore/Server.swift, Sources/CheThingsMCPCore/Version.swift, Sources/CheThingsMCPCore/Things/ThingsManager.swift, Tests/CheThingsMCPTests/ToolCallTests.swift, Tests/CheThingsMCPTests/IDValidationTests.swift, Tests/CheThingsMCPTests/PlistAndHelpTests.swift, README.md, PRIVACY.md, CHANGELOG.md, mcpb/PRIVACY.md, mcpb/manifest.json
  - New: Sources/CheThingsMCPCore/Auth/AuthTokens.swift, Sources/CheThingsMCPCore/Auth/KeychainAuthTokenItem.swift, Tests/CheThingsMCPTests/AuthTokenTests.swift
  - Removed: (none)
