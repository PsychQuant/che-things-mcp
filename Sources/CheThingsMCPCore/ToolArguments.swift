import MCP

/// Compares the arguments of a tool call with the `inputSchema` of the tool (issue 20).
///
/// The handlers read an argument with `if case .string(…)` and the like, which skip a value of
/// another type. This check runs before them, so what they skip was not given.
enum ToolArguments {

    static func check(_ arguments: [String: Value], against schema: Value) throws {
        try check(.object(arguments), against: schema, at: "")
    }

    /// `place` names the value in the error, for example `items[2].due_date`. Schemas use the types
    /// string, boolean, array and object; a value of any other type is refused.
    private static func check(_ value: Value, against schema: Value, at place: String) throws {
        let type = schema.objectValue?["type"]?.stringValue ?? ""
        switch (type, value) {
        case ("string", .string), ("boolean", .bool):
            return
        case ("array", .array(let elements)):
            guard let elementSchema = schema.objectValue?["items"] else { return }
            for (index, element) in elements.enumerated() {
                try check(element, against: elementSchema, at: "\(place)[\(index)]")
            }
        case ("object", .object(let fields)):
            let properties = schema.objectValue?["properties"]?.objectValue ?? [:]
            for (name, property) in properties.sorted(by: { $0.key < $1.key }) {
                // null counts as not given.
                guard let field = fields[name], field != .null else { continue }
                try check(field, against: property, at: place.isEmpty ? name : "\(place).\(name)")
            }
        default:
            let expected = ["string": "text", "boolean": "true or false", "array": "a list", "object": "an object"]
            throw ThingsError.invalidParameter("\(place) must be \(expected[type] ?? type), not \(description(of: value)). The whole call was refused; nothing was done.")
        }
    }

    private static func description(of value: Value) -> String {
        switch value {
        case .null: return "null"
        case .bool: return "true or false"
        case .int, .double: return "a number"
        case .string: return "text"
        // The MCP library decodes a text to binary data when it takes it for a data: URL.
        case .data: return "binary data (most text that begins with \"data:\" and has a comma arrives as that; begin it in another way)"
        case .array: return "a list"
        case .object: return "an object"
        }
    }
}
