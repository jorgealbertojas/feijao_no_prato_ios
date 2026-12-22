// GamificacaoViewModel.swift
// Replaces pontos/model/GamificacaoViewModel.kt

import Foundation
import Combine

struct PontuacaoState: Equatable {
    var totalAcumulado: Int = 0
    var totalConsumido: Int = 0
    var isLoading: Bool = false
    var ultimoModulo: Int = 0
    var ultimoSessao: Int = 0
    var quantidadeIA: Int = 0
    var historicoPontuacaoAlimentacao: [Int] = []
    var historicoReadinessToChange: [Int] = []

    var saldo: Int { totalAcumulado - totalConsumido }
}

@MainActor
final class GamificacaoViewModel: ObservableObject {

    @Published var pontuacao = PontuacaoState()
    @Published var rescuedItems: [Int] = []
    @Published var historico: [PontoAtividade] = []

    private var repository: GamificacaoRepository?

    // Called once from AppNavigation after dependencies are ready
    func setup(repository: GamificacaoRepository) {
        self.repository = repository
        // Show cached values immediately so the UI is not stuck at 0 while the network loads
        aplicarCache(repository.cachedPontuacao())
        Task { await carregarDoBackend() }
    }

    // Sync with backend (async); falls back to local cache on error
    func carregar(repository: GamificacaoRepository? = nil) {
        let repo = repository ?? self.repository
        guard let repo else { return }
        self.repository = repo
        Task { await carregarDoBackend() }
    }

    private func aplicarCache(_ p: PontuacaoUsuario) {
        pontuacao.totalAcumulado = p.totalAcumulado
        pontuacao.totalConsumido = p.totalConsumido
        pontuacao.ultimoModulo   = p.ultimoModulo
        pontuacao.ultimoSessao   = p.ultimoSessao
        pontuacao.quantidadeIA   = p.quantidadeIA
        pontuacao.historicoPontuacaoAlimentacao = p.historicoPontuacaoAlimentacao
        pontuacao.historicoReadinessToChange = p.historicoReadinessToChange
        rescuedItems             = p.list_rescue
    }

    private func carregarDoBackend() async {
        guard let repository else { return }
        pontuacao.isLoading = true
        let p = await repository.sincronizar()
        pontuacao.totalAcumulado = p.totalAcumulado
        pontuacao.totalConsumido = p.totalConsumido
        pontuacao.ultimoModulo   = p.ultimoModulo
        pontuacao.ultimoSessao   = p.ultimoSessao
        pontuacao.quantidadeIA   = p.quantidadeIA
        pontuacao.historicoPontuacaoAlimentacao = p.historicoPontuacaoAlimentacao
        pontuacao.historicoReadinessToChange = p.historicoReadinessToChange
        rescuedItems             = p.list_rescue
        historico                = p.historico.sorted { $0.data > $1.data }
        pontuacao.isLoading = false
    }

    func addPoints(_ amount: Int, repository: GamificacaoRepository? = nil) {
        let repo = repository ?? self.repository
        repo?.addPoints(amount)
        pontuacao.totalAcumulado += amount
    }

    func consumePoints(_ amount: Int, repository: GamificacaoRepository? = nil) {
        let repo = repository ?? self.repository
        repo?.consumePoints(amount)
        pontuacao.totalConsumido += amount
    }

    func carregarRescuedItems(repository: GamificacaoRepository? = nil) {
        let repo = repository ?? self.repository
        guard let repo else { return }
        rescuedItems = repo.getRescuedItems()
    }

    @discardableResult
    func registrarRescue(numero: Int, quantidade: Int, repository: GamificacaoRepository? = nil) -> Bool {
        guard pontuacao.saldo >= quantidade else { return false }
        consumePoints(quantidade, repository: repository)
        let repo = repository ?? self.repository
        repo?.addRescuedItem(id: numero)
        if !rescuedItems.contains(numero) {
            rescuedItems.append(numero)
        }
        return true
    }

    // MARK: - Add points (mirrors Android GamificacaoViewModel.adicionarPontos)

    func adicionarPontos(modulo_numero: String, modulo: String, atividade: String, referenciaUnica: String) {
        guard let repository else { return }
        let pontos = getPontos(modulo: modulo, atividade: atividade)
        guard pontos > 0 else { return }
        Task {
            await repository.adicionarPontos(
                modulo_numero: modulo_numero,
                modulo: modulo,
                atividade: atividade,
                pontos: pontos,
                referenciaUnica: referenciaUnica
            )
            pontuacao.totalAcumulado = repository.cachedPontuacao().totalAcumulado
        }
    }

    // Reads point value for (modulo, atividade) pair from bundled gamificacao.json.
    private func getPontos(modulo: String, atividade: String) -> Int {
        guard let url = Bundle.main.url(forResource: "gamificacao", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let atividades = obj["atividades"] as? [[String: Any]] else { return 0 }
        for item in atividades {
            if (item["modulo"] as? String) == modulo && (item["atividade"] as? String) == atividade {
                return (item["pontos"] as? Int) ?? 0
            }
        }
        return 0
    }

    // Mirrors Android GamificacaoViewModel.adicionarFeijoesDoDesafio —
    // grants 30 feijões ([FOTOS]) when reaching the penultimate page of Sessão 7.
    func adicionarFeijoesDoDesafio(modulo: Int, sessao: Int, paginaAtual: Int, totalDePaginas: Int) {
        guard sessao == 7 else { return }
        let penultima = totalDePaginas - 2
        guard penultima >= 0, paginaAtual == penultima else { return }
        creditarFeijoesDoDesafio(modulo: modulo)
    }

    // Mirrors Android GamificacaoViewModel.adicionarFeijoesDoDesafioAoAnexar —
    // grants 30 feijões early when user opens IA from Sessão 7 of modules 1, 2, 7.
    func adicionarFeijoesDoDesafioAoAnexar(modulo: Int) {
        guard [1, 2, 7].contains(modulo) else { return }
        creditarFeijoesDoDesafio(modulo: modulo)
    }

    private func creditarFeijoesDoDesafio(modulo: Int) {
        guard let repository else { return }
        guard !repository.jaRecebeuFeijoesDoDesafio(modulo) else { return }
        // Mark before the async call to close the race window (mirrors Android GamificacaoViewModel).
        repository.marcarFeijoesDoDesafioRecebidos(modulo)
        adicionarPontos(
            modulo_numero: String(modulo),
            modulo: "0",
            atividade: "[FOTOS]",
            referenciaUnica: "desafio_modulo_\(modulo)"
        )
    }

    // Mirrors Android GamificacaoViewModel.adicionarBonusIAAoConcluirSessao
    func adicionarBonusIAAoConcluirSessao(modulo: Int, sessao: Int) {
        guard let repository else { return }
        Task {
            await repository.adicionarBonusIAAoConcluirSessao(modulo: modulo, sessao: sessao)
            pontuacao.quantidadeIA = repository.getQuantidadeIA()
        }
    }

    // Mirrors Android GamificacaoViewModel.adicionarBonusIAAoEntrarSessao1
    func adicionarBonusIAAoEntrarSessao1(modulo: Int, sessao: Int) {
        guard let repository else { return }
        Task {
            await repository.adicionarBonusIAAoEntrarSessao1(modulo: modulo, sessao: sessao)
            pontuacao.quantidadeIA = repository.getQuantidadeIA()
        }
    }

    // Mirrors Android GamificacaoViewModel.adicionarQuantidadeIA
    func adicionarQuantidadeIA(quantidade: Int) {
        pontuacao.quantidadeIA += quantidade
        guard let repository else { return }
        Task { await repository.adicionarQuantidadeIA(quantidade: quantidade) }
    }

    // Mirrors Android: credits are deducted after a successful IA analysis
    func deduzirQuantidadeIA() {
        guard pontuacao.quantidadeIA > 0 else { return }
        pontuacao.quantidadeIA -= 1
        guard let repository else { return }
        Task { await repository.deduzirQuantidadeIA() }
    }

    // Mirrors Android GamificacaoViewModel.salvarReadinessToChange
    func salvarReadinessToChange(valor: Int) {
        guard let repository else { return }
        // Skip if same value as the most recent entry (mirrors Android guard).
        guard pontuacao.historicoReadinessToChange.first != valor else { return }
        Task {
            await repository.salvarReadinessToChange(valor: valor)
            pontuacao.historicoReadinessToChange = repository.cachedPontuacao().historicoReadinessToChange
        }
    }

    // Mirrors Android GamificacaoViewModel.salvarPontuacaoAlimentacao
    // posicao 0 = intro, 1 = módulo 5, 2 = módulo 8 (re-entrada → appended ao final)
    func salvarPontuacaoAlimentacao(novaPontuacao: Int, posicao: Int) {
        guard let repository else { return }
        Task {
            await repository.salvarPontuacaoAlimentacao(novaPontuacao: novaPontuacao, posicao: posicao)
            pontuacao.historicoPontuacaoAlimentacao = repository.cachedPontuacao().historicoPontuacaoAlimentacao
        }
    }
}
