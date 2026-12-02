// AdicionarPontosRepositoryTests.swift
// Tests GamificacaoRepository.adicionarPontos — the core point-granting method.
//
// Covers:
// - Guards (pontos <= 0, sem token)
// - Accumulation for activities without deduplication
// - Deduplication for [FIXANDO] (reference-specific)
// - Deduplication for [CHECK_CONCLUIDO] (prefix-based, reference-specific)
// - [FOTOS] deduplication (module-scoped, ignores referenciaUnica) is covered
//   in FeijoesDesafioRepositoryTests.

import XCTest
@testable import FeijaoNoPrato

final class AdicionarPontosRepositoryTests: XCTestCase {

    private var appPreferences: AppPreferences!
    private var authPreferences: AuthPreferences!
    private var sut: GamificacaoRepository!

    override func setUp() {
        super.setUp()
        appPreferences = AppPreferences()
        authPreferences = AuthPreferences()
        authPreferences.token = "test_token_adicionar_pontos"
        UserDefaults.standard.set(0, forKey: "app_gamificacao_points")
        sut = GamificacaoRepository(
            appPreferences: appPreferences,
            authPreferences: authPreferences,
            networkClient: NetworkClient(baseURLString: "http://localhost:9999/")
        )
    }

    override func tearDown() {
        UserDefaults.standard.set(0, forKey: "app_gamificacao_points")
        authPreferences.token = nil
        super.tearDown()
    }

    // MARK: - Guards

    func testPontosZeroNaoAdicionaNada() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: 0, referenciaUnica: "ref_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    func testPontosNegativoNaoAdicionaNada() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: -10, referenciaUnica: "ref_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    func testSemTokenNaoAdicionaNada() async {
        authPreferences.token = nil
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: 10, referenciaUnica: "ref_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 0)
    }

    // MARK: - Acumulação sem deduplicação

    func testAtividadeGenericaCreditaPontos() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: 10, referenciaUnica: "ref_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 10)
    }

    func testAtividadeGenericaAcumulaEmChamadasSuccessivas() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: 10, referenciaUnica: "ref_1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: 10, referenciaUnica: "ref_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 20,
                       "Atividade genérica não tem dedup e deve acumular")
    }

    func testAtividadesDiferentesAcumulam() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: 10, referenciaUnica: "ref_1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "2", atividade: "[VIDEO]",
            pontos: 20, referenciaUnica: "ref_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30)
    }

    func testVariosValoresDePontosAcumulamCorretamente() async {
        for (i, pontos) in [5, 10, 15, 20].enumerated() {
            await sut.adicionarPontos(
                modulo_numero: "1", modulo: "1", atividade: "[STEP]",
                pontos: pontos, referenciaUnica: "ref_\(i)"
            )
        }
        XCTAssertEqual(appPreferences.gamificacaoPoints, 50)
    }

    func testTotalAcumuladoCachedRefletePontos() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: 25, referenciaUnica: "ref_1"
        )
        XCTAssertEqual(sut.cachedPontuacao().totalAcumulado, 25)
    }

    // MARK: - Deduplicação — [FIXANDO] (específica por referenciaUnica)

    func testFixandoMesmaRefEhBloqueadaNaSegundaChamada() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "1_3"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "1_3"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 10,
                       "[FIXANDO] com mesma ref deve creditar apenas uma vez")
    }

    func testFixandoRefDiferenteEPermitida() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "1_3"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "1_5"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 20,
                       "[FIXANDO] com refs diferentes deve acumular")
    }

    func testFixandoModuloDiferenteEPermitido() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "1_3"
        )
        await sut.adicionarPontos(
            modulo_numero: "2", modulo: "1", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "1_3"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 20,
                       "[FIXANDO] em modulo_numero diferente não é duplicata")
    }

    func testFixandoModuloContextoDiferenteEPermitido() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "1_3"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "2", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "1_3"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 20,
                       "[FIXANDO] com modulo diferente não é duplicata")
    }

    // MARK: - Deduplicação — [CHECK_CONCLUIDO] (prefixo, específico por referenciaUnica)

    func testCheckConcluidoMesmaRefEhBloqueado() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[CHECK_CONCLUIDO_SESSAO]",
            pontos: 15, referenciaUnica: "sessao_1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[CHECK_CONCLUIDO_SESSAO]",
            pontos: 15, referenciaUnica: "sessao_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 15,
                       "[CHECK_CONCLUIDO] com mesma ref deve creditar apenas uma vez")
    }

    func testCheckConcluidoRefDiferenteEPermitida() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[CHECK_CONCLUIDO_SESSAO]",
            pontos: 15, referenciaUnica: "sessao_1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[CHECK_CONCLUIDO_SESSAO]",
            pontos: 15, referenciaUnica: "sessao_2"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30,
                       "[CHECK_CONCLUIDO] com refs diferentes deve acumular")
    }

    func testCheckConcluidoPrefixoVarianteEhDeduplicado() async {
        // Verifica que qualquer variante do prefixo [CHECK_CONCLUIDO é tratada
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[CHECK_CONCLUIDO_MODULO]",
            pontos: 20, referenciaUnica: "modulo_1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[CHECK_CONCLUIDO_MODULO]",
            pontos: 20, referenciaUnica: "modulo_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 20)
    }

    func testCheckConcluidoVariantesDiferentesNaoSaoDuplicatas() async {
        // [CHECK_CONCLUIDO_SESSAO] e [CHECK_CONCLUIDO_MODULO] são atividades diferentes
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[CHECK_CONCLUIDO_SESSAO]",
            pontos: 15, referenciaUnica: "ref_1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[CHECK_CONCLUIDO_MODULO]",
            pontos: 20, referenciaUnica: "ref_1"
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 35,
                       "Variantes diferentes de [CHECK_CONCLUIDO] não são duplicatas entre si")
    }

    // MARK: - Combinação de atividades com e sem dedup

    func testMixDeAtividadesAcumulaCorretamente() async {
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: 10, referenciaUnica: "q1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "f1"
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[FIXANDO]",
            pontos: 10, referenciaUnica: "f1"  // duplicata — bloqueada
        )
        await sut.adicionarPontos(
            modulo_numero: "1", modulo: "1", atividade: "[QUIZ]",
            pontos: 10, referenciaUnica: "q1"  // sem dedup — acumula
        )
        XCTAssertEqual(appPreferences.gamificacaoPoints, 30)
    }
}
