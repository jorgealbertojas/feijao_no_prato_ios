// AppPreferencesReadinessTests.swift

import XCTest
@testable import FeijaoNoPrato

final class AppPreferencesReadinessTests: XCTestCase {

    private var sut: AppPreferences!
    private let key = "app_readiness_history"

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: key)
        sut = AppPreferences()
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: key)
        super.tearDown()
    }

    func testDefaultEhVazio() {
        XCTAssertTrue(sut.readinessToChangeHistory.isEmpty)
    }

    func testPersistirERecuperar() {
        sut.readinessToChangeHistory = [3, 7, 2]
        XCTAssertEqual(sut.readinessToChangeHistory, [3, 7, 2])
    }

    func testSubstituirValorExistente() {
        sut.readinessToChangeHistory = [1, 2, 3]
        sut.readinessToChangeHistory = [9, 8]
        XCTAssertEqual(sut.readinessToChangeHistory, [9, 8])
    }

    func testLimparHistorico() {
        sut.readinessToChangeHistory = [4, 5]
        sut.readinessToChangeHistory = []
        XCTAssertTrue(sut.readinessToChangeHistory.isEmpty)
    }
}
