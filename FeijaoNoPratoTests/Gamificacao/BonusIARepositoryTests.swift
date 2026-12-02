// BonusIARepositoryTests.swift
// Tests GamificacaoRepository.adicionarBonusIAAoEntrarSessao1 and
// adicionarBonusIAAoConcluirSessao. Network calls fail silently — only local
// state (appPreferences.iaQuantity and bonus flags) is verified.

import XCTest
@testable import FeijaoNoPrato

final class BonusIARepositoryTests: XCTestCase {

    private var appPreferences: AppPreferences!
    private var authPreferences: AuthPreferences!
    private var sut: GamificacaoRepository!

    override func setUp() {
        super.setUp()
        appPreferences = AppPreferences()
        authPreferences = AuthPreferences()
        authPreferences.token = "test_token_ia_repo"
        cleanUp()
        sut = GamificacaoRepository(
            appPreferences: appPreferences,
            authPreferences: authPreferences,
            networkClient: NetworkClient(baseURLString: "http://localhost:9999/")
        )
    }

    override func tearDown() {
        cleanUp()
        authPreferences.token = nil
        super.tearDown()
    }

    private func cleanUp() {
        UserDefaults.standard.set(0, forKey: "app_ia_quantity")
        for m in 1...8 {
            UserDefaults.standard.removeObject(forKey: "app_bonus_ia_modulo_\(m)")
        }
        UserDefaults.standard.removeObject(forKey: "app_bonus_ia_final_m8_s7")
    }

    // MARK: - adicionarBonusIAAoEntrarSessao1

    func testModulo1Sessao1Credita10IA() async {
        await sut.adicionarBonusIAAoEntrarSessao1(modulo: 1, sessao: 1)
        XCTAssertEqual(appPreferences.iaQuantity, 10)
    }

    func testTodosModulos1a8Sessao1Creditam() async {
        for modulo in 1...8 {
            UserDefaults.standard.removeObject(forKey: "app_bonus_ia_modulo_\(modulo)")
            UserDefaults.standard.set(0, forKey: "app_ia_quantity")
            sut = GamificacaoRepository(
                appPreferences: appPreferences,
                authPreferences: authPreferences,
                networkClient: NetworkClient(baseURLString: "http://localhost:9999/")
            )
            await sut.adicionarBonusIAAoEntrarSessao1(modulo: modulo, sessao: 1)
            XCTAssertEqual(appPreferences.iaQuantity, 10, "Módulo \(modulo) deve creditar 10 IA")
        }
    }

    func testSessao2NaoCreditaIA() async {
        await sut.adicionarBonusIAAoEntrarSessao1(modulo: 1, sessao: 2)
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }

    func testModulo9NaoCreditaIA() async {
        await sut.adicionarBonusIAAoEntrarSessao1(modulo: 9, sessao: 1)
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }

    func testModulo0NaoCreditaIA() async {
        await sut.adicionarBonusIAAoEntrarSessao1(modulo: 0, sessao: 1)
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }

    func testBonusEntradaEhIdempotente() async {
        await sut.adicionarBonusIAAoEntrarSessao1(modulo: 1, sessao: 1)
        await sut.adicionarBonusIAAoEntrarSessao1(modulo: 1, sessao: 1)
        XCTAssertEqual(appPreferences.iaQuantity, 10, "Deve creditar apenas uma vez")
    }

    func testFlagMarcadaAposReceberBonusEntrada() async {
        await sut.adicionarBonusIAAoEntrarSessao1(modulo: 3, sessao: 1)
        XCTAssertTrue(appPreferences.jaRecebeuBonusIAModulo(3))
    }

    func testFlagJaMarcadaImpedeCredito() async {
        appPreferences.marcarBonusIAModuloRecebido(1)
        await sut.adicionarBonusIAAoEntrarSessao1(modulo: 1, sessao: 1)
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }

    func testSemTokenNaoCreditaIAEntrada() async {
        authPreferences.token = nil
        await sut.adicionarBonusIAAoEntrarSessao1(modulo: 1, sessao: 1)
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }

    // MARK: - adicionarBonusIAAoConcluirSessao

    func testM8S7Credita10IA() async {
        await sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 7)
        XCTAssertEqual(appPreferences.iaQuantity, 10)
    }

    func testM8S6NaoCreditaIA() async {
        await sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 6)
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }

    func testM7S7NaoCreditaIA() async {
        await sut.adicionarBonusIAAoConcluirSessao(modulo: 7, sessao: 7)
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }

    func testBonusConclusaoEhIdempotente() async {
        await sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 7)
        await sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 7)
        XCTAssertEqual(appPreferences.iaQuantity, 10, "Deve creditar apenas uma vez")
    }

    func testFlagMarcadaAposReceberBonusConclusao() async {
        await sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 7)
        XCTAssertTrue(appPreferences.jaRecebeuBonusIAFinalSessao(modulo: 8, sessao: 7))
    }

    func testSemTokenNaoCreditaIAConclusao() async {
        authPreferences.token = nil
        await sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 7)
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }
}
