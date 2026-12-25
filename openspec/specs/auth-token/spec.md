# auth-token Specification

## Purpose

States where the server takes the auth token of Things 3 from, who may change it, and what is said about it. The behaviour of the real macOS keychain (its dialogs, which program may read an item) is not part of this specification: it was not measured.

## Requirements

### Requirement: The auth token comes from the environment or the keychain

The system SHALL take the auth token from the environment variable `THINGS3_AUTH_TOKEN` when that is not empty, and otherwise from the item of the macOS keychain with service `com.checheng.CheThingsMCP` and account `THINGS3_AUTH_TOKEN`. It SHALL read the keychain only when `add_checklist_items`, `set_checklist_items`, `set_auth_token` or `check_auth_status` needs the token, not when the server starts, and each time anew. The server SHALL tell macOS not to show a dialog for the keychain, so that no tool call waits for an answer; the command `--store-auth-token` SHALL let macOS show one. When the keychain answers with anything other than a token or "no such item", the two checklist tools SHALL fail with an error that gives the reason, and no URL SHALL be opened. When there is no token, they SHALL open the URL without one. `check_auth_status` SHALL return as `source` one of `environment`, `keychain`, `none` and `unknown`, the last when the keychain cannot be read, and SHALL NOT return the token. Unless the source is `environment`, its message SHALL hold the command with which the user stores or replaces the token.

#### Scenario: The server needs the token

- **WHEN** a checklist tool or `check_auth_status` is called
- **THEN** the token of the first source that has one is used, and `check_auth_status` names that source

##### Example: the sources in their order

- **GIVEN** the tokens in the table
- **WHEN** a checklist tool and `check_auth_status` are called
- **THEN** the URL has the token in the third column, `source` is the text in the last column, the reply of `check_auth_status` does not hold a token, and its message holds `--store-auth-token` unless the source is `environment`

| Environment | Keychain | Token in the URL | `source` |
| ----------- | -------- | ---------------- | -------- |
| `tok-E` | `tok-K` | `tok-E` | `environment` |
| `tok-E` | (none) | `tok-E` | `environment` |
| (not set) | `tok-K` | `tok-K` | `keychain` |
| (empty) | `tok-K` | `tok-K` | `keychain` |
| (not set) | (none) | (none) | `none` |

##### Example: the keychain is not read before it is needed

- **GIVEN** a server that has started
- **WHEN** `get_areas` is called, and `add_checklist_items` with a token in the environment
- **THEN** the keychain has not been read; it is read once when `add_checklist_items` is called without a token in the environment

##### Example: a keychain that cannot be read

- **GIVEN** a keychain that answers with status -25308
- **WHEN** a checklist tool is called
- **THEN** it fails with an error that holds `could not be read` and `(-25308)`, and no URL is opened; `check_auth_status` returns `source` `unknown` and `configured` false

---
### Requirement: No tool replaces an auth token

`set_auth_token` SHALL store the token in the keychain only when neither source has one. When there is a token, or the keychain cannot be read, or the text without the white space around it is empty or has white space or a control character inside, the call SHALL fail and nothing SHALL be stored or changed. When there is a token, the error SHALL say how the user changes it, whatever the text is: for the environment variable, where the server is configured; for the keychain, with `--store-auth-token`. A token that another program stores between the check and the write SHALL stay as it is.

#### Scenario: A client sets the token

- **WHEN** `set_auth_token` is called
- **THEN** the token is stored if it is the first one, and otherwise the token that is there stays

##### Example: the first token

- **GIVEN** no token in the environment and none in the keychain
- **WHEN** `set_auth_token` is called with ` new` and a line break
- **THEN** the keychain has `new`, the reply does not hold the token, and the next checklist tool uses it

##### Example: there is a token already

- **GIVEN** a token in the environment, in the keychain, or in both
- **WHEN** `set_auth_token` is called with another one, with `two words` and with an empty text
- **THEN** each call fails with an error that holds `does not replace a token` and the way to change the token that is used, and the keychain is not written

##### Example: another server stores one at the same time

- **GIVEN** no token when `set_auth_token` checks, and `other` in the keychain when it writes
- **WHEN** it writes
- **THEN** it fails with an error that holds `does not replace a token`, and the keychain still has `other`

##### Example: the keychain cannot be read

- **GIVEN** no token in the environment, and a keychain that refuses to answer
- **WHEN** `set_auth_token` is called
- **THEN** it fails with an error that holds `could not be read`, and does not try to write

##### Example: a text that is not a token

- **GIVEN** no token, and an empty text, two spaces, `two words`, `a`, line break, `b`, and `a`, U+0000, `b`
- **WHEN** `set_auth_token` is called with each
- **THEN** each call fails with an error that holds `not an auth token`, and nothing is stored

---
### Requirement: The user stores or replaces the token with a command

`CheThingsMCP --store-auth-token` SHALL store a token in the keychain in place of the one that is there, and exit without starting the server. An argument that begins with `--store-auth-token` SHALL ask for this command; `--version` or `-v`, `--help` or `-h`, `--setup` and `--print-tcc-path` go before it when one of them is there too. When that option is not the only argument, or a text is joined to it, the command SHALL store nothing and ask for nothing and read nothing, and the message SHALL say that the command asks for the token itself, without repeating the text. When standard input is a terminal, it SHALL ask for the token there and not show what is typed or pasted; the text is then the line that the terminal hands over, up to the first line break or U+0000, and a line of 1023 bytes or more SHALL be refused. Otherwise it SHALL read the token from standard input. It SHALL NOT print the token. A text that `set_auth_token` would refuse as not a token SHALL be refused, and the stored token SHALL stay. The exit code SHALL be 0 when the token is stored and 1 when it is not, also when nothing can be read. It removes the older item before it adds the new one; when only the second step fails, the message SHALL say that the older token is removed.

#### Scenario: The user stores the token

- **WHEN** the command runs
- **THEN** the keychain has the new token, or the message says why not

##### Example: with and without an older token

- **GIVEN** a keychain without a token, and one with `old`
- **WHEN** the command reads `new-token` and a line break
- **THEN** both have `new-token`, the exit code is 0, and the output does not hold the token

##### Example: input that cannot be used

- **GIVEN** a keychain with `old`
- **WHEN** the command cannot read anything, reads an empty text, or reads `two words`
- **THEN** the exit code is 1 each time, and the keychain still has `old`

##### Example: other text on the command line

- **GIVEN** a keychain with `old`
- **WHEN** the program is started with `--store-auth-token abc123`, `abc123 --store-auth-token` or `--store-auth-token=abc123`
- **THEN** the exit code is 1 each time, the keychain still has `old`, and the message holds `asks for the token itself` and does not hold `abc123`
