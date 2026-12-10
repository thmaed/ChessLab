import SwiftUI

/// Feuille « pleine page » sur iPad, y compris sous iPadOS 17 (cible abaissée à 17.4, 10/12/2026).
///
/// `presentationSizing(.page)` n'existe qu'à partir d'iOS 18. Sans lui, une feuille d'iPad garde sa taille par défaut
/// (~540×620) : le scanner y perd la précision de son recadrage et l'éditeur de position cache son bouton de validation
/// sous le pli. Sous iOS 17, sur iPad, on présente donc en plein écran ; ces deux feuilles portent un bouton « Annuler »,
/// le geste de fermeture par glissement n'est donc pas la seule sortie. Sur iPhone, une feuille ordinaire dans tous les cas.
extension View {
    func pageSheet<Sheet: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Sheet) -> some View {
        modifier(PageSheetModifier(isPresented: isPresented, sheetContent: content))
    }

    /// `presentationSizing(.page)` quand le système le connaît, rien sinon (feuille à sa taille par défaut).
    @ViewBuilder func pagePresentationSizing() -> some View {
        if #available(iOS 18, *) { presentationSizing(.page) } else { self }
    }
}

private struct PageSheetModifier<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let sheetContent: () -> Sheet

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.sheet(isPresented: $isPresented) { sheetContent().presentationSizing(.page) }
        } else if UIDevice.current.userInterfaceIdiom == .pad {
            content.fullScreenCover(isPresented: $isPresented, content: sheetContent)
        } else {
            content.sheet(isPresented: $isPresented, content: sheetContent)
        }
    }
}
