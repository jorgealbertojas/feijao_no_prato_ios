// GamificacaoViewModelTests.swift
// Tests GamificacaoViewModel — state management, synchronous operations and async saves.
//
// Not covered here (each has its own file):
//   adicionarBonusIAAo...        → BonusIAViewModelTests
//   adicionarFeijoesDoDesafio... → FeijoesDesafioViewModelTests
//   salvarReadinessToChange      → ReadinessToChangeViewModelTests

import XCTest
@testable import FeijaoNoPrato

@MainActor
final class GamificacaoViewModelTests: XCTestCase {

    private var sut: GamificacaoViewModel!
    private var repository: GamificacaoRepository!
    private var appPreferences: AppPreferences!
    private var authPreferences: AuthPreferences!

    override func setUp() async throws {
        appPreferences = AppPreferences()
        authPreferences = AuthPreferences()
        authPreferences.token = "test_token_vm"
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
        UserDefaults.standard.set(0, forKey: "app_gamificacao_points")
        UserDefaults.standard.set(0, forKey: "app_gamificacao_pontos_consumidos")
        UserDefaults.standard.removeObject(forKey: "app_rescued_items")
        UserDefaults.standard.removeObject(forKey: "app_alimentacao_scores")
        UserDefaults.standard.set(0, forKey: "app_ia_quantity")
    }

    // MARK: - PontuacaoState.saldo

    func testSaldoEhDiferencaEntreAcumuladoEConsumido() {
        sut.pontuacao.totalAcumulado = 100
        sut.pontuacao.totalConsumido = 30
        XCTAssertEqual(sut.pontuacao.saldo, 70)
    }

    func testSaldoPodeSerNegativo() {
        sut.pontuacao.totalAcumulado = 10
        sut.pontuacao.totalConsumido = 50
        XCTAssertEqual(sut.pontuacao.saldo, -40)
    }

    // MARK: - setup

    func testSetupAplicaCacheInicialImediatamente() async throws {
        // Pré-popular cache antes de um novo setup
        appPreferences.gamificacaoPoints = 42
        let novoSut = GamificacaoViewModel()
        novoSut.setup(repository: repository)
        // Cache é aplicado sincronamente pelo setup — verificamos antes do sleep
        XCTAssertEqual(novoSut.pontuacao.totalAcumulado, 42)
    }

    func testIsLoadingFalseAposSetup() {
        XCTAssertFalse(sut.pontuacao.isLoading,
                       "isLoading deve ser false após a tentativa de sincronização falhar (URL inválida)")
    }

    // MARK: - addPoints (síncrono)

    func testAddPointsAtualizaTotalAcumulado() {
        sut.addPoints(50)
        XCTAssertEqual(sut.pontuacao.totalAcumulado, 50)
    }

    func testAddPointsAcumula() {
        sut.addPoints(20)
        sut.addPoints(30)
        XCTAssertEqual(sut.pontuacao.totalAcumulado, 50)
    }

    func testAddPointsPersistePorMeioDoRepositorio() {
        sut.addPoints(15)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 15)
    }

    func testAddPointsAtualizaSaldo() {
        sut.addPoints(100)
        sut.pontuacao.totalConsumido = 40
        XCTAssertEqual(sut.pontuacao.saldo, 60)
    }

    // MARK: - consumePoints (síncrono)

    func testConsumePointsAtualizaTotalConsumido() {
        sut.consumePoints(25)
        XCTAssertEqual(sut.pontuacao.totalConsumido, 25)
    }

    func testConsumePointsReduzSaldo() {
        sut.addPoints(100)
        sut.consumePoints(40)
        XCTAssertEqual(sut.pontuacao.saldo, 60)
    }

    // MARK: - carregarRescuedItems (síncrono)

    func testCarregarRescuedItemsPopulaEstado() {
        appPreferences.rescuedItems = [1, 3, 5]
        sut.carregarRescuedItems()
        XCTAssertEqual(sut.rescuedItems, [1, 3, 5])
    }

    func testCarregarRescuedItemsVazioQuandoNaoHaNada() {
        sut.carregarRescuedItems()
        XCTAssertTrue(sut.rescuedItems.isEmpty)
    }

    // MARK: - registrarRescue (síncrono)

    func testRegistrarResccueFalhaComSaldoInsuficiente() {
        sut.pontuacao.totalAcumulado = 10
        sut.pontuacao.totalConsumido = 10  // saldo == 0
        let resultado = sut.registrarRescue(numero: 1, quantidade: 5)
        XCTAssertFalse(resultado)
        XCTAssertTrue(sut.rescuedItems.isEmpty)
    }

    func testRegistrarRescueSucessoComSaldoSuficiente() {
        sut.addPoints(50)
        let resultado = sut.registrarRescue(numero: 1, quantidade: 20)
        XCTAssertTrue(resultado)
        XCTAssertEqual(sut.pontuacao.totalConsumido, 20)
        XCTAssertTrue(sut.rescuedItems.contains(1))
    }

    func testRegistrarRescueBoundary_SaldoExatoPermite() {
        sut.addPoints(30)
        let resultado = sut.registrarRescue(numero: 2, quantidade: 30)
        XCTAssertTrue(resultado)
        XCTAssertEqual(sut.pontuacao.saldo, 0)
    }

    func testRegistrarRescueIdempotente_MesmoNumeroNaoDuplica() {
        sut.addPoints(100)
        sut.registrarRescue(numero: 3, quantidade: 10)
        sut.registrarRescue(numero: 3, quantidade: 10)
        XCTAssertEqual(sut.rescuedItems.filter { $0 == 3 }.count, 1,
                       "O mesmo número não deve aparecer duas vezes em rescuedItems")
    }

    func testRegistrarRescueNumeroDiferenteAdiciona() {
        sut.addPoints(100)
        sut.registrarRescue(numero: 1, quantidade: 10)
        sut.registrarRescue(numero: 2, quantidade: 10)
        XCTAssertTrue(sut.rescuedItems.contains(1))
        XCTAssertTrue(sut.rescuedItems.contains(2))
        XCTAssertEqual(sut.pontuacao.totalConsumido, 20)
    }

    // MARK: - adicionarQuantidadeIA (síncrono no estado, assíncrono no save)

    func testAdicionarQuantidadeIAAtualizaEstadoImediatamente() {
        sut.adicionarQuantidadeIA(quantidade: 5)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 5)
    }

    func testAdicionarQuantidadeIAAcumula() {
        sut.adicionarQuantidadeIA(quantidade: 3)
        sut.adicionarQuantidadeIA(quantidade: 7)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 10)
    }

    func testAdicionarZeroNaoMudaQuantidadeIA() {
        sut.adicionarQuantidadeIA(quantidade: 0)
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 0)
    }

    // MARK: - deduzirQuantidadeIA (síncrono no estado)

    func testDeduzirQuantidadeIADecrementa() {
        sut.pontuacao.quantidadeIA = 5
        sut.deduzirQuantidadeIA()
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 4)
    }

    func testDeduzirQuantidadeIAGuardaContra0() {
        sut.pontuacao.quantidadeIA = 0
        sut.deduzirQuantidadeIA()
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 0, "Não deve ir abaixo de 0")
    }

    func testDeduzirQuantidadeIAUmaVez_DeUm() {
        sut.pontuacao.quantidadeIA = 1
        sut.deduzirQuantidadeIA()
        XCTAssertEqual(sut.pontuacao.quantidadeIA, 0)
    }

    // MARK: - salvarPontuacaoAlimentacao (assíncrono)

    func testSalvarPontuacaoAlimentacaoAtualizaHistorico() async throws {
        sut.salvarPontuacaoAlimentacao(novaPontuacao: 7)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertTrue(sut.pontuacao.historicoPontuacaoAlimentacao.contains(7))
    }

    func testSalvarMultiplasPontuacoesAlimentacao_MaisRecentePrimeiro() async throws {
        sut.salvarPontuacaoAlimentacao(novaPontuacao: 5)
        try await Task.sleep(nanoseconds: 500_000_000)
        sut.salvarPontuacaoAlimentacao(novaPontuacao: 8)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(sut.pontuacao.historicoPontuacaoAlimentacao.first, 8,
                       "O valor mais recente deve ser o primeiro no histórico")
    }

    // MARK: - Sem repositório

    func testAddPointsSemRepositorioAtualizaEstado() {
        let novoSut = GamificacaoViewModel()
        novoSut.addPoints(10)
        XCTAssertEqual(novoSut.pontuacao.totalAcumulado, 10,
                       "addPoints deve atualizar o estado mesmo sem repositório")
    }

    func testAdicionarQuantidadeIASemRepositorioAtualizaEstado() {
        let novoSut = GamificacaoViewModel()
        novoSut.adicionarQuantidadeIA(quantidade: 3)
        XCTAssertEqual(novoSut.pontuacao.quantidadeIA, 3,
                       "adicionarQuantidadeIA deve atualizar o estado mesmo sem repositório")
    }
}
