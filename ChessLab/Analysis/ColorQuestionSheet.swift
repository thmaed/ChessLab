import SwiftUI

/// La question posée UNE fois, après l'analyse d'une partie importée : de quel côté jouiez-vous ? (01/12/2026)
/// Sans la réponse, ses erreurs ne peuvent pas devenir des exercices.
struct ColorQuestion: Identifiable, Equatable {
    var id: String { key }
    let key: String
    let whiteName: String
    let blackName: String
}

struct ColorQuestionSheet: View {
    let question: ColorQuestion
    /// `nil` : ni l'un ni l'autre. `rememberName` : le pseudo à retenir, s'il est coché.
    let onAnswer: (PlayerIdentity.Choice, _ rememberName: String?) -> Void
    @State private var remember = true

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Qui étiez-vous dans cette partie ?")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Pour transformer vos erreurs en exercices, ChessLab doit savoir de quel côté vous jouiez.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            sideButton(.white, name: question.whiteName, label: "Je jouais les Blancs", fill: .white)
            sideButton(.black, name: question.blackName, label: "Je jouais les Noirs", fill: .black)
            Toggle(isOn: $remember) {
                Text("Retenir le pseudo choisi pour les prochaines parties")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            .tint(Theme.accent)
            .accessibilityIdentifier("colorQuestionRemember")
            Button("Ce n'est pas moi") { onAnswer(.neither, nil) }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("colorQuestionNeither")
        }
        .padding(22)
        .background(Theme.surface.ignoresSafeArea())
    }

    private func sideButton(_ choice: PlayerIdentity.Choice, name: String, label: LocalizedStringKey, fill: Color) -> some View {
        Button {
            onAnswer(choice, remember && !name.isEmpty ? name : nil)
        } label: {
            HStack(spacing: 14) {
                Circle().fill(fill).frame(width: 22, height: 22)
                    .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1))
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.headline).foregroundStyle(Theme.textPrimary)
                    if !name.isEmpty {
                        Text(verbatim: name).font(.subheadline).foregroundStyle(Theme.textSecondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.footnote.weight(.bold)).foregroundStyle(Theme.textTertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(Theme.surfaceElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier(choice == .white ? "colorQuestionWhite" : "colorQuestionBlack")
    }
}
