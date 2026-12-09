import Foundation

public enum UsageFormat {
    /// 950 → "950", 12_300 → "12.3K", 4_560_000 → "4.56M", 1_200_000_000 → "1.2B".
    public static func tokens(_ count: Int) -> String {
        let value = Double(count)
        switch abs(value) {
        case 1_000_000_000...: return compact(value / 1_000_000_000) + "B"
        case 1_000_000...: return compact(value / 1_000_000) + "M"
        case 1_000...: return compact(value / 1_000) + "K"
        default: return String(count)
        }
    }

    public static func cost(_ dollars: Double) -> String {
        dollars.formatted(.currency(code: "USD").precision(.fractionLength(2)).locale(Locale(identifier: "en_US")))
    }

    /// One decimal below 10% so small changes stay visible: 0.016 → "1.6%", 0.42 → "42%".
    public static func percent(_ ratio: Double) -> String {
        let value = ratio * 100
        guard value < 10 else { return "\(Int(value.rounded()))%" }
        return value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en_US"))) + "%"
    }

    /// 8_000s → "2시간 13분", 300s → "5분".
    public static func duration(_ interval: TimeInterval) -> String {
        let totalMinutes = max(Int(interval / 60), 0)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return hours > 0 ? "\(hours)시간 \(minutes)분" : "\(minutes)분"
    }

    /// 20s → "방금", 300s → "5분 전", 7_200s → "2시간 전".
    public static func ago(_ interval: TimeInterval) -> String {
        let minutes = Int(max(interval, 0) / 60)
        if minutes < 1 { return "방금" }
        if minutes < 60 { return "\(minutes)분 전" }
        return "\(minutes / 60)시간 전"
    }

    private static func compact(_ value: Double) -> String {
        let digits = value >= 100 ? 0 : (value >= 10 ? 1 : 2)
        let formatted = value.formatted(.number.precision(.fractionLength(0...digits)).locale(Locale(identifier: "en_US")))
        return formatted.replacingOccurrences(of: ",", with: "")
    }
}
