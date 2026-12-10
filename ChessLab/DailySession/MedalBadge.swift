import SwiftUI

/// La médaille DESSINÉE (2.8) : un disque à deux tons, deux pans de ruban, et le nombre de jours gravé au centre — on la
/// reconnaît sans se fier à la couleur. Trois états : obtenue (pleine), prochaine (contour + anneau qui se remplit, comme
/// celui de la séance du jour), à venir (contour). Pendant Android : `MedalBadge` (Compose), mêmes proportions (64 × 76).
struct MedalBadge: View {
    enum Status: Equatable {
        case earned
        /// `progress` de 0 à 1 : la part du palier déjà faite par la série en cours.
        case next(progress: Double)
        case locked
    }

    let medal: StreakMedal
    var status: Status = .earned
    /// Largeur ; la hauteur suit (76/64).
    var size: CGFloat = 64

    var body: some View {
        let u = size / 64
        ZStack(alignment: .top) {
            if status == .earned {
                MedalRibbon().fill(medal.rim)
                Circle().fill(medal.rim).frame(width: 56 * u, height: 56 * u).offset(y: 2 * u)
                Circle().fill(medal.face).frame(width: 44 * u, height: 44 * u).offset(y: 8 * u)
            } else {
                Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: max(1.5, 2 * u))
                    .frame(width: 56 * u, height: 56 * u).offset(y: 2 * u)
                if case let .next(progress) = status {
                    Circle().trim(from: 0, to: min(1, max(0, progress)))
                        .stroke(medal.face, style: StrokeStyle(lineWidth: max(2, 3 * u), lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 54 * u, height: 54 * u).offset(y: 3 * u)
                }
            }
            // Le nombre de jours : illisible en très petit (ligne de l'accueil), où la forme suffit.
            if size >= 26 {
                Text(verbatim: "\(medal.days)")
                    .font(.system(size: (medal.days >= 100 ? 15 : 20) * u, weight: .heavy, design: .rounded))
                    .foregroundStyle(status == .earned ? medal.ink : Color.white.opacity(0.6))
                    .frame(width: 56 * u, height: 56 * u).offset(y: 2 * u)
            }
        }
        .frame(width: size, height: size * 76 / 64, alignment: .top)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: status == .earned
            ? medal.name : medal.name + ", " + LocalizationController.string("Pas encore obtenue")))
    }
}

/// Les deux pans du ruban, sous le disque (dessinés dans un repère 64 × 76).
private struct MedalRibbon: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 64, sy = rect.height / 76
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        path.addLines([point(20, 44), point(13, 75), point(24, 67), point(32, 75), point(32, 44)])
        path.closeSubpath()
        path.addLines([point(44, 44), point(51, 75), point(40, 67), point(32, 75), point(32, 44)])
        path.closeSubpath()
        return path
    }
}
