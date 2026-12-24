import Foundation

/// What each puppy wears today, and how many days it has been around. See `WardrobeSpecs.md`.
enum PuppyCloset {
    static var days: Int { Int(string("puppyDays")) ?? 0 }
    private static var today: String { day(Date()) }

    /// Call when the switcher opens: the first time of a day counts, and returns what that day unlocks.
    static func countToday() -> [Wardrobe.Item] {
        let today = today
        guard string("puppyLastDay") != today else { return [] }
        let day = days + 1
        Preferences.set("puppyDays", String(day), false)
        Preferences.set("puppyLastDay", today, false)
        // everything the first day brings was there from the start
        return day == 1 || Pet.isCat ? [] : Wardrobe.shared.items.filter { $0.day == day }
    }

    /// The cat has everything from the start. The puppy and the seal grow into their special items.
    static func isUnlocked(_ day: Int) -> Bool { Pet.isCat || day <= max(1, days) }

    static func holiday(onLeft: Bool) -> Wardrobe.Holiday? {
        guard string("puppyHolidays") == "true", let holiday = Wardrobe.shared.holiday(on: today) else { return nil }
        return string("puppyHolidaySkipped" + side(onLeft)) == skipMark(holiday) ? nil : holiday
    }

    /// From 11 in the evening to 5 in the morning. The night belongs to the day it started on.
    static func night(_ date: Date = Date()) -> String? {
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= 23 ? day(date) : hour < 5 ? day(date.addingTimeInterval(-6 * 3600)) : nil
    }

    static func isInPajamas(onLeft: Bool) -> Bool {
        guard string("puppyNights") == "true", holiday(onLeft: onLeft) == nil, let night = night() else { return false }
        return string("puppyNightSkipped" + side(onLeft)) != night
    }

    static func outfit(onLeft: Bool) -> [String] {
        let chosen = string("puppyOutfit" + side(onLeft)).split(separator: ",").map(String.init).filter { id in Wardrobe.shared.item(id).map { isUnlocked($0.day) } ?? false }
        guard let items = holiday(onLeft: onLeft)?.items ?? (isInPajamas(onLeft: onLeft) ? Wardrobe.shared.pajamas : nil) else { return chosen }
        return items + chosen.filter { Wardrobe.shared.item($0)?.slot == .fur }
    }

    /// Puts it on, or takes it off when it was on.
    static func toggle(_ ids: [String], onLeft: Bool) { save(Wardrobe.shared.toggling(ids, in: outfit(onLeft: onLeft)), onLeft: onLeft) }

    static func wear(_ id: String, onLeft: Bool) {
        if !outfit(onLeft: onLeft).contains(id) { toggle([id], onLeft: onLeft) }
    }

    /// The slots whose item the user moved to the other side.
    static func turned(onLeft: Bool) -> Set<Wardrobe.Slot> { Set(string("puppyTurned" + side(onLeft)).split(separator: ",").compactMap { Wardrobe.Slot(rawValue: String($0)) }) }

    static func turn(_ slot: Wardrobe.Slot, onLeft: Bool) {
        let slots = turned(onLeft: onLeft).symmetricDifference([slot])
        Preferences.set("puppyTurned" + side(onLeft), slots.map { $0.rawValue }.sorted().joined(separator: ","))
    }

    static let longestName = 20

    static func name(onLeft: Bool) -> String { string(nameKey(onLeft)).trimmingCharacters(in: .whitespacesAndNewlines) }

    static func rename(_ name: String, onLeft: Bool) { Preferences.set(nameKey(onLeft), String(name.prefix(longestName))) }

    private static func nameKey(_ onLeft: Bool) -> String { Pet.current.rawValue + "Name" + side(onLeft) }

    static func takeAllOff(onLeft: Bool) { save([], onLeft: onLeft) }

    /// A choice made on a holiday or at night is kept: that puppy no longer dresses up by itself until the next one.
    private static func save(_ outfit: [String], onLeft: Bool) {
        if let holiday = holiday(onLeft: onLeft) { Preferences.set("puppyHolidaySkipped" + side(onLeft), skipMark(holiday)) }
        else if isInPajamas(onLeft: onLeft) { Preferences.set("puppyNightSkipped" + side(onLeft), night()!) }
        Preferences.set("puppyOutfit" + side(onLeft), outfit.joined(separator: ","))
    }

    private static func skipMark(_ holiday: Wardrobe.Holiday) -> String { holiday.id + "-" + today.prefix(4) }

    private static func side(_ onLeft: Bool) -> String { onLeft ? "Left" : "Right" }

    private static func string(_ key: String) -> String { UserDefaults.standard.string(forKey: key) ?? "" }

    static func day(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
}

extension Pet {
    /// Changes whenever the bare animal has to be drawn anew: the seal's fur turns gray as it grows up.
    static var look: String { current == .seal ? "seal \(Wardrobe.shared.sealStage(PuppyCloset.days))" : current.rawValue }
}
