import Foundation

/// The version and build of the app the kit is running in.
public enum InstalledVersion {
    public static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    public static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    }

    /// For example `1.0 (6)`.
    public static var description: String { "\(version) (\(build))" }
}
