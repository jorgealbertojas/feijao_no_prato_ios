// ScreenSectionView.swift
// Ports ScreenSection.kt — content delivery screen with paged dynamic content

import SwiftUI

struct ScreenSectionView: View {

    var navigate: (AppRoute) -> Void
    var dismiss: () -> Void
    var navigateHome: () -> Void = {}

    @StateObject private var viewModel = ScreenSectionViewModel()
    @EnvironmentObject private var gamificacaoViewModel: GamificacaoViewModel
    @State private var keyboardHeight: CGFloat = 0

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            switch viewModel.loadState {
            case .loading, .idle:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .error(let msg):
                VStack(spacing: 16) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary)
                    Text("Não foi possível carregar o conteúdo.")
                        .font(.system(size: 16))
                        .multilineTextAlignment(.center)
                    Text(msg)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Tentar novamente") { viewModel.load() }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.brandOrange)
                }
                .padding(32)

            case .loaded:
                contentView
            }
        }
        .navigationBarHidden(true)
        .onAppear { viewModel.load() }
        .onChange(of: viewModel.loadState) { state in
            guard case .loaded = state else { return }
            // Grant 10 IA credits when entering session 1 of modules 1–8 (once per module).
            gamificacaoViewModel.adicionarBonusIAAoEntrarSessao1(
                modulo: viewModel.moduloAtual,
                sessao: viewModel.sessaoAtual + 1  // convert to 1-based
            )
            // Edge case: user resumes at the last page of M8.S7 (saved index).
            if viewModel.isLastPage && viewModel.totalPages > 0 {
                gamificacaoViewModel.adicionarBonusIAAoConcluirSessao(
                    modulo: viewModel.moduloAtual,
                    sessao: viewModel.sessaoAtual + 1
                )
            }
        }
        .onChange(of: viewModel.currentPageIndex) { _ in
            let sessao = viewModel.sessaoAtual + 1  // 1-based
            let modulo = viewModel.moduloAtual
            // Grant 10 IA credits when the user navigates to the last page of M8.S7.
            if viewModel.isLastPage, viewModel.totalPages > 0 {
                gamificacaoViewModel.adicionarBonusIAAoConcluirSessao(modulo: modulo, sessao: sessao)
            }
            // Grant 30 feijões ([FOTOS]) at the penultimate page of Sessão 7 (any module).
            gamificacaoViewModel.adicionarFeijoesDoDesafio(
                modulo: modulo,
                sessao: sessao,
                paginaAtual: viewModel.currentPageIndex,
                totalDePaginas: viewModel.totalPages
            )
        }
        .alert("Parabéns!", isPresented: $viewModel.sessionConcluded) {
            Button("OK") { dismiss() }
        } message: {
            Text("Você concluiu esta sessão!")
        }
        .sheet(isPresented: $viewModel.showFeedback) {
            FeedbackSheet(
                isCorrect: viewModel.feedbackIsCorrect,
                feedbackText: viewModel.feedbackText,
                correctAnswer: viewModel.feedbackCorrectAnswer,
                onContinue: {
                    if let page = viewModel.currentPage,
                       let pergunta = page.itens?.first(where: { $0.tipo == "Pergunta" }) {
                        // Award [FIXANDO] points when answer is correct, mirroring Android ScreenSection.kt
                        if viewModel.feedbackIsCorrect, pergunta.personalizacao == "[FIXANDO]" {
                            let ref = "\(viewModel.sessaoAtual + 1)_\(viewModel.currentPageIndex)"
                            gamificacaoViewModel.adicionarPontos(
                                modulo_numero: String(viewModel.moduloAtual),
                                modulo: "0",
                                atividade: "[FIXANDO]",
                                referenciaUnica: ref
                            )
                        }
                        // Save readiness-to-change slider value ([SELECT_SLIDER_NUMBER] only).
                        if pergunta.personalizacao == "[SELECT_SLIDER_NUMBER]",
                           let selectedStr = viewModel.selectedOption,
                           let valor = Int(selectedStr) {
                            gamificacaoViewModel.salvarReadinessToChange(valor: valor)
                        }
                    }
                    viewModel.dismissFeedbackAndAdvance()
                }
            )
            .presentationDetents([.medium, .large])
        }
    }

    // MARK: - Content

    private var contentView: some View {
        VStack(spacing: 0) {

            // Header
            headerView

            // Module/Section label
            Text(viewModel.moduloLabel)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.secondary)
                .tracking(1.5)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.top, 8)

            // Scrollable page content + floating bottom bar overlay
            ZStack(alignment: .bottom) {
                ScrollViewReader { proxy in
                ScrollView {
                    if let page = viewModel.currentPage, let items = page.itens {
                        DynamicContentView(
                            items: items,
                            imageBaseURL: viewModel.imageBaseURL,
                            selectedOption: viewModel.selectedOption,
                            tempCorrectCount: viewModel.tempCorrectCount,
                            onOptionSelected: { viewModel.selectedOption = $0.isEmpty ? nil : $0 },
                            navigate: navigate,
                            onBotaoExtra: { personalizacao in
                                if personalizacao.contains("[OPEN_FEIRA") {
                                    // Extract everything between OPEN_FEIRA_ and ]
                                    // e.g. [OPEN_FEIRA_Cozinhando*Padaria em Casa] → "Cozinhando*Padaria em Casa"
                                    let raw = personalizacao
                                        .components(separatedBy: "OPEN_FEIRA_").dropFirst().first?
                                        .components(separatedBy: "]").first ?? ""

                                    // Split on * to get category and optional child item name
                                    // e.g. "Cozinhando*Padaria em Casa" → categoria="Cozinhando", itemName="Padaria em Casa"
                                    let parts = raw.components(separatedBy: "*")
                                    let categoria = parts[0].trimmingCharacters(in: .whitespaces)
                                    let itemName = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""

                                    guard !categoria.isEmpty,
                                          let url = Bundle.main.url(forResource: "resources_local", withExtension: "json"),
                                          let data = try? Data(contentsOf: url),
                                          let allItems = try? JSONDecoder().decode([ResourceItem].self, from: data) else {
                                        navigate(.resourcesFiltered(categoria: categoria))
                                        return
                                    }

                                    let categoryItems = allItems.filter {
                                        $0.categoria.trimmingCharacters(in: .whitespaces).lowercased()
                                        == categoria.lowercased()
                                    }

                                    if !itemName.isEmpty {
                                        // Try to find specific child item by name (Android: listOf(filho))
                                        for parent in categoryItems {
                                            if let child = parent.listArrayResourceItem.first(where: {
                                                $0.name.trimmingCharacters(in: .whitespaces).lowercased()
                                                == itemName.lowercased()
                                            }) {
                                                navigate(.resourceList(title: parent.categoria, items: [child]))
                                                return
                                            }
                                        }
                                        // Child not found in local JSON: show all items for the category
                                    }

                                    if !categoryItems.isEmpty {
                                        navigate(.resourceList(title: categoria, items: categoryItems))
                                    } else {
                                        navigate(.resourcesFiltered(categoria: categoria))
                                    }
                                } else if personalizacao.contains("[OPEN_IA]") {
                                    // Mirrors Android adicionarFeijoesDoDesafioAoAnexar:
                                    // grant desafio feijões early for photo-challenge modules (1, 2, 7) in Sessão 7.
                                    if viewModel.sessaoAtual + 1 == 7 {
                                        gamificacaoViewModel.adicionarFeijoesDoDesafioAoAnexar(
                                            modulo: viewModel.moduloAtual
                                        )
                                    }
                                    navigate(.food)
                                } else if personalizacao.contains("[OPEN_QUESTION2]") || personalizacao.contains("[OPEN_QUESTION]") {
                                    // Both [OPEN_QUESTION] and [OPEN_QUESTION2] open the food-frequency
                                    // questionnaire from a module section. In this context the questionnaire
                                    // must ALWAYS return to the caller (never advance to Introduction7).
                                    // [OPEN_QUESTION] = Android INTRODUCTION_6_2 (old data)
                                    // [OPEN_QUESTION2] = Android INTRODUCTION_6_2_NEW (new data)
                                    // posicao: módulo 5 → 1, módulo 8 → 2, outros → 1 por padrão
                                    let posicao = viewModel.moduloAtual == 8 ? 2 : 1
                                    navigate(.introduction6Questionnaire(posicao: posicao))
                                } else if personalizacao == "[OPEN_MENU]" {
                                    navigateHome()
                                } else if personalizacao == "[NEXT_SECTION]" {
                                    dismiss()
                                } else if personalizacao.hasPrefix("http") {
                                    if let url = URL(string: personalizacao) {
                                        UIApplication.shared.open(url)
                                    }
                                }
                            },
                            onGamificacao: { moduloNumero, atividade, refUnica in
                                let modulo = moduloNumero.isEmpty
                                    ? String(viewModel.moduloAtual)
                                    : moduloNumero
                                gamificacaoViewModel.adicionarPontos(
                                    modulo_numero: modulo,
                                    modulo: "0",
                                    atividade: atividade,
                                    referenciaUnica: refUnica
                                )
                            }
                        )
                    }
                    // Extra padding so last content is not hidden behind floating bar
                    Spacer().frame(height: 88)
                    // Scroll anchor: when keyboard opens, proxy scrolls here so the
                    // text input at the bottom of the page is visible above the keyboard.
                    Color.clear.frame(height: 1).id("input_anchor")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onChange(of: keyboardHeight) { height in
                    if height > 0 {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo("input_anchor", anchor: .bottom)
                        }
                    }
                }
                } // ScrollViewReader

                // Bottom navigation — hidden while keyboard is open so it
                // doesn't cover the text input. User dismisses keyboard first, then confirms.
                if keyboardHeight == 0 {
                    bottomBar
                }
            }
            .padding(.bottom, keyboardHeight)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { n in
                if let frame = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
                    withAnimation(.easeOut(duration: 0.25)) { keyboardHeight = frame.height }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                withAnimation(.easeOut(duration: 0.25)) { keyboardHeight = 0 }
            }
        }
        // Disable SwiftUI's automatic keyboard avoidance — we handle it manually above
        // so the floating bottom bar stays correctly positioned above the keyboard.
        .ignoresSafeArea(.keyboard)
    }

    // MARK: - Header (X button + progress bar)

    private var headerView: some View {
        VStack(spacing: 6) {
            HStack {
                Button(action: dismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(.primary)
                }
                .buttonStyle(.plain)
                .padding(.leading, 16)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(red: 0.957, green: 0.910, blue: 0.882)) // neutral_new #F4E8E1
                            .frame(height: 12)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color(red: 0.122, green: 0.757, blue: 0.420)) // green_200 #1fc16b
                            .frame(width: geo.size.width * CGFloat(viewModel.progress), height: 12)
                            .animation(.easeInOut(duration: 0.3), value: viewModel.progress)
                    }
                }
                .frame(height: 12)
                .padding(.horizontal, 12)
            }
            .frame(height: 44)
            .padding(.top, 8)
        }
    }

    // MARK: - Bottom bar (prev/next/CONFIRMAR/SEGUIR)

    private var bottomBar: some View {
        HStack(spacing: 12) {

            if viewModel.prevVisible {
                Button(action: { viewModel.goPrev() }) {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Color.brandOrange)
                        .frame(width: 48, height: 48)
                        .background(Color(.systemBackground))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.brandOrange, lineWidth: 2))
                }
                .buttonStyle(.plain)
            }

            if viewModel.nextVisible {
                let desc = viewModel.nextDescricao.uppercased()
                let isConfirmar = desc == "CONFIRMAR"
                let isSeguir = desc.contains("SELECT_DOUBLE")
                let isProximo = desc == "PRÓXIMO"
                // Android: "Próximo" always shows circle arrow icon, never text
                let label = isSeguir ? "SEGUIR" : (isConfirmar ? "CONFIRMAR" : desc)
                let confirmarDisabled = (isConfirmar || isSeguir) && viewModel.selectedOption == nil

                if isProximo {
                    Spacer()
                    Button(action: { viewModel.goNext() }) {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 48, height: 48)
                            .background(Color.brandOrange)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(action: {
                        if isConfirmar {
                            viewModel.confirmarResposta()
                        } else {
                            viewModel.goNext()
                        }
                    }) {
                        Text(label)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background((confirmarDisabled) ? Color.brandOrange.opacity(0.4) : Color.brandOrange)
                            .cornerRadius(50)
                    }
                    .disabled(confirmarDisabled)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            LinearGradient(
                colors: [
                    Color(.systemBackground).opacity(0),
                    Color(.systemBackground).opacity(0.85),
                    Color(.systemBackground)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

// MARK: - FeedbackSheet

private struct FeedbackSheet: View {
    let isCorrect: Bool
    let feedbackText: String
    let correctAnswer: String
    let onContinue: () -> Void

    private var accentColor: Color { isCorrect ? Color(red: 0.18, green: 0.6, blue: 0.25) : Color(red: 0.72, green: 0.22, blue: 0.18) }

    private var parsedFeedback: AttributedString {
        // Android uses *text* for bold; convert single-asterisk markers to **text** for SwiftUI markdown bold
        let converted = feedbackText.replacingOccurrences(
            of: #"\*([^*\n]+)\*"#,
            with: "**$1**",
            options: .regularExpression
        )
        return (try? AttributedString(markdown: converted)) ?? AttributedString(feedbackText)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 20)

                // Icon + title row
                HStack(spacing: 12) {
                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 32))
                        .foregroundColor(accentColor)

                    Text(isCorrect ? "CORRETO" : "INCORRETO")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(accentColor)
                }

                Spacer().frame(height: 8)

                // Subtitle
                Text(isCorrect ? "Parabéns! Acertou em cheio." : "Ops! Não é essa a resposta.")
                    .font(.system(size: 15))
                    .foregroundColor(accentColor)

                Spacer().frame(height: 12)

                // Feedback body with bold markdown support
                Text(parsedFeedback)
                    .font(.system(size: 15))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                // Correct answer (only when wrong)
                if !isCorrect && !correctAnswer.isEmpty {
                    Spacer().frame(height: 12)
                    Text("Resposta correta é:")
                        .font(.system(size: 15))
                        .foregroundColor(.primary)
                    Text(correctAnswer)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.primary)
                }

                Spacer().frame(height: 24)

                Button(action: onContinue) {
                    Text("CONTINUAR")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(accentColor)
                        .cornerRadius(50)
                }

                Spacer().frame(height: 16)
            }
            .padding(.horizontal, 24)
        }
        .background(Color(.systemBackground))
    }
}
