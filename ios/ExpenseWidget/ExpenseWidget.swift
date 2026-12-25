import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Design Tokens (Aligned with DESIGN.md: Refined Obsidian & Emerald Finance)

private enum WidgetPalette {
    static let canvas          = Color(hex: 0x090B0E) // OLED obsidian canvas
    static let surface         = Color(hex: 0x13171F) // Ledger card surface
    static let surfaceElevated = Color(hex: 0x1B212C) // Progress track & control surface
    static let border          = Color(hex: 0x2B3444) // Hairline card border
    static let divider         = Color(hex: 0x222938) // Internal separator

    // Brand & Semantic Status (all verified >= 5.53:1 WCAG AA on canvas & surface)
    static let primary         = Color(hex: 0x22C55E) // Solid primary fill
    static let onPrimary       = Color(hex: 0x05140E) // Ink on solid primary fill (8.28:1)
    static let emerald         = Color(hex: 0x34D399) // Under-budget & brand ink (9.34:1)
    static let steelBlue       = Color(hex: 0x60A5FA) // BCA Statement cycle accent (7.06:1)
    static let warning         = Color(hex: 0xFBBF24) // Caution >= 80% & alerts (10.75:1)
    static let error           = Color(hex: 0xF87171) // Over budget (6.49:1)

    // Text Hierarchy (zero .tertiary / .quaternary opacity failures)
    static let textPrimary     = Color(hex: 0xF4F7FA) // 16.69:1 on surface
    static let textSecondary   = Color(hex: 0x9BA7BA) // 7.38:1 on surface
    static let textMuted       = Color(hex: 0x8B98AD) // 6.15:1 on surface, 6.75:1 on canvas
}

private extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}

// MARK: - Cached Formatters (Memory-safe for WidgetKit)

private enum WidgetFormatters {
    static let rupiah: NumberFormatter = {
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        fmt.groupingSeparator = "."
        fmt.groupingSize = 3
        return fmt
    }()

    static let shortDate: DateFormatter = {
        let fmt = DateFormatter()
        fmt.dateFormat = "EEE, d MMM"
        fmt.locale = Locale(identifier: "en_US")
        return fmt
    }()

    static let time24h: DateFormatter = {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        return fmt
    }()
}

// MARK: - Models

struct BudgetPeriod: Codable {
    let budget: Int
    let realSpent: Int
    let totalSpent: Int
    let remaining: Int
    let percentUsed: Int
    let isOverBudget: Bool
    let cycleLabel: String?

    enum CodingKeys: String, CodingKey {
        case budget, realSpent, totalSpent, remaining, percentUsed, isOverBudget, cycleLabel
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        func decodeInt(forKey key: CodingKeys) -> Int? {
            if let val = try? container.decode(Int.self, forKey: key) {
                return val
            }
            if let val = try? container.decode(Double.self, forKey: key) {
                return Int(val)
            }
            if let str = try? container.decode(String.self, forKey: key), let val = Double(str) {
                return Int(val)
            }
            return nil
        }

        let decodedReal = decodeInt(forKey: .realSpent) ?? 0
        self.budget = decodeInt(forKey: .budget) ?? 0
        self.realSpent = decodedReal
        self.totalSpent = decodeInt(forKey: .totalSpent) ?? decodedReal
        self.remaining = decodeInt(forKey: .remaining) ?? 0
        self.percentUsed = decodeInt(forKey: .percentUsed) ?? 0
        self.isOverBudget = (try? container.decode(Bool.self, forKey: .isOverBudget)) ?? false
        self.cycleLabel = try? container.decode(String.self, forKey: .cycleLabel)
    }

    init(
        budget: Int,
        realSpent: Int,
        totalSpent: Int? = nil,
        remaining: Int,
        percentUsed: Int,
        isOverBudget: Bool,
        cycleLabel: String? = nil
    ) {
        self.budget = budget
        self.realSpent = realSpent
        self.totalSpent = totalSpent ?? realSpent
        self.remaining = remaining
        self.percentUsed = percentUsed
        self.isOverBudget = isOverBudget
        self.cycleLabel = cycleLabel
    }
}

struct BudgetSummary: Codable {
    let week: BudgetPeriod
    let month: BudgetPeriod
    let creditCard: BudgetPeriod?
}

struct WidgetEntry: TimelineEntry {
    let date: Date
    let week: BudgetPeriod?
    let month: BudgetPeriod?
    let creditCard: BudgetPeriod?
    let error: String?
    /// Number of unresolved parse-failure alerts driving the Home Screen alert indicator.
    let alertCount: Int

    var hasData: Bool {
        week != nil || month != nil || creditCard != nil
    }

    static var placeholder: WidgetEntry {
        WidgetEntry(
            date: Date(),
            week: BudgetPeriod(
                budget: 2_000_000,
                realSpent: 850_000,
                remaining: 1_150_000,
                percentUsed: 42,
                isOverBudget: false
            ),
            month: BudgetPeriod(
                budget: 8_000_000,
                realSpent: 4_200_000,
                remaining: 3_800_000,
                percentUsed: 52,
                isOverBudget: false
            ),
            creditCard: BudgetPeriod(
                budget: 8_000_000,
                realSpent: 2_540_000,
                totalSpent: 2_540_000,
                remaining: 5_460_000,
                percentUsed: 31,
                isOverBudget: false,
                cycleLabel: "4th to 3rd"
            ),
            error: nil,
            alertCount: 0
        )
    }
}

// MARK: - Keychain Helper

struct KeychainHelper {
    static func readToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String:           kSecClassGenericPassword,
            kSecAttrService as String:     "flutter_secure_storage_service",
            kSecAttrAccount as String:     "jwt_token",
            kSecReturnData as String:      true,
            kSecMatchLimit as String:      kSecMatchLimitOne,
            kSecAttrAccessGroup as String: "2L6GH4B3U6.com.ericanthonywu.expenseTracker",
        ]
        var dataTypeRef: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &dataTypeRef)
        guard status == errSecSuccess,
              let data = dataTypeRef as? Data,
              let token = String(data: data, encoding: .utf8)
        else { return nil }
        return token
    }
}

// MARK: - Network

struct BudgetFetcher {
    static var baseURL: String {
        let defaults = UserDefaults(suiteName: "group.com.ericanthonywu.expenseTracker")
        if let savedUrl = defaults?.string(forKey: "base_url"), !savedUrl.isEmpty {
            return savedUrl
        }
        return "http://localhost:3000/api"
    }

    static func fetch(token: String, maxRetries: Int = 2) async throws -> BudgetSummary {
        var lastError: Error = URLError(.unknown)
        for attempt in 0...maxRetries {
            do {
                return try await _fetchOnce(token: token)
            } catch let error as URLError {
                let retryable: [URLError.Code] = [
                    .timedOut,
                    .networkConnectionLost,
                    .notConnectedToInternet,
                    .cannotConnectToHost,
                ]
                guard retryable.contains(error.code) else { throw error }
                lastError = error
                if attempt < maxRetries {
                    try? await Task.sleep(nanoseconds: UInt64(1_000_000_000) << attempt)
                }
            }
        }
        throw lastError
    }

    private static func _fetchOnce(token: String) async throws -> BudgetSummary {
        guard let url = URL(string: "\(baseURL)/budget") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(BudgetSummary.self, from: data)
    }
}

// MARK: - Alert Count Fetcher

struct AlertFetcher {
    static func fetchCount(token: String) async -> Int {
        guard let url = URL(string: "\(BudgetFetcher.baseURL)/alerts/count") else { return 0 }
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return 0 }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let count = json["count"] as? Int {
                return count
            }
            return 0
        } catch {
            return 0
        }
    }
}

// MARK: - Refresh Intent (iOS 17+ interactive widget button)

struct RefreshBudgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh Budget"
    static var description = IntentDescription("Reloads budget data from the server.")

    func perform() async throws -> some IntentResult {
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// MARK: - App Group Cache Helper

struct CacheHelper {
    static let suiteName = "group.com.ericanthonywu.expenseTracker"
    static let cacheKey = "cached_budget_summary"
    static let alertKey = "cached_alert_count"

    static func saveCache(summary: BudgetSummary, alertCount: Int) {
        let defaults = UserDefaults(suiteName: suiteName)
        if let data = try? JSONEncoder().encode(summary) {
            defaults?.set(String(data: data, encoding: .utf8), forKey: cacheKey)
            defaults?.set(alertCount, forKey: alertKey)
        }
    }

    static func loadCache() -> (summary: BudgetSummary?, alertCount: Int) {
        let defaults = UserDefaults(suiteName: suiteName)
        let alertCount = defaults?.integer(forKey: alertKey) ?? 0

        guard let jsonString = defaults?.string(forKey: cacheKey),
              let data = jsonString.data(using: .utf8),
              let summary = try? JSONDecoder().decode(BudgetSummary.self, from: data)
        else {
            return (nil, alertCount)
        }
        return (summary, alertCount)
    }
}

// MARK: - Timeline Provider

struct BudgetTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> WidgetEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (WidgetEntry) -> Void) {
        if context.isPreview { completion(.placeholder); return }
        Task { completion(await fetchEntry()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WidgetEntry>) -> Void) {
        Task {
            let entry = await fetchEntry()
            let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date())
                ?? Date().addingTimeInterval(1800)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }

    private func fetchEntry() async -> WidgetEntry {
        guard let token = KeychainHelper.readToken() else {
            let (cachedSummary, cachedAlerts) = CacheHelper.loadCache()
            if let cachedSummary = cachedSummary {
                return WidgetEntry(
                    date: Date(),
                    week: cachedSummary.week,
                    month: cachedSummary.month,
                    creditCard: cachedSummary.creditCard,
                    error: nil,
                    alertCount: cachedAlerts
                )
            }
            return WidgetEntry(
                date: Date(),
                week: nil,
                month: nil,
                creditCard: nil,
                error: "Open BCA Ledger and sign in to view your budget.",
                alertCount: 0
            )
        }
        do {
            async let budgetFetch = BudgetFetcher.fetch(token: token)
            async let alertFetch  = AlertFetcher.fetchCount(token: token)
            let (summary, alertCount) = try await (budgetFetch, alertFetch)

            CacheHelper.saveCache(summary: summary, alertCount: alertCount)

            return WidgetEntry(
                date: Date(),
                week: summary.week,
                month: summary.month,
                creditCard: summary.creditCard,
                error: nil,
                alertCount: alertCount
            )
        } catch {
            let (cachedSummary, cachedAlerts) = CacheHelper.loadCache()
            if let cachedSummary = cachedSummary {
                return WidgetEntry(
                    date: Date(),
                    week: cachedSummary.week,
                    month: cachedSummary.month,
                    creditCard: cachedSummary.creditCard,
                    error: nil,
                    alertCount: cachedAlerts
                )
            }
            return WidgetEntry(
                date: Date(),
                week: nil,
                month: nil,
                creditCard: nil,
                error: "Could not refresh budget data.",
                alertCount: 0
            )
        }
    }
}

// MARK: - Formatting & Status Helpers

extension Int {
    var rupiahCompact: String {
        if self >= 1_000_000 {
            let val = Double(self) / 1_000_000.0
            return String(format: val.truncatingRemainder(dividingBy: 1) == 0 ? "%.0fM" : "%.1fM", val)
        } else if self >= 1_000 {
            return String(format: "%.0fK", Double(self) / 1_000.0)
        }
        return "Rp\(self)"
    }

    var rupiah: String {
        "Rp" + (WidgetFormatters.rupiah.string(from: NSNumber(value: self)) ?? "\(self)")
    }
}

private func statusColor(for period: BudgetPeriod, baseAccent: Color = WidgetPalette.emerald) -> Color {
    if period.isOverBudget { return WidgetPalette.error }
    if period.percentUsed >= 80 { return WidgetPalette.warning }
    return baseAccent
}

// MARK: - Shared UI Components

/// Clean custom progress bar without ProgressView scaleEffect distortion.
private struct LedgerProgressBar: View {
    let progress: Double
    let tint: Color
    var height: CGFloat = 6

    private var clamped: Double { min(max(progress, 0.0), 1.0) }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2, style: .continuous)
                    .fill(WidgetPalette.surfaceElevated)
                RoundedRectangle(cornerRadius: height / 2, style: .continuous)
                    .fill(tint)
                    .frame(width: max(clamped > 0 ? height : 0, geo.size.width * clamped))
                    .widgetAccentable()
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Compact semantic status pill (WCAG AA verified).
private struct PercentPill: View {
    let percentUsed: Int
    let color: Color

    var body: some View {
        Text("\(percentUsed)%")
            .font(.caption2.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                color.opacity(0.14),
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(color.opacity(0.45), lineWidth: 0.75)
            )
            .widgetAccentable()
    }
}

/// Alert count pill shown only when unresolved email parse alerts exist.
private struct AlertCountPill: View {
    let count: Int

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption2)
            Text("\(count)")
                .font(.caption2.weight(.bold))
                .monospacedDigit()
        }
        .foregroundStyle(WidgetPalette.warning)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            WidgetPalette.warning.opacity(0.14),
            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(WidgetPalette.warning.opacity(0.5), lineWidth: 0.75)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) unresolved email alert\(count == 1 ? "" : "s")")
    }
}

/// Tactile interactive refresh button with genuine 44x44pt WidgetKit hit box.
private struct RefreshButton: View {
    var body: some View {
        Button(intent: RefreshBudgetIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.caption.weight(.semibold))
                .foregroundStyle(WidgetPalette.textSecondary)
                .frame(width: 28, height: 28)
                .background(
                    WidgetPalette.surfaceElevated,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(WidgetPalette.border, lineWidth: 1)
                )
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-8)
        .accessibilityLabel("Refresh budget data")
    }
}

/// Informative error view with interactive Retry button (R-27).
private struct WidgetErrorView: View {
    let message: String
    var compact: Bool = false

    var body: some View {
        VStack(spacing: compact ? 6 : 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(WidgetPalette.warning)
                .font(compact ? .body : .title3)
                .accessibilityHidden(true)

            Text(message)
                .font(.caption)
                .foregroundStyle(WidgetPalette.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(compact ? 2 : 3)

            Button(intent: RefreshBudgetIntent()) {
                Label("Retry", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WidgetPalette.onPrimary)
                    .padding(.horizontal, 14)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(
                        WidgetPalette.primary,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Retry loading budget")
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Informative empty state when no budget data is available yet (R-27).
private struct WidgetEmptyView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.title3)
                .foregroundStyle(WidgetPalette.textMuted)
                .accessibilityHidden(true)
            Text("No budget data yet")
                .font(.caption.weight(.semibold))
                .foregroundStyle(WidgetPalette.textPrimary)
            Button(intent: RefreshBudgetIntent()) {
                Text("Refresh")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WidgetPalette.emerald)
                    .padding(.horizontal, 14)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(
                        WidgetPalette.surfaceElevated,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(WidgetPalette.border, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Refresh budget data")
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Small Widget (Focused Weekly Hero + Compact BCA Bill Strip)

struct SmallWidgetView: View {
    let entry: WidgetEntry

    var body: some View {
        if let error = entry.error {
            WidgetErrorView(message: error, compact: true)
        } else if !entry.hasData {
            WidgetEmptyView()
        } else {
            VStack(alignment: .leading, spacing: 0) {
                // Header: date on left, optional alert badge + 44x44pt interactive refresh on right
                HStack(spacing: 4) {
                    Text(WidgetFormatters.shortDate.string(from: entry.date))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(WidgetPalette.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 4)
                    if entry.alertCount > 0 {
                        AlertCountPill(count: entry.alertCount)
                    }
                    RefreshButton()
                }

                Spacer(minLength: 4)

                if let week = entry.week {
                    let accent = statusColor(for: week)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text("This Week")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(WidgetPalette.textSecondary)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            PercentPill(
                                percentUsed: week.percentUsed,
                                color: accent
                            )
                        }

                        Text(week.realSpent.rupiah)
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(WidgetPalette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .widgetAccentable()

                        LedgerProgressBar(
                            progress: Double(week.percentUsed) / 100.0,
                            tint: accent,
                            height: 6
                        )

                        Text(
                            week.isOverBudget
                                ? "Over \((week.realSpent - week.budget).rupiahCompact)"
                                : "\(week.remaining.rupiahCompact) left"
                        )
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                        .lineLimit(1)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(
                        "This week spent \(week.realSpent.rupiah), \(week.percentUsed) percent of \(week.budget.rupiah) budget"
                    )
                }

                if let cc = entry.creditCard {
                    let ccAccent = statusColor(for: cc, baseAccent: WidgetPalette.steelBlue)
                    Spacer(minLength: 6)
                    HStack(spacing: 6) {
                        Text("BCA Bill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WidgetPalette.textSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(cc.totalSpent.rupiahCompact)
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(ccAccent)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        WidgetPalette.surface,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(WidgetPalette.border, lineWidth: 1)
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("BCA statement bill \(cc.totalSpent.rupiah)")
                }
            }
            .padding(13)
        }
    }
}

// MARK: - Medium Widget (Single Header + Weekly Hero & Monthly/Statement Summary)

struct MediumWidgetView: View {
    let entry: WidgetEntry

    var body: some View {
        if let error = entry.error {
            WidgetErrorView(message: error)
        } else if !entry.hasData {
            WidgetEmptyView()
        } else {
            VStack(alignment: .leading, spacing: 10) {
                // Single full-width header (eliminates duplicate dates & left-column crowding)
                HStack(spacing: 8) {
                    Text("BCA Ledger")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WidgetPalette.textPrimary)
                        .lineLimit(1)

                    Text(WidgetFormatters.shortDate.string(from: entry.date))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(WidgetPalette.textMuted)
                        .lineLimit(1)

                    Spacer()

                    if entry.alertCount > 0 {
                        AlertCountPill(count: entry.alertCount)
                    }
                    RefreshButton()
                }

                Rectangle()
                    .fill(WidgetPalette.divider)
                    .frame(height: 1)

                // Asymmetric 2-column ledger: Hero Weekly on left, Month + BCA Bill on right
                HStack(alignment: .top, spacing: 12) {
                    if let week = entry.week {
                        let weekColor = statusColor(for: week)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text("This Week")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(WidgetPalette.textSecondary)
                                Spacer()
                                PercentPill(percentUsed: week.percentUsed, color: weekColor)
                            }

                            Text(week.realSpent.rupiah)
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(WidgetPalette.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .widgetAccentable()

                            LedgerProgressBar(
                                progress: Double(week.percentUsed) / 100.0,
                                tint: weekColor,
                                height: 6
                            )

                            Spacer(minLength: 0)

                            Text(
                                week.isOverBudget
                                    ? "Over \((week.realSpent - week.budget).rupiahCompact)"
                                    : "\(week.remaining.rupiahCompact) left of \(week.budget.rupiahCompact)"
                            )
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(weekColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(
                            "This week spent \(week.realSpent.rupiah), \(week.percentUsed) percent of \(week.budget.rupiah) limit"
                        )
                    }

                    Rectangle()
                        .fill(WidgetPalette.divider)
                        .frame(width: 1)

                    VStack(alignment: .leading, spacing: 6) {
                        if let month = entry.month {
                            let monthColor = statusColor(for: month)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("This Month")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(WidgetPalette.textSecondary)
                                    Spacer()
                                    Text("\(month.percentUsed)%")
                                        .font(.caption2.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(monthColor)
                                }

                                Text(month.realSpent.rupiahCompact)
                                    .font(.headline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(WidgetPalette.textPrimary)
                                    .lineLimit(1)

                                LedgerProgressBar(
                                    progress: Double(month.percentUsed) / 100.0,
                                    tint: monthColor,
                                    height: 5
                                )
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(
                                "This month spent \(month.realSpent.rupiah), \(month.percentUsed) percent of \(month.budget.rupiah)"
                            )
                        }

                        Spacer(minLength: 2)

                        if let cc = entry.creditCard {
                            let ccColor = statusColor(for: cc, baseAccent: WidgetPalette.steelBlue)
                            HStack(spacing: 6) {
                                Text("BCA Bill")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(WidgetPalette.textSecondary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(cc.totalSpent.rupiahCompact)
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(ccColor)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                WidgetPalette.surface,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(WidgetPalette.border, lineWidth: 1)
                            )
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("BCA statement bill \(cc.totalSpent.rupiah)")
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .padding(14)
        }
    }
}

// MARK: - Large Widget (Matches DashboardScreen: Hero Weekly + 2-Col Month & BCA Statement)

struct LargeWidgetView: View {
    let entry: WidgetEntry

    var body: some View {
        if let error = entry.error {
            WidgetErrorView(message: error)
        } else if !entry.hasData {
            WidgetEmptyView()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                // Header
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("BCA Ledger")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(WidgetPalette.textPrimary)
                        Text(WidgetFormatters.shortDate.string(from: entry.date))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(WidgetPalette.textMuted)
                    }
                    Spacer()
                    if entry.alertCount > 0 {
                        AlertCountPill(count: entry.alertCount)
                    }
                    RefreshButton()
                }

                // 1. Focal Hero Card: This Week
                if let week = entry.week {
                    let accent = statusColor(for: week)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("This Week")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(WidgetPalette.textSecondary)
                            Spacer()
                            PercentPill(percentUsed: week.percentUsed, color: accent)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(week.realSpent.rupiah)
                                .font(.title2.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(WidgetPalette.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .widgetAccentable()

                            Text("of \(week.budget.rupiah) weekly limit")
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(WidgetPalette.textSecondary)
                        }

                        LedgerProgressBar(
                            progress: Double(week.percentUsed) / 100.0,
                            tint: accent,
                            height: 7
                        )

                        Text(
                            week.isOverBudget
                                ? "Over by \((week.realSpent - week.budget).rupiah)"
                                : "\(week.remaining.rupiah) left"
                        )
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                    }
                    .padding(14)
                    .background(
                        WidgetPalette.surface,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                week.isOverBudget
                                    ? WidgetPalette.error.opacity(0.5)
                                    : WidgetPalette.border,
                                lineWidth: 1
                            )
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(
                        "This week spent \(week.realSpent.rupiah) of \(week.budget.rupiah), \(week.percentUsed) percent used"
                    )
                }

                // 2. Compact 2-Column Secondary Pair: This Month & BCA Statement
                HStack(spacing: 10) {
                    if let month = entry.month {
                        CompactPeriodTile(
                            title: "This Month",
                            subtitle: "Limit \(month.budget.rupiahCompact)",
                            spent: month.realSpent,
                            percentUsed: month.percentUsed,
                            accent: statusColor(for: month)
                        )
                    }

                    if let cc = entry.creditCard {
                        CompactPeriodTile(
                            title: "BCA Statement",
                            subtitle: cc.cycleLabel ?? "4th to 3rd",
                            spent: cc.totalSpent,
                            percentUsed: cc.percentUsed,
                            accent: statusColor(for: cc, baseAccent: WidgetPalette.steelBlue)
                        )
                    }
                }

                Spacer(minLength: 0)

                // Footer timestamp (6.75:1 contrast in textMuted; never .quaternary)
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                        .font(.caption2)
                    Text("Updated \(WidgetFormatters.time24h.string(from: entry.date))")
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                }
                .foregroundStyle(WidgetPalette.textMuted)
            }
            .padding(16)
        }
    }
}

private struct CompactPeriodTile: View {
    let title: String
    let subtitle: String
    let spent: Int
    let percentUsed: Int
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WidgetPalette.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text("\(percentUsed)%")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(accent)
            }

            Text(spent.rupiahCompact)
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(WidgetPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            LedgerProgressBar(
                progress: Double(percentUsed) / 100.0,
                tint: accent,
                height: 5
            )

            Text(subtitle)
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(WidgetPalette.textMuted)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            WidgetPalette.surface,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(WidgetPalette.border, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) spent \(spent.rupiah), \(percentUsed) percent used, \(subtitle)")
    }
}

// MARK: - Lock Screen & CarPlay Accessory Views (Native Vibrant Rendering)

struct LockScreenRectangularView: View {
    let entry: WidgetEntry

    var body: some View {
        if let week = entry.week {
            VStack(alignment: .leading, spacing: 2) {
                Text("BCA Ledger")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)

                HStack {
                    Text("Week")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text("\(week.realSpent.rupiahCompact) / \(week.budget.rupiahCompact)")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                if let cc = entry.creditCard {
                    HStack {
                        Text("BCA Bill")
                            .font(.caption.weight(.medium))
                        Spacer()
                        Text("\(cc.totalSpent.rupiahCompact) / \(cc.budget.rupiahCompact)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                } else if let month = entry.month {
                    HStack {
                        Text("Month")
                            .font(.caption.weight(.medium))
                        Spacer()
                        Text("\(month.realSpent.rupiahCompact) / \(month.budget.rupiahCompact)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("BCA Ledger. This week \(week.realSpent.rupiah) of \(week.budget.rupiah)")
        } else {
            HStack(spacing: 4) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.caption2)
                Text(entry.error ?? "BCA Ledger")
                    .font(.caption2)
                    .lineLimit(2)
            }
        }
    }
}

struct LockScreenCircularView: View {
    let entry: WidgetEntry

    var body: some View {
        if let week = entry.week {
            Gauge(value: min(Double(week.percentUsed) / 100.0, 1.0)) {
                Image(systemName: "creditcard.fill")
            } currentValueLabel: {
                Text("\(week.percentUsed)%")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
            }
            .gaugeStyle(.accessoryCircular)
            .accessibilityLabel("Weekly budget \(week.percentUsed) percent used")
        } else {
            Image(systemName: "creditcard.fill")
                .accessibilityLabel("BCA Ledger")
        }
    }
}

struct LockScreenInlineView: View {
    let entry: WidgetEntry

    var body: some View {
        if let week = entry.week {
            if let month = entry.month {
                Label(
                    "Wk \(week.realSpent.rupiahCompact)/\(week.budget.rupiahCompact) · Mo \(month.realSpent.rupiahCompact)",
                    systemImage: "creditcard.fill"
                )
            } else {
                Label(
                    "Wk \(week.realSpent.rupiahCompact)/\(week.budget.rupiahCompact)",
                    systemImage: "creditcard.fill"
                )
            }
        } else {
            Label("BCA Ledger", systemImage: "creditcard.fill")
        }
    }
}

// MARK: - Entry View Dispatcher

struct ExpenseWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: WidgetEntry

    private var isHomeScreenFamily: Bool {
        switch family {
        case .systemSmall, .systemMedium, .systemLarge:
            return true
        default:
            return false
        }
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:           SmallWidgetView(entry: entry)
            case .systemMedium:          MediumWidgetView(entry: entry)
            case .systemLarge:           LargeWidgetView(entry: entry)
            case .accessoryRectangular:  LockScreenRectangularView(entry: entry)
            case .accessoryCircular:     LockScreenCircularView(entry: entry)
            case .accessoryInline:       LockScreenInlineView(entry: entry)
            default:                     MediumWidgetView(entry: entry)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .containerBackground(for: .widget) {
            if isHomeScreenFamily {
                WidgetPalette.canvas
            } else {
                Color.clear
            }
        }
    }
}

// MARK: - Widget Configuration

struct ExpenseWidget: Widget {
    let kind: String = "ExpenseWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BudgetTimelineProvider()) { entry in
            ExpenseWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("BCA Ledger")
        .description("Track your weekly budget, monthly spend, and BCA credit card statement.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
        ])
        .contentMarginsDisabled()
    }
}
