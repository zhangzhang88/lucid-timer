import Foundation

public enum DurationParser {
    /// Parses natural-language and clock-style duration strings into seconds.
    /// A dotted value follows Lucid's convention: "1.2" means 1 minute 02 seconds.
    public static func parse(_ rawInput: String) -> TimeInterval? {
        let input = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return nil }

        if input.contains(":") && !input.contains(where: { $0.isLetter }) {
            return parseColonFormat(input)
        }

        if let dotted = parseDottedClockFormat(input) {
            return dotted
        }

        // Whole numbers without units are interpreted as minutes.
        if input.allSatisfy({ $0.isNumber }),
           let minutes = Int(input), minutes > 0 {
            return TimeInterval(minutes * 60)
        }

        let normalized = input.lowercased().replacingOccurrences(of: ",", with: " ")
        let pattern = #"([+-]?\d+(?:\.\d+)?)\s*([a-z]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }

        let fullRange = NSRange(normalized.startIndex..<normalized.endIndex, in: normalized)
        let matches = regex.matches(in: normalized, range: fullRange)
        guard !matches.isEmpty else { return nil }

        var consumed: [Range<String.Index>] = []
        var total: TimeInterval = 0

        for match in matches {
            guard
                let whole = Range(match.range, in: normalized),
                let numberRange = Range(match.range(at: 1), in: normalized),
                let unitRange = Range(match.range(at: 2), in: normalized),
                let value = Double(normalized[numberRange]),
                value >= 0,
                value.isFinite,
                let multiplier = unitMultiplier(for: String(normalized[unitRange]))
            else { return nil }

            total += value * multiplier
            consumed.append(whole)
        }

        var remainder = normalized
        for range in consumed.reversed() {
            remainder.removeSubrange(range)
        }
        let extra = remainder.split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .filter { $0 != "and" }

        guard extra.isEmpty, total > 0 else { return nil }
        return total
    }

    private static func parseDottedClockFormat(_ input: String) -> TimeInterval? {
        let parts = input.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2,
              !parts[0].isEmpty,
              (1...2).contains(parts[1].count),
              parts.allSatisfy({ $0.allSatisfy(\.isNumber) }),
              let minutes = Int(parts[0]),
              let seconds = Int(parts[1]),
              seconds < 60 else {
            return nil
        }

        let total = minutes * 60 + seconds
        return total > 0 ? TimeInterval(total) : nil
    }

    private static func parseColonFormat(_ input: String) -> TimeInterval? {
        let parts = input.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2 || parts.count == 3 else { return nil }
        let values = parts.compactMap { Double($0) }
        guard values.count == parts.count,
              values.allSatisfy({ $0 >= 0 && $0.isFinite }) else { return nil }

        let total: TimeInterval
        if values.count == 2 {
            guard values[1] < 60 else { return nil }
            total = values[0] * 60 + values[1]
        } else {
            guard values[1] < 60, values[2] < 60 else { return nil }
            total = values[0] * 3600 + values[1] * 60 + values[2]
        }
        return total > 0 ? total : nil
    }

    private static func unitMultiplier(for unit: String) -> TimeInterval? {
        switch unit {
        case "s", "sec", "secs", "second", "seconds": return 1
        case "m", "min", "mins", "minute", "minutes": return 60
        case "h", "hr", "hrs", "hour", "hours": return 3600
        default: return nil
        }
    }

    public static func formatClock(_ remaining: TimeInterval) -> String {
        let seconds = max(0, Int(ceil(remaining)))
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let remainder = seconds % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, remainder)
            : String(format: "%02d:%02d", minutes, remainder)
    }

    public static func formatElapsedClock(_ elapsed: TimeInterval) -> String {
        let seconds = max(0, Int(floor(elapsed)))
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let remainder = seconds % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, remainder)
            : String(format: "%02d:%02d", minutes, remainder)
    }

    public static func formatDurationLabel(_ duration: TimeInterval) -> String {
        let total = max(1, Int(duration.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        var parts: [String] = []
        if hours > 0 { parts.append("\(hours) hr") }
        if minutes > 0 { parts.append("\(minutes) min") }
        if seconds > 0 || parts.isEmpty { parts.append("\(seconds) sec") }
        return parts.joined(separator: " ")
    }
}
