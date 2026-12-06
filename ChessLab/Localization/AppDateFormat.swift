import Foundation

/// Les dates, dans la langue ET le calendrier de l'APP (arabe, 06/12/2026).
///
/// `Date.formatted(…)` lit la locale et le calendrier du SYSTÈME : un iPhone réglé en arabe d'Arabie saoudite (`ar_SA`)
/// affichait « 24 جمادى الآخرة 1448 هـ » (calendrier hégirien) et des chiffres indo-arabes, alors que l'app écrit
/// partout les chiffres occidentaux et le calendrier grégorien. Ces fonctions passent par ``AppSettings/locale``.
extension Date {
    /// Pendant de `formatted(date:time:)`.
    @MainActor func appFormatted(date: Date.FormatStyle.DateStyle = .omitted, time: Date.FormatStyle.TimeStyle = .omitted) -> String {
        let locale = AppSettings.shared.locale
        return formatted(Date.FormatStyle(date: date, time: time, locale: locale, calendar: Self.appCalendar(locale)))
    }

    /// Pendant de `formatted(_ style:)` pour un style composé (`.dateTime.day().month()`).
    @MainActor func appFormatted(_ style: Date.FormatStyle) -> String {
        let locale = AppSettings.shared.locale
        var style = style
        style.locale = locale
        style.calendar = Self.appCalendar(locale)
        return formatted(style)
    }

    static func appCalendar(_ locale: Locale) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar
    }
}
