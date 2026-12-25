# release-binaries Specification

## Purpose

Keeps the account name and the folders of the machine that builds a release out of the published binary.

## Requirements

### Requirement: A released binary holds no path of the build machine

Before it signs, the build of a release SHALL take the debug entries of the symbol table out of the binary, and every runtime search path that is neither in `/usr/lib` nor relative to the binary (it begins with `@`). It SHALL do so for each architecture by itself, also when their search paths differ. The binary SHALL run as before, and its permissions and the kind of file, universal or for one architecture, SHALL stay. When a step before the replacement of the file fails, the file SHALL stay as it was. A link SHALL be refused, because the new file would take the place of the link and not of the binary.

The check SHALL then fail when one of these is left, a closed list:

- a text, anywhere in the raw bytes of the file, that begins with `/Users/`, `/var/folders/`, the home folder of the account that builds, or the folder of the project, also when the project was reached through a link
- a runtime search path of any of its architectures that is neither in `/usr/lib` nor relative to the binary

When the file is missing, is no Mach-O binary, is cut off or cannot be read, the check SHALL fail as well. It SHALL NOT report that nothing was found.

#### Scenario: Paths are taken out

- **WHEN** a binary with debug entries and search paths of the build machine is treated
- **THEN** the check finds nothing, and the binary runs

##### Example: debug entries and search paths

- **GIVEN** a program for arm64 and x86_64 with debug entries and the search paths `/usr/lib/swift`, `@loader_path`, `/Users/example/Toolchains/lib` and `/opt/toolchain with space/lib`
- **WHEN** the paths are taken out
- **THEN** the check fails before and passes after, the first two search paths are still there, the last two are not, the signature is valid, and the program runs

##### Example: architectures that differ

- **GIVEN** the pairs arm64 and x86_64, and arm64e and x86_64, and the search path `/opt/toolchain/lib` in only one of the two, once in each
- **WHEN** the paths are taken out
- **THEN** the check fails before and passes after, and both architectures are still there

##### Example: the same search path twice, and one architecture

- **GIVEN** a program for arm64 only, with the search path `/opt/aa/lib` twice, that only its owner may use
- **WHEN** the paths are taken out
- **THEN** the check passes, the file is still one for a single architecture, and its permissions are the same

#### Scenario: Taking out does not work

- **WHEN** a step fails, or the file is a link
- **THEN** it ends with exit code 2, and the file and the link are as they were

##### Example: a tool, the folder for temporary files, a link

- **GIVEN** a program with a search path of the build machine, and a link to it
- **WHEN** `install_name_tool` fails, when the folder for temporary files does not exist, and when the link is given
- **THEN** it ends with exit code 2 each time, and the program has the same bytes as before

#### Scenario: A path is left

- **WHEN** the code of the binary holds a path, or a search path was not taken out
- **THEN** the check fails and shows it

##### Example: each kind

| What is left | The check |
| ------------ | --------- |
| a text `/Users/example/file.swift` | fails |
| a text `/var/folders/xy/file.o` | fails |
| the search path `/opt/toolchain/lib` | fails |

##### Example: a home folder and a project in another place

- **GIVEN** the home folder `/opt/homes/a+b`, and a project below `/private/tmp` that is reached through a link

| Text in the program | The check |
| ------------------- | --------- |
| a file in the home folder | fails |
| a file in the real folder of the project | fails |
| a file under the path of the link | fails |
| `/opt/homes/other` | passes |

#### Scenario: The check cannot be made

- **WHEN** the file cannot be checked
- **THEN** the check fails

##### Example: no file and no program

- **WHEN** the check gets a path without a file, a text file, and the first 700 bytes of a program
- **THEN** it ends with exit code 2 each time

---
### Requirement: A binary with such a path is not signed

The build script SHALL make the check before it signs. The signing script SHALL make it as its first step, before it looks for an identity and before anything is sent to Apple. When the check fails, both SHALL stop.

#### Scenario: Nothing is signed with a path in it

- **WHEN** the check fails
- **THEN** nothing is signed with an identity, notarized or packed

##### Example: the signing script by itself

- **GIVEN** no signing identity in the environment
- **WHEN** the signing script gets a binary with a path of the build machine, and one without
- **THEN** it refuses the first because of the path, and the second because of the missing identity

##### Example: the build script

- **WHEN** the build script is read from top to bottom
- **THEN** the paths are taken out first, the check comes next, and the signature after both
