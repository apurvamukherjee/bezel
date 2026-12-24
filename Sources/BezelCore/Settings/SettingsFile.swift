import Foundation

/// The settings as a file to keep or to carry to another Mac: readable JSON, one line per preference.
public enum SettingsFile {
    public enum Failure: Error, Equatable {
        /// Not JSON, or JSON that some other app wrote.
        case notSettings
        /// Written by a newer version than this one.
        case tooNew
    }

    private static let marker = "bezel"

    public static func data(for settings: Settings) throws -> Data {
        var values = settings.values
        values[marker] = SettingsMigration.current
        return try JSONSerialization.data(withJSONObject: values, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }

    public static func settings(from data: Data) throws -> Settings {
        guard let values = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let version = values[marker] as? Int else { throw Failure.notSettings }
        guard version <= SettingsMigration.current else { throw Failure.tooNew }
        return Settings { values[$0.rawValue] }
    }
}
