## Problem

`CheThingsMCP --store-auth-token <token>` ignores the text after the option and asks for the token as usual. With `--store-auth-token=<token>` the program starts the server. In both cases the token stays in the shell history, and nothing tells the user.

## Root Cause

`main.swift` only asks whether one argument is equal to the option, and calls the command without the arguments.

## Proposed Solution

When an argument begins with `--store-auth-token`, the command gets all arguments. Unless the option is the only one, it stores nothing, reads nothing, exits with 1 and says that it asks for the token itself. The message does not repeat the text.

## Non-Goals

- Checking the arguments of the other options.
- Removing the text from the shell history.

## Success Criteria

- With text after the option, before it or joined to it with `=`, the keychain is not touched, standard input is not read, the exit code is 1, and the output does not hold the text.

## Impact

- Affected specs: auth-token
- Affected code:
  - Modified: Sources/CheThingsMCPCore/Auth/AuthTokens.swift, Sources/CheThingsMCP/main.swift, Tests/CheThingsMCPTests/AuthTokenTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
