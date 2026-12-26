# che-things-mcp

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![macOS](https://img.shields.io/badge/macOS-15.0%2B-blue)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-6-orange.svg)](https://swift.org/)
[![MCP](https://img.shields.io/badge/MCP-Compatible-green.svg)](https://modelcontextprotocol.io/)

**Things 3 MCP server** - Native AppleScript integration for comprehensive task management.

---

## Features

- **48 tools** for comprehensive Things 3 management
- **Native AppleScript** integration for reliable data access
- **Universal Binary** supporting both Apple Silicon and Intel Macs
- **Zero dependencies** at runtime - just the binary

---

## Quick Start

### For Claude Desktop

#### Option A: MCPB One-Click Install (Recommended)

Download the latest `.mcpb` file from [Releases](https://github.com/PsychQuant/che-things-mcp/releases) and double-click to install. It does not update itself: to update, download the new file and install it again.

#### Option B: Manual Configuration

Download the binary as in [Register the binary yourself](#option-b-register-the-binary-yourself), without the last command. It never updates itself; that section says how to update it. Then edit `~/Library/Application Support/Claude/claude_desktop_config.json`:

```json
{
  "mcpServers": {
    "che-things-mcp": {
      "command": "/Users/YOUR_USERNAME/bin/CheThingsMCP"
    }
  }
}
```

### For Claude Code (CLI)

#### Option A: Plugin (Recommended)

```
/plugin marketplace add PsychQuant/psychquant-claude-plugins
/plugin install che-things-mcp@psychquant-claude-plugins
```

The plugin downloads the binary to `~/bin/CheThingsMCP`, and the newer one when an update of the plugin asks for it. Claude Code does not update plugins of this marketplace by itself unless you turn that on: `/plugin` > **Marketplaces** > `psychquant-claude-plugins` > auto-update. Without it, run `claude plugin update che-things-mcp@psychquant-claude-plugins` now and then.

If you registered the binary yourself before (Option B), remove that registration: `claude mcp remove --scope user che-things-mcp`. An auth token in its configuration goes with it, so [store the token](#storing-it-v180-and-later) first.

#### Option B: Register the binary yourself

> ⚠️ **This binary never updates itself, and nothing tells you when a fix is released.** To update it, run the `rm`, `curl` and `chmod` lines again and restart the program that uses it: Claude Code, or Claude Desktop (quit it and open it again; closing the window is not enough). `~/bin/CheThingsMCP --version` prints the version that you have; the newest one is on the [releases page](https://github.com/PsychQuant/che-things-mcp/releases/latest).

```bash
# Create ~/bin if it doesn't exist
mkdir -p ~/bin

# Download the latest release. Remove the old file first: overwriting a binary that a running
# process holds open can leave a stale code-signature cache, and macOS then kills the new one.
rm -f ~/bin/CheThingsMCP
curl -L https://github.com/PsychQuant/che-things-mcp/releases/latest/download/CheThingsMCP -o ~/bin/CheThingsMCP
chmod +x ~/bin/CheThingsMCP

# Add to Claude Code
# --scope user    : available across all projects (stored in ~/.claude.json)
# --transport stdio: local binary execution via stdin/stdout
# --              : separator between claude options and the command
claude mcp add --scope user --transport stdio che-things-mcp -- ~/bin/CheThingsMCP
```

### Build from Source

```bash
git clone https://github.com/PsychQuant/che-things-mcp.git
cd che-things-mcp
swift build -c release

# Copy binary to ~/bin (remove the old file first, see above)
rm -f ~/bin/CheThingsMCP
cp .build/release/CheThingsMCP ~/bin/
```

> **💡 Tip:** Always install the binary to a local directory like `~/bin/`. Avoid placing it in cloud-synced folders (Dropbox, iCloud, OneDrive) as file sync operations can cause MCP connection timeouts.

### Permission: Automation (Apple Events)

Things 3 is controlled through Apple Events, so macOS asks for the **Automation** permission (System Settings > Privacy & Security > Automation). This is *not* the Accessibility permission.

If a tool call fails with `Not authorized to control Things 3`:

1. Open System Settings > Privacy & Security > Automation, find the app that launches this server (Claude Desktop, Claude Code, your terminal app or your editor) and turn on **Things 3** under it. Then retry the tool call.
2. If that app has no entry, or you cannot turn it on: open Things 3 and run `~/bin/CheThingsMCP --setup` in the terminal app you actually use (Terminal.app, iTerm2, or the terminal inside your editor; not over SSH) and click **Allow**. That grants the terminal app. If the server is started by another app (Claude Desktop, for example), that app still needs its own entry from step 1.
3. `~/bin/CheThingsMCP --print-tcc-path` prints the binary path, bundle identifier and the current status without showing any dialog. It reports the status of the context it runs in (for example your terminal), which is not necessarily the app that launches the server.

Once macOS has recorded a "denied" decision it normally does not show the dialog again; turning the switch on in System Settings (step 1) is the way back.

Since v1.7.0 the release binary is signed with a Developer ID certificate and notarized, and it carries an embedded Info.plist with the usage description and the `com.apple.security.automation.apple-events` entitlement (see issues #1 and #4).

---

## Authentication

Some operations (like checklist management) require a Things3 auth token.

### Getting your token

1. Open **Things3** → **Settings** (⌘,)
2. Go to **General** → **Enable Things URLs**
3. Click **Manage** and copy your token

### Storing it (v1.8.0 and later)

Run this in a terminal. It asks for the token: copy it in Things 3, paste it and press Return. What comes after a line break is ignored. Do not type the token after the command: it then stores nothing, and the token stays in the shell history.

```bash
~/bin/CheThingsMCP --store-auth-token
```

It stores the token in the macOS keychain, in place of an older one. The token does not appear on the screen, in the shell history or in a conversation. Versions before v1.8.0 do not have this command and start the server instead; `~/bin/CheThingsMCP --help` lists it when yours has it. When the server runs from another place, as with the `.mcpb` file, use the command that `check_auth_status` prints when no token is set or the token is in the keychain: it has the right path.

The tool `set_auth_token` stores a token in the keychain too, but the token then passes through the conversation. It works only while there is no token: **it never replaces one**. To replace a token, run the command above, or change the environment variable below if you use it.

`check_auth_status` says where the token comes from (`environment`, `keychain`, `none`, or `unknown` when the keychain cannot be read), never what it is. The server never lets macOS ask you about the keychain, because a tool call would wait for the answer; a refusal shows up as `unknown`. Then run the command above again: macOS decides which program may read the item, and the one that stored it may.

### With an environment variable

A token in the environment variable `THINGS3_AUTH_TOKEN` goes before the one in the keychain. Before v1.8.0 this is the only way to keep a token.

**Claude Desktop** (`~/Library/Application Support/Claude/claude_desktop_config.json`):

```json
{
  "mcpServers": {
    "che-things-mcp": {
      "command": "/Users/YOUR_USERNAME/bin/CheThingsMCP",
      "env": {
        "THINGS3_AUTH_TOKEN": "your-token-here"
      }
    }
  }
}
```

**Claude Code**, for a [binary that you registered yourself](#option-b-register-the-binary-yourself), which never updates itself:

```bash
claude mcp add --scope user --transport stdio che-things-mcp \
  --env THINGS3_AUTH_TOKEN=your-token \
  -- ~/bin/CheThingsMCP
```

---

## All 48 Tools

<details>
<summary><b>List Access (7)</b></summary>

| Tool | Description |
|------|-------------|
| `get_inbox` | Get all to-dos in the Inbox |
| `get_today` | Get all to-dos scheduled for Today |
| `get_upcoming` | Get all to-dos in the Upcoming list |
| `get_anytime` | Get all to-dos in the Anytime list |
| `get_someday` | Get all to-dos in the Someday list |
| `get_logbook` | Get completed to-dos from the Logbook |
| `get_projects` | Get all projects with details |

</details>

<details>
<summary><b>Task Operations (5)</b></summary>

| Tool | Description |
|------|-------------|
| `add_todo` | Create a new to-do with optional scheduling |
| `update_todo` | Update an existing to-do |
| `complete_todo` | Mark a to-do as completed or incomplete |
| `delete_todo` | Delete a to-do (moves to Trash) |
| `search_todos` | Search for to-dos by name or notes |

</details>

<details>
<summary><b>Project Operations (3)</b></summary>

| Tool | Description |
|------|-------------|
| `add_project` | Create a new project |
| `update_project` | Update an existing project |
| `delete_project` | Delete a project (moves to Trash) |

</details>

<details>
<summary><b>Area Operations (4)</b></summary>

| Tool | Description |
|------|-------------|
| `get_areas` | Get all areas |
| `add_area` | Create a new area |
| `update_area` | Update an existing area |
| `delete_area` | Delete an area |

</details>

<details>
<summary><b>Tag Operations (4)</b></summary>

| Tool | Description |
|------|-------------|
| `get_tags` | Get all tags (includes parent tag info) |
| `add_tag` | Create a new tag with optional parent |
| `update_tag` | Update tag name or parent |
| `delete_tag` | Delete a tag |

> 💡 **Hierarchical Tags**: Tags can be nested using the `parent_tag` parameter. For example, create a "Work" tag, then create "Meetings" with `parent_tag: "Work"` to get "Work → Meetings".

</details>

<details>
<summary><b>Move Operations (2)</b></summary>

| Tool | Description |
|------|-------------|
| `move_todo` | Move a to-do to a different list or project |
| `move_project` | Move a project to a different area |

</details>

<details>
<summary><b>UI Operations (4)</b></summary>

| Tool | Description |
|------|-------------|
| `show_todo` | Show a to-do in the Things 3 app |
| `show_project` | Show a project in the Things 3 app |
| `show_list` | Show a list in the Things 3 app |
| `show_quick_entry` | Open the Quick Entry panel |

</details>

<details>
<summary><b>Cancel Operations (2)</b></summary>

| Tool | Description |
|------|-------------|
| `cancel_todo` | Cancel a to-do (shows as struck-through) |
| `cancel_project` | Cancel a project (shows as struck-through) |

> 💡 **Cancel vs Delete**: Canceled items remain visible but struck-through. Use this for items you decided not to do but want to keep a record of.

</details>

<details>
<summary><b>Edit Operations (2)</b></summary>

| Tool | Description |
|------|-------------|
| `edit_todo` | Open to-do in Things 3 edit view |
| `edit_project` | Open project in Things 3 edit view |

</details>

<details>
<summary><b>Utility Operations (3)</b></summary>

| Tool | Description |
|------|-------------|
| `empty_trash` | Permanently delete all items in Trash |
| `get_selected_todos` | Get currently selected to-dos |
| `log_completed_now` | Move completed items to Logbook immediately |

</details>

<details>
<summary><b>Advanced Queries (3)</b></summary>

| Tool | Description |
|------|-------------|
| `get_todos_in_project` | Get all to-dos in a specific project |
| `get_todos_in_area` | Get all to-dos directly in a specific area, without its projects |
| `get_projects_in_area` | Get all projects in a specific area |

</details>

<details>
<summary><b>Batch Operations (5)</b></summary>

| Tool | Description |
|------|-------------|
| `create_todos_batch` | Create multiple to-dos in a single operation |
| `complete_todos_batch` | Mark multiple to-dos as completed |
| `delete_todos_batch` | Delete multiple to-dos |
| `move_todos_batch` | Move multiple to-dos to a different list/project |
| `update_todos_batch` | Update multiple to-dos |

A value of the wrong type refuses the whole call: the error names its place, and no item is handled. A call that is accepted returns detailed results. For `create_todos_batch`, the error of a failed item says that nothing was created, that the to-do was created, or that this is not known. When it was created, `id` holds its id if that could be read. An answer of `create_todos_batch`:
```json
{
  "total": 3,
  "succeeded": 2,
  "failed": 1,
  "results": [
    {"index": 0, "success": true, "id": "ABC123"},
    {"index": 1, "success": true, "id": "DEF456"},
    {"index": 2, "success": false, "error": "Nothing was created. Invalid parameter: Area 'Home' not found"}
  ]
}
```

</details>

<details>
<summary><b>Checklist Operations (2)</b></summary>

| Tool | Description |
|------|-------------|
| `add_checklist_items` | Add checklist items to an existing to-do |
| `set_checklist_items` | Replace all checklist items in a to-do |

> ⚠️ **API Limitation**: Due to Things 3's AppleScript limitations, checklist operations can only **add** or **replace** items. Reading existing checklist items or marking individual items as complete is not supported.

</details>

<details>
<summary><b>Auth Token (2)</b></summary>

| Tool | Description |
|------|-------------|
| `set_auth_token` | Store the Things3 auth token in the keychain when there is none; never replaces one |
| `check_auth_status` | Check if auth token is configured, and where it comes from |

</details>

---

## Usage Examples

```
"Show me my tasks for today"
"Add a todo called 'Review quarterly report' with due date tomorrow"
"Find all tasks related to 'marketing'"
"Mark the 'Submit expense report' task as done"
"Move task 'Buy groceries' to the Someday list"
"Show me all my areas"
```

---

## Scheduling Options

When creating or updating tasks:

- `today` - Schedule for today
- `tomorrow` - Schedule for tomorrow
- `evening` - Schedule for this evening
- `anytime` - Available anytime (clears scheduling)
- `someday` - Defer indefinitely
- A date as `YYYY-MM-DD` (e.g., `2024-12-25`) - Schedule for specific date. Due dates use the same form. A date that could mean two days, such as `04/12/2027`, `April 12` without a year or `next friday`, is refused

---

## When Things 3 Is Slow

Requests to Things 3 run one at a time, in the order in which they arrive. A tool call does not wait without an end (v1.8.0 and later):

- **It has waited 120 seconds for its turn**, all the requests of the call together: the request fails with `Not started, and nothing was done`. You can try again.
- **It has started, and there is no answer within 300 seconds, or Things 3 does not answer a single question within about 120 seconds**: the call fails and says that the change may have been made or may still be made. Check in Things 3 before you try again. One case is different: when the question for a project, area or list before a to-do or project is created gets no answer, the call fails with `Not started, and nothing was done`.

In a batch, each item has its own error, and after one of these errors the items that are left are not started. When you cancel a call, what has not started is dropped; what is running goes on.

---

## Requirements

- macOS 15 (Sequoia) or later. 1.8.0 is the last version for macOS 13 and 14.
- [Things 3](https://culturedcode.com/things/) installed
- Automation permission to control Things 3 (see [Permission: Automation](#permission-automation-apple-events))

---

## Privacy

This extension:
- Runs entirely locally on your Mac
- Does not transmit any data externally
- Only accesses Things 3 data through AppleScript
- See [PRIVACY.md](mcpb/PRIVACY.md) for full details

---

## Version History

| Version | Changes |
|---------|---------|
| v2.0.0 | **macOS 15 is required.** An idle server no longer wakes up, and MCP 2026-07-28 is served next to the older versions. |
| v1.8.0 | **Dates, token and waiting.** Dates are stored as the day that was given, in every region, and a date that could mean two days is refused (#7). The auth token can stay in the macOS keychain, with `--store-auth-token` (#18). `search_todos` and four other tools read in bulk (#6), and a call no longer waits for Things 3 without an end (#8). Wrong argument types, and names with a comma in `tags`, are refused (#20, #13); `get_todos_in_area` no longer lists projects (#16). |
| v1.7.1 | **No more multi-minute stalls** (#5). AppleScript runs on the main thread (it stalled for 120 s or more on a background queue); `get_tags` and `get_areas` read in bulk. Tool calls now run one at a time, so a slow tool delays the others (#8). |
| v1.7.0 | **Automation permission.** A refused Apple Events call now returns an actionable error naming Things 3, the binary path and the fix, instead of the raw AppleScript message. New `--setup` and `--print-tcc-path`. Release binary is Developer ID signed and notarized, with an embedded Info.plist and the Apple Events entitlement. `--help` now names the Automation permission (it said Accessibility). |
| v1.6.2 | **Bug fix.** Fixed `add_project` failing with AppleScript error when `area` parameter is provided. Uses create-then-move pattern. |
| v1.6.1 | **Version management.** Centralized `Version.swift`, CLI `--version`/`--help` support. |
| v1.6.0 | **MCP SDK 0.11.0 upgrade.** |
| v1.4.0 | **11 new tools (37→47).** Full Area CRUD (`add_area`, `update_area`, `delete_area`), Tag CRUD with hierarchy (`add_tag`, `update_tag`, `delete_tag`), Cancel operations (`cancel_todo`, `cancel_project`), Edit operations (`edit_todo`, `edit_project`), and `log_completed_now`. |
| v1.3.1 | **AppleScript integration fixes.** Fixed `activation date` read-only issue, `add_todo` with list/project parameters. Added `docs/applescript-reference.md`. |
| v1.2.2 | **CLI syntax update.** Updated `claude mcp add` commands with correct `--scope user --transport stdio` syntax. |
| v1.2.1 | **Documentation & tests.** Updated installation guide to recommend `~/bin/` over cloud-synced folders. Added MCP protocol tests and integration tests. |
| v1.2.0 | **Performance optimization & MCP fix.** Batch property fetching (29x faster). Fixed MCP event loop blocking - AppleScript now runs on background thread via DispatchQueue. |
| v1.1.1 | Simplified AppleScript syntax: use `list id` instead of `first list whose source type is`. |
| v1.1.0 | **Complete i18n support.** Fixed all localization issues for built-in lists (Inbox, Today, Upcoming, etc.) using Things3 internal source types. |
| v1.0.0 | **First stable release.** 37 tools with full i18n support. Fixed localization bug for non-English systems. |
| v0.4.1 | Fixed delete operations failing on localized Things3 (Chinese, Japanese, etc.) |
| v0.4.0 | Added auth token support for URL Scheme operations. Added 2 new tools: `set_auth_token`, `check_auth_status`. |
| v0.3.0 | Added 7 new tools: batch operations (5) and checklist support (2). Improved error messages with specific IDs. Added unit tests. |
| v0.2.0 | Added 13 new tools: areas, tags, move operations, UI controls, utility operations, advanced queries |
| v0.1.0 | Initial release with 15 tools |

---

## Release Process (for maintainers)

### Signing & Notarization

Release binaries are signed with a Developer ID Application certificate (Hardened Runtime) and notarized with `notarytool`. On macOS 26 ad-hoc signed binaries were reported (che-ical-mcp issues 44 and 154) to be unable to create TCC grants for Calendar and Reminders. For Automation, which this project uses, that is inferred from Apple's documentation and has not been observed here yet.

**Prerequisites** (one-time):

1. Apple Developer Program enrollment and a Developer ID Application certificate in the login keychain. Check with `security find-identity -p codesigning -v`.
2. A `notarytool` keychain profile, created interactively so the password stays out of shell history:
   ```bash
   xcrun notarytool store-credentials che-things-mcp --apple-id <your-apple-id> --team-id <your-team-id>
   ```
3. Export your identity (the scripts have no defaults, so a fork never sees the maintainer's identity):
   ```bash
   export DEVELOPER_ID='Developer ID Application: <Your Name> (<TeamID>)'
   export NOTARY_PROFILE='che-things-mcp'
   ```

**Per release:**

```bash
make release-signed    # tests -> universal build -> content check -> paths out -> sign -> entitlements check -> notarize -> .mcpb
```

Before anything is signed, `scripts/build-mcpb.sh` checks every architecture slice of the build: it must contain the current version, the `--print-tcc-path` code and the embedded Info.plist, so an old build left in `.build` cannot be shipped under a new version number. `scripts/build-paths.sh` then takes the paths of the build machine out of the binary (debug entries and search paths of the toolchain), and the build stops when one is left. `scripts/sign-and-notarize.sh` then checks that the **signed** binary carries `com.apple.security.automation.apple-events` as `true` before it submits to Apple, and that the submission ended with `status: Accepted`.

**Verify the result:**

```bash
codesign -dv --verbose=2 mcpb/server/CheThingsMCP        # flags=0x10000(runtime), TeamIdentifier set
codesign -d --entitlements - mcpb/server/CheThingsMCP    # automation.apple-events = true
spctl -a -vvv -t install mcpb/server/CheThingsMCP        # accepted; source=Notarized Developer ID
```

Use `-t install`, not `-t execute`: the `execute` assessment is for app bundles and answers `rejected (the code is valid but does not seem to be an app)` for a bare command-line binary, which is not a notarization failure. `codesign --verify --strict -R="notarized" --check-notarization mcpb/server/CheThingsMCP` checks the notarization ticket directly (it fails for an ad-hoc signed binary, so it does tell the two apart), and `xcrun notarytool info <submission-id> --keychain-profile che-mcps-notary` shows Apple's record.

**Local development:**

```bash
make install           # ad-hoc signed, dev only
make install-signed    # Developer ID + entitlements, NOT notarized, dev only (needs DEVELOPER_ID only)
```

Use `make install-signed` to try the permission flow on your own machine without waiting for notarization.

| Env var | Default | Purpose |
|---------|---------|---------|
| `DEVELOPER_ID` | unset | Signing identity. Unset: the build script skips signing with a warning |
| `NOTARY_PROFILE` | unset | `notarytool` keychain profile; required for `release-signed` |
| `ENTITLEMENTS` | `Sources/CheThingsMCP/Entitlements.plist` | Override the entitlements file |
| `SKIP_CODESIGN` | unset | `1` skips signing even when the certificate is present |
| `REQUIRE_CODESIGN` | unset | `1` fails fast when signing prerequisites are missing (set by `release-signed`) |

**Known limitation, no stapling:** `stapler staple` does not support raw Mach-O binaries. A file that carries a quarantine attribute (for example a browser download) is checked online by Gatekeeper on first launch; a binary fetched with `curl` does not carry that attribute.

**Upgrade trap:** copying a new binary over one that a running process holds open leaves a stale code-signature cache per inode and the kernel kills the new binary on exec. `make install` and the build script remove the old file first; do the same when installing by hand (`rm -f ~/bin/CheThingsMCP`).

**Troubleshooting:** `xcrun notarytool log <submission-id> --keychain-profile $NOTARY_PROFILE` shows Apple's reason for a rejection; the script prints the submission ID on every run.

---

## Related Projects

- [che-ical-mcp](https://github.com/kiki830621/che-ical-mcp) - MCP server for macOS Calendar & Reminders

---

## License

MIT

## Author

[Che Cheng](https://github.com/kiki830621)
