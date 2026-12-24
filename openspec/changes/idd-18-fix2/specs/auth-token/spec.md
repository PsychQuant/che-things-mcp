## MODIFIED Requirements

### Requirement: The user stores or replaces the token with a command

`CheThingsMCP --store-auth-token` SHALL store a token in the keychain in place of the one that is there, and exit without starting the server. When standard input is a terminal, it SHALL ask for the token there and not show what is typed or pasted; the text is then the line that the terminal hands over, up to the first line break or U+0000, and a line of 1023 bytes or more SHALL be refused. Otherwise it SHALL read the token from standard input. It SHALL NOT print the token. A text that `set_auth_token` would refuse as not a token SHALL be refused, and the stored token SHALL stay. The exit code SHALL be 0 when the token is stored and 1 when it is not, also when nothing can be read. It removes the older item before it adds the new one; when only the second step fails, the message SHALL say that the older token is removed.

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

