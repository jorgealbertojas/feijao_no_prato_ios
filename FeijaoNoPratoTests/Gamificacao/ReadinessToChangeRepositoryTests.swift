// ReadinessToChangeRepositoryTests.swift
// Tests GamificacaoRepository.salvarReadinessToChange logic (clamping, prepend, max 10, cache).
// Network calls fail silently — only local state is verified.

import XCTest
@testable import FeijaoNoPrato

final class ReadinessToChangeRepositoryTests: XCTestCase {

    private var appPreferences: AppPreferences!
    private var authPreferences: AuthPreferences!
    private var sut: GamificacaoRepository!

    override func setUp() {
        super.setUp()
        appPreferences = AppPreferences()
        authPreferences = AuthPreferences()
        // Fake token so the guard passes; real network calls fail silently.
        authPreferences.token = "test_token_readiness"
        UserDefaults.standard.removeObject(forKey: "app_readiness_history")
        // Use a port that refuses connections immediately so salvar fails fast.
        sut = GamificacaoRepository(
            appPreferences: appPreferences,
            authPreferences: authPreferences,
            networkClient: NetworkClient(baseURLString: "http://localhost:9999/")
        )
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "app_readiness_history")
        authPreferences.token = nil
        super.tearDown()
    }

    // MARK: - Comportamentos principais

    func testSalvarUmValorAdicionaAoHistorico() async {
        await sut.salvarReadinessToChange(valor: 5)
        XCTAssertEqual(appPreferences.readinessToChangeHistory, [5])
    }

    func testSegundoValorEPrependeAoPrimeiro() async {
        await sut.salvarReadinessToChange(valor: 3)
        await sut.salvarReadinessToChange(valor: 7)
        XCTAssertEqual(appPreferences.readinessToChangeHistory, [7, 3])
    }

    func testCachedPontuacaoRefletteHistorico() async {
        await sut.salvarReadinessToChange(valor: 6)
        await sut.salvarReadinessToChange(valor: 4)
        let pontuacao = sut.cachedPontuacao()
        XCTAssertEqual(pontuacao.historicoReadinessToChange, [4, 6])
    }

    // MARK: - Clamping

    func testValorAcimaDe10EhClampadoPara10() async {
        await sut.salvarReadinessToChange(valor: 15)
        XCTAssertEqual(appPreferences.readinessToChangeHistory, [10])
    }

    func testValorAbaixoDe0EhClampadoPara0() async {
        await sut.salvarReadinessToChange(valor: -5)
        XCTAssertEqual(appPreferences.readinessToChangeHistory, [0])
    }

    func testValorNaFronteira0EhValido() async {
        await sut.salvarReadinessToChange(valor: 0)
        XCTAssertEqual(appPreferences.readinessToChangeHistory, [0])
    }

    func testValorNaFronteira10EhValido() async {
        await sut.salvarReadinessToChange(valor: 10)
        XCTAssertEqual(appPreferences.readinessToChangeHistory, [10])
    }

    // MARK: - Limite de 10 entradas

    func testHistoricoNaoUltrapassaDezeEntradas() async {
        for i in 0..<12 {
            await sut.salvarReadinessToChange(valor: i % 11)
        }
        XCTAssertEqual(appPreferences.readinessToChangeHistory.count, 10)
    }

    func testPrimeiraEntradaEhAMaisRecente() async {
        for i in 0..<12 {
            await sut.salvarReadinessToChange(valor: i % 11)
        }
        // Last call was valor = 11 % 11 = 0 (index 11 in loop)
        // Actually loop goes 0,1,2,3,4,5,6,7,8,9,10,0 — last is 0
        XCTAssertEqual(appPreferences.readinessToChangeHistory.first, 0)
    }

    // MARK: - Sem token

    func testSemTokenNaoSalva() async {
        authPreferences.token = nil
        await sut.salvarReadinessToChange(valor: 5)
        XCTAssertTrue(appPreferences.readinessToChangeHistory.isEmpty)
    }
}
