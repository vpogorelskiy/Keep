/// The app's tips. The raw value is the tip's TipKit id and the value `--ui-show-tips` takes.
public enum FeatureTipID: String, CaseIterable, Sendable {
    case holdToSpeak = "hold-to-speak"
    case splitReceipt = "split-receipt"
}
