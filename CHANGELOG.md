# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [2.0.0] - 2026-12-26

### Added
- **MCP 2026-07-28** (#57), next to the older versions.

### Changed
- **macOS 15 is required** (#57), because swift-sdk 1.0 needs it. 1.8.0 is the last version for macOS 13 and 14.
- **An idle server no longer wakes up.** It used to look for input every 10 ms, once for each open client session.
- swift-sdk 1.x through [che-mcp-kit-swift](https://github.com/PsychQuant/che-mcp-kit-swift), and Swift 6 language mode. Building needs Swift 6.2.3.
- **The example ids in the tests and specs are plainly invented** (#46). Nothing changes for users.

### Fixed
- **Text that begins with `data:` and has a comma is written as it is** (#57), for example the notes `data: age, sex and income`. It was refused, because the MCP library took it for binary data.
- **`add_todo`, `add_project` and `create_todos_batch` create nothing when the area or list does not exist** (#38). The item was created first and moved after, so an unknown place gave an error although the item was there, and trying again made a second one. Things 3 is now asked for the place before, as for a project. An error now says what was created: nothing; the item, when a later step failed; or that it is not known. It gives the id of a created item when that could be read; in a batch the id is also in `id`. When the creation had started and Things 3 did not answer in time, the error says that the change may have been made, and gives no id.
- **The error for a stopped Things 3 no longer asks to retry the call** (#44): `Things 3 is not running. Open Things 3 first.` The advice was wrong when the item had been created already.
- **README, `--help` and the description of the Claude Desktop extension say 48 tools** (#45), the number that the server has. They said 47.
- **A read that Things 3 does not answer is an error, not an empty name** (#39). The to-do lists, `get_selected_todos`, `get_projects`, `get_projects_in_area` and `get_tags` took every error for "no project", "no area" or "no parent tag", so a timeout gave incomplete data that looked complete. No answer in time (-1712), Things 3 not running (-600), a lost connection (-609) and a missing permission (-1743) now make the call fail. Every other error still counts as empty, not only -1728, the one that Things 3.25 gives for a to-do without a project or area (#43).
- **The error for a request that was not started names no cause that may be false** (#40): `Not started, and nothing was done: Things 3 was busy or did not answer in time.` It named an earlier request, also when Things 3 had only not answered the question whether the project of a new to-do exists.
- **`update_tag` changes nothing when the parent tag does not exist** (#41). The name was set first, so an unknown parent gave an error although the tag had its new name. The parent is now looked for before. When `update_tag`, `update_todo`, `update_project`, `update_area` or an item of `update_todos_batch` fails after its first change, the error now begins with `A part of the changes may have been made`. The error for no answer in time is as before: it says that the change may have been made.
- **The released binary no longer holds the paths of the machine that built it** (#53): folders with the name of the account, left by the linker. The build stops before the signature when a path is left. Binaries that are published already keep theirs.

## [1.8.0] - 2026-12-25

### Calls that now fail or answer differently
Each point is explained below.

- **Dates**: `04/12/2027`, `4/12/27`, `12/4`, `April 12` without a year, `next friday`, `12. März 2027`, a day that does not exist and an empty text are refused. `YYYY-MM-DD` always works. `12.04.2027` is 12 April; it could be stored as 4 December. (#7)
- **Arguments of the wrong type** are refused, and so is a whole batch that holds one. (#20)
- **A tag name with a comma** in `tags` is refused. (#13)
- **An id** with anything other than letters, digits and `-` is refused. (#9)
- **`get_todos_in_area`** no longer lists the projects of the area. (#16)
- **`set_auth_token`** fails when there is a token already. What it stores now survives a restart. (#15, #18)
- **A call that waits too long for Things 3** fails: after 120 seconds of waiting for its turns, all together, after 300 seconds without an answer, or when Things 3 leaves a single question unanswered for about 120 seconds. (#8, #17)
- **An empty date** is left out of the reply by every tool; three tools returned the text `missing value`. (#6)

### Security
- **Tool arguments no longer reach AppleScript source unescaped** (#9). Ids were inserted into scripts without escaping, and so were tags, date strings that do not parse, and list names that are not built-in lists; a `"` in any of them ended the string literal. Every tool that takes an id now refuses one outside `[A-Za-z0-9-]` (1–64 characters, the shape of a Things id) before building a script, and the other values are escaped, character by character as AppleScript reads them (a quote followed by a combining accent was missed before); a date string that is not a date is refused (#7). The URL-scheme checklist tools validate the id and encode the item text with a set that also encodes `& = + ? #`, so checklist text cannot add URL parameters; the auth token is encoded in the same way.
- **A text in Things 3 can no longer hide or forge a record** (#23). A name, note or tag holding U+001F or U+001E (from sync, an import or the Things window) changed how the output of a read tool was cut: its record was left out without a word, or a text written for that purpose was read as a to-do, project, area or tag of its own. The scripts now return lists, and the server replaces the two characters by a space in every value. What still cannot be read makes the call fail instead of going missing.
- **`set_auth_token` no longer replaces a token** (#15). A client could swap the token that the server uses, at any time and without a question. The tool now stores a token only while there is none; otherwise it fails, changes nothing, and says how the user changes the token.

### Added
- **The auth token can stay in the macOS keychain** (#18). It could only come from the environment variable `THINGS3_AUTH_TOKEN`, and what `set_auth_token` set was gone after a restart, so everyone who needed the token was led to the installation that never updates. `CheThingsMCP --store-auth-token` asks for it in a terminal, without showing it, and stores or replaces it; with any other text on the command line it stores nothing and says so (#34); `set_auth_token` stores the first one, and refuses a text that is empty or has a space or a control character inside. The environment variable still goes first. The keychain is read when a checklist tool, `set_auth_token` or `check_auth_status` needs the token, not at the start, and the server never lets macOS show a dialog for it. When macOS refuses the real keychain has not been measured.
- `check_auth_status` says where the token comes from: `source` is `environment`, `keychain`, `none`, or `unknown` when the keychain cannot be read. A checklist tool then fails with the reason instead of sending a URL without the token.

### Fixed
- **Explicit dates in `due_date` and `when` are stored as the day that was given, in every region** (#7). The date went to AppleScript as text, which AppleScript reads by the region format of macOS: `2027-04-12` became 18 October 2017 with region Germany. It is now built from year, month and day. `12.04.2027` is read as 12 April (it could be read as 4 December).
- **Input that is not certainly one day is refused before anything is created or changed** (#7): `04/12/2027` (April or December), `4/12/27`, `12/4`, a day that does not exist (`2027-02-30`, stored as 2 March before), an empty string, and text that is not a date. The error asks for `YYYY-MM-DD`.
- **Dates in words are read whole or refused** (#7). Read are an English month name with day and year (`12. April 2027`, `Monday, April 12, 2027`), `today`, `tomorrow`, `in 3 days`, `in 2 weeks`, and the form in which the read tools return dates, with its time. Other forms that macOS writes in the region's language, such as `12. März 2027`, are no longer read, nor is any form in a calendar that names years in cycles of 60 (Chinese, Korean and Vietnamese lunar calendar). Refused are dates without a year (`April 12`) and everything else, `next friday` included: it means this week to some and next week to others. Before, macOS picked a date out of the text and ignored the rest, so `二月三十日` (30 February) became 2 March. Keywords such as `anytime` may have spaces around them.
- When Things 3 is not installed or not running, the error says so, in every system language: it is decided by the AppleScript error number instead of English text (which did not match the real English message either). "Not running" has a message of its own and no longer says that Things 3 is not installed. (#10)
- **`move_todo`, `move_project` and `show_list` answer with valid JSON for every name when they succeed** (#25). A quote, a backslash or a line break in the name of a project, area or list made the reply unreadable as JSON.
- **An argument of the wrong type is refused instead of ignored** (#20). `add_todo` with the number `20270412` as `due_date` created the to-do without a deadline, `complete_todo` with `"completed": "false"` completed it, and a list lost every element that is not text. Every tool now compares its arguments with its schema before it does anything, and the error names the place, for example `items[2].due_date`; in a batch one such value refuses the whole call, and no item is created or changed; the error says so, and so does the description of `create_todos_batch` (#29). `null` counts as not given, except as an element of a list. Most texts that begin with `data:` and have a comma, such as `data: age, sex and income`, are refused as well, because the MCP library hands them over as binary data; before, such a note was left out without an error.
- **`add_todo` and `create_todos_batch` report a project as not found only when there is none** (#19). A missing Automation permission, Things 3 not running or a timeout was reported as `Project '…' not found` too.
- **A tag name with a comma is refused** (#13). Things 3 takes the tags of an item as one text with commas between the names, so `["a, b"]` set the two tags `a` and `b`. The tools that set tags now refuse it with an error before a script runs (in a batch, for that item only); pass `["a", "b"]` for two tags.
- **A slow request to Things 3 no longer holds every other tool without an end** (#8, #17). A call waits at most 120 seconds for its turns, all its requests together. A request whose turn does not come in that time fails, and says that it was not started and nothing was done. A request that has started and gets no answer within 300 seconds fails too, and so does one whose Apple Event times out (-1712, before a plain script error): the error says that the change may have been made or may still be made. In a batch the items after such an error are not started, and each one says so. Scripts still run one at a time on the main thread (#5).
- **A cancelled call that has not started is dropped** (#8). It ran before, although nobody waited for it. A batch stops at the item that is running. A cancelled call gets no reply, as MCP asks.
- Names, notes or tags containing `|||` or `###` no longer shift fields when results are parsed (#9).
- **Empty dates from `get_todos_in_project`, `get_todos_in_area` and `get_selected_todos` are now left out** (#6). These three returned the text `missing value` for a to-do with no due, scheduled or completion date; the list tools already left such a date out, and now all of them do.
- **`get_projects_in_area` now works** (#6, #14). It used `projects of <area>`, which current Things rejects for every area (`-1728`). It now lists all projects in one read and keeps the ones in that area; a missing area is still an error. When that read leaves out a project that has an area, both project tools read the areas project by project, as before.

### Changed
- **The README recommends the plugin for Claude Code** (#18), and says that a binary you register yourself never updates and how to update it, for Claude Desktop too (#33). It also says that only a batch call that is accepted returns detailed results (#31). Links point to `PsychQuant/che-things-mcp`.
- **`get_todos_in_area` no longer lists the projects of the area** (#16). Things 3 counts a project as a to-do of its area, so the tool returned both. Use `get_projects_in_area` for the projects. When the ids of the projects cannot be read, the call fails instead of returning projects as to-dos.

### Performance
- **Five read tools read in bulk instead of one Apple Event per property per item** (#6). Measured over MCP on one Things 3 database on 20 October 2026:

  | Tool | 1.7.1 | 1.8.0 |
  |---|---|---|
  | `search_todos` | 63–112 s | 5.5–8 s |
  | `get_todos_in_project` (one large project) | 24.8 s | 0.4 s |
  | `get_projects` | 2.4 s | 0.2 s |
  | `get_todos_in_area` | 2.0 s | 0.1 s |
  | `get_projects_in_area` | error | 0.2 s |

  The 1.8.0 column is from a build before the release. The scripts have changed since then, and `get_todos_in_area` now also reads the ids of all projects (#16). Only `search_todos` was measured again.

- **`search_todos` measured again on 25 December 2026**, on the real Things 3 of one user, on a Mac with 18 cores:

  | Requests | 1.7.1 | 1.8.0 |
  |---|---|---|
  | One search (same text, same number of results), each measured once at a load average of 20 to 45 | about 82 s | about 6 s |
  | Two searches and one `get_tags`, sent together, until the last answer | not measured | about 20 s; about 50 s in another run, a few minutes after the Mac was restarted |

  Most of the time goes into Things 3 reading out the to-dos (#47), and calls wait for each other. When the Mac is busy it takes much longer: one search with 1.8.0 took 79 s at a load average of about 680; at about 380 to 530, two searches sent together took 142 and 143 s, and the `get_tags` sent with them failed after waiting 120 s (#17).

- `get_selected_todos` still reads item by item, now from one reading of the selection, so that a click during the call cannot mix two to-dos.

- For `search_todos` the cost was the `to dos whose status is open` query, which was evaluated about ten times; it is now evaluated once. Results are the same as before, except that a to-do with several tags may list them in a different order.

### Tests
- Tools take an injectable script runner and URL opener, so id validation and escaping are tested without Things. `ScriptCompileTests` (`CHE_THINGS_COMPILE=1`) compiles every generated script with `osacompile`, which needs no Automation permission.
- `LiveThingsQueryTests` (`CHE_THINGS_LIVE=1`) compares the new project and to-do scripts with the per-item scripts they replace, on real data (#6). It was not run for this release.
- The test for U+FEFF compares the characters that AppleScript read, not only their number (#24). The read scripts return an empty list when there is nothing to read; no tool answers differently (#27).

## [1.7.1] - 2026-10-19

### Fixed
- **`get_tags`, `get_areas` and `get_today` no longer stall for minutes** (#5). Every tool ran `NSAppleScript` on a background queue; Apple documents it as main-thread only. In the diagnosis experiment 4 of 5 runs of the same script on a background queue stalled for 120 s or more (2 returned `-1712 AppleEvent timed out`), while every main-thread run finished in 1–4 s. Scripts now run on the main thread. This is an empirical result on one machine; the mechanism is not fully established. Over MCP stdio, measured by several reviewers: `get_tags` 0.08–0.43 s (1.7.0: no answer within 150 s in 3 of 3 runs), `get_areas` 0.11–0.22 s, `get_today` (354 items) 0.9–7.3 s.
- Not fixed here: the six tools that still read one Apple Event per item (#6) stay slow; `search_todos` takes 40–90 s.

### Changed
- **Tool calls now run one at a time.** Scripts execute on the main queue in arrival order, so a long script delays every later tool call, writes included (measured: `get_tags` waited 37.6 s behind a 40.6 s `search_todos`; 1.7.0 answered in 9 s in the same situation). `ping` and `tools/list` are not affected. This is the trade-off for removing the stalls; options are in #8.
- `get_tags` and `get_areas` read each property for the whole collection in one Apple Event instead of one per property per item, and fall back to reading item by item if a bulk read comes back shorter than the id list. Output is unchanged (checked byte for byte against the old scripts on live data).
- Removed the unused `executeAppleScriptReturningList`.

### Tests
- `AppleScriptRunnerTests`: an AppleScriptObjC script reports the thread it runs on; result and error mapping are pinned. No Things 3 needed.
- `LiveThingsQueryTests`: byte-for-byte comparison of the tags and areas scripts with the old per-item scripts, and a check that the data includes a tag with a parent; runs only with `CHE_THINGS_LIVE=1` and Things 3 running.

---

## [1.7.0] - 2026-10-18

Refs #1, #4. Those issues stay open until the permission flow has been verified on a signed build.

### Added
- **`--setup`**: asks macOS for permission to control Things 3. Things 3 must be running; it refuses over SSH because the dialog cannot appear there.
- **`--print-tcc-path`**: prints the binary path, bundle identifier, macOS version and the Automation (Apple Events) status for Things 3, without showing any dialog. The status is read in the context the command runs in, which is not necessarily the app that launches the server.
- **Info.plist embedded in the binary** (`NSAppleEventsUsageDescription`) and **`Entitlements.plist`** (`com.apple.security.automation.apple-events`). Tests pin both files and pin `CFBundleVersion` and `mcpb/manifest.json` to `AppVersion.current`.

### Changed
- **A refused Apple Events call (`-1743`) returns an actionable error** naming Things 3, the binary path and the order of the fix, instead of the raw `AppleScript error: Not authorized to send Apple events to Things3.` The error number is checked first; the English message is only a fallback.
- **`--help` names the Automation permission.** It used to say "Accessibility permission for AppleScript", which pointed users at the wrong pane.
- README: new "Permission: Automation" section and a maintainer "Signing & Notarization" section. The install commands now remove the old binary before copying, to avoid the code-signature cache trap.
- `mcpb/PRIVACY.md` named the Accessibility permission; it now says Automation.

### Distribution
- Release binary signed with Developer ID and the Hardened Runtime, then notarized (`scripts/sign-and-notarize.sh`, `make release-signed`). The script checks that the **signed** binary carries the Apple Events entitlement as `true` before submitting to Apple.
- New `Makefile`: `install` (ad-hoc, dev only) and `install-signed` (Developer ID, not notarized, dev only).
- The build script removes the previous universal binary before `lipo` (inode-cache trap).
- `make release-signed` checks its environment first, then runs the tests, so a missing variable fails at once.
- The build script now builds both architectures in one invocation and locates the product with `--show-bin-path`. The old per-architecture paths (`.build/<arch>-apple-macosx/release`) only held leftovers from earlier toolchains, and under the `swiftbuild` build system both `--arch` values write to the same directory, so building them one after the other would have shipped an old binary under this version number. Every slice is also checked for the current version, the `--print-tcc-path` code and the embedded Info.plist before it is signed.
- `mcpb pack` now gets an explicit output path. Without it the bundle was written to `mcpb/mcpb.mcpb` (hidden by `.gitignore`) while the script reported, and the repository tracked, `mcpb/che-things-mcp.mcpb`, which would have stayed at the previous release. The script also checks that the binary inside the bundle is the one it just verified.
- The signing script ends the run only when notarytool reports `status: Accepted`, and keeps its temporary files in one private directory.
- Known limitation: stapling is skipped because raw Mach-O binaries do not support it. A file with a quarantine attribute (for example a browser download) is checked online by Gatekeeper on first launch; a binary fetched with `curl` is not.

### Notes
- What macOS does when the Apple Events entitlement is missing is inferred from Apple's documentation. It has been observed for Calendar in another project, not yet for Apple Events here.

---

## [1.6.2] - 2026-03-16

### Fixed
- **`add_project` with area parameter**: Fixed AppleScript error `-10000` when creating a project with an area. Things 3's `make` command does not support `in area "..."` for projects — now uses create-then-move pattern (same as `add_todo`)

---

## [1.6.1] - 2026-01-19

### Added
- **Centralized version management**: New `Version.swift` as single source of truth
- **CLI support**: `--version` / `-v` and `--help` / `-h` command line arguments

### Technical
- `AppVersion.current` replaces hardcoded version strings
- Consistent version across CLI, MCP server registration, and documentation

---

## [1.6.0] - 2026-01-16

### Changed
- **`project` parameter is now required** for `add_todo` and `create_todos_batch`
- Implements **Explicit Null Pattern**: Use empty string `""` to explicitly indicate no project assignment
- This prevents AI from accidentally forgetting to assign tasks to projects

### Technical
- Empty string for `project` is treated as `nil` internally
- Added validation in both `handleAddTodo` and `createTodosBatch`
- See: `docs/AI_ERA_API_DESIGN.md` for the design principle

---

## [1.5.0] - 2026-01-16

### Added
- **`area` parameter for `add_todo`**: To-dos can now be placed directly into an Area without being in a project
- **`area` parameter for `create_todos_batch`**: Batch creation now supports area assignment
- This aligns with the AI_ERA_API_DESIGN principle: consistent API across similar operations

### Changed
- `add_todo` tool now accepts optional `area` parameter (same as `add_project`)
- `create_todos_batch` tool items now accept optional `area` field

### Fixed
- API inconsistency: `add_project` had `area` parameter but `add_todo` didn't

## [1.4.0] - 2026-01-16

### Added
- **11 new tools** for complete Things 3 API coverage (37 → 47 tools)
- Area CRUD operations:
  - `add_area` - Create a new area
  - `update_area` - Update an existing area
  - `delete_area` - Delete an area
- Tag CRUD operations with hierarchical support:
  - `add_tag` - Create a new tag (supports parent tag for hierarchy)
  - `update_tag` - Update tag name or parent
  - `delete_tag` - Delete a tag
- Cancel operations:
  - `cancel_todo` - Cancel a to-do (shows as struck-through)
  - `cancel_project` - Cancel a project (shows as struck-through)
- Edit operations:
  - `edit_todo` - Open to-do in Things 3 edit view
  - `edit_project` - Open project in Things 3 edit view
- Utility:
  - `log_completed_now` - Move completed items to Logbook immediately

### Changed
- `get_tags` now returns parent tag information for hierarchical tags

## [1.3.1] - 2026-01-15

### Fixed
- **activation date handling**: Fixed read-only property issue by using `schedule` command instead of direct property assignment
- **add_todo + list parameter**: Fixed by creating todo first, then moving to target list
- **add_todo + project parameter**: Fixed by creating todo first, then setting project property
- **date formatting**: Improved AppleScript date compatibility for various locales

### Added
- Comprehensive `docs/applescript-reference.md` documenting Things 3 AppleScript API

### Technical Details
- Discovered via AppleScript Dictionary (`sdef /Applications/Things3.app`) that:
  - `activation date` is read-only (`access="r"`)
  - Things 3's `make` command does NOT support `in list id` or `in project` syntax
  - Must use `schedule <todo> for <date>` for scheduling
  - Must create todo first, then move/set project

## [1.2.2] - 2026-01-15

### Changed
- **CLI syntax update**: Updated `claude mcp add` commands with correct `--scope user --transport stdio` syntax
- Documentation improvements

## [1.2.1] - 2026-01-15

### Added
- MCP protocol tests and integration tests
- Updated installation guide to recommend `~/bin/` over cloud-synced folders

### Changed
- Documentation improvements for installation

## [1.2.0] - 2026-01-14

### Changed
- **Performance optimization**: Batch property fetching (29x faster)
- **MCP fix**: Fixed event loop blocking - AppleScript now runs on background thread via DispatchQueue

## [1.1.1] - 2026-01-13

### Changed
- Simplified AppleScript syntax: use `list id` instead of `first list whose source type is`

## [1.1.0] - 2026-01-12

### Fixed
- **Complete i18n support**: Fixed all localization issues for built-in lists (Inbox, Today, Upcoming, etc.) using Things3 internal source types

## [1.0.0] - 2026-01-11

### Added
- **First stable release**: 37 tools with full i18n support
- Fixed localization bug for non-English systems

## [0.4.1] - 2026-01-10

### Fixed
- Delete operations failing on localized Things3 (Chinese, Japanese, etc.)

## [0.4.0] - 2026-01-09

### Added
- Auth token support for URL Scheme operations
- 2 new tools: `set_auth_token`, `check_auth_status`

## [0.3.0] - 2026-01-08

### Added
- 7 new tools: batch operations (5) and checklist support (2)
  - `create_todos_batch`
  - `complete_todos_batch`
  - `delete_todos_batch`
  - `move_todos_batch`
  - `update_todos_batch`
  - `add_checklist_items`
  - `set_checklist_items`

### Changed
- Improved error messages with specific IDs
- Added unit tests

## [0.2.0] - 2026-01-07

### Added
- 13 new tools:
  - Areas & Tags: `get_areas`, `get_tags`
  - Move operations: `move_todo`, `move_project`
  - UI controls: `show_todo`, `show_project`, `show_list`, `show_quick_entry`
  - Utility: `empty_trash`, `get_selected_todos`
  - Advanced queries: `get_todos_in_project`, `get_todos_in_area`, `get_projects_in_area`

## [0.1.0] - 2026-01-06

### Added
- Initial release with 15 tools
- List access: `get_inbox`, `get_today`, `get_upcoming`, `get_anytime`, `get_someday`, `get_logbook`, `get_projects`
- Task operations: `add_todo`, `update_todo`, `complete_todo`, `delete_todo`, `search_todos`
- Project operations: `add_project`, `update_project`, `delete_project`

---

## Tool Count by Version

| Version | Total Tools | New Tools |
|---------|-------------|-----------|
| 1.6.1   | 47          | CLI support (--version, --help) |
| 1.6.0   | 47          | Explicit Null Pattern for project param |
| 1.5.0   | 47          | Area support for add_todo |
| 1.4.0   | 47          | +11 (area, tag, cancel, edit, log) |
| 1.3.1   | 37          | AppleScript integration fixes |
| 1.2.2   | 37          | Documentation update |
| 1.2.1   | 37          | Tests and documentation |
| 1.2.0   | 37          | Performance optimization |
| 1.1.1   | 37          | AppleScript simplification |
| 1.1.0   | 37          | i18n fixes |
| 1.0.0   | 37          | First stable release |
| 0.4.1   | 37          | Localization fix |
| 0.4.0   | 37          | +2 (auth token tools) |
| 0.3.0   | 35          | +7 (batch + checklist) |
| 0.2.0   | 28          | +13 (areas, tags, UI, queries) |
| 0.1.0   | 15          | Initial release |
