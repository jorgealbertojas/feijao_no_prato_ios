// Introduction1View.swift
// 4 screens: welcome → nutrition → balloon x2
// Mirrors ScreenIntroduction_1.kt (screens 3 and 6 removed per product update)

import SwiftUI

struct Introduction1View: View {

    let initialScreen: Int
    var navigate: (AppRoute) -> Void

    @State private var screenNumber: Int

    private let totalScreens = 4

    init(initialScreen: Int = 1, navigate: @escaping (AppRoute) -> Void) {
        self.initialScreen = initialScreen
        self.navigate = navigate
        _screenNumber = State(initialValue: initialScreen)
    }

    var body: some View {
        IntroductionBackground {
            VStack(spacing: 0) {
                ScrollView {
                    screenContent
                        .padding(.horizontal, 16)
                        .padding(.vertical, 24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                footerCard
            }
        }
        .navigationBarHidden(true)
    }

    // MARK: - Screen content

    @ViewBuilder
    private var screenContent: some View {
        switch screenNumber {
        case 1:
            VStack(spacing: 24) {
                // Android uses R.drawable.introduction_app (200dp) = feijão colorido
                Image("icon_logo")
                    .resizable().scaledToFit()
                    .frame(width: 200, height: 200)
                    .padding(.top, 30)
                Text("Boas vindas ao\nFeijão no Prato!")
                    .font(.system(size: 28, weight: .bold))
                    .multilineTextAlignment(.center)
                    .foregroundColor(Color(red: 0.231, green: 0.231, blue: 0.231))
                    .lineSpacing(8)
                Text("Transforme sua alimentação com o Guia Alimentar para a População Brasileira.")
                    .font(.system(size: 18))
                    .multilineTextAlignment(.center)
                    .foregroundColor(Color(red: 0.231, green: 0.231, blue: 0.231))
                    .lineSpacing(6)
            }

        case 2:
            // Android: Introduction_1_2 shows R.drawable.parabens_atitude (305×250dp)
            // text goes into the footer card (title + subTitle), not here
            VStack {
                Spacer().frame(height: 50)
                Image("parabens_atitude")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 305, height: 250)
            }

        case 3:
            // Android: Introduction_1_4 — speech balloon card + icon_c3 character (300dp)
            VStack(spacing: 0) {
                // Speech balloon: content VStack with background card + triangle tail
                VStack(spacing: 6) {
                    Text("Oi, prazer,\neu sou o Feijuca!")
                        .font(.system(size: 28, weight: .bold))
                        .multilineTextAlignment(.center)
                        // Android primary_200 = #9E472E
                        .foregroundColor(Color(red: 0.620, green: 0.278, blue: 0.180))
                        .lineSpacing(4)
                    Text("É sempre bom ter uma\ncompanhia na trilha.")
                        .font(.system(size: 18))
                        .multilineTextAlignment(.center)
                        .foregroundColor(.black)
                        .lineSpacing(4)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 32)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
                )

                // Triangle tail centered pointing down
                TriangleDown()
                    .fill(Color.white)
                    .frame(width: 32, height: 18)

                Spacer().frame(height: 16)

                Image("icon_c3")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 240, height: 240)
            }
            .padding(.horizontal, 4)

        case 4:
            // Android: Introduction_1_55 — speech balloon card, same layout as case 3
            VStack(spacing: 0) {
                VStack(spacing: 10) {
                    Text("Provavelmente eu já te acompanho muitos dias à mesa. Pode ser preto, branco, marrom, vermelho…")
                        .font(.system(size: 18))
                        .multilineTextAlignment(.center)
                        .foregroundColor(.black)
                        .lineSpacing(4)
                    Text("O que importa é\nFeijão no Prato!")
                        .font(.system(size: 24, weight: .bold))
                        .multilineTextAlignment(.center)
                        .foregroundColor(Color(red: 0.2, green: 0.2, blue: 0.2))
                        .lineSpacing(4)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 32)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color.white)
                        .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
                )

                TriangleDown()
                    .fill(Color.white)
                    .frame(width: 32, height: 18)

                Spacer().frame(height: 16)

                Image("icon_c3")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 240, height: 240)
            }
            .padding(.horizontal, 4)

        default:
            EmptyView()
        }
    }

    // MARK: - Footer

    @ViewBuilder
    private var footerCard: some View {
        switch screenNumber {
        case 1:
            IntroductionFooterCard {
                // Android shows "Vamos começar?" as title in the footer card
                Text("Vamos começar?")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Color(red: 0.231, green: 0.231, blue: 0.231))
                    .padding(.bottom, 8)

                Button {
                    screenNumber = 2
                } label: {
                    Text("COMEÇAR")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.brandOrange)
                        .cornerRadius(12)
                }

                IntroductionNavRow(total: totalScreens, current: screenNumber, showArrows: false, onBack: goBack, onNext: goNext)
            }

        case 2:
            IntroductionFooterCard {
                Text(boldText("Mudar de hábitos não é fácil, mas vamos te ajudar.\n\nSerá uma jornada com **seções educativas diárias** que irão transformar sua alimentação. Sem contar calorias, sem dietas da moda e sem metas impossíveis.\n\nE você terá um amigo nessa viagem…"))
                    .font(.system(size: 18))
                    .multilineTextAlignment(.center)
                    .foregroundColor(Color(red: 0.231, green: 0.231, blue: 0.231))
                    .lineSpacing(6)
                    .padding(.bottom, 12)
                IntroductionNavRow(total: totalScreens, current: screenNumber, onBack: goBack, onNext: goNext)
            }

        case 3, 4:
            IntroductionFooterCard(isTransparent: true) {
                IntroductionNavRow(total: totalScreens, current: screenNumber, onBack: goBack, onNext: goNext)
            }

        default:
            EmptyView()
        }
    }

    // MARK: - Navigation

    private func goBack() {
        if screenNumber > 1 { screenNumber -= 1 }
    }

    private func goNext() {
        if screenNumber < totalScreens {
            screenNumber += 1
        } else {
            navigate(.introduction2(screen: 1))
        }
    }
}

#Preview {
    Introduction1View(navigate: { _ in })
}
