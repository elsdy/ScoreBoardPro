import Foundation

/// A minimal localized string container that ships inside preset/skin JSON.
public struct LocalizedName: Codable, Equatable, Sendable, Hashable {
    public let en: String
    public let ko: String?

    public init(en: String, ko: String? = nil) {
        self.en = en
        self.ko = ko
    }

    /// Resolves the display string for the given locale, falling back to English.
    public func resolved(for locale: Locale = .current) -> String {
        if locale.identifier.hasPrefix("ko"), let ko {
            return ko
        }
        return en
    }
}
