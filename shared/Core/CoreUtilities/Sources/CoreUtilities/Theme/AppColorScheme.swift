/// Represents the app-wide theme preference selected by the user.
public enum AppColorScheme: String, CaseIterable, Identifiable {
    case system, light, dark

    public var id: String { rawValue }
}
