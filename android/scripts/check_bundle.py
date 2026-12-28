#!/usr/bin/env python3
"""Checks a release App Bundle before it goes to Google Play (ADR 0084): signed with the upload key, the expected package
and version code, the target SDK, 16 KB pages, and the size per ABI against android/size-budget.json.

Usage: python3 -I android/scripts/check_bundle.py app-release.aab --package <id> --version-code <n>
KEEP_UPLOAD_KEYSTORE and KEEP_UPLOAD_KEYSTORE_PASSWORD name the upload key; without them the signature isn't checked,
which --unsigned has to allow. Needs bundletool (brew install bundletool) and a JDK.
"""

import argparse
import csv
import io
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

BUDGET = Path(__file__).resolve().parent.parent / "size-budget.json"
# Play's floor for new apps and updates since 2026-08-31.
MIN_TARGET_SDK = 36
PAGE = 16 * 1024
PT_LOAD = 1
MB = 1_000_000


class CheckError(Exception):
    pass


def run(*command):
    try:
        result = subprocess.run(command, capture_output=True, text=True)
    except FileNotFoundError:
        raise CheckError(f"{command[0]} isn't installed (android/README.md, Release)")
    if result.returncode != 0:
        # keytool reports its errors on standard output.
        raise CheckError(f"{command[0]} {command[1]} failed: {(result.stderr or result.stdout).strip()}")
    return result.stdout


def native_abis(names):
    return sorted({name.split("/")[2] for name in names if re.fullmatch(r"base/lib/[^/]+/[^/]+\.so", name)})


def install_sizes(bundle):
    """Bytes a phone of each ABI unpacks: everything but the other ABIs' libraries and Play's metadata."""
    with zipfile.ZipFile(bundle) as archive:
        entries = [entry for entry in archive.infolist() if entry.filename.startswith("base/")]
    abis = native_abis(entry.filename for entry in entries)
    shared = sum(entry.file_size for entry in entries if not entry.filename.startswith("base/lib/"))
    return {
        abi: shared + sum(e.file_size for e in entries if e.filename.startswith(f"base/lib/{abi}/")) for abi in abis
    }


def download_sizes(bundle):
    """The largest compressed download per ABI, as bundletool estimates it for Play."""
    with tempfile.TemporaryDirectory() as folder:
        apks = str(Path(folder) / "app.apks")
        run("bundletool", "build-apks", f"--bundle={bundle}", f"--output={apks}")
        return parse_download_sizes(run("bundletool", "get-size", "total", f"--apks={apks}", "--dimensions=ABI"))


def parse_download_sizes(text):
    rows = list(csv.DictReader(io.StringIO(text)))
    if not rows or not {"ABI", "MAX"} <= rows[0].keys():
        raise CheckError(f"Can't read bundletool's sizes:\n{text}")
    return {row["ABI"]: int(row["MAX"]) for row in rows}


def load_alignments(data):
    """p_align of every PT_LOAD segment of a 64-bit little-endian ELF file; None for a 32-bit one."""
    if data[:4] != b"\x7fELF":
        raise CheckError("not an ELF file")
    if data[4] != 2:
        return None
    offset = struct.unpack_from("<Q", data, 32)[0]
    size, count = struct.unpack_from("<HH", data, 54)
    headers = (struct.unpack_from("<IIQQQQQQ", data, offset + index * size) for index in range(count))
    return [header[7] for header in headers if header[0] == PT_LOAD]


def misaligned_libraries(bundle):
    """64-bit libraries that don't load on a phone with 16 KB pages, which Play rejects."""
    found = []
    with zipfile.ZipFile(bundle) as archive:
        for name in archive.namelist():
            if not re.fullmatch(r"base/lib/[^/]+/[^/]+\.so", name):
                continue
            with archive.open(name) as library:
                # The program headers follow the ELF header; no need to unpack a 40 MB library.
                data = library.read(64 * 1024)
            try:
                alignments = load_alignments(data)
            except (CheckError, struct.error) as error:
                found.append(f"{name}: unreadable ({error})")
                continue
            if alignments is not None and (not alignments or min(alignments) < PAGE):
                found.append(f"{name}: aligned to {min(alignments, default=0)} bytes")
    return found


def manifest_value(bundle, xpath):
    return run("bundletool", "dump", "manifest", f"--bundle={bundle}", f"--xpath={xpath}").strip()


def fingerprints(text):
    return set(re.findall(r"SHA256:\s*([0-9A-F:]{95})", text))


def signature_problems(bundle, keystore):
    english = "-J-Duser.language=en"
    expected = fingerprints(
        run("keytool", "-list", "-v", english, "-keystore", keystore, "-storepass:env", "KEEP_UPLOAD_KEYSTORE_PASSWORD")
    )
    actual = fingerprints(run("keytool", "-printcert", english, "-jarfile", str(bundle)))
    if not expected:
        return [f"No certificate found in {keystore}"]
    if actual != expected:
        return [f"Signed with {', '.join(sorted(actual)) or 'no key'}, not the upload key {', '.join(sorted(expected))}"]
    return []


def budget_problems(budget, install, download):
    problems = []
    for abi in sorted(set(budget) | set(install)):
        if abi not in budget:
            problems.append(f"{abi} has no budget in {BUDGET.name}")
            continue
        for kind, sizes in (("install", install), ("download", download)):
            limit = budget[abi][f"{kind}_mb"] * MB
            if abi not in sizes:
                problems.append(f"{abi} is missing from the bundle's {kind} sizes")
            elif sizes[abi] > limit:
                problems.append(f"{abi} {kind} size is {sizes[abi] / MB:.1f} MB, over the budget of {limit / MB:.1f} MB")
    return problems


def check(bundle, package, version_code, keystore, budget):
    with ThreadPoolExecutor() as pool:
        download = pool.submit(download_sizes, bundle)
        values = {
            what: pool.submit(manifest_value, bundle, xpath)
            for what, xpath in (
                ("package", "/manifest/@package"),
                ("version code", "/manifest/@android:versionCode"),
                ("target SDK", "/manifest/uses-sdk/@android:targetSdkVersion"),
            )
        }
        config = pool.submit(run, "bundletool", "dump", "config", f"--bundle={bundle}")
        signature = pool.submit(signature_problems, bundle, keystore) if keystore else None
        misaligned = pool.submit(misaligned_libraries, bundle)
        install = install_sizes(bundle)

        problems = signature.result() if signature else []
        for what, expected in (("package", package), ("version code", str(version_code))):
            if values[what].result() != expected:
                problems.append(f"The {what} is '{values[what].result()}', not '{expected}'")
        target = values["target SDK"].result()
        if not target.isdigit() or int(target) < MIN_TARGET_SDK:
            problems.append(f"The target SDK is '{target}'; Play needs {MIN_TARGET_SDK} or later")
        problems += misaligned.result()
        if "PAGE_ALIGNMENT_16K" not in config.result():
            problems.append("The bundle doesn't ask for 16 KB alignment of its libraries (PAGE_ALIGNMENT_16K)")
        sizes = download.result()

    print("ABI            install     download")
    for abi, size in install.items():
        print(f"{abi:<12} {size / MB:6.1f} MB  {sizes.get(abi, 0) / MB:7.1f} MB")
    return problems + budget_problems(budget, install, sizes)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--package", required=True)
    parser.add_argument("--version-code", type=int, required=True)
    parser.add_argument("--budget", type=Path, default=BUDGET)
    parser.add_argument("--unsigned", action="store_true", help="skip the signature check")
    args = parser.parse_args()

    keystore = None if args.unsigned else os.environ.get("KEEP_UPLOAD_KEYSTORE")
    try:
        if not args.bundle.is_file():
            raise CheckError(f"No bundle at {args.bundle}")
        if not keystore and not args.unsigned:
            raise CheckError("KEEP_UPLOAD_KEYSTORE isn't set; run the check through `fastlane build`, or pass --unsigned")
        budget = json.loads(args.budget.read_text(encoding="utf-8"))
        problems = check(args.bundle, args.package, args.version_code, keystore, budget)
    except (CheckError, OSError, ValueError, zipfile.BadZipFile) as error:
        problems = [str(error)]
    for problem in problems:
        print(f"error: {problem}", file=sys.stderr)
    if not problems:
        print("The bundle passes every check." if keystore else "The bundle passes; its signature wasn't checked.")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
