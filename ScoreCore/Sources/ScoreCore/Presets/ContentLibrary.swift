import Foundation

/// Loads bundled sport presets and skins from JSON resources.
public enum ContentLibrary {
    public enum LoadError: Error, Equatable {
        case resourceMissing(String)
    }

    /// IDs in display order.
    public static let presetIDs = ["table_tennis", "tennis", "badminton", "volleyball", "squash"]
    public static let skinIDs = ["classic_dark", "stadium_night", "retro_led"]

    private static let decoder = JSONDecoder()

    /// `bundle == nil` falls back to the package's resource bundle
    /// (`Bundle.module` is internal, so it cannot be a public default).
    public static func loadPresets(bundle: Bundle? = nil) throws -> [SportPreset] {
        try presetIDs.map { try loadPreset(id: $0, bundle: bundle) }
    }

    public static func loadPreset(id: String, bundle: Bundle? = nil) throws -> SportPreset {
        try load(name: "preset_\(id)", bundle: bundle)
    }

    public static func loadSkins(bundle: Bundle? = nil) throws -> [SkinDefinition] {
        try skinIDs.map { try loadSkin(id: $0, bundle: bundle) }
    }

    public static func loadSkin(id: String, bundle: Bundle? = nil) throws -> SkinDefinition {
        try load(name: "skin_\(id)", bundle: bundle)
    }

    private static func load<T: Decodable>(name: String, bundle: Bundle?) throws -> T {
        let resourceBundle = bundle ?? Bundle.module
        guard let url = resourceBundle.url(forResource: name, withExtension: "json") else {
            throw LoadError.resourceMissing(name)
        }
        let data = try Data(contentsOf: url)
        return try decoder.decode(T.self, from: data)
    }
}
