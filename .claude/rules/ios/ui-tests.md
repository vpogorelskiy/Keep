---
paths:
  - "ios/Packages/**/*Screen.swift"
  - "ios/Packages/**/*Sheet.swift"
  - "shared/Packages/**/*Screen.swift"
  - "shared/Packages/**/*Sheet.swift"
  - "ios/KeepUITests/**/*.swift"
---

# Screens: UI tests, screenshots, UI structure

Full workflow: the `ios-ui-tests` skill (suite mapping, identifiers, xctestplan registration).

- Run UI tests only through Fastlane from `ios/`:
  `bundle exec fastlane ui_test_suite suite:<SuiteName> test:<testA>[,<testB>]`. Never raw `xcodebuild`.
  A task compiles with `build_ui_tests`, then runs only the edited feature's tests (ADR 0063). Changing
  `BaseUITest` or shared UI-test code does not widen that selection. Ask the user before another suite,
  a whole suite, several suites or `ui_test_all`; the nightly full run is the safety net.
- A failing test: read its app log (`fastlane/test_output/ui/…/app-logs/<Suite>/<test>.log`) before
  changing the test.
- Don't make a test pass by working around the accessibility tree (coordinate taps, merged elements):
  an element VoiceOver can't reach is an app bug. Fix the view, or report it.
- Changed behavior on a screen → update its `*UITests.swift`, then run `bundle exec fastlane build_ui_tests`
  and the edited feature's tests before finishing. Not running other suites doesn't make updating the
  feature's tests optional.
- New screen → new suite, `UITestIdentifiers` for every interactable element (an identifier no view or
  test uses is flagged by `ios/scripts/check_swift_style.py`; SwiftUI's `.searchable` field takes none), registration in
  `UITests.xctestplan`, `CI.xctestplan` and `ios/scripts/ui_test_map.json` (suite → the packages it covers; the
  Fastfile reads the suites from `UITests.xctestplan`; `test_all` checks all three, ADR 0054).
- Visual change → check it with the `ios-screen-screenshots` skill (light + dark) and compare with the
  Penpot mockup. Run screenshots before the UI tests: cheaper, and they catch more layout problems.
- Changed screen structure or navigation → update `ios/doc/UI_STRUCTURE.md` in the same change.
