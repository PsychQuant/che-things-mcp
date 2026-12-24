import Foundation
import XCTest
@testable import CheThingsMCPCore

/// Issue 16: `to dos of area …` lists the projects of the area too. Stand-ins replace the script
/// runner, so nothing here contacts Things 3.
final class AreaToDosTests: XCTestCase {

    private static func records(_ records: [String]...) -> String {
        records.map { $0.joined(separator: AppleScriptText.fieldSeparator) + AppleScriptText.recordSeparator }.joined()
    }

    private func manager(projectIds: @escaping @Sendable () throws -> String) -> ThingsManager {
        ThingsManager(runScript: { script in
            switch script {
            case ThingsManager.projectIdsScript: return try projectIds()
            case ThingsManager.todoContainersScript: return Self.records(["area", "Home", "T1,P1"])
            default: return Self.records(["T1", "Buy milk", "", "open", "", "", "", "", "", ""],
                                         ["P1", "Renovation", "", "open", "", "", "", "", "", ""])
            }
        }, openURL: { _ in })
    }

    // spectra-scenario: area-to-dos / An area holds a project / one to-do and one project
    func testTheProjectsOfTheAreaAreLeftOut() async throws {
        let manager = manager { Self.records(["P0"], ["P1"]) }
        for todos in [try await manager.getTodosInArea(areaName: "Home"), try await manager.getTodosInArea(areaId: "A1")] {
            XCTAssertEqual(todos.map(\.id), ["T1"])
            XCTAssertEqual(todos.first?.areaName, "Home")
        }
    }

    // spectra-scenario: area-to-dos / The ids of the projects cannot be read / an error for the projects
    func testAnErrorForTheProjectsFailsTheCall() async {
        let manager = manager { throw ThingsError.scriptError("no projects") }
        do {
            let todos = try await manager.getTodosInArea(areaName: "Home")
            XCTFail("got \(todos.map(\.id))")
        } catch {
            XCTAssertEqual(error as? ThingsError, .scriptError("no projects"))
        }
    }
}
