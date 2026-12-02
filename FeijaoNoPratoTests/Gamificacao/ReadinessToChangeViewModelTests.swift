// ReadinessToChangeViewModelTests.swift
// Tests GamificacaoViewModel.salvarReadinessToChange:
//   - guard same-as-last (bloqueia duplicata consecutiva)
//   - estado PontuacaoState.historicoReadinessToChange atualizado após salvar

import XCTest
@testable import FeijaoNoPrato

@MainActor
final class ReadinessToChangeViewModelTests: XCTestCase {

    private var sut: GamificacaoViewModel!
    private var repository: GamificacaoRepository!
    private var appPreferences: AppPreferences!
    private var authPreferences: AuthPreferences!

    override func setUp() async throws {
        appPreferences = AppPreferences()
        authPreferences = AuthPreferences()
        authPreferences.token = "test_token_vm"
        UserDefaults.standard.removeObject(forKey: "app_readiness_history")
        repository = GamificacaoRepository(
            appPreferences: appPreferences,
            authPreferences: authPreferences,
            networkClient: NetworkClient(baseURLString: "http://localhost:9999/")
        )
        sut = GamificacaoViewModel()
        sut.setup(repository: repository)
        // Allow carregarDoBackend (which will fail) to settle.
        try await Task.sleep(nanoseconds: 50_000_000)
    }

    override func tearDown() async throws {
        UserDefaults.standard.removeObject(forKey: "app_readiness_history")
        authPreferences.token = nil
    }

    // MARK: - Guard same-as-last

    func testMesmoValorNaoEhSalvoNovamente() async throws {
        // Prime the state with an existing entry
        sut.pontuacao.historicoReadinessToChange = [5]
        appPreferences.readinessToChangeHistory = [5]

        sut.salvarReadinessToChange(valor: 5)
        // No async task was launched (guard returned early), so no sleep needed.
        XCTAssertEqual(sut.pontuacao.historicoReadinessToChange, [5],
                       "Deve ignorar valor idêntico ao último")
    }

    func testValorDiferenteDoUltimoEhSalvo() async throws {
        sut.pontuacao.historicoReadinessToChange = [3]
        appPreferences.readinessToChangeHistory = [3]

        sut.salvarReadinessToChange(valor: 7)
        // Allow the internal Task to complete.
        try await Task.sleep(nanoseconds: 500_000_000)

        XCTAssertEqual(sut.pontuacao.historicoReadinessToChange.first, 7,
                       "O novo valor deve ser o mais recente")
    }

    // MARK: - Primeira entrada

    func testHistoricoVazioAceitaPrimeiroValor() async throws {
        XCTAssertTrue(sut.pontuacao.historicoReadinessToChange.isEmpty)

        sut.salvarReadinessToChange(valor: 8)
        try await Task.sleep(nanoseconds: 500_000_000)

        XCTAssertEqual(sut.pontuacao.historicoReadinessToChange, [8])
    }

    // MARK: - PontuacaoState

    func testPontuacaoStateAtualizado() async throws {
        sut.salvarReadinessToChange(valor: 4)
        try await Task.sleep(nanoseconds: 500_000_000)

        XCTAssertFalse(sut.pontuacao.historicoReadinessToChange.isEmpty,
                       "PontuacaoState deve refletir o histórico salvo")
        XCTAssertEqual(sut.pontuacao.historicoReadinessToChange.first, 4)
    }

    // MARK: - Sem repositório

    func testSemRepositorioNaoCrash() {
        let isolatedVM = GamificacaoViewModel()
        // No setup(repository:) called — repository is nil.
        isolatedVM.salvarReadinessToChange(valor: 5)
        XCTAssertTrue(isolatedVM.pontuacao.historicoReadinessToChange.isEmpty)
    }
}
