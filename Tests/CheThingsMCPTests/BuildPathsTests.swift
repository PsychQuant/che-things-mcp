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

    /// A program that prints `text`, for both architectures unless told otherwise.
    private func program(printing text: String, _ flags: [String] = [], for archs: [String] = ["arm64", "x86_64"],
                         named name: String = "program") throws -> String {
        let source = folder.appendingPathComponent("main.c"), object = folder.appendingPathComponent("main.o")
        let binary = folder.appendingPathComponent(name)
        try "#include <stdio.h>\nint main(void) { puts(\"\(text)\"); return 0; }\n".write(to: source, atomically: true, encoding: .utf8)
        let both = archs.flatMap { ["-arch", $0] }
        let compiled = try run("/usr/bin/xcrun", ["clang"] + both + ["-g", "-c", source.path, "-o", object.path])
        XCTAssertEqual(compiled.status, 0, compiled.output)
        let linked = try run("/usr/bin/xcrun", ["clang"] + both + [object.path, "-o", binary.path] + flags)
        XCTAssertEqual(linked.status, 0, linked.output)
        return binary.path
    }

    private func buildPaths(_ command: String, _ binary: String, in scripts: URL = scripts, home: String = NSHomeDirectory(),
                            tools: String = "/usr/bin", temporary: String = NSTemporaryDirectory()) throws -> (status: Int32, output: String) {
        try run("/bin/bash", [scripts.appendingPathComponent("build-paths.sh").path, command, binary],
                environment: ["PATH": "\(tools):/usr/bin:/bin:/usr/sbin:/sbin", "HOME": home, "TMPDIR": temporary])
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

    // spectra-scenario: release-binaries / Paths are taken out / architectures that differ
    func testEachArchitectureIsLookedAtByItself() throws {
        let foreign = "/opt/toolchain/lib"
        // arm64e is the exact architecture of an Apple silicon Mac: without `-arch all`, otool shows only it.
        for pair in [["arm64", "x86_64"], ["arm64e", "x86_64"]] {
            for owner in pair {
                let slices = try pair.map { arch in
                    try program(printing: "hello", arch == owner ? ["-Wl,-rpath,\(foreign)"] : [], for: [arch], named: arch)
                }
                let binary = folder.appendingPathComponent("whole").path
                XCTAssertEqual(try run("/usr/bin/xcrun", ["lipo", "-create", "-output", binary] + slices).status, 0)
                XCTAssertEqual(try run("/usr/bin/xcrun", ["strip", "-S", binary]).status, 0)
                let before = try buildPaths("check", binary)
                XCTAssertEqual(before.status, 1, "\(pair) \(owner)")
                XCTAssertTrue(before.output.contains(foreign), before.output)
                let removed = try buildPaths("remove", binary)
                XCTAssertEqual(removed.status, 0, removed.output)
                XCTAssertEqual(try buildPaths("check", binary).status, 0, "\(pair) \(owner)")
                let archs = try run("/usr/bin/xcrun", ["lipo", "-archs", binary]).output
                XCTAssertEqual(Set(archs.split(whereSeparator: \.isWhitespace).map(String.init)), Set(pair))
            }
        }
    }

    // spectra-scenario: release-binaries / Paths are taken out / the same search path twice, and one architecture
    func testASearchPathThatStandsTwiceIsTakenOut() throws {
        // The linker leaves out the second one, so it gets its text here.
        let binary = try program(printing: "hello", ["-Wl,-rpath,/opt/aa/lib", "-Wl,-rpath,/opt/ab/lib"], for: ["arm64"])
        var data = try Data(contentsOf: URL(fileURLWithPath: binary))
        let place = try XCTUnwrap(data.range(of: Data("/opt/ab/lib".utf8)))
        data.replaceSubrange(place, with: Data("/opt/aa/lib".utf8))
        try data.write(to: URL(fileURLWithPath: binary))
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: binary)
        let removed = try buildPaths("remove", binary)
        XCTAssertEqual(removed.status, 0, removed.output)
        XCTAssertEqual(try buildPaths("check", binary).status, 0)
        // Neither the kind of file nor its permissions change.
        XCTAssertTrue(try run("/usr/bin/xcrun", ["lipo", "-info", binary]).output.hasPrefix("Non-fat file"))
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: binary)[.posixPermissions] as? Int, 0o700)
    }

    // spectra-scenario: release-binaries / A path is left / a home folder and a project in another place
    func testTheHomeAndTheProjectFolderAreLookedFor() throws {
        // Below /private/tmp, which no other rule of the check covers.
        let place = URL(fileURLWithPath: "/private/tmp/build-paths-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: place) }
        let real = place.appendingPathComponent("real (1)"), link = place.appendingPathComponent("link")
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Self.scripts, to: real.appendingPathComponent("scripts"))
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        let scripts = link.appendingPathComponent("scripts"), home = "/opt/homes/a+b"
        for (text, status) in [("\(home)/file", 1), ("\(real.path)/file", 1), ("\(link.path)/file", 1), ("/opt/homes/other", 0)] {
            let binary = try program(printing: text)
            XCTAssertEqual(try buildPaths("remove", binary).status, 0, text)
            let check = try buildPaths("check", binary, in: scripts, home: home)
            XCTAssertEqual(check.status, Int32(status), "\(text): \(check.output)")
        }
    }

    // spectra-scenario: release-binaries / A path is left / each kind
    func testAPathThatIsLeftFailsTheCheck() throws {
        for text in ["/Users/example/file.swift", "/var/folders/xy/file.o"] {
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
        // The first 700 bytes of a program: the list of its search paths is cut off.
        let whole = try program(printing: "hello", ["-Wl,-rpath,/opt/toolchain/lib"], for: ["arm64"])
        XCTAssertEqual(try run("/usr/bin/xcrun", ["strip", "-S", whole]).status, 0)
        try Data(contentsOf: URL(fileURLWithPath: whole)).prefix(700).write(to: text)
        XCTAssertEqual(try buildPaths("check", text.path).status, 2)
    }

    // spectra-scenario: release-binaries / Taking out does not work / a tool, the folder for temporary files, a link
    func testAFailureLeavesTheFileAsItWas() throws {
        let binary = try program(printing: "hello", ["-Wl,-rpath,/opt/toolchain/lib"])
        let link = folder.appendingPathComponent("link").path, tools = folder.appendingPathComponent("tools")
        try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: binary)
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        let tool = tools.appendingPathComponent("install_name_tool").path
        XCTAssertTrue(FileManager.default.createFile(atPath: tool, contents: Data("#!/bin/bash\nexit 1\n".utf8), attributes: [.posixPermissions: 0o755]))
        let before = try Data(contentsOf: URL(fileURLWithPath: binary))
        XCTAssertEqual(try buildPaths("remove", binary, tools: tools.path).status, 2)
        XCTAssertEqual(try buildPaths("remove", binary, temporary: folder.path + "/missing").status, 2)
        XCTAssertEqual(try buildPaths("remove", link).status, 2)
        XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: binary)), before)
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link), binary)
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
