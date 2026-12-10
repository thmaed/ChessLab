import Foundation
import Testing
@testable import ChessLab

/// Les médailles gagnées, lues dans les jours d'entraînement (2.8). Pendant Android : `MedalHistoryTest.kt`, mêmes cas.
@MainActor
struct MedalHistoryTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Zurich")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    /// `count` jours de suite à partir de `start`.
    private func run(from start: Date, count: Int) -> Set<String> {
        Set((0..<count).map { TrainingStreak.key(for: calendar.date(byAdding: .day, value: $0, to: start)!, calendar: calendar) })
    }

    @Test func noDaysNoMedal() {
        let history = MedalHistory.compute(days: [], now: date(2026, 12, 10), calendar: calendar)
        #expect(!history.hasAnyMedal)
        #expect(history.bestStreak == 0)
        #expect(history.totalDays == 0)
        #expect(history.currentStreak == 0)
        #expect(history.nextMedal == .bronze)
    }

    @Test func aStreakEarnsEveryTierItReachesDatedTheDayItReachesIt() {
        // 35 jours à partir du 1er novembre : bronze le 3, argent le 7, or le 30.
        let days = run(from: date(2026, 11, 1), count: 35)
        let history = MedalHistory.compute(days: days, now: date(2026, 12, 5), calendar: calendar)
        #expect(history.entry(for: .bronze).count == 1)
        #expect(history.entry(for: .silver).count == 1)
        #expect(history.entry(for: .gold).count == 1)
        #expect(history.entry(for: .platinum).count == 0)
        #expect(history.entry(for: .bronze).firstEarned.map { TrainingStreak.key(for: $0, calendar: calendar) } == "2026-11-03")
        #expect(history.entry(for: .silver).firstEarned.map { TrainingStreak.key(for: $0, calendar: calendar) } == "2026-11-07")
        #expect(history.entry(for: .gold).firstEarned.map { TrainingStreak.key(for: $0, calendar: calendar) } == "2026-11-30")
        #expect(history.bestStreak == 35)
        #expect(history.totalDays == 35)
        #expect(history.currentStreak == 35)
        #expect(history.nextMedal == .platinum)
    }

    /// Le cœur de la demande : une série BRISÉE ne retire pas la médaille, et une nouvelle série la redonne.
    @Test func aBrokenStreakKeepsItsMedalsAndANewOneEarnsThemAgain() {
        let days = run(from: date(2026, 9, 1), count: 8)        // bronze + argent
            .union(run(from: date(2026, 10, 1), count: 4))      // bronze
            .union(run(from: date(2026, 12, 9), count: 2))      // série en cours : 2 jours, rien
        let history = MedalHistory.compute(days: days, now: date(2026, 12, 10), calendar: calendar)
        #expect(history.entry(for: .bronze).count == 2)
        #expect(history.entry(for: .silver).count == 1)
        #expect(history.entry(for: .bronze).firstEarned.map { TrainingStreak.key(for: $0, calendar: calendar) } == "2026-09-03")
        #expect(history.bestStreak == 8)
        #expect(history.totalDays == 14)
        #expect(history.currentStreak == 2)
        #expect(history.hasAnyMedal)
        // La prochaine médaille suit la série EN COURS : le bronze, à regagner.
        #expect(history.nextMedal == .bronze)
    }

    @Test func aStreakAcrossTheNewYearAndAMonthEndIsOneStreak() {
        let days = run(from: date(2026, 12, 29), count: 7)      // 29/12 → 04/01
        let history = MedalHistory.compute(days: days, now: date(2027, 1, 4), calendar: calendar)
        #expect(history.bestStreak == 7)
        #expect(history.entry(for: .silver).firstEarned.map { TrainingStreak.key(for: $0, calendar: calendar) } == "2027-01-04")
    }

    @Test func anUnreadableKeyIsIgnored() {
        let days = run(from: date(2026, 12, 8), count: 3).union(["", "pas-une-date", "2026-13"])
        let history = MedalHistory.compute(days: days, now: date(2026, 12, 10), calendar: calendar)
        #expect(history.totalDays == 3)
        #expect(history.entry(for: .bronze).count == 1)
    }

    // MARK: Ce que l'écran montre

    @Test func theFirstTierNeverEarnedCarriesTheRingTheNextOnesAreLocked() {
        let days = run(from: date(2026, 12, 1), count: 10)      // bronze + argent, série en cours 10
        let history = MedalHistory.compute(days: days, now: date(2026, 12, 10), calendar: calendar)
        #expect(MedalsView.status(of: .bronze, in: history) == .earned)
        #expect(MedalsView.status(of: .silver, in: history) == .earned)
        #expect(MedalsView.status(of: .gold, in: history) == .next(progress: 10.0 / 30.0))
        #expect(MedalsView.status(of: .platinum, in: history) == .locked)
    }

    @Test func theCaptionSaysFirstMedalOnlyWhenNoneWasEverEarned() {
        #expect(StreakMedal.caption(forStreak: 1) == LocalizationController.string("Première médaille à %lld jours", 3))
        #expect(StreakMedal.caption(forStreak: 1, hasPastMedal: true)
            == LocalizationController.string("Prochaine médaille à %lld jours", 3))
    }

    // MARK: La fête, une seule fois

    @Test func aMilestoneIsCelebratedOnceAndOnlyOnATrainingDay() throws {
        let defaults = try #require(UserDefaults(suiteName: "MedalHistoryTests.\(UUID().uuidString)"))
        let today = date(2026, 12, 10)
        #expect(!MedalCelebration.shouldCelebrate(streak: 7, trainedToday: false, now: today, defaults: defaults))
        #expect(!MedalCelebration.shouldCelebrate(streak: 8, trainedToday: true, now: today, defaults: defaults))
        #expect(MedalCelebration.shouldCelebrate(streak: 7, trainedToday: true, now: today, defaults: defaults))
        #expect(!MedalCelebration.shouldCelebrate(streak: 7, trainedToday: true, now: today, defaults: defaults))
    }

    // MARK: Les jours sont gardés assez longtemps

    @Test func trainingDaysAreKeptWellBeyondAYear() throws {
        let defaults = try #require(UserDefaults(suiteName: "MedalHistoryTests.\(UUID().uuidString)"))
        let start = date(2024, 1, 1)
        for offset in 0..<800 {
            TrainingDays.markToday(now: Calendar.current.date(byAdding: .day, value: offset, to: start)!, defaults: defaults)
        }
        #expect(TrainingDays.all(defaults: defaults).count == 800)
    }
}
