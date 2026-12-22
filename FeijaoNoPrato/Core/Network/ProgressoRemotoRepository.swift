// ProgressoRemotoRepository.swift
// Ports RespondenteRepository.kt — syncs user progress with the backend
// key: "progresso_usuario", Valor = modulo (String), Complemento = sessao (String)

import Foundation

private struct RemoteProgressoResponse: Decodable {
    let Valor: String
    let Complemento: String
}

private struct RemoteProgressoPutBody: Encodable {
    let valor: String
    let complemento: String
}

final class ProgressoRemotoRepository {

    private let network = NetworkClient()
    private static let chave = "progresso_usuario"
    private static let path = "api/zRespondente/resposta/progresso_usuario"

    // Returns (modulo, sessao) from backend, or nil on failure
    func fetchProgress(token: String) async -> (modulo: Int, sessao: Int)? {
        do {
            let response = try await network.getWithAuth(
                Self.path,
                bearer: token,
                type: RemoteProgressoResponse.self
            )
            guard let modulo = Int(response.Valor),
                  let sessao = Int(response.Complemento),
                  modulo > 0 else { return nil }
            return (modulo, sessao)
        } catch {
            return nil
        }
    }

    // Saves progress only if (modulo, sessao) is ahead of current backend value
    func saveProgressIfAdvanced(token: String, modulo: Int, sessao: Int) async {
        // Load current remote progress first to avoid overwriting a higher value
        if let remote = await fetchProgress(token: token) {
            let isAhead = modulo > remote.modulo ||
                (modulo == remote.modulo && sessao > remote.sessao)
            guard isAhead else { return }
        }
        do {
            try await network.putWithAuth(
                Self.path,
                bearer: token,
                body: RemoteProgressoPutBody(valor: String(modulo), complemento: String(sessao))
            )
        } catch {
            // Silent failure — will sync on next opportunity
        }
    }
}
