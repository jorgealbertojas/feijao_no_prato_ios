// GamificacaoRepositoryTests.swift
// Tests GamificacaoRepository — the methods not covered by their own test files:
//
//   adicionarPontos            → AdicionarPontosRepositoryTests
//   adicionarBonusIA…          → BonusIARepositoryTests
//   jaRecebeu… / marcar…       → FeijoesDesafioRepositoryTests
//   salvarReadinessToChange    → ReadinessToChangeRepositoryTests
//
// Here we cover: cachedPontuacao, sincronizar (fallback paths), addPoints,
// consumePoints, getRescuedItems, addRescuedItem, adicionarQuantidadeIA,
// deduzirQuantidadeIA, getQuantidadeIA, salvarPontuacaoAlimentacao, clearLocalData.

import XCTest
@testable import FeijaoNoPrato

final class GamificacaoRepositoryTests: XCTestCase {

    private var appPreferences: AppPreferences!
    private var authPreferences: AuthPreferences!
    private var sut: GamificacaoRepository!

    override func setUp() {
        super.setUp()
        appPreferences = AppPreferences()
        authPreferences = AuthPreferences()
        authPreferences.token = "test_token_repo"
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
        UserDefaults.standard.set(0, forKey: "app_gamificacao_points")
        UserDefaults.standard.set(0, forKey: "app_gamificacao_pontos_consumidos")
        UserDefaults.standard.removeObject(forKey: "app_rescued_items")
        UserDefaults.standard.removeObject(forKey: "app_alimentacao_scores")
        UserDefaults.standard.set(0, forKey: "app_ia_quantity")
        UserDefaults.standard.set(0, forKey: "app_ultimo_modulo")
        UserDefaults.standard.set(0, forKey: "app_ultimo_sessao")
    }

    // MARK: - cachedPontuacao

    func testCachedPontuacaoRefleteAppPreferences() {
        appPreferences.gamificacaoPoints = 100
        appPreferences.gamificacaoPontosConsumidos = 20
        appPreferences.iaQuantity = 5
        appPreferences.rescuedItems = [1, 2, 3]
        appPreferences.alimentacaoScores = [7, 8]
        appPreferences.readinessToChangeHistory = [4, 6]

        let p = sut.cachedPontuacao()

        XCTAssertEqual(p.totalAcumulado, 100)
        XCTAssertEqual(p.totalConsumido, 20)
        XCTAssertEqual(p.quantidadeIA, 5)
        XCTAssertEqual(p.list_rescue, [1, 2, 3])
        XCTAssertEqual(p.historicoPontuacaoAlimentacao, [7, 8])
        XCTAssertEqual(p.historicoReadinessToChange, [4, 6])
    }

    func testCachedPontuacaoDefaultsZero() {
        let p = sut.cachedPontuacao()
        XCTAssertEqual(p.totalAcumulado, 0)
        XCTAssertEqual(p.totalConsumido, 0)
        XCTAssertEqual(p.quantidadeIA, 0)
        XCTAssertTrue(p.list_rescue.isEmpty)
        XCTAssertTrue(p.historicoPontuacaoAlimentacao.isEmpty)
        XCTAssertTrue(p.historicoReadinessToChange.isEmpty)
    }

    // MARK: - sincronizar (fallback paths)

    func testSincronizarSemTokenRetornaCached() async {
        authPreferences.token = nil
        appPreferences.gamificacaoPoints = 42
        let p = await sut.sincronizar()
        XCTAssertEqual(p.totalAcumulado, 42, "Sem token deve retornar cachedPontuacao")
    }

    func testSincronizarComFalhaDeRedeRetornaCached() async {
        // NetworkClient com URL inválida lança erro → sincronizar retorna cachedPontuacao
        appPreferences.gamificacaoPoints = 77
        let p = await sut.sincronizar()
        XCTAssertEqual(p.totalAcumulado, 77, "Falha de rede deve retornar cachedPontuacao")
    }

    // MARK: - addPoints

    func testAddPointsIncrementaPreferences() {
        sut.addPoints(50)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 50)
    }

    func testAddPointsAcumula() {
        sut.addPoints(30)
        sut.addPoints(20)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 50)
    }

    // MARK: - consumePoints

    func testConsumePointsSubtraiDeConsumidos() {
        appPreferences.gamificacaoPontosConsumidos = 100
        sut.consumePoints(40)
        XCTAssertEqual(appPreferences.gamificacaoPontosConsumidos, 60)
    }

    func testConsumePointsNaoVaiAbaixo0() {
        appPreferences.gamificacaoPontosConsumidos = 10
        sut.consumePoints(50)
        XCTAssertEqual(appPreferences.gamificacaoPontosConsumidos, 0)
    }

    func testConsumePointsZeroNaoMuda() {
        appPreferences.gamificacaoPontosConsumidos = 20
        sut.consumePoints(0)
        XCTAssertEqual(appPreferences.gamificacaoPontosConsumidos, 20)
    }

    // MARK: - getRescuedItems / addRescuedItem

    func testGetRescuedItemsVazioInicial() {
        XCTAssertTrue(sut.getRescuedItems().isEmpty)
    }

    func testGetRescuedItemsRetornaItensPresistidos() {
        appPreferences.rescuedItems = [5, 10, 15]
        XCTAssertEqual(sut.getRescuedItems(), [5, 10, 15])
    }

    func testAddRescuedItemAdicionaItem() {
        sut.addRescuedItem(id: 3)
        XCTAssertTrue(sut.getRescuedItems().contains(3))
    }

    func testAddRescuedItemIdempotente() {
        sut.addRescuedItem(id: 3)
        sut.addRescuedItem(id: 3)
        XCTAssertEqual(sut.getRescuedItems().filter { $0 == 3 }.count, 1)
    }

    func testAddRescuedItemMultiplosItens() {
        sut.addRescuedItem(id: 1)
        sut.addRescuedItem(id: 2)
        sut.addRescuedItem(id: 7)
        XCTAssertEqual(Set(sut.getRescuedItems()), Set([1, 2, 7]))
    }

    // MARK: - adicionarQuantidadeIA / deduzirQuantidadeIA / getQuantidadeIA

    func testAdicionarQuantidadeIAAtualizaPreferences() async {
        await sut.adicionarQuantidadeIA(quantidade: 5)
        XCTAssertEqual(appPreferences.iaQuantity, 5)
    }

    func testAdicionarQuantidadeIAAcumula() async {
        await sut.adicionarQuantidadeIA(quantidade: 3)
        await sut.adicionarQuantidadeIA(quantidade: 7)
        XCTAssertEqual(appPreferences.iaQuantity, 10)
    }

    func testGetQuantidadeIARefleteLivePontuacao() async {
        await sut.adicionarQuantidadeIA(quantidade: 4)
        XCTAssertEqual(sut.getQuantidadeIA(), 4)
    }

    func testDeduzirQuantidadeIADecrementa() async {
        await sut.adicionarQuantidadeIA(quantidade: 3)
        await sut.deduzirQuantidadeIA()
        XCTAssertEqual(appPreferences.iaQuantity, 2)
        XCTAssertEqual(sut.getQuantidadeIA(), 2)
    }

    func testDeduzirQuantidadeIAGuardaContra0() async {
        // livePontuacao.quantidadeIA == 0 → guard bloqueia
        await sut.deduzirQuantidadeIA()
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }

    func testDeduzirQuantidadeIASemTokenNaoDecrementa() async {
        await sut.adicionarQuantidadeIA(quantidade: 5)
        authPreferences.token = nil
        await sut.deduzirQuantidadeIA()
        // guard livePontuacao.quantidadeIA > 0 passa, mas guard token falha
        XCTAssertEqual(sut.getQuantidadeIA(), 5,
                       "Sem token deduzirQuantidadeIA não deve alterar o estado")
    }

    func testAdicionarQuantidadeIASemTokenNaoAltera() async {
        authPreferences.token = nil
        await sut.adicionarQuantidadeIA(quantidade: 10)
        XCTAssertEqual(appPreferences.iaQuantity, 0)
    }

    // MARK: - salvarPontuacaoAlimentacao

    func testSalvarPontuacaoAlimentacaoPersiste() async {
        await sut.salvarPontuacaoAlimentacao(novaPontuacao: 7)
        XCTAssertTrue(sut.cachedPontuacao().historicoPontuacaoAlimentacao.contains(7))
    }

    func testSalvarPontuacaoAlimentacaoMaisRecentePrimeiro() async {
        await sut.salvarPontuacaoAlimentacao(novaPontuacao: 5)
        await sut.salvarPontuacaoAlimentacao(novaPontuacao: 9)
        XCTAssertEqual(sut.cachedPontuacao().historicoPontuacaoAlimentacao.first, 9)
    }

    func testSalvarPontuacaoAlimentacaoLimitado3Entradas() async {
        await sut.salvarPontuacaoAlimentacao(novaPontuacao: 4)
        await sut.salvarPontuacaoAlimentacao(novaPontuacao: 6)
        await sut.salvarPontuacaoAlimentacao(novaPontuacao: 8)
        await sut.salvarPontuacaoAlimentacao(novaPontuacao: 10)
        let historico = sut.cachedPontuacao().historicoPontuacaoAlimentacao
        XCTAssertEqual(historico.count, 3)
        XCTAssertEqual(historico.first, 10, "O mais recente deve ser o primeiro")
        XCTAssertFalse(historico.contains(4), "O mais antigo deve ser descartado")
    }

    func testSalvarPontuacaoAlimentacaoSemTokenNaoAltera() async {
        authPreferences.token = nil
        await sut.salvarPontuacaoAlimentacao(novaPontuacao: 5)
        XCTAssertTrue(sut.cachedPontuacao().historicoPontuacaoAlimentacao.isEmpty)
    }

    // MARK: - clearLocalData

    func testClearLocalDataZeraPreferences() async {
        appPreferences.gamificacaoPoints = 100
        appPreferences.gamificacaoPontosConsumidos = 50
        appPreferences.rescuedItems = [1, 2]
        appPreferences.alimentacaoScores = [7, 8]
        appPreferences.readinessToChangeHistory = [3, 5]
        await sut.adicionarQuantidadeIA(quantidade: 10)

        sut.clearLocalData()

        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
        XCTAssertEqual(appPreferences.gamificacaoPontosConsumidos, 0)
        XCTAssertTrue(appPreferences.rescuedItems.isEmpty)
        XCTAssertTrue(appPreferences.alimentacaoScores.isEmpty)
        XCTAssertTrue(appPreferences.readinessToChangeHistory.isEmpty)
    }

    func testClearLocalDataZeraLivePontuacao() async {
        await sut.adicionarQuantidadeIA(quantidade: 5)
        sut.clearLocalData()
        XCTAssertEqual(sut.getQuantidadeIA(), 0,
                       "clearLocalData deve zerar livePontuacao.quantidadeIA")
    }

    func testClearLocalDataPermiteReacumulacao() async {
        await sut.adicionarQuantidadeIA(quantidade: 5)
        sut.clearLocalData()
        authPreferences.token = "test_token_repo"
        await sut.adicionarQuantidadeIA(quantidade: 3)
        XCTAssertEqual(sut.getQuantidadeIA(), 3,
                       "Após clearLocalData deve ser possível acumular novamente desde 0")
    }
}
