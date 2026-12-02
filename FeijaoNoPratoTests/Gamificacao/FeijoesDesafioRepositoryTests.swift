// FeijoesDesafioRepositoryTests.swift
// Tests GamificacaoRepository behaviour for feijões do desafio:
// - adicionarPontos with [FOTOS] activity (30 feijões, deduplication, isolation)
// - jaRecebeuFeijoesDoDesafio / marcarFeijoesDoDesafioRecebidos flag helpers

import XCTest
@testable import FeijaoNoPrato

final class FeijoesDesafioRepositoryTests: XCTestCase {

    private var appPreferences: AppPreferences!
    private var authPreferences: AuthPreferences!
    private var sut: GamificacaoRepository!

    override func setUp() {
        super.setUp()
        appPreferences = AppPreferences()
        authPreferences = AuthPreferences()
        authPreferences.token = "test_token_feijoes_repo"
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
        for m in 1...8 {
            UserDefaults.standard.removeObject(forKey: "app_feijoes_desafio_\(m)")
        }
    }

    // MARK: - adicionarPontos com [FOTOS]

    func testAdicionarFotosCredita30Feijoes() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "desafio_modulo_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30)
    }

    func testTotalAcumuladoAtualizadoViacache() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "desafio_modulo_1"
        )
        XCTAssertEqual(sut.cachedPontuacao().totalAcumulado, 30)
    }

    // MARK: - Deduplicação por [FOTOS]

    func testDeduplicacaoMesmaChave() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "desafio_modulo_1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "desafio_modulo_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30, "[FOTOS] deve creditar apenas uma vez por módulo")
    }

    func testDeduplicacaoIgnoraReferenciaUnica() async {
        // [FOTOS] é ehAtividadeUnicaPorModulo → ignora referenciaUnica na checagem de duplicidade
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "desafio_modulo_1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "referencia_diferente"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30,
                       "Referência diferente não deve permitir segunda concessão do mesmo módulo")
    }

    func testDeduplicacaoPorModuloNumero() async {
        // Módulo 1 e módulo 2 são contados independentemente
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "desafio_modulo_1"
        )
        await sut.adicionarPontos(
            modulo_numero: "2", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "desafio_modulo_2"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 60,
                       "Módulos diferentes devem acumular independentemente")
    }

    func testTresModulosAcumulam() async {
        for m in [1, 2, 7] {
            await sut.adicionarPontos(
                modulo_numero: String(m), modulo: "0", atividade: "[FOTOS]",
                pontos: 30, referenciaUnica: "desafio_modulo_\(m)"
            )
        }
        XCTAssertEqual(appPreferences.gamificacaoPoints, 90)
    }

    // MARK: - Guards

    func testPontos0NaoAdicionaNada() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 0, referenciaUnica: "desafio_modulo_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    func testSemTokenNaoAdicionaPontos() async {
        authPreferences.token = nil
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "desafio_modulo_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    // MARK: - jaRecebeuFeijoesDoDesafio / marcarFeijoesDoDesafioRecebidos

    func testFlagInicialmenteFalsa() {
        for m in 1...8 {
            XCTAssertFalse(sut.jaRecebeuFeijoesDoDesafio(m),
                           "Módulo \(m) deve iniciar sem feijões marcados")
        }
    }

    func testMarcarFlagRetornaVerdadeiro() {
        sut.marcarFeijoesDoDesafioRecebidos(1)
        XCTAssertTrue(sut.jaRecebeuFeijoesDoDesafio(1))
    }

    func testFlagIsolarPorModulo() {
        sut.marcarFeijoesDoDesafioRecebidos(2)
        XCTAssertFalse(sut.jaRecebeuFeijoesDoDesafio(1))
        XCTAssertTrue(sut.jaRecebeuFeijoesDoDesafio(2))
        XCTAssertFalse(sut.jaRecebeuFeijoesDoDesafio(7))
    }

    func testFlagNaoInfluenciaPontuacao() async {
        // marcar a flag não adiciona pontos — só bloqueia o ViewModel de chamar adicionarPontos
        sut.marcarFeijoesDoDesafioRecebidos(1)
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    // MARK: - Consistência entre pontuação e flag

    func testAdicionarPontosNaoMarcaFlagAutomaticamente() async {
        // A flag é marcada pelo ViewModel (creditarFeijoesDoDesafio), não pelo repositório
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "0", atividade: "[FOTOS]",
            pontos: 30, referenciaUnica: "desafio_modulo_1"
        )
        XCTAssertFalse(sut.jaRecebeuFeijoesDoDesafio(1),
                       "O repositório não deve marcar a flag — essa é responsabilidade do ViewModel")
    }
}
