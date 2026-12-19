#!/usr/bin/env python3
"""Make the signed Apple Pay shortcut for each build (KEEP-103, ADR 0046).

The shortcut's only action is the app's `LogWalletPaymentIntent`, bound to Wallet's transaction
trigger (any card), with Amount, Merchant and Card or Pass passed as text. The action names the app's
bundle ID, so each build (dev, beta, release) needs its own shortcut and iCloud link.

    python3 -I scripts/apple-pay-shortcut/make_shortcuts.py            # all three builds
    python3 -I scripts/apple-pay-shortcut/make_shortcuts.py beta       # one build
    python3 -I scripts/apple-pay-shortcut/make_shortcuts.py --out DIR  # where the files go

`template.plist` is the unsigned plist of a shortcut authored on an iPhone with the dev build
(KEEP-027), with the bundle ID replaced by `__BUNDLE_ID__`. The files are signed with
`shortcuts sign --mode anyone` (macOS, signed in to iCloud). Then, on an iPhone (see README.md):
AirDrop each file, add it, share it as an iCloud link, and put the link into the build setting
`KEEP_APPLE_PAY_SHORTCUT_URL` of that configuration.
"""

import argparse
import pathlib
import plistlib
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
TEMPLATE = HERE / "template.plist"
PLACEHOLDER = "__BUNDLE_ID__"
TEAM_ID = "R4G26CHU6B"
SHORTCUT_NAME = "Keep Apple Pay"

BUILDS = {
    "dev": ("com.vpogorelskiy.keep.dev", f"{SHORTCUT_NAME} (Dev)"),
    "beta": ("com.vpogorelskiy.keep.beta", f"{SHORTCUT_NAME} (Beta)"),
    "release": ("com.vpogorelskiy.keep", SHORTCUT_NAME),
}

# What published links bind (ADR 0046): never rename these in the app.
INTENT = "LogWalletPaymentIntent"
PARAMETERS = {"amountText", "merchant", "card"}


def shortcut_for(bundle_id: str) -> dict:
    text = TEMPLATE.read_text(encoding="utf-8")
    if text.count(PLACEHOLDER) != 2:
        sys.exit(f"{TEMPLATE.name}: expected 2 {PLACEHOLDER} placeholders, found {text.count(PLACEHOLDER)}")
    shortcut = plistlib.loads(text.replace(PLACEHOLDER, bundle_id).encode("utf-8"))
    check(shortcut, bundle_id)
    return shortcut


def check(shortcut: dict, bundle_id: str) -> None:
    """Fails unless the shortcut is one Wallet-triggered action of this build's intent."""
    actions = shortcut.get("WFWorkflowActions", [])
    triggers = shortcut.get("WFWorkflowTriggers", [])
    problems = []
    if len(actions) != 1:
        problems.append(f"{len(actions)} actions, expected 1")
    else:
        action = actions[0]
        parameters = action.get("WFWorkflowActionParameters", {})
        descriptor = parameters.get("AppIntentDescriptor", {})
        if action.get("WFWorkflowActionIdentifier") != f"{bundle_id}.{INTENT}":
            problems.append("action identifier")
        if descriptor.get("AppIntentIdentifier") != INTENT or descriptor.get("BundleIdentifier") != bundle_id:
            problems.append("app intent descriptor")
        if descriptor.get("TeamIdentifier") != TEAM_ID:
            problems.append("team ID")
        bound = PARAMETERS & parameters.keys()
        if bound != PARAMETERS:
            problems.append(f"bound parameters {sorted(bound)}, expected {sorted(PARAMETERS)}")
    if [t.get("WFTriggerIdentifier") for t in triggers] != ["WFWalletTransactionTrigger"]:
        problems.append("trigger is not the Wallet transaction trigger")
    if problems:
        sys.exit(f"{TEMPLATE.name} for {bundle_id}: " + "; ".join(problems))


def sign(shortcut: dict, name: str, out_dir: pathlib.Path) -> pathlib.Path:
    output = out_dir / f"{name}.shortcut"
    with tempfile.TemporaryDirectory() as tmp:
        # `shortcuts sign` refuses an input without the .shortcut extension.
        unsigned = pathlib.Path(tmp) / f"{name}.shortcut"
        unsigned.write_bytes(plistlib.dumps(shortcut, fmt=plistlib.FMT_BINARY))
        result = subprocess.run(
            ["shortcuts", "sign", "--mode", "anyone", "--input", str(unsigned), "--output", str(output)],
            capture_output=True,
            text=True,
        )
    if result.returncode != 0 or not output.exists():
        sys.exit(f"shortcuts sign failed for {name}: {result.stderr.strip() or result.stdout.strip()}")
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("build", nargs="?", choices=[*BUILDS, "all"], default="all")
    parser.add_argument("--out", type=pathlib.Path, default=HERE / "out", help="output folder (git-ignored default)")
    args = parser.parse_args()

    args.out.mkdir(parents=True, exist_ok=True)
    builds = BUILDS if args.build == "all" else {args.build: BUILDS[args.build]}
    for build, (bundle_id, name) in builds.items():
        path = sign(shortcut_for(bundle_id), name, args.out)
        print(f"{build}: {path}")
    print("Next, on an iPhone: AirDrop each file, add it, share it as an iCloud link, and set the link as "
          "KEEP_APPLE_PAY_SHORTCUT_URL for that configuration (see README.md).")


if __name__ == "__main__":
    main()
