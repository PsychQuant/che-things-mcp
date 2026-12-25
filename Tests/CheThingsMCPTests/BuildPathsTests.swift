import Foundation
import XCTest

/// Issue 53: a released binary holds no path of the machine that built it. `scripts/build-paths.sh` runs on
/// small programs that are built here. Nothing is signed with a real identity.
final class BuildPathsTests: XCTestCase {

    private var folder: URL!
    private static let scripts = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("scripts")

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("build-paths-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: folder)
    }

    @discardableResult
    private func run(_ tool: String, _ arguments: [String], environment: [String: String]? = nil) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.environment = environment
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    /// A program for both architectures that prints `text`.
    private func program(printing text: String, _ flags: [String] = []) throws -> String {
        let source = folder.appendingPathComponent("main.c"), object = folder.appendingPathComponent("main.o")
        let binary = folder.appendingPathComponent("program")
        try "#include <stdio.h>\nint main(void) { puts(\"\(text)\"); return 0; }\n".write(to: source, atomically: true, encoding: .utf8)
        let both = ["-arch", "arm64", "-arch", "x86_64"]
        let compiled = try run("/usr/bin/xcrun", ["clang"] + both + ["-g", "-c", source.path, "-o", object.path])
        XCTAssertEqual(compiled.status, 0, compiled.output)
        let linked = try run("/usr/bin/xcrun", ["clang"] + both + [object.path, "-o", binary.path] + flags)
        XCTAssertEqual(linked.status, 0, linked.output)
        return binary.path
    }

    private func buildPaths(_ command: String, _ binary: String) throws -> (status: Int32, output: String) {
        try run("/bin/bash", [Self.scripts.appendingPathComponent("build-paths.sh").path, command, binary])
    }

    // spectra-scenario: release-binaries / Paths are taken out / debug entries and search paths
    func testDebugEntriesAndSearchPathsAreTakenOut() throws {
        let kept = ["/usr/lib/swift", "@loader_path"]
        let foreign = ["/Users/example/Toolchains/lib", "/opt/toolchain with space/lib"]
        let binary = try program(printing: "hello", (kept + foreign).map { "-Wl,-rpath,\($0)" })
        XCTAssertEqual(try buildPaths("check", binary).status, 1)

        let removed = try buildPaths("remove", binary)
        XCTAssertEqual(removed.status, 0, removed.output)
        let check = try buildPaths("check", binary)
        XCTAssertEqual(check.status, 0, check.output)

        let commands = try run("/usr/bin/xcrun", ["otool", "-l", binary]).output
        for path in kept { XCTAssertTrue(commands.contains("path \(path) "), path) }
        for path in foreign { XCTAssertFalse(commands.contains(path), path) }
        XCTAssertEqual(try run("/usr/bin/codesign", ["--verify", "--strict", binary]).status, 0)
        XCTAssertEqual(try run(binary, []).output, "hello\n")
    }

    // spectra-scenario: release-binaries / A path is left / each kind
    func testAPathThatIsLeftFailsTheCheck() throws {
        let project = Self.scripts.deletingLastPathComponent().path
        for text in ["/Users/example/file.swift", "/var/folders/xy/file.o", NSHomeDirectory() + "/file", project + "/file"] {
            let binary = try program(printing: text)
            XCTAssertEqual(try buildPaths("remove", binary).status, 0, text)
            let check = try buildPaths("check", binary)
            XCTAssertEqual(check.status, 1, text)
            XCTAssertTrue(check.output.contains("holds paths of this machine"), check.output)
        }
        let searched = try program(printing: "hello", ["-Wl,-rpath,/opt/toolchain/lib"])
        XCTAssertEqual(try run("/usr/bin/xcrun", ["strip", "-S", searched]).status, 0)
        let check = try buildPaths("check", searched)
        XCTAssertEqual(check.status, 1)
        XCTAssertTrue(check.output.contains("/opt/toolchain/lib"), check.output)
    }

    // spectra-scenario: release-binaries / The check cannot be made / no file and no program
    func testAFileThatCannotBeCheckedFails() throws {
        let text = folder.appendingPathComponent("text")
        try "no program".write(to: text, atomically: true, encoding: .utf8)
        for path in [folder.appendingPathComponent("missing").path, text.path] {
            for command in ["remove", "check"] {
                XCTAssertEqual(try buildPaths(command, path).status, 2, "\(command) \(path)")
            }
        }
        XCTAssertEqual(try buildPaths("other", program(printing: "hello")).status, 2)
    }

    // spectra-scenario: release-binaries / Nothing is signed with a path in it / the signing script by itself
    func testTheSigningScriptStopsBeforeItLooksForAnIdentity() throws {
        let sign = Self.scripts.appendingPathComponent("sign-and-notarize.sh").path
        let environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": NSHomeDirectory()]
        let binary = try program(printing: "/Users/example/file.swift")
        let refused = try run("/bin/bash", [sign, binary], environment: environment)
        XCTAssertEqual(refused.status, 1)
        XCTAssertTrue(refused.output.contains("holds paths of this machine"), refused.output)
        XCTAssertFalse(refused.output.contains("DEVELOPER_ID"), refused.output)

        let clean = try program(printing: "hello")
        XCTAssertEqual(try buildPaths("remove", clean).status, 0)
        let next = try run("/bin/bash", [sign, clean], environment: environment)
        XCTAssertEqual(next.status, 1)
        XCTAssertTrue(next.output.contains("DEVELOPER_ID is not set"), next.output)
    }

    // spectra-scenario: release-binaries / Nothing is signed with a path in it / the build script
    func testTheBuildScriptRemovesAndChecksBeforeItSigns() throws {
        let text = try String(contentsOf: Self.scripts.appendingPathComponent("build-mcpb.sh"), encoding: .utf8)
        let order = [#"build-paths.sh" remove "$UNIVERSAL_BINARY""#, #"build-paths.sh" check "$UNIVERSAL_BINARY""#,
                     #"sign-and-notarize.sh" "$UNIVERSAL_BINARY""#]
        let places = try order.map { try XCTUnwrap(text.range(of: $0), $0).lowerBound }
        XCTAssertEqual(places, places.sorted())
    }
}
