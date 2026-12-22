// AppNavigation.swift
// Root navigation — mirrors Navigation.kt + AppRoutes.kt

import SwiftUI

enum AppRoute: Hashable {
    // Auth
    case start
    case email
    case verify(email: String)
    case register

    // Intro
    case introduction1(screen: Int)
    case introduction2(screen: Int)
    case introduction3(screen: Int)
    case introduction4(screen: Int)
    case introduction5(screen: Int)
    case introduction6(screen: Int)
    // Android INTRODUCTION_6_2_NEW: questionnaire that returns to the calling screen after confirm
    // posicao: 0 = intro, 1 = módulo 5, 2 = módulo 8
    case introduction6Questionnaire(posicao: Int)
    case introduction7(screen: Int)

    // Main tabs
    case home
    case profile
    case progress
    case resources
    case food

    // Module / section
    case screenModule
    case screenSection
    case moduleDetail(id: Int)

    // Gamification
    case gamificacao

    // AI Food
    case takePhoto
    case howItWorksCard
    case mealAnalysis
    case confirmPhotoFromGallery
    case attachFood
    case history

    // Resources / Feira
    case resourceList(title: String, items: [ResourceItem])
    case resourceDetail(item: ResourceItem, isAvailable: Bool)
    // Direct Feira navigation from module content (mirrors Android ?categoriaFiltro= param)
    case resourcesFiltered(categoria: String)

    // Profile text pages
    case profileText(title: String)

    // Web
    case webView(url: String)
}

struct AppNavigation: View {

    @EnvironmentObject var appDependencies: AppDependencies
    @State private var path: NavigationPath
    @State private var mainTabSelection = 0
    @StateObject private var iaFoodViewModel = IaFoodViewModel()
    @StateObject private var gamificacaoViewModel = GamificacaoViewModel()

    // Start at home if the user already has a saved token (mirrors Android startDestination logic)
    init() {
        let authPrefs = AuthPreferences()
        if authPrefs.isLoggedIn, authPrefs.token != nil {
            var initial = NavigationPath()
            initial.append(AppRoute.home)
            _path = State(initialValue: initial)
        } else {
            _path = State(initialValue: NavigationPath())
        }
    }

    // Replace current route — mirrors NavController.navigateReplacing
    private func navigateReplacing(_ route: AppRoute) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }

    // Navigate to home — mirrors Android popUpTo(HOME) { inclusive = true } + navigate(HOME)
    // Clears the entire navigation stack and pushes .home, then resets tab to Início (index 0).
    // Works from any depth, including the intro flow where path.count == 1.
    private func navigateToHome() {
        path.removeLast(path.count)
        path.append(AppRoute.home)
        mainTabSelection = 0
    }

    private func makeAuthViewModel() -> AuthViewModel {
        AuthViewModel(
            authRepository: appDependencies.authRepository,
            appPreferences: appDependencies.appPreferences
        )
    }

    var body: some View {
        NavigationStack(path: $path) {
            // Start at the login/splash screen
            LoginStartView(navigate: { route in
                path.append(route)
            })
            .navigationDestination(for: AppRoute.self) { route in
                destination(for: route)
            }
        }
        .onAppear {
            gamificacaoViewModel.setup(repository: appDependencies.gamificacaoRepository)
            // Wire GamificacaoViewModel.deduzirQuantidadeIA as the IA credit callback so
            // the server is updated and pontuacao.quantidadeIA reflects the real count.
            iaFoodViewModel.onCreditConsumed = { [weak gamificacaoViewModel] in
                gamificacaoViewModel?.deduzirQuantidadeIA()
            }
        }
    }

    @ViewBuilder
    private func destination(for route: AppRoute) -> some View {
        switch route {
        case .start:
            LoginStartView(navigate: { path.append($0) })
        case .email:
            EmailInputView(
                navigate: { path.append($0) },
                dismiss: { path.removeLast() },
                viewModel: makeAuthViewModel()
            )
        case .verify(let email):
            CodeVerificationView(
                email: email,
                onSuccess: { route in
                    path.removeLast(path.count)
                    path.append(route)
                },
                dismiss: { path.removeLast() },
                isRegisterFlow: false,
                viewModel: makeAuthViewModel()
            )
        case .register:
            ScreenRegisterView(
                navigate: { route in
                    path.removeLast(path.count)
                    path.append(route)
                },
                dismiss: { path.removeLast() },
                viewModel: makeAuthViewModel()
            )
        case .introduction1(let n):
            Introduction1View(initialScreen: n, navigate: navigateReplacing)
        case .introduction2(let n):
            Introduction2View(initialScreen: n, navigate: navigateReplacing)
        case .introduction3(let n):
            Introduction3View(initialScreen: n, navigate: navigateReplacing)
        case .introduction4(let n):
            Introduction4View(initialScreen: n, navigate: navigateReplacing)
        case .introduction5(let n):
            Introduction5View(initialScreen: n, navigate: navigateReplacing)
        case .introduction6(let n):
            Introduction6View(initialScreen: n, navigate: navigateReplacing)
                .environmentObject(gamificacaoViewModel)
        case .introduction6Questionnaire(let posicao):
            // Android INTRODUCTION_6_2_NEW: questionnaire that returns to caller after confirm.
            // Uses a dedicated wrapper type so SwiftUI never reuses a cached Introduction6View
            // from the intro onboarding flow (same Swift type → same NavigationStack cache slot).
            // Navigation back is handled by @Environment(\.dismiss) inside Intro6QuestionnaireView,
            // so no explicit dismiss closure is needed here.
            Introduction6QuestionnaireDestination(
                posicao: posicao,
                navigate: navigateReplacing
            )
            .environmentObject(gamificacaoViewModel)
        case .introduction7(let n):
            Introduction7View(initialScreen: n, navigate: { route in
                if case .home = route {
                    navigateToHome()
                } else {
                    navigateReplacing(route)
                }
            })
        case .home, .profile, .progress, .resources:
            MainTabView(
                navigate: { path.append($0) },
                onLogout: { path.removeLast(path.count) },
                selectedTab: $mainTabSelection
            )
            .environmentObject(iaFoodViewModel)
            .environmentObject(gamificacaoViewModel)
        case .screenModule:
            ScreenModuleView(
                navigate: { path.append($0) },
                dismiss: { path.removeLast() }
            )
        case .screenSection:
            ScreenSectionView(
                navigate: { path.append($0) },
                dismiss: { path.removeLast() },
                navigateHome: navigateToHome
            )
            .environmentObject(gamificacaoViewModel)
        case .moduleDetail:
            ModuleDetailView(dismiss: { path.removeLast() })
        case .gamificacao:
            GamificacaoView(dismiss: { path.removeLast() })
        case .takePhoto, .food:
            IaFoodView(navigate: { path.append($0) }, dismiss: { path.removeLast() })
                .environmentObject(iaFoodViewModel)
        case .confirmPhotoFromGallery:
            ConfirmPhotoView(navigate: { path.append($0) }, dismiss: { path.removeLast() })
                .environmentObject(iaFoodViewModel)
                .environmentObject(gamificacaoViewModel)
                .environmentObject(appDependencies)
        case .mealAnalysis:
            // Home FAB → go back to MainTabView (same as Android [OPEN_MENU]: popUpTo HOME)
            MealAnalysisView(navigate: { path.append($0) }, dismiss: navigateToHome)
                .environmentObject(iaFoodViewModel)
        case .howItWorksCard:
            HowItWorksView(dismiss: { path.removeLast() })
        case .attachFood:
            IaFoodView(navigate: { path.append($0) }, dismiss: { path.removeLast() })
                .environmentObject(iaFoodViewModel)
        case .history:
            HistoricoFeijoesView(dismiss: { path.removeLast() })
                .environmentObject(gamificacaoViewModel)
        case .resourcesFiltered(let categoria):
            // Android mirrors: when a category is given, skip the main Feira screen and go
            // directly to the first matching item's list (ResourcesScreen LaunchedEffect).
            ResourcesFilteredRouter(
                categoria: categoria,
                navigate: { path.append($0) },
                dismiss: { path.removeLast() }
            )
            .environmentObject(gamificacaoViewModel)
            .environmentObject(appDependencies)
        case .resourceList(let title, let items):
            ResourceListView(
                title: title,
                items: items,
                navigate: { path.append($0) },
                dismiss: { path.removeLast() }
            )
            .environmentObject(gamificacaoViewModel)
            .environmentObject(appDependencies)
        case .resourceDetail(let item, let isAvailable):
            ResourceDetailView(
                item: item,
                isAvailable: isAvailable,
                dismiss: { path.removeLast() },
                navigate: { path.append($0) }
            )
            .environmentObject(gamificacaoViewModel)
            .environmentObject(appDependencies)
        case .profileText(let title):
            ProfileTextView(title: title, dismiss: { path.removeLast() })
        case .webView(let url):
            WebViewScreen(url: url)
        }
    }
}

// A distinct view type wrapping Introduction6View for the mid-module questionnaire flow.
// SwiftUI's NavigationStack caches destination views by type; using a separate type here
// prevents the runtime from reusing an Introduction6View instance created during the intro
// onboarding flow (which would have isQuestionnaire=false).
// Navigation back is handled by @Environment(\.dismiss) inside Introduction6View, so no
// explicit dismiss closure is needed.
private struct Introduction6QuestionnaireDestination: View {
    let posicao: Int
    let navigate: (AppRoute) -> Void

    var body: some View {
        Introduction6View(
            initialScreen: 2,
            navigate: navigate,
            posicao: posicao,
            isQuestionnaire: true
        )
    }
}

// MARK: - ResourcesFilteredRouter
// Android mirrors ResourcesScreen LaunchedEffect: when a category is given, skip the main
// Feira screen and go directly to the first matching item's list.
private struct ResourcesFilteredRouter: View {
    let categoria: String
    let navigate: (AppRoute) -> Void
    let dismiss: () -> Void

    @EnvironmentObject var gamificacaoViewModel: GamificacaoViewModel
    @EnvironmentObject var appDependencies: AppDependencies

    private var resolvedView: AnyView {
        if !categoria.isEmpty,
           let url = Bundle.main.url(forResource: "resources_local", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let items = try? JSONDecoder().decode([ResourceItem].self, from: data),
           let item = items.first(where: {
               $0.categoria.trimmingCharacters(in: .whitespaces).lowercased()
               == categoria.trimmingCharacters(in: .whitespaces).lowercased()
           }) {
            return AnyView(
                ResourceListView(
                    title: item.categoria,
                    items: item.listArrayResourceItem,
                    navigate: navigate,
                    dismiss: dismiss
                )
            )
        }
        return AnyView(
            ResourcesView(navigate: navigate, dismiss: dismiss)
        )
    }

    var body: some View {
        resolvedView
            .environmentObject(gamificacaoViewModel)
            .environmentObject(appDependencies)
    }
}
