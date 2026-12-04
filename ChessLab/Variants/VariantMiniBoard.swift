import SwiftUI

/// Le mini-plateau d'une tuile du hub Variantes : la VRAIE position de départ de la variante, en petit, avec son
/// signe distinctif qui vit doucement — les quatre cases du centre qui battent (Roi de la colline), la rangée d'arrivée
/// (Course des rois), le souffle d'une capture (Atomique), la pièce qui retombe (Crazyhouse), le canard qui rebondit…
/// On comprend la variante avant de lire son nom. « Réduire les animations » : une image fixe.
///
/// Prototype du 04/12/2026. Même pièces (`chessnut_*`) et même encre que ``ModeFilm``.
struct VariantMiniBoard: View {
    let fen: String
    let variantID: String
    let tint: Color
    var side: CGFloat = 84

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Cell { let col: Int; let row: Int; let asset: String? }   // asset nil = mur
    private let cells: [Cell]
    private let blackKing: (col: Int, row: Int)?

    init(fen: String, variantID: String, tint: Color, side: CGFloat = 84) {
        self.fen = fen
        self.variantID = variantID
        self.tint = tint
        self.side = side
        var parsed: [Cell] = []
        var king: (Int, Int)?
        let placement = fen.split(separator: " ").first.map(String.init) ?? ""
        for (row, rank) in placement.split(separator: "/").enumerated() {
            var col = 0
            for ch in rank {
                if let n = ch.wholeNumberValue { col += n; continue }
                if ch == "W" {
                    parsed.append(Cell(col: col, row: row, asset: nil))
                } else if ch.isLetter {
                    let white = ch.isUppercase
                    parsed.append(Cell(col: col, row: row, asset: "chessnut_\(white ? "w" : "b")\(ch.uppercased())"))
                    if ch == "k" { king = (col, row) }
                }
                col += 1
            }
        }
        cells = parsed
        blackKing = king
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 10, paused: reduceMotion)) { context in
            let seconds = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { gc, size in
                draw(&gc, size: size, seconds: seconds)
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side * 0.09, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: side * 0.09, style: .continuous).strokeBorder(tint.lightened(by: 0.38).opacity(0.35), lineWidth: 1))
        .accessibilityHidden(true)
    }

    // MARK: Dessin

    private func draw(_ gc: inout GraphicsContext, size: CGSize, seconds: Double) {
        let cell = size.width / 8
        let ink = tint.lightened(by: 0.38)
        let pulse = reduceMotion ? 0.8 : 0.5 + 0.5 * sin(seconds * 2 * .pi / 1.8)
        func rect(_ col: Double, _ row: Double, _ span: Double = 1) -> CGRect {
            CGRect(x: col * cell, y: row * cell, width: span * cell, height: span * cell)
        }

        // Le damier.
        for row in 0..<8 {
            for col in 0..<8 {
                gc.fill(Path(rect(Double(col), Double(row))), with: .color(ink.opacity((row + col) % 2 == 0 ? 0.20 : 0.08)))
            }
        }

        // Ce qui est dessous les pièces.
        switch variantID {
        case "kingofthehill":
            for (c, r) in [(3, 3), (4, 3), (3, 4), (4, 4)] {
                gc.fill(Path(rect(Double(c), Double(r))), with: .color(ink.opacity(0.18 + 0.34 * pulse)))
            }
        case "racingkings":
            for col in 0..<8 {
                gc.fill(Path(rect(Double(col), 0)), with: .color(ink.opacity((col % 2 == 0 ? 0.20 : 0.04) + 0.22 * pulse)))
            }
        case "3check":
            if let king = blackKing {
                gc.fill(Path(rect(Double(king.col), Double(king.row))), with: .color(ink.opacity(0.15 + 0.40 * pulse)))
            }
        default: break
        }

        // Les murs : des blocs pleins.
        for wall in cells where wall.asset == nil {
            gc.fill(Path(roundedRect: rect(Double(wall.col), Double(wall.row)).insetBy(dx: cell * 0.06, dy: cell * 0.06), cornerRadius: cell * 0.18),
                    with: .color(ink.opacity(0.85)))
        }
        if variantID == "barricades-random" || variantID == "randombarricades" || variantID.contains("random") {
            let alt = Int(seconds / 1.6) % 2 == 0
            for (c, r) in (alt ? [(1, 3), (5, 4), (3, 2)] : [(6, 3), (2, 4), (4, 5)]) {
                gc.fill(Path(roundedRect: rect(Double(c), Double(r)).insetBy(dx: cell * 0.06, dy: cell * 0.06), cornerRadius: cell * 0.18),
                        with: .color(ink.opacity(0.85)))
            }
        }

        // Les pièces.
        for piece in cells {
            guard let asset = piece.asset else { continue }
            let cellRect = rect(Double(piece.col), Double(piece.row))
            if side >= 110 {
                // Assez grand pour reconnaître les pièces : les vraies.
                gc.draw(Image(asset), in: cellRect.insetBy(dx: -cell * 0.04, dy: -cell * 0.04))
            } else {
                // Petit : une carte de la position. Une pastille par pièce, plus grosse pour les pièces lourdes —
                // la densité de Horde et l'équilibre du départ se lisent d'un coup d'œil, sans bruit.
                let white = asset.contains("_w")
                let kind = asset.last ?? "P"
                let radius: CGFloat = kind == "P" ? 0.24 : (kind == "N" || kind == "B" ? 0.31 : 0.37) * 1.0
                let disc = CGRect(x: cellRect.midX - cell * radius, y: cellRect.midY - cell * radius, width: cell * radius * 2, height: cell * radius * 2)
                gc.fill(Path(ellipseIn: disc), with: .color(white ? Color.white.opacity(0.94) : Color(white: 0.07).opacity(0.92)))
                if !white { gc.stroke(Path(ellipseIn: disc), with: .color(ink.opacity(0.55)), lineWidth: 0.6) }
            }
        }

        // Ce qui est PAR-DESSUS : le signe vivant de la variante.
        let phase = (seconds / 3.2).truncatingRemainder(dividingBy: 1)
        switch variantID {
        case "atomic":
            // Le souffle d'une capture : un disque qui grandit au centre et s'éteint.
            let grow = min(1, phase / 0.7)
            let radius = cell * (0.4 + 2.6 * grow)
            let fade = phase < 0.7 ? 1 - grow * 0.7 : max(0, 1 - (phase - 0.7) / 0.3) * 0.3
            let disc = CGRect(x: 4 * cell - radius, y: 4 * cell - radius, width: radius * 2, height: radius * 2)
            gc.fill(Path(ellipseIn: disc), with: .color(ink.opacity(0.55 * fade)))
        case "crazyhouse":
            // Une pièce capturée retombe sur le plateau.
            let fall = min(1, phase / 0.55)
            let y = -1.0 + 4.0 * fall * fall
            let alpha = phase < 0.85 ? 1.0 : max(0, 1 - (phase - 0.85) / 0.15)
            gc.opacity = alpha
            gc.draw(Image("chessnut_wN"), in: rect(4, y).insetBy(dx: -cell * 0.04, dy: -cell * 0.04))
            gc.opacity = 1
        case "stolenmove":
            drawSymbol("bolt.fill", in: &gc, rect: rect(3.2, 3.2, 1.6), color: .white.opacity(0.35 + 0.6 * pulse))
        case "duck":
            let bounce = reduceMotion ? 0 : abs(sin(seconds * 2 * .pi / 1.4)) * cell * 0.5
            var shifted = rect(3, 3, 2)
            shifted.origin.y -= bounce
            drawSymbol("bird.fill", in: &gc, rect: shifted, color: Color(red: 0.99, green: 0.84, blue: 0.25))
        default: break
        }
    }

    private func drawSymbol(_ name: String, in gc: inout GraphicsContext, rect: CGRect, color: Color) {
        var resolved = gc.resolve(Image(systemName: name))
        resolved.shading = .color(color)
        gc.draw(resolved, in: rect)
    }
}
