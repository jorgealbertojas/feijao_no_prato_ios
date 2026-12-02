// FeijoesDesafioViewModelTests.swift
// Tests GamificacaoViewModel.adicionarFeijoesDoDesafio and
// adicionarFeijoesDoDesafioAoAnexar — 30 feijões ([FOTOS]) para a Seção 7.

import XCTest
@testable import FeijaoNoPrato

@MainActor
final class FeijoesDesafioViewModelTests: XCTestCase {

    private var sut: GamificacaoViewModel!
    private var repository: GamificacaoRepository!
    private var appPreferences: AppPreferences!
    private var authPreferences: AuthPreferences!

    override func setUp() async throws {
        appPreferences = AppPreferences()
        authPreferences = AuthPreferences()
        authPreferences.token = "test_token_feijoes"
        cleanUp()
        repository = GamificacaoRepository(
            appPreferences: appPreferences,
            authPreferences: authPreferences,
            networkClient: NetworkClient(baseURLString: "http://localhost:9999/")
        )
        sut = GamificacaoViewModel()
        sut.setup(repository: repository)
        try await Task.sleep(nanoseconds: 50_000_000)
    }

    override func tearDown() async throws {
        cleanUp()
        authPreferences.token = nil
    }

    private func cleanUp() {
        UserDefaults.standard.set(0, forKey: "app_gamificacao_points")
        for m in 1...8 {
            UserDefaults.standard.removeObject(forKey: "app_feijoes_desafio_\(m)")
        }
    }

    // MARK: - adicionarFeijoesDoDesafio (guarda de paginação)

    func testPenultimaPageDeSessao7Credita30Feijoes() async throws {
        // totalDePaginas=5, paginaAtual=3 → penúltima = 5-2 = 3 ✓
        sut.adicionarFeijoesDoDesafio(modulo: 1, sessao: 7, paginaAtual: 3, totalDePaginas: 5)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30)
    }

    func testUltimaPageNaoCreditaFeijoes() async throws {
        // paginaAtual=4 (última), penúltima=3 → não corresponde
        sut.adicionarFeijoesDoDesafio(modulo: 1, sessao: 7, paginaAtual: 4, totalDePaginas: 5)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    func testPrimeiraPaginaNaoCreditaFeijoes() async throws {
        sut.adicionarFeijoesDoDesafio(modulo: 1, sessao: 7, paginaAtual: 0, totalDePaginas: 5)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    func testSessao6NaoCreditaFeijoesNaPenultima() async throws {
        sut.adicionarFeijoesDoDesafio(modulo: 1, sessao: 6, paginaAtual: 3, totalDePaginas: 5)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    func testSessao8NaoCreditaFeijoes() async throws {
        sut.adicionarFeijoesDoDesafio(modulo: 1, sessao: 8, paginaAtual: 3, totalDePaginas: 5)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    func testFeijoesDesafioEhIdempotentePorPaginacao() async throws {
        sut.adicionarFeijoesDoDesafio(modulo: 1, sessao: 7, paginaAtual: 3, totalDePaginas: 5)
        try await Task.sleep(nanoseconds: 500_000_000)
        sut.adicionarFeijoesDoDesafio(modulo: 1, sessao: 7, paginaAtual: 3, totalDePaginas: 5)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30, "Deve creditar apenas uma vez")
    }

    // MARK: - adicionarFeijoesDoDesafioAoAnexar

    func testModulo1AoAnexarCreditaFeijoes() async throws {
        sut.adicionarFeijoesDoDesafioAoAnexar(modulo: 1)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30)
    }

    func testModulo2AoAnexarCreditaFeijoes() async throws {
        sut.adicionarFeijoesDoDesafioAoAnexar(modulo: 2)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30)
    }

    func testModulo7AoAnexarCreditaFeijoes() async throws {
        sut.adicionarFeijoesDoDesafioAoAnexar(modulo: 7)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30)
    }

    func testModulo3AoAnexarNaoCreditaFeijoes() async throws {
        sut.adicionarFeijoesDoDesafioAoAnexar(modulo: 3)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    func testModulo4AoAnexarNaoCreditaFeijoes() async throws {
        sut.adicionarFeijoesDoDesafioAoAnexar(modulo: 4)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    func testFeijoesAoAnexarEhIdempotente() async throws {
        sut.adicionarFeijoesDoDesafioAoAnexar(modulo: 1)
        try await Task.sleep(nanoseconds: 500_000_000)
        sut.adicionarFeijoesDoDesafioAoAnexar(modulo: 1)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30, "Deve creditar apenas uma vez")
    }

    func testFlagMarcadaSincronamente() {
        // creditarFeijoesDoDesafio marca a flag antes de lançar o Task async.
        sut.adicionarFeijoesDoDesafioAoAnexar(modulo: 1)
        XCTAssertTrue(repository.jaRecebeuFeijoesDoDesafio(1),
                      "Flag deve ser marcada sincronamente para fechar a janela de corrida")
    }

    func testFeijoesModulosDiferentesNaoInterferem() async throws {
        sut.adicionarFeijoesDoDesafioAoAnexar(modulo: 1)
        try await Task.sleep(nanoseconds: 500_000_000)
        // Módulo 2 ainda não recebeu
        XCTAssertFalse(repository.jaRecebeuFeijoesDoDesafio(2))
        XCTAssertFalse(repository.jaRecebeuFeijoesDoDesafio(7))
    }
}
