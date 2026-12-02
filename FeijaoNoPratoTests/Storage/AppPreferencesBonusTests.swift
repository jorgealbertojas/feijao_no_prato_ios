// AppPreferencesBonusTests.swift
// Tests the flag helpers for IA bonuses and feijões do desafio in AppPreferences.

import XCTest
@testable import FeijaoNoPrato

final class AppPreferencesBonusTests: XCTestCase {

    private var sut: AppPreferences!

    override func setUp() {
        super.setUp()
        sut = AppPreferences()
        cleanUp()
    }

    override func tearDown() {
        cleanUp()
        super.tearDown()
    }

    private func cleanUp() {
        for m in 1...8 {
            UserDefaults.standard.removeObject(forKey: "app_bonus_ia_modulo_\(m)")
        }
        UserDefaults.standard.removeObject(forKey: "app_bonus_ia_final_m8_s7")
        UserDefaults.standard.removeObject(forKey: "app_bonus_ia_final_m7_s7")
        for m in 1...8 {
            UserDefaults.standard.removeObject(forKey: "app_feijoes_desafio_\(m)")
        }
    }

    // MARK: - Bônus IA por módulo

    func testBonusIAModuloInicialmenteNaoRecebido() {
        for m in 1...8 {
            XCTAssertFalse(sut.jaRecebeuBonusIAModulo(m), "Módulo \(m) deve iniciar sem bônus")
        }
    }

    func testMarcarBonusIAModuloRecebido() {
        sut.marcarBonusIAModuloRecebido(1)
        XCTAssertTrue(sut.jaRecebeuBonusIAModulo(1))
    }

    func testBonusIAModuloIndependentePorModulo() {
        sut.marcarBonusIAModuloRecebido(3)
        XCTAssertFalse(sut.jaRecebeuBonusIAModulo(2))
        XCTAssertTrue(sut.jaRecebeuBonusIAModulo(3))
        XCTAssertFalse(sut.jaRecebeuBonusIAModulo(4))
    }

    func testTodosModulosPodeSerMarcadosIndependentemente() {
        for m in 1...8 {
            sut.marcarBonusIAModuloRecebido(m)
        }
        for m in 1...8 {
            XCTAssertTrue(sut.jaRecebeuBonusIAModulo(m), "Módulo \(m) deve estar marcado")
        }
    }

    // MARK: - Bônus IA final de sessão

    func testBonusIAFinalSessaoInicialmenteNaoRecebido() {
        XCTAssertFalse(sut.jaRecebeuBonusIAFinalSessao(modulo: 8, sessao: 7))
    }

    func testMarcarBonusIAFinalSessaoRecebido() {
        sut.marcarBonusIAFinalSessaoRecebido(modulo: 8, sessao: 7)
        XCTAssertTrue(sut.jaRecebeuBonusIAFinalSessao(modulo: 8, sessao: 7))
    }

    func testBonusIAFinalNaoContaminaOutrosCombos() {
        sut.marcarBonusIAFinalSessaoRecebido(modulo: 8, sessao: 7)
        XCTAssertFalse(sut.jaRecebeuBonusIAFinalSessao(modulo: 7, sessao: 7))
        XCTAssertFalse(sut.jaRecebeuBonusIAFinalSessao(modulo: 8, sessao: 6))
    }

    // MARK: - Feijões do desafio

    func testFeijoesDesafioInicialmenteNaoRecebidos() {
        for m in 1...8 {
            XCTAssertFalse(sut.jaRecebeuFeijoesDoDesafio(m), "Módulo \(m) deve iniciar sem feijões")
        }
    }

    func testMarcarFeijoesDesafioRecebidos() {
        sut.marcarFeijoesDoDesafioRecebidos(1)
        XCTAssertTrue(sut.jaRecebeuFeijoesDoDesafio(1))
    }

    func testFeijoesDesafioIndependentePorModulo() {
        sut.marcarFeijoesDoDesafioRecebidos(2)
        XCTAssertFalse(sut.jaRecebeuFeijoesDoDesafio(1))
        XCTAssertTrue(sut.jaRecebeuFeijoesDoDesafio(2))
        XCTAssertFalse(sut.jaRecebeuFeijoesDoDesafio(7))
    }
}
