# Android end-to-end tests

[Maestro](https://maestro.mobile.dev/) flows over the debug app (`com.vpogorelskiy.keep.dev`) on an emulator (ADR 0092).

```bash
android/scripts/e2e.sh                      # builds the debug APK and runs every flow
android/scripts/e2e.sh --apk <path> search  # one flow, with an APK that is already built
android/scripts/e2e.sh --repeat 3           # the whole set three times in a row
```

- Needs an emulator that is running and has no screen lock; with several connected, set `ANDROID_SERIAL`. The script
  refuses a physical device, since it erases Keep's data and sets a PIN.
- The first run downloads the pinned Maestro CLI (about 350 MB) into `~/Library/Caches/Keep-maestro/`; it needs Java 17+.
- A failed flow leaves Maestro's log, screenshots and logcat in `output/<round>/<flow>/`. With App lock on the
  screenshots are blank (`FLAG_SECURE`): check state, not pictures.
- About 6 minutes for the whole set on an idle Apple Silicon Mac, without the build.
- On a heavily loaded machine (another build running) a flow can fail with "Keep isn't responding" or a gesture can
  be lost. Such a failure is reported like any other; run the set again when the machine is idle.

## The flows

| Flow | Starts from | Checks |
|---|---|---|
| `first-launch` | a new install | the question on usage statistics comes first, with nothing behind it, and only once; Home; "Share Space" creates a file through the system picker; it is still open after a restart |
| `add-transaction` | `space` | the form; the row survives a restart |
| `edit-and-delete-transaction` | `space` | a new amount, delete by swipe; both survive a restart |
| `search` | `space` | the search field filters rows |
| `open-shared-file` | `space`, `shared` in Downloads | Join a shared space through the system picker; its data replaces the device's |
| `settings-round-trip` | `space` | accounts and categories in Settings; a new category survives a restart |
| `app-lock` | `space`, a device PIN | turning it on, a fresh start, a wrong PIN, the right one, leaving the app |

## Writing a flow

- A new file in `flows/`. Its first lines say what it needs, and the script sets it up before the flow:
  `# fixture: <name>` (`fixtures/<name>.keep` becomes the space) and `# needs: screen-lock` or `shared-file`.
- Find elements by `id:`, the value in `UITestIdentifiers`
  (`shared/Core/CoreUI/Sources/CoreUI/UITesting/`). Never by translated text. Data from a fixture (a name, a file name)
  is fine. System screens have resource ids: `android:id/button1`, `com.android.systemui:id/lockPassword`.
- An identifier that is missing on Android goes into the view, so that iOS keeps the same one. SkipUI drops it on a
  swipe action's button (use `swipeLabelAccessibilityIdentifier` on the label) and in an alert.
- A toggle's identifier is on its row and only the switch takes a tap: `point: "91%,50%"`.
- No fixed sleeps: `extendedWaitUntil` for what takes longer than Maestro's own wait.
- The fixtures' dates are fixed: run `subflows/open-all-time.yaml` before looking for their rows.
- Every flow starts with cleared data, so the question on usage statistics comes first: `subflows/launch.yaml` answers it
  with "Not now". Never tap Share in a flow: a debug build with the Firebase config would send events.
- After `stopApp` use `subflows/relaunch.yaml`, which fails if the question comes back. Keep opens on the tab used last,
  so both wait for the tab bar.

## Fixtures

`Tests/AndroidTests/EndToEndFixtures/EndToEndFixtureRecorder.swift` writes them through the app's store. Change it, then
run `android/scripts/record-e2e-fixtures.sh` with an emulator running and commit the files. Record again when the
document format changes.

## CI

`.github/workflows/android-e2e.yml`: after a merge into `skip`, nightly once `skip` is on `main`, by hand, and on pull
requests that change the flows or the runner. A Mac job builds the APK, a Linux job runs `e2e.sh` on an emulator.
