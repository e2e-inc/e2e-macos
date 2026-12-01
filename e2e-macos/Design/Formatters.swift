import Foundation
import SwiftUI

enum Formatters {
    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func chatListStamp(_ date: Date, now: Date = .now) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return time(date) }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day, days < 7 {
            return date.formatted(.dateTime.weekday(.wide))
        }
        return date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year(.twoDigits))
    }

    static func daySeparator(_ date: Date, now: Date = .now) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day, days < 7 {
            return date.formatted(.dateTime.weekday(.wide))
        }
        if calendar.isDate(date, equalTo: now, toGranularity: .year) {
            return date.formatted(.dateTime.weekday(.abbreviated).day().month(.wide))
        }
        return date.formatted(date: .long, time: .omitted)
    }

    static func lastSeen(_ date: Date, now: Date = .now) -> String {
        let calendar = Calendar.current
        if now.timeIntervalSince(date) < 60 { return "last seen just now" }
        if calendar.isDateInToday(date) { return "last seen today at \(time(date))" }
        if calendar.isDateInYesterday(date) { return "last seen yesterday at \(time(date))" }
        return "last seen \(date.formatted(.dateTime.day().month(.abbreviated))) at \(time(date))"
    }

    static func relative(_ date: Date, now: Date = .now) -> String {
        let interval = now.timeIntervalSince(date)
        if interval < 60 { return "Just now" }
        if interval < 3600 { return "\(Int(interval / 60)) minutes ago" }
        if Calendar.current.isDateInToday(date) { return "Today, \(time(date))" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday, \(time(date))" }
        return "\(date.formatted(.dateTime.day().month(.wide))), \(time(date))"
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, secs) }
        return String(format: "%d:%02d", minutes, secs)
    }

    static func callDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        if total < 60 { return "\(total) sec" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes) min" }
        return "\(minutes / 60) hr \(minutes % 60) min"
    }

    static func compactNumber(_ value: Int) -> String {
        value.formatted(.number.notation(.compactName))
    }
}

enum RichText {
    /// Converts WhatsApp-style markup (*bold*, _italic_, ~strike~, ```mono```) into an AttributedString and detects links.
    static func make(_ source: String, highlight: String? = nil) -> AttributedString {
        var result = AttributedString()
        var index = source.startIndex
        let markers: [Character] = ["*", "_", "~", "`"]

        func isBoundary(_ i: String.Index) -> Bool {
            i == source.startIndex || source[source.index(before: i)].isWhitespace || source[source.index(before: i)].isPunctuation
        }

        while index < source.endIndex {
            let char = source[index]
            if markers.contains(char), isBoundary(index) {
                let afterMarker = source.index(after: index)
                if afterMarker < source.endIndex, !source[afterMarker].isWhitespace,
                   let close = source[afterMarker...].firstIndex(of: char), close > afterMarker,
                   !source[source.index(before: close)].isWhitespace,
                   !source[afterMarker..<close].contains("\n") {
                    var piece = AttributedString(String(source[afterMarker..<close]))
                    switch char {
                    case "*": piece.inlinePresentationIntent = .stronglyEmphasized
                    case "_": piece.inlinePresentationIntent = .emphasized
                    case "~": piece.inlinePresentationIntent = .strikethrough
                    default: piece.inlinePresentationIntent = .code
                    }
                    result.append(piece)
                    index = source.index(after: close)
                    continue
                }
            }
            result.append(AttributedString(String(char)))
            index = source.index(after: index)
        }

        addLinks(to: &result)
        if let highlight, !highlight.isEmpty {
            addHighlight(highlight, to: &result)
        }
        return result
    }

    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue | NSTextCheckingResult.CheckingType.phoneNumber.rawValue)

    private static func addLinks(to string: inout AttributedString) {
        let plain = String(string.characters)
        guard let detector else { return }
        let nsRange = NSRange(plain.startIndex..., in: plain)
        for match in detector.matches(in: plain, range: nsRange) {
            guard let range = Range(match.range, in: plain),
                  let lower = AttributedString.Index(range.lowerBound, within: string),
                  let upper = AttributedString.Index(range.upperBound, within: string) else { continue }
            if let url = match.url {
                string[lower..<upper].link = url
            } else if let phone = match.phoneNumber, let url = URL(string: "tel:\(phone.filter { !$0.isWhitespace })") {
                string[lower..<upper].link = url
            }
            string[lower..<upper].underlineStyle = .single
        }
    }

    private static func addHighlight(_ query: String, to string: inout AttributedString) {
        var searchRange = string.startIndex..<string.endIndex
        while let found = string[searchRange].range(of: query, options: .caseInsensitive) {
            string[found].backgroundColor = Theme.accent.opacity(0.45)
            searchRange = found.upperBound..<string.endIndex
        }
    }
}
