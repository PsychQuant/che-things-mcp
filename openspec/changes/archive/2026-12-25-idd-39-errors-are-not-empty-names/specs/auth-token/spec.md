## MODIFIED Requirements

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
