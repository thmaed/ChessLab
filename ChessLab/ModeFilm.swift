import SwiftUI
import UIKit

/// Le petit film d'une grande tuile de l'accueil (01/12/2026), à la place du motif en filigrane : ce que le mode fait,
/// en quatre secondes qui reviennent. Jouer : un pion avance sous la flèche du coup. Puzzles : un cavalier saute vers
/// la case qui gagne. Ouvertures : un arbre de coups pousse. Analyser : la courbe d'évaluation se dessine, avec le
/// beau coup et la gaffe. Pendant Android : `ModeFilm.kt`.
///
/// Dessiné dans une grille de 112 × 94, mise à l'échelle de la largeur donnée. « Réduire les animations » : une image
/// fixe, celle où tout est visible.
enum ModeFilmKind { case play, puzzles, openings, analysis }

struct ModeFilm: View {
    let kind: ModeFilmKind
    /// La teinte du mode ; le film la prend éclaircie.
    let tint: Color
    var width: CGFloat = 92

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let period = 3.6
    private static let designSize = CGSize(width: 112, height: 94)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion)) { context in
            let seconds = context.date.timeIntervalSinceReferenceDate
            Canvas { gc, size in
                let scale = size.width / Self.designSize.width
                gc.scaleBy(x: scale, y: scale)
                let ink = tint.lightened(by: 0.38)
                let phase = (seconds / Self.period).truncatingRemainder(dividingBy: 1)
                Self.draw(kind, in: &gc, ink: ink, seconds: reduceMotion ? 0 : seconds, phase: phase, still: reduceMotion)
            }
        }
        .frame(width: width, height: width * Self.designSize.height / Self.designSize.width)
        .accessibilityHidden(true)
    }

    // MARK: Chronologie

    private static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    /// 0 avant `a`, 1 après `b`, doucement entre les deux.
    private static func ease(_ p: Double, _ a: Double, _ b: Double) -> Double {
        let x = clamp((p - a) / (b - a))
        return x * x * (3 - 2 * x)
    }
    /// L'apparition puis la disparition d'un élément « qui pousse » (bulle, étoile).
    private static func pop(_ p: Double) -> Double { ease(p, 0.30, 0.42) * (1 - ease(p, 0.86, 0.96)) }
    /// Là où en est le film, `seconds` d'AVANCE (la première image n'est pas un écran vide) ; immobile : l'image où tout se voit.
    private static func at(_ phase: Double, ahead seconds: Double, still: Bool) -> Double {
        still ? 0.6 : (phase + seconds / period).truncatingRemainder(dividingBy: 1)
    }
    private static func shifted(_ p: Double, by delay: Double) -> Double {
        var q = (p - delay / period).truncatingRemainder(dividingBy: 1)
        if q < 0 { q += 1 }
        return q
    }
    /// Un trait qui se dessine, tient, puis s'efface par où il a commencé.
    private static func trim(_ p: Double, delay: Double = 0) -> (from: Double, to: Double) {
        let q = shifted(p, by: delay)
        return (ease(q, 0.84, 1), ease(q, 0, 0.35))
    }
    /// Une valeur qui suit des images clés `(instant, x, y)`, en douceur.
    private static func keyframes(_ p: Double, _ keys: [(Double, Double, Double)]) -> CGPoint {
        for index in 1..<keys.count where p <= keys[index].0 {
            let (t0, x0, y0) = keys[index - 1]
            let (t1, x1, y1) = keys[index]
            let e = t1 > t0 ? ease(p, t0, t1) : 1
            return CGPoint(x: x0 + (x1 - x0) * e, y: y0 + (y1 - y0) * e)
        }
        return CGPoint(x: keys[keys.count - 1].1, y: keys[keys.count - 1].2)
    }

    // MARK: Dessin

    private static func board(_ gc: inout GraphicsContext, ink: Color) {
        for row in 0..<3 {
            for col in 0..<3 {
                let rect = CGRect(x: CGFloat(col) * 28, y: CGFloat(row) * 28, width: 28, height: 28)
                gc.fill(Path(rect), with: .color(ink.opacity((row + col) % 2 == 0 ? 0.22 : 0.09)))
            }
        }
    }

    private static func target(_ gc: inout GraphicsContext, ink: Color, col: Int, row: Int, seconds: Double) {
        let pulse = 0.65 + 0.35 * cos(seconds * 2 * .pi / 1.8)
        gc.fill(Path(CGRect(x: CGFloat(col) * 28, y: CGFloat(row) * 28, width: 28, height: 28)), with: .color(ink.opacity(0.5 * pulse)))
    }

    private static func marching(_ seconds: Double) -> CGFloat { CGFloat(-seconds * 18 / 1.1) }

    private static func draw(_ kind: ModeFilmKind, in gc: inout GraphicsContext, ink: Color, seconds: Double, phase: Double, still: Bool) {
        switch kind {
        case .play: drawPlay(&gc, ink: ink, seconds: seconds, phase: phase, still: still)
        case .puzzles: drawPuzzles(&gc, ink: ink, seconds: seconds, phase: phase, still: still)
        case .openings: drawOpenings(&gc, ink: ink, phase: phase, still: still)
        case .analysis: drawAnalysis(&gc, ink: ink, phase: phase, still: still)
        }
    }

    private static func drawPlay(_ gc: inout GraphicsContext, ink: Color, seconds: Double, phase: Double, still: Bool) {
        let p = at(phase, ahead: 1.4, still: still)
        gc.translateBy(x: 14, y: 5)
        gc.translateBy(x: 42, y: 42); gc.rotate(by: .degrees(-5)); gc.translateBy(x: -42, y: -42)
        board(&gc, ink: ink)
        target(&gc, ink: ink, col: 1, row: 0, seconds: seconds)
        var trail = Path(); trail.move(to: CGPoint(x: 42, y: 54)); trail.addLine(to: CGPoint(x: 42, y: 16))
        gc.stroke(trail, with: .color(ink), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, dash: [4, 5], dashPhase: marching(seconds)))
        let lift = -56 * (ease(p, 0.12, 0.36) - ease(p, 0.82, 0.94))
        gc.draw(Image("chessnut_wP"), in: CGRect(x: 28, y: 56 + lift, width: 28, height: 28))
    }

    private static func drawPuzzles(_ gc: inout GraphicsContext, ink: Color, seconds: Double, phase: Double, still: Bool) {
        let p = at(phase, ahead: 1.6, still: still)
        gc.translateBy(x: 14, y: 5)
        board(&gc, ink: ink)
        target(&gc, ink: ink, col: 2, row: 1, seconds: seconds)
        var path = Path()
        path.move(to: CGPoint(x: 14, y: 70)); path.addLine(to: CGPoint(x: 70, y: 70)); path.addLine(to: CGPoint(x: 70, y: 42))
        gc.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round, dash: [4, 5], dashPhase: marching(seconds)))
        let hop = keyframes(p, [(0, 0, 0), (0.12, 0, 0), (0.28, 28, -40), (0.40, 56, -28), (0.82, 56, -28), (0.94, 0, 0), (1, 0, 0)])
        gc.draw(Image("chessnut_wN"), in: CGRect(x: hop.x, y: 56 + hop.y, width: 28, height: 28))
        // L'étincelle sur la case gagnante.
        let sparkle = pop(shifted(at(phase, ahead: 1.9, still: still), by: 0.2))
        if sparkle > 0.01 {
            var star = Path()
            let c = CGPoint(x: 80, y: 33)
            let pts: [(CGFloat, CGFloat)] = [(0, -9), (2.6, -2.6), (9, 0), (2.6, 2.6), (0, 9), (-2.6, 2.6), (-9, 0), (-2.6, -2.6)]
            for (i, pt) in pts.enumerated() {
                let point = CGPoint(x: c.x + pt.0 * sparkle, y: c.y + pt.1 * sparkle)
                if i == 0 { star.move(to: point) } else { star.addLine(to: point) }
            }
            star.closeSubpath()
            gc.fill(star, with: .color(.white))
        }
    }

    private static func drawOpenings(_ gc: inout GraphicsContext, ink: Color, phase: Double, still: Bool) {
        let p = at(phase, ahead: 1.5, still: still)
        gc.translateBy(x: 8, y: 5)   // un peu plus bas que la maquette : un dessin ne sort pas de son cadre
        let curves: [(Path, Double)] = [
            (curve(10, 47, 28, 47, 30, 22, 48, 22), 0), (line(10, 47, 48, 47), 0.12), (curve(10, 47, 28, 47, 30, 72, 48, 72), 0.24),
            (curve(52, 22, 66, 22, 68, 10, 84, 10), 0.45), (curve(52, 22, 66, 22, 68, 34, 84, 34), 0.55),
        ]
        for (path, delay) in curves {
            let t = trim(p, delay: delay)
            if t.to > t.from {
                gc.stroke(path.trimmedPath(from: t.from, to: t.to), with: .color(ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
        }
        let nodes: [(CGFloat, CGFloat, CGFloat, Double)] = [(10, 47, 6, 1), (50, 22, 4.6, 1), (50, 47, 4.6, 0.6), (50, 72, 4.6, 0.6), (87, 10, 4, 0.85), (87, 34, 4, 0.85)]
        for node in nodes {
            gc.fill(Path(ellipseIn: CGRect(x: node.0 - node.2, y: node.1 - node.2, width: node.2 * 2, height: node.2 * 2)), with: .color(ink.opacity(node.3)))
        }
        let labels: [(String, CGFloat, CGFloat, Double)] = [("e4", 4, 66, 1), ("e5", 40, 14, 1), ("c5", 42, 86, 0.8), ("Cf3", 78, 6, 1), ("Fc4", 76, 52, 1)]
        for label in labels {
            gc.draw(Text(verbatim: label.0).font(.system(size: 9.5, weight: .semibold)).foregroundColor(ink.opacity(label.3)),
                    at: CGPoint(x: label.1, y: label.2), anchor: .bottomLeading)
        }
        bubble(&gc, "12", center: CGPoint(x: 92, y: 68), radius: 11, text: Color(red: 0.17, green: 0.37, blue: 0.75), scale: pop(at(phase, ahead: 1.9, still: still)))
    }

    private static func drawAnalysis(_ gc: inout GraphicsContext, ink: Color, phase: Double, still: Bool) {
        let p = at(phase, ahead: 1.5, still: still)
        let points: [CGPoint] = [(0, 62), (14, 58), (28, 52), (40, 55), (56, 26), (68, 30), (82, 78), (96, 72), (112, 76)].map { CGPoint(x: $0.0, y: $0.1) }
        var curve = Path(); curve.move(to: points[0]); points.dropFirst().forEach { curve.addLine(to: $0) }
        var area = curve
        area.addLine(to: CGPoint(x: 112, y: 94)); area.addLine(to: CGPoint(x: 0, y: 94)); area.closeSubpath()
        var base = Path(); base.move(to: CGPoint(x: 0, y: 52)); base.addLine(to: CGPoint(x: 112, y: 52))
        gc.stroke(base, with: .color(ink.opacity(0.35)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 4]))
        gc.fill(area, with: .linearGradient(Gradient(colors: [ink.opacity(0.45), ink.opacity(0)]), startPoint: CGPoint(x: 0, y: 26), endPoint: CGPoint(x: 0, y: 94)))
        let t = trim(p)
        if t.to > t.from {
            gc.stroke(curve.trimmedPath(from: t.from, to: t.to), with: .color(ink), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
        }
        let good = pop(at(phase, ahead: 1.9, still: still))
        let bad = pop(shifted(at(phase, ahead: 1.9, still: still), by: 0.1))
        tag(&gc, "!!", dot: points[4], box: CGRect(x: 42, y: 2, width: 28, height: 15), text: Color(red: 0.11, green: 0.56, blue: 0.29), scale: good)
        tag(&gc, "??", dot: points[6], box: CGRect(x: 68, y: 58, width: 28, height: 15), text: Color(red: 0.85, green: 0.22, blue: 0.18), scale: bad)
    }

    // MARK: Pièces de dessin

    private static func curve(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x3: CGFloat, _ y3: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x0, y: y0))
        path.addCurve(to: CGPoint(x: x3, y: y3), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
        return path
    }

    private static func line(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x0, y: y0)); path.addLine(to: CGPoint(x: x1, y: y1))
        return path
    }

    /// Une pastille blanche qui pousse, avec son texte.
    private static func bubble(_ gc: inout GraphicsContext, _ label: String, center: CGPoint, radius: CGFloat, text: Color, scale: Double) {
        guard scale > 0.01 else { return }
        var inner = gc
        inner.translateBy(x: center.x, y: center.y); inner.scaleBy(x: scale, y: scale); inner.translateBy(x: -center.x, y: -center.y)
        inner.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(.white))
        inner.draw(Text(verbatim: label).font(.system(size: 12, weight: .bold)).foregroundColor(text), at: center, anchor: .center)
    }

    /// Un point sur la courbe et son étiquette (« !! », « ?? »), qui poussent ensemble.
    private static func tag(_ gc: inout GraphicsContext, _ label: String, dot: CGPoint, box: CGRect, text: Color, scale: Double) {
        guard scale > 0.01 else { return }
        var inner = gc
        let center = CGPoint(x: box.midX, y: box.midY)
        inner.translateBy(x: center.x, y: center.y); inner.scaleBy(x: scale, y: scale); inner.translateBy(x: -center.x, y: -center.y)
        inner.fill(Path(ellipseIn: CGRect(x: dot.x - 4.5, y: dot.y - 4.5, width: 9, height: 9)), with: .color(.white))
        inner.fill(Path(roundedRect: box, cornerRadius: 7.5), with: .color(.white))
        inner.draw(Text(verbatim: label).font(.system(size: 10.5, weight: .bold)).foregroundColor(text), at: center, anchor: .center)
    }
}

extension Color {
    /// Cette couleur mêlée de blanc : `fraction` 0 = elle-même, 1 = blanc.
    func lightened(by fraction: Double) -> Color {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        guard UIColor(self).getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return self }
        let f = CGFloat(fraction)
        return Color(red: Double(red + (1 - red) * f), green: Double(green + (1 - green) * f), blue: Double(blue + (1 - blue) * f), opacity: Double(alpha))
    }
}
