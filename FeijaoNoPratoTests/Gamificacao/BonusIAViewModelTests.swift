// BonusIAViewModelTests.swift
// Tests GamificacaoViewModel.adicionarBonusIAAoEntrarSessao1 and
// adicionarBonusIAAoConcluirSessao — verifies that pontuacao.quantidadeIA
// is updated and the operations are idempotent.

import XCTest
@testable import FeijaoNoPrato

@MainActor
final class BonusIAViewModelTests: XCTestCase {

    private var sut: GamificacaoViewModel!
    private var repository: GamificacaoRepository!
    private var appPreferences: AppPreferences!
    private var authPreferences: AuthPreferences!

    override func setUp() async throws {
        appPreferences = AppPreferences()
        authPreferences = AuthPreferences()
        authPreferences.token = "test_token_ia_vm"
        cleanUp()
        repository = GamificacaoRepository(
            appPreferences: appPreferences,
            authPreferences: authPreferences,
            networkClient: NetworkClient(baseURLString: "http://localhost:9999/")
        )
        sut = GamificacaoViewModel()
        sut.setup(repository: repository)
        // Allow carregarDoBackend (which will fail on the fake URL) to settle.
        try await Task.sleep(nanoseconds: 50_000_000)
    }

    override func tearDown() async throws {
        cleanUp()
        authPreferences.token = nil
    }

    private func cleanUp() {
        UserDefaults.standard.set(0, forKey: "app_ia_quantity")
        for m in 1...8 {
            UserDefaults.standard.removeObject(forKey: "app_bonus_ia_modulo_\(m)")
        }
        UserDefaults.standard.removeObject(forKey: "app_bonus_ia_final_m8_s7")
    }

    // MARK: - adicionarBonusIAAoEntrarSessao1

    func testAtualizaQuantidadeIAAoEntrarSessao1() async throws {
        sut.adicionarBonusIAAoEntrarSessao1(modulo: 1, sessao: 1)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 10)
    }

    func testIgnoraSessao2NoBonusEntrada() async throws {
        sut.adicionarBonusIAAoEntrarSessao1(modulo: 1, sessao: 2)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 0)
    }

    func testIgnoraModulo9NoBonusEntrada() async throws {
        sut.adicionarBonusIAAoEntrarSessao1(modulo: 9, sessao: 1)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 0)
    }

    func testBonusEntradaEhIdempotenteNoViewModel() async throws {
        sut.adicionarBonusIAAoEntrarSessao1(modulo: 2, sessao: 1)
        try await Task.sleep(nanoseconds: 500_000_000)
        sut.adicionarBonusIAAoEntrarSessao1(modulo: 2, sessao: 1)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 10, "Deve creditar apenas uma vez")
    }

    // MARK: - adicionarBonusIAAoConcluirSessao

    func testAtualizaQuantidadeIAAoConcluirM8S7() async throws {
        sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 7)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 10)
    }

    func testIgnoraM8S6NoBonusConclusao() async throws {
        sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 6)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 0)
    }

    func testIgnoraM7S7NoBonusConclusao() async throws {
        sut.adicionarBonusIAAoConcluirSessao(modulo: 7, sessao: 7)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 0)
    }

    func testBonusConclusaoEhIdempotenteNoViewModel() async throws {
        sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 7)
        try await Task.sleep(nanoseconds: 500_000_000)
        sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 7)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 10, "Deve creditar apenas uma vez")
    }

    func testBonusEntradaEConclusaoSaoAcumulativos() async throws {
        sut.adicionarBonusIAAoEntrarSessao1(modulo: 8, sessao: 1)
        try await Task.sleep(nanoseconds: 500_000_000)
        sut.adicionarBonusIAAoConcluirSessao(modulo: 8, sessao: 7)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 20)
    }
}
