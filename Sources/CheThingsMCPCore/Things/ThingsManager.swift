import Foundation
import AppKit

// MARK: - Data Models

public struct Todo: Codable {
    public let id: String
    public let name: String
    public let notes: String?
    public let status: String  // "open", "completed", "canceled"
    public let tagNames: [String]
    public let dueDate: String?
    public let scheduledDate: String?
    public let completionDate: String?
    public let projectName: String?
    public let areaName: String?

    public init(id: String, name: String, notes: String?, status: String, tagNames: [String], dueDate: String?, scheduledDate: String?, completionDate: String?, projectName: String?, areaName: String?) {
        self.id = id
        self.name = name
        self.notes = notes
        self.status = status
        self.tagNames = tagNames
        self.dueDate = dueDate
        self.scheduledDate = scheduledDate
        self.completionDate = completionDate
        self.projectName = projectName
        self.areaName = areaName
    }
}

public struct Project: Codable {
    public let id: String
    public let name: String
    public let notes: String?
    public let status: String
    public let tagNames: [String]
    public let areaName: String?
    public let todoCount: Int

    public init(id: String, name: String, notes: String?, status: String, tagNames: [String], areaName: String?, todoCount: Int) {
        self.id = id
        self.name = name
        self.notes = notes
        self.status = status
        self.tagNames = tagNames
        self.areaName = areaName
        self.todoCount = todoCount
    }
}

public struct Area: Codable {
    public let id: String
    public let name: String
    public let tagNames: [String]

    public init(id: String, name: String, tagNames: [String]) {
        self.id = id
        self.name = name
        self.tagNames = tagNames
    }
}

public struct Tag: Codable {
    public let id: String
    public let name: String
    public let parentTagName: String?

    public init(id: String, name: String, parentTagName: String? = nil) {
        self.id = id
        self.name = name
        self.parentTagName = parentTagName
    }
}

// MARK: - Errors

public enum ThingsError: Error, LocalizedError, Equatable {
    case scriptError(String)
    case notFound(String)
    case todoNotFound(id: String)
    case projectNotFound(id: String)
    case areaNotFound(id: String)
    case tagNotFound(name: String)
    case invalidParameter(String)
    case thingsNotInstalled
    /// Things 3 is installed, but the application is not running (error -600).
    case thingsNotRunning
    case urlSchemeError(String)
    /// macOS refused to let this server send Apple events to Things 3 (error -1743).
    case automationNotAuthorized(binaryPath: String)

    /// Single-quotes a path for a shell command, escaping embedded single quotes. The `.mcpb`
    /// install path contains spaces, so a command copied from an error message must be quoted.
    static func shellQuoted(_ path: String) -> String {
        "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// Maps a failed `NSAppleScript` execution to `.automationNotAuthorized`,
    /// or returns nil when the failure is something else.
    ///
    /// The error number is checked first because the message is localized;
    /// the English text is a fallback for callers that only have the message.
    public static func authorizationError(errorNumber: Int?, message: String, binaryPath: String) -> ThingsError? {
        if errorNumber == Int(errAEEventNotPermitted) || message.contains("Not authorized to send Apple events") {
            return .automationNotAuthorized(binaryPath: binaryPath)
        }
        return nil
    }

    /// Maps a failed `NSAppleScript` execution to `.thingsNotRunning` or `.thingsNotInstalled`,
    /// or returns nil when the failure is something else (issue 10).
    ///
    /// The number decides, because the message is localized. Without Things 3 the scripts do not
    /// compile (-2740, -2741), as its terminology is missing; those numbers and -1728 ("can't get"
    /// an object) also come from ordinary script errors, so they count only when `isInstalled`
    /// says that there is no Things 3. The English text is read only for an error without a number:
    /// a script error can quote it, for example as the name of a project.
    static func unavailableError(errorNumber: Int?, message: String, isInstalled: () -> Bool) -> ThingsError? {
        switch errorNumber {
        case Int(procNotFound):
            return isInstalled() ? .thingsNotRunning : .thingsNotInstalled
        case Int(errAENoSuchObject), Int(kLSApplicationNotFoundErr), -2740, -2741:
            return isInstalled() ? nil : .thingsNotInstalled
        case nil:
            // AppleScript writes the typographic apostrophe.
            let text = message.replacingOccurrences(of: "\u{2019}", with: "'")
            if text.contains("Application isn't running") {
                return isInstalled() ? .thingsNotRunning : .thingsNotInstalled
            }
            return text.contains("Can't get application") && !isInstalled() ? .thingsNotInstalled : nil
        default:
            return nil
        }
    }

    public var errorDescription: String? {
        switch self {
        case .scriptError(let message):
            return "AppleScript error: \(message)"
        case .notFound(let item):
            return "Not found: \(item)"
        case .todoNotFound(let id):
            return "To-do not found with ID: \(id)"
        case .projectNotFound(let id):
            return "Project not found with ID: \(id)"
        case .areaNotFound(let id):
            return "Area not found with ID: \(id)"
        case .tagNotFound(let name):
            return "Tag not found: \(name)"
        case .invalidParameter(let message):
            return "Invalid parameter: \(message)"
        case .thingsNotInstalled:
            return "Things 3 is not installed. Please install it from the Mac App Store."
        case .thingsNotRunning:
            return "Things 3 is not running. Open Things 3, then retry the tool call."
        case .urlSchemeError(let message):
            return "URL Scheme error: \(message)"
        case .automationNotAuthorized(let binaryPath):
            let quoted = ThingsError.shellQuoted(binaryPath)
            return """
            Not authorized to control Things 3 (macOS Automation permission, error -1743). \
            This is the Automation permission, not Accessibility. \
            Binary: \(binaryPath). \
            What to do: \
            (1) open System Settings > Privacy & Security > Automation, find the app that launches \
            this server (Claude, your terminal app or your editor) and turn on "Things 3" under it, \
            then retry the tool call; \
            (2) if that app has no entry or you cannot turn it on, open Things 3 and run \
            \(quoted) --setup in the terminal app you actually use (Terminal.app, iTerm2 or the \
            terminal inside your editor) and click Allow. That grants the terminal app. If the server \
            is started by another app (Claude Desktop, for example), that app still needs its own \
            entry from step 1; \
            (3) \(quoted) --print-tcc-path shows the current status without any dialog.
            """
        }
    }
}

// MARK: - ThingsManager Actor

public actor ThingsManager {

    // MARK: - Auth Token

    private var authToken: String?

    /// Runs AppleScript source and opens `things:///` URLs. Replaced in tests so that no script
    /// or URL reaches Things.
    private let runScript: @Sendable (String) async throws -> String
    private let openURL: @Sendable (URL) -> Void

    public init() {
        self.init(runScript: { try await AppleScriptRunner.run($0) },
                  openURL: { url in NSWorkspace.shared.open(url) })
    }

    init(runScript: @escaping @Sendable (String) async throws -> String,
         openURL: @escaping @Sendable (URL) -> Void) {
        self.runScript = runScript
        self.openURL = openURL
        // Read auth token from environment variable
        self.authToken = ProcessInfo.processInfo.environment["THINGS3_AUTH_TOKEN"]
    }

    /// Set the auth token at runtime
    public func setAuthToken(_ token: String?) {
        self.authToken = token
    }

    /// Check if auth token is configured
    public func hasAuthToken() -> Bool {
        return authToken != nil && !authToken!.isEmpty
    }

    // MARK: - Localization Helpers

    /// Get the Things3 internal list ID for built-in lists
    /// This avoids localization issues (e.g., "Today" vs "今天")
    /// IDs verified via: osascript -e 'tell application "Things3" to get id of every list'
    private func getListIdForBuiltIn(_ listName: String) -> String? {
        switch listName.lowercased() {
        case "inbox": return "TMInboxListSource"
        case "today": return "TMTodayListSource"
        case "upcoming": return "TMCalendarListSource"    // NOT TMUpcomingListSource!
        case "anytime": return "TMNextListSource"         // NOT TMAnytimeListSource!
        case "someday": return "TMSomedayListSource"
        case "logbook": return "TMLogbookListSource"
        default: return nil
        }
    }

    /// Get AppleScript list reference string (locale-independent for built-in lists)
    private func getListReference(_ listName: String) -> String {
        if let listId = getListIdForBuiltIn(listName) {
            return "list id \"\(listId)\""
        }
        return "list \(AppleScriptText.literal(listName))"
    }

    private let dateFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    /// AppleScript that lists every area as id, name, tag names, with the field and record separators of `AppleScriptText`.
    /// Reads each property for all areas in one Apple Event instead of three per area, with the same
    /// length check and per-area fallback as `tagsScript`; issue 5.
    static let areasScript = """
    tell application "Things3"
        set allIds to id of areas
        set areaCount to count of allIds
        if areaCount = 0 then return ""
        set allNames to name of areas
        set allTags to tag names of areas
        if (count of allNames) is not areaCount or (count of allTags) is not areaCount then
            set allNames to {}
            set allTags to {}
            repeat with areaId in allIds
                set a to area id (contents of areaId)
                set end of allNames to name of a
                set end of allTags to tag names of a
            end repeat
        end if
        set output to ""
        repeat with i from 1 to areaCount
            set output to output & (item i of allIds) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allNames) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allTags) & \(AppleScriptText.recordSeparatorExpression)
        end repeat
        return output
    end tell
    """

    /// AppleScript that lists every tag as id, name, parent tag name, with the field and record separators of `AppleScriptText`.
    /// Reads each property for all tags in one Apple Event. If a bulk read fails or comes back with
    /// a different length than the id list (a Things version that refuses the bulk form, or tags
    /// changed between events), it reads tag by tag instead. Output matches the old per-item loop
    /// byte for byte on both paths (`LiveThingsQueryTests`, forced-fallback check); issue 5.
    static let tagsScript = """
    tell application "Things3"
        set allIds to id of tags
        set tagCount to count of allIds
        if tagCount = 0 then return ""
        set allNames to name of tags
        set allParents to {}
        try
            set allParents to name of parent tag of tags
        end try
        if (count of allNames) is not tagCount or (count of allParents) is not tagCount then
            set allNames to {}
            set allParents to {}
            repeat with tagId in allIds
                set t to tag id (contents of tagId)
                set end of allNames to name of t
                set parentName to ""
                try
                    set parentName to name of parent tag of t
                end try
                set end of allParents to parentName
            end repeat
        end if
        set output to ""
        repeat with i from 1 to tagCount
            set parentName to ""
            if item i of allParents is not missing value then set parentName to item i of allParents
            set output to output & (item i of allIds) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allNames) & \(AppleScriptText.fieldSeparatorExpression) & parentName & \(AppleScriptText.recordSeparatorExpression)
        end repeat
        return output
    end tell
    """

    // MARK: - AppleScript Execution

    private func executeAppleScript(_ script: String) async throws -> String {
        try await runScript(script)
    }

    // MARK: - List Access (Read Operations)

    public func getTodos(from listName: String) async throws -> [Todo] {
        // Use source type for built-in lists to avoid localization issues
        let listRef = getListReference(listName)

        // PERFORMANCE OPTIMIZATION: Use batch property fetching instead of repeat loop
        // This reduces execution time from ~30s to ~1s for 361 items (29x improvement)
        // See: docs/APPLESCRIPT_LOCALIZATION.md for details
        let script = Self.todosScript(collection: "to dos of \(listRef)")

        let result = try await executeAppleScript(script)
        return parseTodosFromOutput(result)
    }

    /// AppleScript that lists every to-do of `collection` (an object specifier such as
    /// `to dos of list id "…"` or `selected to dos`). Each property is read for the whole
    /// collection in one Apple Event; project and area names fall back to per-item reads when the
    /// bulk read comes back short (it skips to-dos without a project or area). Empty dates are
    /// tested for, not coerced: `missing value as string` is the text "missing value" (issue 6).
    /// With `readContainers: false` the project and area columns are left empty for the caller to
    /// fill with `withContainerNames(_:)`.
    static func todosScript(collection: String, readContainers: Bool = true) -> String {
        let containerReads = readContainers ? Self.containerNameReads(collection: collection) : """
            -- Project and area names are filled in by the caller from the container lists
            set allProjects to {}
            set allAreas to {}
            repeat todoCount times
                set end of allProjects to ""
                set end of allAreas to ""
            end repeat

        """
        return """
        tell application "Things3"
            set todoCount to count of \(collection)
            if todoCount = 0 then return ""

            -- Batch fetch all properties (8 Apple Events instead of M×N)
            set allIds to id of \(collection)
            set allNames to name of \(collection)
            set allNotes to notes of \(collection)
            set allStatuses to status of \(collection)
            set allTags to tag names of \(collection)
            set allDueDates to due date of \(collection)
            set allScheduledDates to activation date of \(collection)
            set allCompletionDates to completion date of \(collection)

        \(containerReads)            -- Build output (only string concatenation, no Apple Events)
            set output to ""
            repeat with i from 1 to todoCount
                set dueStr to ""
                if item i of allDueDates is not missing value then
                    set dueStr to (item i of allDueDates) as string
                end if

                set schedStr to ""
                if item i of allScheduledDates is not missing value then
                    set schedStr to (item i of allScheduledDates) as string
                end if

                set compStr to ""
                if item i of allCompletionDates is not missing value then
                    set compStr to (item i of allCompletionDates) as string
                end if

                set projStr to ""
                if item i of allProjects is not missing value then
                    set projStr to item i of allProjects as string
                end if

                set areaStr to ""
                if item i of allAreas is not missing value then
                    set areaStr to item i of allAreas as string
                end if

                set output to output & (item i of allIds) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allNames) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allNotes) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allStatuses) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allTags) & \(AppleScriptText.fieldSeparatorExpression) & dueStr & \(AppleScriptText.fieldSeparatorExpression) & schedStr & \(AppleScriptText.fieldSeparatorExpression) & compStr & \(AppleScriptText.fieldSeparatorExpression) & projStr & \(AppleScriptText.fieldSeparatorExpression) & areaStr & \(AppleScriptText.recordSeparatorExpression)
            end repeat

            return output
        end tell
        """
    }

    /// Bulk reads of project and area names for `todosScript`, with a per-item fallback when a bulk
    /// read comes back short (it skips to-dos without a project or area). Used for lists and the
    /// selection, which may hold completed to-dos: `to dos of projects` and `to dos of areas` list
    /// open to-dos only, so their names cannot come from the container lists (issue 6).
    private static func containerNameReads(collection: String) -> String {
        """
            -- project/area need fallback due to potential errors
            set allProjects to {}
            set allAreas to {}
            try
                set allProjects to name of project of \(collection)
            on error
                set todoItems to \(collection)
                repeat with t in todoItems
                    set projStr to ""
                    try
                        set projStr to name of project of t
                    end try
                    set end of allProjects to projStr
                end repeat
            end try

            try
                set allAreas to name of area of \(collection)
            on error
                set todoItems to \(collection)
                repeat with t in todoItems
                    set areaStr to ""
                    try
                        set areaStr to name of area of t
                    end try
                    set end of allAreas to areaStr
                end repeat
            end try

            -- Ensure project/area lists have correct length
            if (count of allProjects) < todoCount then
                set todoItems to \(collection)
                set allProjects to {}
                repeat with t in todoItems
                    set projStr to ""
                    try
                        set projStr to name of project of t
                    end try
                    set end of allProjects to projStr
                end repeat
            end if

            if (count of allAreas) < todoCount then
                set todoItems to \(collection)
                set allAreas to {}
                repeat with t in todoItems
                    set areaStr to ""
                    try
                        set areaStr to name of area of t
                    end try
                    set end of allAreas to areaStr
                end repeat
            end if

        """
    }

    public func getInbox() async throws -> [Todo] {
        return try await getTodos(from: "Inbox")
    }

    public func getToday() async throws -> [Todo] {
        return try await getTodos(from: "Today")
    }

    public func getUpcoming() async throws -> [Todo] {
        return try await getTodos(from: "Upcoming")
    }

    public func getAnytime() async throws -> [Todo] {
        return try await getTodos(from: "Anytime")
    }

    public func getSomeday() async throws -> [Todo] {
        return try await getTodos(from: "Someday")
    }

    public func getLogbook() async throws -> [Todo] {
        return try await getTodos(from: "Logbook")
    }

    // MARK: - Projects

    public func getProjects() async throws -> [Project] {
        parseProjectsFromOutput(try await executeAppleScript(Self.projectsScript(areaRef: nil)))
    }

    /// AppleScript that lists every project, or only those in `areaRef` (an object specifier such as
    /// `area id "…"`). Each property is read for all projects in one Apple Event. The area of each
    /// project comes from `id of to dos of areas`, which lists the projects in each area:
    /// `area of projects` skips projects without an area and so cannot be aligned by index, and
    /// `projects of <area>` fails with -1728 on current Things (issue 14). A filtered call resolves
    /// the area's id first, so a missing area is an error, as before (issue 6). The number of
    /// projects matched to an area is checked against `count of (area of projects)`, so a Things
    /// version that stops listing projects under their area fails here instead of returning
    /// projects without areas.
    static func projectsScript(areaRef: String?) -> String {
        let target = areaRef.map { "set targetAreaId to id of \($0)\n" } ?? ""
        let keep = areaRef == nil ? "true" : "projAreaId is targetAreaId"
        return """
        tell application "Things3"
            \(target)set allIds to id of projects
            set projectCount to count of allIds
            if projectCount = 0 then return ""
            set allNames to name of projects
            set allNotes to notes of projects
            set allStatuses to status of projects
            set allTags to tag names of projects
            set allTodoIds to id of to dos of projects
            set areaIds to id of areas
            set areaNames to name of areas
            set areaTodoIds to id of to dos of areas
            set projectsWithArea to 0
            try
                set projectsWithArea to count of (area of projects)
            end try
            set projectsMatched to 0
            set output to ""
            repeat with i from 1 to projectCount
                set projId to item i of allIds
                set projArea to ""
                set projAreaId to ""
                repeat with j from 1 to count of areaTodoIds
                    if projId is in (item j of areaTodoIds) then
                        set projArea to item j of areaNames
                        set projAreaId to item j of areaIds
                        set projectsMatched to projectsMatched + 1
                        exit repeat
                    end if
                end repeat
                if \(keep) then
                    set output to output & projId & \(AppleScriptText.fieldSeparatorExpression) & (item i of allNames) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allNotes) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allStatuses) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allTags) & \(AppleScriptText.fieldSeparatorExpression) & projArea & \(AppleScriptText.fieldSeparatorExpression) & (count of (item i of allTodoIds)) & \(AppleScriptText.recordSeparatorExpression)
                end if
            end repeat
            if projectsMatched is not projectsWithArea then error "Things listed " & projectsMatched & " of " & projectsWithArea & " projects that have an area under that area; project areas would be incomplete" number 1001
            return output
        end tell
        """
    }

    // MARK: - Search

    public func searchTodos(query: String) async throws -> [Todo] {
        // Use Swift-layer filtering for reliable UTF-8/Unicode support
        // AppleScript's "contains" has issues with CJK and special characters
        let allTodos = try await getAllOpenTodos()
        let lowerQuery = query.lowercased()

        return allTodos.filter { todo in
            todo.name.lowercased().contains(lowerQuery) ||
            (todo.notes?.lowercased().contains(lowerQuery) ?? false)
        }
    }

    /// All open to-dos with their project and area names.
    ///
    /// `to dos whose status is open` costs 6–11 s per evaluation on a few hundred to-dos, and the old
    /// script evaluated it about ten times (one count, eight bulk properties, one item list). It is
    /// now evaluated once, through `properties`, which returns every field of every record in one
    /// Apple Event. Bulk `name of project of (…)` cannot be used for the containers: it skips to-dos
    /// without a project and so cannot be aligned by index. Project and area names come from a
    /// second script that lists each container's to-do ids, and are filled in here (issue 6).
    private func getAllOpenTodos() async throws -> [Todo] {
        try await withContainerNames(parseTodosFromOutput(try await executeAppleScript(Self.openTodosScript)))
    }

    /// Fills project and area names by to-do id from `todoContainersScript`. Only for open to-dos:
    /// `to dos of projects` and `to dos of areas` do not list completed ones (measured: none of 134
    /// logbook to-dos with a project appear), so a completed to-do would lose its names here.
    private func withContainerNames(_ todos: [Todo]) async throws -> [Todo] {
        guard !todos.isEmpty else { return [] }
        let containers = Self.parseContainers(try await executeAppleScript(Self.todoContainersScript))
        return todos.map { todo in
            Todo(id: todo.id, name: todo.name, notes: todo.notes, status: todo.status, tagNames: todo.tagNames,
                 dueDate: todo.dueDate, scheduledDate: todo.scheduledDate, completionDate: todo.completionDate,
                 projectName: containers.project[todo.id], areaName: containers.area[todo.id])
        }
    }

    /// Every open to-do, in the to-do record format, with empty project and area columns.
    static let openTodosScript = """
    tell application "Things3"
        set ps to properties of (to dos whose status is open)
        set output to ""
        repeat with r in ps
            set dueStr to ""
            if due date of r is not missing value then set dueStr to (due date of r) as string
            set schedStr to ""
            if activation date of r is not missing value then set schedStr to (activation date of r) as string
            set compStr to ""
            if completion date of r is not missing value then set compStr to (completion date of r) as string
            set output to output & (id of r) & \(AppleScriptText.fieldSeparatorExpression) & (name of r) & \(AppleScriptText.fieldSeparatorExpression) & (notes of r) & \(AppleScriptText.fieldSeparatorExpression) & (status of r) & \(AppleScriptText.fieldSeparatorExpression) & (tag names of r) & \(AppleScriptText.fieldSeparatorExpression) & dueStr & \(AppleScriptText.fieldSeparatorExpression) & schedStr & \(AppleScriptText.fieldSeparatorExpression) & compStr & \(AppleScriptText.fieldSeparatorExpression) & "" & \(AppleScriptText.fieldSeparatorExpression) & "" & \(AppleScriptText.recordSeparatorExpression)
        end repeat
        return output
    end tell
    """

    /// Each project and area as `kind, name, comma-separated to-do ids`: four Apple Events in all.
    static let todoContainersScript = """
    tell application "Things3"
        set projectNames to name of projects
        set projectTodoIds to id of to dos of projects
        set areaNames to name of areas
        set areaTodoIds to id of to dos of areas
        set savedDelimiters to AppleScript's text item delimiters
        set AppleScript's text item delimiters to ","
        set output to ""
        repeat with j from 1 to count of projectNames
            set output to output & "project" & \(AppleScriptText.fieldSeparatorExpression) & (item j of projectNames) & \(AppleScriptText.fieldSeparatorExpression) & ((item j of projectTodoIds) as text) & \(AppleScriptText.recordSeparatorExpression)
        end repeat
        repeat with j from 1 to count of areaNames
            set output to output & "area" & \(AppleScriptText.fieldSeparatorExpression) & (item j of areaNames) & \(AppleScriptText.fieldSeparatorExpression) & ((item j of areaTodoIds) as text) & \(AppleScriptText.recordSeparatorExpression)
        end repeat
        set AppleScript's text item delimiters to savedDelimiters
        return output
    end tell
    """

    /// Maps to-do id → project name and to-do id → area name from `todoContainersScript` output.
    /// A record without exactly three fields is skipped, like the other parsers.
    static func parseContainers(_ output: String) -> (project: [String: String], area: [String: String]) {
        var project: [String: String] = [:], area: [String: String] = [:]
        for record in output.components(separatedBy: AppleScriptText.recordSeparator) where !record.isEmpty {
            let parts = record.components(separatedBy: AppleScriptText.fieldSeparator)
            guard parts.count == 3, !parts[1].isEmpty else { continue }
            for todoID in parts[2].split(separator: ",").map(String.init) {
                if parts[0] == "project" { project[todoID] = parts[1] } else if parts[0] == "area" { area[todoID] = parts[1] }
            }
        }
        return (project, area)
    }

    // MARK: - Create Operations

    public func addTodo(
        name: String,
        notes: String? = nil,
        dueDate: String? = nil,
        tags: [String]? = nil,
        listName: String? = nil,
        projectName: String? = nil,
        areaName: String? = nil,
        when: String? = nil  // "today", "tomorrow", "evening", "anytime", "someday", or date string
    ) async throws -> Todo {
        // Validate project exists before attempting to create todo
        if let projectName = projectName {
            let checkScript = """
            tell application "Things3"
                try
                    set proj to first project whose name is "\(escapeForAppleScript(projectName))"
                    return "found"
                on error
                    return "not_found"
                end try
            end tell
            """
            let checkResult = try await executeAppleScript(checkScript)
            if checkResult.trimmingCharacters(in: .whitespacesAndNewlines) == "not_found" {
                throw ThingsError.invalidParameter("Project '\(projectName)' not found")
            }
        }

        var properties = "name:\"\(escapeForAppleScript(name))\""

        if let notes = notes {
            properties += ", notes:\"\(escapeForAppleScript(notes))\""
        }

        if let tags = tags, !tags.isEmpty {
            properties += ", tag names:\(AppleScriptText.literal(tags.joined(separator: ", ")))"
        }

        // Determine where to create the todo
        // Note: Things 3's `make` command does NOT support `in project "..."` or `in list id "..."`
        // We must create first, then set project or move to list/area
        var postCreateStatements: [String] = []
        if let projectName = projectName {
            // Set project property after creation
            postCreateStatements.append("set project of newTodo to project \"\(escapeForAppleScript(projectName))\"")
        } else if let areaName = areaName {
            // Move to area (for to-dos not in a project)
            postCreateStatements.append("move newTodo to area \"\(escapeForAppleScript(areaName))\"")
        } else if let listName = listName {
            // For lists, we need to move after creation
            if let listId = getListIdForBuiltIn(listName) {
                // Built-in list: move to list id
                postCreateStatements.append("move newTodo to list id \"\(listId)\"")
            } else {
                // Custom list: try move to list by name
                postCreateStatements.append("move newTodo to list \"\(escapeForAppleScript(listName))\"")
            }
        }

        // Build due date statement with proper date parsing
        let dueDateStatement: String
        if let dueDate = dueDate {
            dueDateStatement = "set due date of newTodo to \(formatDateForAppleScript(dueDate))"
        } else {
            dueDateStatement = ""
        }

        // Build post-create statements
        if let when = when {
            postCreateStatements.append(getWhenStatement("newTodo", when))
        }
        if !dueDateStatement.isEmpty {
            postCreateStatements.append(dueDateStatement)
        }

        let script = """
        tell application "Things3"
            set newTodo to make new to do with properties {\(properties)}
            \(postCreateStatements.joined(separator: "\n            "))
            return id of newTodo
        end tell
        """

        let todoId = try await executeAppleScript(script)

        // Fetch and return the created todo
        return Todo(
            id: todoId.trimmingCharacters(in: .whitespacesAndNewlines),
            name: name,
            notes: notes,
            status: "open",
            tagNames: tags ?? [],
            dueDate: dueDate,
            scheduledDate: nil,
            completionDate: nil,
            projectName: projectName,
            areaName: areaName
        )
    }

    public func addProject(
        name: String,
        notes: String? = nil,
        tags: [String]? = nil,
        areaName: String? = nil,
        when: String? = nil
    ) async throws -> Project {
        var properties = "name:\"\(escapeForAppleScript(name))\""

        if let notes = notes {
            properties += ", notes:\"\(escapeForAppleScript(notes))\""
        }

        if let tags = tags, !tags.isEmpty {
            properties += ", tag names:\(AppleScriptText.literal(tags.joined(separator: ", ")))"
        }

        // Things 3's `make` command does NOT support `in area "..."` for projects.
        // We must create first, then move to area (same pattern as addTodo).
        var postCreateStatements: [String] = []
        if let areaName = areaName {
            postCreateStatements.append("move newProject to area \"\(escapeForAppleScript(areaName))\"")
        }
        if let when = when {
            postCreateStatements.append(getWhenStatement("newProject", when))
        }

        let script = """
        tell application "Things3"
            set newProject to make new project with properties {\(properties)}
            \(postCreateStatements.joined(separator: "\n            "))
            return id of newProject
        end tell
        """

        let projectId = try await executeAppleScript(script)

        return Project(
            id: projectId.trimmingCharacters(in: .whitespacesAndNewlines),
            name: name,
            notes: notes,
            status: "open",
            tagNames: tags ?? [],
            areaName: areaName,
            todoCount: 0
        )
    }

    // MARK: - Update Operations

    public func updateTodo(
        id: String,
        name: String? = nil,
        notes: String? = nil,
        dueDate: String? = nil,
        tags: [String]? = nil,
        when: String? = nil
    ) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        var updates: [String] = []

        if let name = name {
            updates.append("set name of targetTodo to \"\(escapeForAppleScript(name))\"")
        }
        if let notes = notes {
            updates.append("set notes of targetTodo to \"\(escapeForAppleScript(notes))\"")
        }
        if let tags = tags {
            updates.append("set tag names of targetTodo to \(AppleScriptText.literal(tags.joined(separator: ", ")))")
        }
        if let dueDate = dueDate {
            updates.append("set due date of targetTodo to \(formatDateForAppleScript(dueDate))")
        }
        if let when = when {
            updates.append(getWhenStatement("targetTodo", when))
        }

        guard !updates.isEmpty else {
            throw ThingsError.invalidParameter("No updates specified")
        }

        let script = """
        tell application "Things3"
            set targetTodo to to do id "\(id)"
            \(updates.joined(separator: "\n            "))
        end tell
        """

        _ = try await executeAppleScript(script)
    }

    public func updateProject(
        id: String,
        name: String? = nil,
        notes: String? = nil,
        tags: [String]? = nil
    ) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        var updates: [String] = []

        if let name = name {
            updates.append("set name of targetProject to \"\(escapeForAppleScript(name))\"")
        }
        if let notes = notes {
            updates.append("set notes of targetProject to \"\(escapeForAppleScript(notes))\"")
        }
        if let tags = tags {
            updates.append("set tag names of targetProject to \(AppleScriptText.literal(tags.joined(separator: ", ")))")
        }

        guard !updates.isEmpty else {
            throw ThingsError.invalidParameter("No updates specified")
        }

        let script = """
        tell application "Things3"
            set targetProject to project id "\(id)"
            \(updates.joined(separator: "\n            "))
        end tell
        """

        _ = try await executeAppleScript(script)
    }

    // MARK: - Complete/Delete Operations

    public func completeTodo(id: String, completed: Bool = true) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        let status = completed ? "completed" : "open"
        let script = """
        tell application "Things3"
            set status of to do id "\(id)" to \(status)
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func cancelTodo(id: String, canceled: Bool = true) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        let status = canceled ? "canceled" : "open"
        let script = """
        tell application "Things3"
            set status of to do id "\(id)" to \(status)
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func cancelProject(id: String, canceled: Bool = true) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        let status = canceled ? "canceled" : "open"
        let script = """
        tell application "Things3"
            set status of project id "\(id)" to \(status)
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    // MARK: - Edit Operations (Open in Things UI)

    public func editTodo(id: String) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        let script = """
        tell application "Things3"
            edit to do id "\(id)"
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func editProject(id: String) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        let script = """
        tell application "Things3"
            edit project id "\(id)"
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    // MARK: - Log Completed

    public func logCompletedNow() async throws {
        let script = """
        tell application "Things3"
            log completed now
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func deleteTodo(id: String) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        // Use 'delete' command instead of moving to localized "Trash" list
        // This works regardless of Things3 language settings
        let script = """
        tell application "Things3"
            delete to do id "\(id)"
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func deleteProject(id: String) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        // Use 'delete' command instead of moving to localized "Trash" list
        // This works regardless of Things3 language settings
        let script = """
        tell application "Things3"
            delete project id "\(id)"
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    // MARK: - Areas

    public func getAreas() async throws -> [Area] {
        let script = Self.areasScript

        let result = try await executeAppleScript(script)
        return parseAreasFromOutput(result)
    }

    // MARK: - Area Operations

    public func addArea(
        name: String,
        tags: [String]? = nil
    ) async throws -> Area {
        var properties = "name:\"\(escapeForAppleScript(name))\""

        if let tags = tags, !tags.isEmpty {
            properties += ", tag names:\(AppleScriptText.literal(tags.joined(separator: ", ")))"
        }

        let script = """
        tell application "Things3"
            set newArea to make new area with properties {\(properties)}
            return id of newArea
        end tell
        """

        let areaId = try await executeAppleScript(script)

        return Area(
            id: areaId.trimmingCharacters(in: .whitespacesAndNewlines),
            name: name,
            tagNames: tags ?? []
        )
    }

    public func updateArea(
        id: String,
        name: String? = nil,
        tags: [String]? = nil
    ) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        var updates: [String] = []

        if let name = name {
            updates.append("set name of targetArea to \"\(escapeForAppleScript(name))\"")
        }
        if let tags = tags {
            updates.append("set tag names of targetArea to \(AppleScriptText.literal(tags.joined(separator: ", ")))")
        }

        guard !updates.isEmpty else {
            throw ThingsError.invalidParameter("No updates specified")
        }

        let script = """
        tell application "Things3"
            set targetArea to area id "\(id)"
            \(updates.joined(separator: "\n            "))
        end tell
        """

        _ = try await executeAppleScript(script)
    }

    public func deleteArea(id: String) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        // Note: When deleting an area, the area itself is not moved to Trash,
        // but its children (projects and to-dos) will be moved to Trash
        let script = """
        tell application "Things3"
            delete area id "\(id)"
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    // MARK: - Tags

    public func getTags() async throws -> [Tag] {
        let script = Self.tagsScript

        let result = try await executeAppleScript(script)
        return parseTagsFromOutput(result)
    }

    // MARK: - Tag Operations

    public func addTag(
        name: String,
        parentTagName: String? = nil
    ) async throws -> Tag {
        var script: String

        if let parentName = parentTagName {
            script = """
            tell application "Things3"
                set parentT to tag "\(escapeForAppleScript(parentName))"
                set newTag to make new tag with properties {name:"\(escapeForAppleScript(name))", parent tag:parentT}
                return id of newTag
            end tell
            """
        } else {
            script = """
            tell application "Things3"
                set newTag to make new tag with properties {name:"\(escapeForAppleScript(name))"}
                return id of newTag
            end tell
            """
        }

        let tagId = try await executeAppleScript(script)

        return Tag(
            id: tagId.trimmingCharacters(in: .whitespacesAndNewlines),
            name: name,
            parentTagName: parentTagName
        )
    }

    public func updateTag(
        id: String,
        name: String? = nil,
        parentTagName: String? = nil
    ) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        var updates: [String] = []

        if let name = name {
            updates.append("set name of targetTag to \"\(escapeForAppleScript(name))\"")
        }
        if let parentName = parentTagName {
            if parentName.isEmpty {
                // Remove parent tag (make it a top-level tag)
                updates.append("set parent tag of targetTag to missing value")
            } else {
                updates.append("set parent tag of targetTag to tag \"\(escapeForAppleScript(parentName))\"")
            }
        }

        guard !updates.isEmpty else {
            throw ThingsError.invalidParameter("No updates specified")
        }

        let script = """
        tell application "Things3"
            set targetTag to tag id "\(id)"
            \(updates.joined(separator: "\n            "))
        end tell
        """

        _ = try await executeAppleScript(script)
    }

    public func deleteTag(id: String) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        let script = """
        tell application "Things3"
            delete tag id "\(id)"
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    // MARK: - Move Operations

    public func moveTodo(id: String, toList: String? = nil, toProject: String? = nil) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        var moveCommand = ""

        if let projectName = toProject {
            moveCommand = "move to do id \"\(id)\" to project \"\(escapeForAppleScript(projectName))\""
        } else if let listName = toList {
            // Use source type for built-in lists to avoid localization issues
            let listRef = getListReference(listName)
            moveCommand = "move to do id \"\(id)\" to \(listRef)"
        } else {
            throw ThingsError.invalidParameter("Either toList or toProject must be specified")
        }

        let script = """
        tell application "Things3"
            \(moveCommand)
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func moveProject(id: String, toArea: String) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        let script = """
        tell application "Things3"
            move project id "\(id)" to area "\(escapeForAppleScript(toArea))"
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    // MARK: - UI Operations

    public func showTodo(id: String) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        let script = """
        tell application "Things3"
            show to do id "\(id)"
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func showProject(id: String) async throws {
        let id = try AppleScriptText.validatedID(id)  // issue 9: ids enter script source
        let script = """
        tell application "Things3"
            show project id "\(id)"
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func showList(name: String) async throws {
        // Use source type for built-in lists to avoid localization issues
        let listRef = getListReference(name)
        let script = """
        tell application "Things3"
            show \(listRef)
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func showQuickEntry(
        name: String? = nil,
        notes: String? = nil,
        when: String? = nil,
        listName: String? = nil
    ) async throws {
        var properties: [String] = []

        if let name = name {
            properties.append("name:\"\(escapeForAppleScript(name))\"")
        }
        if let notes = notes {
            properties.append("notes:\"\(escapeForAppleScript(notes))\"")
        }

        var showCommand = "show quick entry panel"
        if !properties.isEmpty {
            showCommand += " with properties {\(properties.joined(separator: ", "))}"
        }

        let script = """
        tell application "Things3"
            \(showCommand)
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    // MARK: - Utility Operations

    public func emptyTrash() async throws {
        let script = """
        tell application "Things3"
            empty trash
        end tell
        """
        _ = try await executeAppleScript(script)
    }

    public func getSelectedTodos() async throws -> [Todo] {
        let script = Self.selectedTodosScript

        let result = try await executeAppleScript(script)
        return parseTodosFromOutput(result)
    }

    /// The selection, read once and then item by item. `selected to dos` changes with the user's
    /// clicks, so the bulk reads `todosScript` uses would each see a possibly different selection
    /// and could pair one to-do's id with another's name; a bulk read on the snapshot list fails
    /// (-1728), so its items are read one at a time. Empty dates are tested for, not coerced
    /// (issue 6).
    static let selectedTodosScript = """
    tell application "Things3"
        set output to ""
        set selectedItems to selected to dos
        repeat with t in selectedItems
            set dueValue to due date of t
            set dueStr to ""
            if dueValue is not missing value then set dueStr to dueValue as string
            set scheduledValue to activation date of t
            set schedStr to ""
            if scheduledValue is not missing value then set schedStr to scheduledValue as string
            set completionValue to completion date of t
            set compStr to ""
            if completionValue is not missing value then set compStr to completionValue as string
            set projStr to ""
            try
                set projStr to name of project of t
            end try
            set areaStr to ""
            try
                set areaStr to name of area of t
            end try
            set output to output & (id of t) & \(AppleScriptText.fieldSeparatorExpression) & (name of t) & \(AppleScriptText.fieldSeparatorExpression) & (notes of t) & \(AppleScriptText.fieldSeparatorExpression) & (status of t) & \(AppleScriptText.fieldSeparatorExpression) & (tag names of t) & \(AppleScriptText.fieldSeparatorExpression) & dueStr & \(AppleScriptText.fieldSeparatorExpression) & schedStr & \(AppleScriptText.fieldSeparatorExpression) & compStr & \(AppleScriptText.fieldSeparatorExpression) & projStr & \(AppleScriptText.fieldSeparatorExpression) & areaStr & \(AppleScriptText.recordSeparatorExpression)
        end repeat
        return output
    end tell
    """

    // MARK: - Advanced Queries

    public func getTodosInProject(projectId: String? = nil, projectName: String? = nil) async throws -> [Todo] {
        var projectRef = ""
        if let id = try projectId.map(AppleScriptText.validatedID) {
            projectRef = "project id \"\(id)\""
        } else if let name = projectName {
            projectRef = "project \"\(escapeForAppleScript(name))\""
        } else {
            throw ThingsError.invalidParameter("Either projectId or projectName must be specified")
        }

        // A project or area lists open to-dos only, so names come from the container lists (issue 6).
        let script = Self.todosScript(collection: "to dos of \(projectRef)", readContainers: false)
        return try await withContainerNames(parseTodosFromOutput(try await executeAppleScript(script)))
    }

    public func getTodosInArea(areaId: String? = nil, areaName: String? = nil) async throws -> [Todo] {
        var areaRef = ""
        if let id = try areaId.map(AppleScriptText.validatedID) {
            areaRef = "area id \"\(id)\""
        } else if let name = areaName {
            areaRef = "area \"\(escapeForAppleScript(name))\""
        } else {
            throw ThingsError.invalidParameter("Either areaId or areaName must be specified")
        }

        // A project or area lists open to-dos only, so names come from the container lists (issue 6).
        let script = Self.todosScript(collection: "to dos of \(areaRef)", readContainers: false)
        return try await withContainerNames(parseTodosFromOutput(try await executeAppleScript(script)))
    }

    public func getProjectsInArea(areaId: String? = nil, areaName: String? = nil) async throws -> [Project] {
        var areaRef = ""
        if let id = try areaId.map(AppleScriptText.validatedID) {
            areaRef = "area id \"\(id)\""
        } else if let name = areaName {
            areaRef = "area \"\(escapeForAppleScript(name))\""
        } else {
            throw ThingsError.invalidParameter("Either areaId or areaName must be specified")
        }

        let script = Self.projectsScript(areaRef: areaRef)

        let result = try await executeAppleScript(script)
        return parseProjectsFromOutput(result)
    }

    // MARK: - Helper Methods

    /// Characters left unencoded in a URL query value. `.urlQueryAllowed` keeps `&`, `=`, `+`,
    /// `?` and `#`, so checklist text could add parameters to a `things:///` URL (issue 9).
    static let urlQueryValueAllowed: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "&=+?#")
        return set
    }()


    private func escapeForAppleScript(_ string: String) -> String {
        AppleScriptText.escape(string)
    }

    /// Returns an AppleScript statement to schedule an item
    /// Uses the `schedule <item> for <date>` command (activation date is read-only)
    /// - Parameters:
    ///   - varName: The AppleScript variable name (e.g., "newTodo", "targetTodo")
    ///   - when: The schedule value ("today", "tomorrow", "anytime", "someday", or a date string)
    /// - Returns: Complete AppleScript statement for scheduling
    private func getWhenStatement(_ varName: String, _ when: String) -> String {
        switch when.lowercased() {
        case "today":
            // Schedule for current date
            return "schedule \(varName) for (current date)"
        case "tomorrow":
            // Schedule for tomorrow
            return "schedule \(varName) for ((current date) + 1 * days)"
        case "evening":
            // Note: Things 3 "evening" is a UI concept, schedule for today
            return "schedule \(varName) for (current date)"
        case "anytime":
            // Move to Anytime list (clears schedule)
            return "move \(varName) to \(getListReference("Anytime"))"
        case "someday":
            // Move to Someday list
            return "move \(varName) to \(getListReference("Someday"))"
        default:
            // Try to parse as date and schedule
            if let date = parseDate(when) {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.dateFormat = "yyyy-MM-dd"
                return "schedule \(varName) for date \"\(formatter.string(from: date))\""
            }
            // Fallback: try original string as date
            return "schedule \(varName) for date \(AppleScriptText.literal(when))"
        }
    }

    /// Formats a date string for AppleScript's `date "..."` syntax
    /// Parses various date formats and outputs in a locale-independent format
    private func formatDateForAppleScript(_ dateString: String) -> String {
        if let date = parseDate(dateString) {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            return "date \"\(formatter.string(from: date))\""
        }
        // Fallback: use original string (may fail for non-English locales)
        return "date \(AppleScriptText.literal(dateString))"
    }

    /// Parse date string using NSDataDetector (locale-independent, supports all system languages)
    private func parseDate(_ string: String) -> Date? {
        // 1. Try ISO8601 format first (most reliable)
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withFullDate]
        if let date = isoFormatter.date(from: string) {
            return date
        }

        // 2. Try common formats with POSIX locale (for explicit formats like yyyy-MM-dd)
        let commonFormats = ["yyyy-MM-dd", "yyyy/MM/dd", "MM/dd/yyyy", "dd/MM/yyyy"]
        for format in commonFormats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: string) {
                return date
            }
        }

        // 3. Try current locale's natural date parsing (handles all localized formats)
        let localFormatter = DateFormatter()
        localFormatter.locale = Locale.current
        for style in [DateFormatter.Style.short, .medium, .long, .full] {
            localFormatter.dateStyle = style
            localFormatter.timeStyle = .none
            if let date = localFormatter.date(from: string) {
                return date
            }
        }

        // 4. Use NSDataDetector as final fallback (intelligent date detection)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else {
            return nil
        }
        let range = NSRange(string.startIndex..., in: string)
        if let match = detector.firstMatch(in: string, options: [], range: range),
           let date = match.date {
            return date
        }

        return nil
    }

    private func parseTodosFromOutput(_ output: String) -> [Todo] {
        guard !output.isEmpty else { return [] }

        let todoStrings = output.components(separatedBy: AppleScriptText.recordSeparator).filter { !$0.isEmpty }
        return todoStrings.compactMap { todoString -> Todo? in
            let parts = todoString.components(separatedBy: AppleScriptText.fieldSeparator)
            guard parts.count == 10 else { return nil }  // exact: a shifted record is dropped (issue 9)

            return Todo(
                id: parts[0],
                name: parts[1],
                notes: parts[2].isEmpty ? nil : parts[2],
                status: parts[3],
                tagNames: parts[4].isEmpty ? [] : parts[4].components(separatedBy: ", "),
                dueDate: parts[5].isEmpty ? nil : parts[5],
                scheduledDate: parts[6].isEmpty ? nil : parts[6],
                completionDate: parts[7].isEmpty ? nil : parts[7],
                projectName: parts[8].isEmpty ? nil : parts[8],
                areaName: parts[9].isEmpty ? nil : parts[9]
            )
        }
    }

    private func parseProjectsFromOutput(_ output: String) -> [Project] {
        guard !output.isEmpty else { return [] }

        let projectStrings = output.components(separatedBy: AppleScriptText.recordSeparator).filter { !$0.isEmpty }
        return projectStrings.compactMap { projectString -> Project? in
            let parts = projectString.components(separatedBy: AppleScriptText.fieldSeparator)
            guard parts.count == 7 else { return nil }  // exact: a shifted record is dropped (issue 9)

            return Project(
                id: parts[0],
                name: parts[1],
                notes: parts[2].isEmpty ? nil : parts[2],
                status: parts[3],
                tagNames: parts[4].isEmpty ? [] : parts[4].components(separatedBy: ", "),
                areaName: parts[5].isEmpty ? nil : parts[5],
                todoCount: Int(parts[6]) ?? 0
            )
        }
    }

    private func parseAreasFromOutput(_ output: String) -> [Area] {
        guard !output.isEmpty else { return [] }

        let areaStrings = output.components(separatedBy: AppleScriptText.recordSeparator).filter { !$0.isEmpty }
        return areaStrings.compactMap { areaString -> Area? in
            let parts = areaString.components(separatedBy: AppleScriptText.fieldSeparator)
            guard parts.count == 3 else { return nil }  // exact: a shifted record is dropped (issue 9)

            return Area(
                id: parts[0],
                name: parts[1],
                tagNames: parts[2].isEmpty ? [] : parts[2].components(separatedBy: ", ")
            )
        }
    }

    private func parseTagsFromOutput(_ output: String) -> [Tag] {
        guard !output.isEmpty else { return [] }

        let tagStrings = output.components(separatedBy: AppleScriptText.recordSeparator).filter { !$0.isEmpty }
        return tagStrings.compactMap { tagString -> Tag? in
            let parts = tagString.components(separatedBy: AppleScriptText.fieldSeparator)
            guard parts.count == 3 else { return nil }  // exact: id, name, parent (issue 9)

            return Tag(
                id: parts[0],
                name: parts[1],
                parentTagName: parts[2].isEmpty ? nil : parts[2]
            )
        }
    }

    // MARK: - Batch Operations

    public struct BatchResult: Codable {
        public let total: Int
        public let succeeded: Int
        public let failed: Int
        public let results: [BatchItemResult]

        public init(total: Int, succeeded: Int, failed: Int, results: [BatchItemResult]) {
            self.total = total
            self.succeeded = succeeded
            self.failed = failed
            self.results = results
        }
    }

    public struct BatchItemResult: Codable {
        public let index: Int
        public let success: Bool
        public let id: String?
        public let error: String?

        public init(index: Int, success: Bool, id: String?, error: String?) {
            self.index = index
            self.success = success
            self.id = id
            self.error = error
        }
    }

    public func createTodosBatch(
        items: [[String: Any]]
    ) async -> BatchResult {
        var results: [BatchItemResult] = []
        var succeeded = 0
        var failed = 0

        for (index, item) in items.enumerated() {
            do {
                let name = item["name"] as? String ?? ""
                guard !name.isEmpty else {
                    throw ThingsError.invalidParameter("name is required at index \(index)")
                }

                // Handle explicit null pattern: empty string means no project
                let projectName: String? = {
                    if let p = item["project"] as? String, !p.isEmpty { return p }
                    return nil
                }()

                let todo = try await addTodo(
                    name: name,
                    notes: item["notes"] as? String,
                    dueDate: item["due_date"] as? String,
                    tags: item["tags"] as? [String],
                    listName: item["list"] as? String,
                    projectName: projectName,
                    areaName: item["area"] as? String,
                    when: item["when"] as? String
                )
                results.append(BatchItemResult(index: index, success: true, id: todo.id, error: nil))
                succeeded += 1
            } catch {
                results.append(BatchItemResult(index: index, success: false, id: nil, error: error.localizedDescription))
                failed += 1
            }
        }

        return BatchResult(total: items.count, succeeded: succeeded, failed: failed, results: results)
    }

    public func completeTodosBatch(ids: [String], completed: Bool = true) async -> BatchResult {
        var results: [BatchItemResult] = []
        var succeeded = 0
        var failed = 0

        for (index, id) in ids.enumerated() {
            do {
                try await completeTodo(id: id, completed: completed)
                results.append(BatchItemResult(index: index, success: true, id: id, error: nil))
                succeeded += 1
            } catch {
                results.append(BatchItemResult(index: index, success: false, id: id, error: error.localizedDescription))
                failed += 1
            }
        }

        return BatchResult(total: ids.count, succeeded: succeeded, failed: failed, results: results)
    }

    public func deleteTodosBatch(ids: [String]) async -> BatchResult {
        var results: [BatchItemResult] = []
        var succeeded = 0
        var failed = 0

        for (index, id) in ids.enumerated() {
            do {
                try await deleteTodo(id: id)
                results.append(BatchItemResult(index: index, success: true, id: id, error: nil))
                succeeded += 1
            } catch {
                results.append(BatchItemResult(index: index, success: false, id: id, error: error.localizedDescription))
                failed += 1
            }
        }

        return BatchResult(total: ids.count, succeeded: succeeded, failed: failed, results: results)
    }

    public func moveTodosBatch(ids: [String], toList: String? = nil, toProject: String? = nil) async -> BatchResult {
        var results: [BatchItemResult] = []
        var succeeded = 0
        var failed = 0

        for (index, id) in ids.enumerated() {
            do {
                try await moveTodo(id: id, toList: toList, toProject: toProject)
                results.append(BatchItemResult(index: index, success: true, id: id, error: nil))
                succeeded += 1
            } catch {
                results.append(BatchItemResult(index: index, success: false, id: id, error: error.localizedDescription))
                failed += 1
            }
        }

        return BatchResult(total: ids.count, succeeded: succeeded, failed: failed, results: results)
    }

    public func updateTodosBatch(updates: [[String: Any]]) async -> BatchResult {
        var results: [BatchItemResult] = []
        var succeeded = 0
        var failed = 0

        for (index, update) in updates.enumerated() {
            do {
                guard let id = update["id"] as? String else {
                    throw ThingsError.invalidParameter("id is required at index \(index)")
                }

                try await updateTodo(
                    id: id,
                    name: update["name"] as? String,
                    notes: update["notes"] as? String,
                    dueDate: update["due_date"] as? String,
                    tags: update["tags"] as? [String],
                    when: update["when"] as? String
                )
                results.append(BatchItemResult(index: index, success: true, id: id, error: nil))
                succeeded += 1
            } catch {
                let id = update["id"] as? String
                results.append(BatchItemResult(index: index, success: false, id: id, error: error.localizedDescription))
                failed += 1
            }
        }

        return BatchResult(total: updates.count, succeeded: succeeded, failed: failed, results: results)
    }

    // MARK: - Checklist Operations (via URL Scheme)

    /// Add checklist items to an existing to-do (appends to existing checklist)
    /// - Note: Due to Things 3 API limitations, this can only ADD items. It cannot read or mark items as complete.
    public func addChecklistItems(todoId: String, items: [String]) throws {
        let todoId = try AppleScriptText.validatedID(todoId)  // issue 9: id enters the URL
        guard !items.isEmpty else {
            throw ThingsError.invalidParameter("items array cannot be empty")
        }

        let itemsString = items.joined(separator: "\n")
        guard let encodedItems = itemsString.addingPercentEncoding(withAllowedCharacters: Self.urlQueryValueAllowed) else {
            throw ThingsError.urlSchemeError("Failed to encode checklist items")
        }

        var urlString = "things:///update?id=\(todoId)&append-checklist-items=\(encodedItems)"

        // Add auth token if configured
        if let token = authToken, !token.isEmpty {
            // Encoded like every other query value: a token must not add URL parameters (issue 9).
            guard let encodedToken = token.addingPercentEncoding(withAllowedCharacters: Self.urlQueryValueAllowed) else {
                throw ThingsError.urlSchemeError("Failed to encode the auth token")
            }
            urlString += "&auth-token=\(encodedToken)"
        }

        guard let url = URL(string: urlString) else {
            throw ThingsError.urlSchemeError("Failed to create URL")
        }

        openURL(url)
    }

    /// Set (replace) all checklist items for a to-do
    /// - Warning: This will REPLACE all existing checklist items!
    public func setChecklistItems(todoId: String, items: [String]) throws {
        let todoId = try AppleScriptText.validatedID(todoId)  // issue 9: id enters the URL
        let itemsString = items.joined(separator: "\n")
        guard let encodedItems = itemsString.addingPercentEncoding(withAllowedCharacters: Self.urlQueryValueAllowed) else {
            throw ThingsError.urlSchemeError("Failed to encode checklist items")
        }

        var urlString = "things:///update?id=\(todoId)&checklist-items=\(encodedItems)"

        // Add auth token if configured
        if let token = authToken, !token.isEmpty {
            // Encoded like every other query value: a token must not add URL parameters (issue 9).
            guard let encodedToken = token.addingPercentEncoding(withAllowedCharacters: Self.urlQueryValueAllowed) else {
                throw ThingsError.urlSchemeError("Failed to encode the auth token")
            }
            urlString += "&auth-token=\(encodedToken)"
        }

        guard let url = URL(string: urlString) else {
            throw ThingsError.urlSchemeError("Failed to create URL")
        }

        openURL(url)
    }
}
