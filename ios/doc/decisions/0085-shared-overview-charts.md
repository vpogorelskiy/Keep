# 0085. Overview's charts are shared SwiftUI shapes on both platforms (2026-12-28)

Status: Accepted (KEEP-145). Part of the Android plan (ADR 0080, milestone m-8).

**Decision:**
- **One implementation of the donut and the line chart, without a chart library**, in
  `Overview/Presentation/Charts`. `DonutSectorShape`, `TrendLineShape` and `TrendsChartScale` are pure geometry with
  unit tests; `CategoryDonutChart` and `LineChart` draw them with SwiftUI views, which SkipUI renders on Android.
- **iOS no longer uses Swift Charts.** The shapes copy what Overview took from it: parallel gaps and rounded corners
  between slices, centripetal Catmull-Rom smoothing, and gridlines at rounded amounts.

**Why:** Swift Charts doesn't exist on Android. With a second implementation there, every change to a chart is made and
checked twice, and the two drift apart. Overview needs two static charts, not a general chart library. The
interactions (tap a slice, hide a line) are Keep's own code already.

**Rejected alternatives:**
- *Swift Charts on iOS, shapes on Android:* two implementations of each chart.
- *Vico or a Compose Canvas behind `ComposeView`* (what the task proposed): Kotlin code and a dependency for two charts,
  with the view-model data bridged to it, and still a second implementation.
- *SwiftUI `Canvas`:* SkipUI doesn't have it.

**Consequence:**
- Gaps, corners, smoothing, gridlines and label placement are ours to maintain. A new kind of chart starts from
  these files, or reopens this decision.
- Selecting a slice animates on iOS. On Android it changes size at once: SkipUI doesn't animate custom shapes.
- On iOS every slice is still a VoiceOver button. On Android one tap area covers the donut and finds the slice from the
  position, because SkipUI hit-tests frames, not shapes; TalkBack reads the category rows.
