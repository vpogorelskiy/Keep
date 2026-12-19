#!/usr/bin/env python3
"""Check the built website in web/dist/ for broken internal links and external requests.

Run `python3 scripts/build_web.py` first. Standard library only.

Fails (exit 1) when, in any web/dist/**/*.html page:
  - an internal href/src/srcset/CSS url() points at a file that does not exist, or a same-page
    #fragment has no matching id;
  - the page loads anything from another origin (src, srcset, <link href>, CSS url()/@import,
    <script>, <iframe>, <form action>), or uses inline <script>/<style>/style="" (blocked by the CSP).
    A same-origin <script src> is allowed, but only on the English root pages (the language redirect);
  - a page under /<tag>/ links to a page outside its own language (nav, footer, privacy link);
  - the markup is not well formed (unclosed or mismatched tag), or lacks lang, title, viewport,
    exactly one h1, the #main skip-link target, or an img alt.
It also checks web/_headers for the security headers. Outbound <a href="https://..."> links are
allowed and listed.
"""

import re
import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "web" / "dist"
TAG_DIR = re.compile(r"^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$")

VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}
CSS_URL = re.compile(r"url\(\s*['\"]?([^'\")]+)['\"]?\s*\)|@import\s+['\"]([^'\"]+)['\"]")


def is_external(url):
    return url.startswith(("http://", "https://", "//"))


def is_skipped(url):
    return url == "" or url.startswith(("mailto:", "tel:", "data:", "javascript:"))


class PageChecker(HTMLParser):
    def __init__(self, path):
        super().__init__(convert_charrefs=True)
        self.path = path
        self.errors = []
        self.outbound = []
        self.internal = []  # (url, kind) to resolve later
        self.ids = set()
        self.fragments = []
        self.scripts = []
        self.anchors = []  # (url, line, has_hreflang)
        self.stack = []
        self.h1 = 0
        self.has_lang = False
        self.has_viewport = False
        self.title = ""
        self.in_title = False

    def error(self, message):
        line, _ = self.getpos()
        self.errors.append(f"{self.path.relative_to(ROOT)}:{line}: {message}")

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag not in VOID:
            self.stack.append((tag, self.getpos()[0]))
        if "id" in a:
            self.ids.add(a["id"])
        if "style" in a:
            self.error('inline style="" is blocked by the CSP')
        if tag == "html" and a.get("lang"):
            self.has_lang = True
        elif tag == "meta" and a.get("name") == "viewport":
            self.has_viewport = True
        elif tag == "title":
            self.in_title = True
        elif tag == "h1":
            self.h1 += 1
        elif tag == "script":
            if not a.get("src"):
                self.error("inline <script> is blocked by the CSP")
            else:
                self.scripts.append(a["src"])
                self.handle_url(a["src"], "script")
        elif tag in ("style", "iframe", "object", "embed"):
            self.error(f"<{tag}> is not allowed (no inline styles or embeds)")
        elif tag == "img" and "alt" not in a:
            self.error("<img> without alt")
        elif tag == "form" and a.get("action", "") and is_external(a["action"]):
            self.error(f"form posts to another origin: {a['action']}")

        if tag == "a":
            if a.get("href"):
                self.anchors.append((a["href"], self.getpos()[0], "hreflang" in a))
            self.handle_url(a.get("href"), "a")
        elif tag == "link":
            self.handle_url(a.get("href"), "link")
        elif tag in ("img", "source", "audio", "video", "track"):
            self.handle_url(a.get("src"), tag)
            for candidate in (a.get("srcset") or "").split(","):
                if candidate.strip():
                    self.handle_url(candidate.strip().split()[0], tag)

    def handle_startendtag(self, tag, attrs):
        self.handle_starttag(tag, attrs)
        if tag not in VOID and self.stack and self.stack[-1][0] == tag:
            self.stack.pop()

    def handle_endtag(self, tag):
        if tag == "title":
            self.in_title = False
        if tag in VOID:
            return
        if not self.stack or self.stack[-1][0] != tag:
            opened = self.stack[-1] if self.stack else None
            self.error(f"</{tag}> does not match the open <{opened[0]}> from line {opened[1]}" if opened else f"</{tag}> without an open tag")
            if tag in [t for t, _ in self.stack]:
                while self.stack and self.stack.pop()[0] != tag:
                    pass
            return
        self.stack.pop()

    def handle_data(self, data):
        if self.in_title:
            self.title += data

    def handle_url(self, url, kind):
        if url is None or is_skipped(url):
            return
        if is_external(url):
            if kind == "a":
                self.outbound.append(url)
            else:
                self.error(f"external request from <{kind}>: {url}")
            return
        if url.startswith("#"):
            self.fragments.append((url[1:], self.getpos()[0]))
            return
        self.internal.append((url, self.getpos()[0]))

    def finish(self):
        for tag, line in self.stack:
            self.errors.append(f"{self.path.relative_to(ROOT)}:{line}: <{tag}> is never closed")
        where = self.path.relative_to(ROOT)
        if not self.has_lang:
            self.errors.append(f"{where}: <html> has no lang")
        if not self.has_viewport:
            self.errors.append(f"{where}: no viewport meta")
        if not self.title.strip():
            self.errors.append(f"{where}: empty or missing <title>")
        if self.h1 != 1:
            self.errors.append(f"{where}: {self.h1} <h1> elements, expected 1")
        if "main" not in self.ids:
            self.errors.append(f"{where}: no #main (skip-link target)")
        for fragment, line in self.fragments:
            if fragment and fragment not in self.ids:
                self.errors.append(f"{where}:{line}: #{fragment} has no matching id")


def resolve(url, page):
    """Map an internal URL to a file under web/, or None when it escapes web/ or is missing."""
    parts = urlsplit(url)
    path = parts.path
    base = WEB if path.startswith("/") else page.parent
    target = (base / path.lstrip("/")).resolve()
    try:
        target.relative_to(WEB.resolve())
    except ValueError:
        return None
    if target.is_dir():
        target = target / "index.html"
    return target if target.is_file() else None


def language_of(page):
    """The language tag when the page lives under web/dist/<tag>/, else None (English root pages, 404)."""
    parts = page.relative_to(WEB).parts
    if len(parts) > 1 and TAG_DIR.match(parts[0]) and parts[0] not in ("assets",):
        return parts[0]
    return None


def check_language(page, checker):
    """A page of one language links only to pages of that language, and has no redirect script."""
    errors = []
    tag = language_of(page)
    where = page.relative_to(ROOT)
    if tag is None:
        return errors
    if checker.scripts:
        errors.append(f"{where}: /{tag}/ pages must not load a script (the redirect belongs on the English root pages)")
    for url, line, has_hreflang in checker.anchors:
        if has_hreflang or is_external(url) or is_skipped(url) or url.startswith("#"):
            continue
        if url.startswith("/") and not url.startswith(f"/{tag}/"):
            errors.append(f"{where}:{line}: link {url} leaves the page's language (expected /{tag}/...)")
    return errors


def check_css(css_path, errors):
    text = css_path.read_text(encoding="utf-8")
    for match in CSS_URL.finditer(text):
        url = match.group(1) or match.group(2)
        if is_skipped(url):
            continue
        line = text.count("\n", 0, match.start()) + 1
        where = f"{css_path.relative_to(ROOT)}:{line}"
        if is_external(url):
            errors.append(f"{where}: external request from CSS: {url}")
        elif resolve(url, css_path) is None:
            errors.append(f"{where}: broken CSS url {url}")


def check_headers(errors):
    path = WEB / "_headers"
    if not path.is_file():
        errors.append("web/_headers is missing")
        return
    text = path.read_text(encoding="utf-8")
    csp = re.search(r"^\s*Content-Security-Policy:\s*(.+)$", text, re.M)
    if not csp:
        errors.append("web/_headers: no Content-Security-Policy")
    elif re.search(r"https?:|\*", csp.group(1)):
        errors.append("web/_headers: the CSP names an external source or a wildcard")
    for header, needle in (("X-Content-Type-Options", "nosniff"), ("Referrer-Policy", None)):
        match = re.search(rf"^\s*{header}:\s*(.+)$", text, re.M)
        if not match or (needle and needle not in match.group(1)):
            errors.append(f"web/_headers: missing {header}" + (f": {needle}" if needle else ""))


def main():
    pages = sorted(WEB.rglob("*.html"))
    if not (WEB / "index.html").is_file():
        print("error: web/dist/ is missing. Run: python3 scripts/build_web.py", file=sys.stderr)
        return 1

    errors = []
    outbound = {}
    link_count = 0
    for page in pages:
        checker = PageChecker(page)
        checker.feed(page.read_text(encoding="utf-8"))
        checker.close()
        checker.finish()
        errors.extend(checker.errors)
        for url, line in checker.internal:
            link_count += 1
            if resolve(url, page) is None:
                errors.append(f"{page.relative_to(ROOT)}:{line}: broken internal link {url}")
        errors.extend(check_language(page, checker))
        for url in checker.outbound:
            outbound.setdefault(url, set()).add(page.relative_to(WEB).as_posix())
    for css in sorted(WEB.rglob("*.css")):
        check_css(css, errors)
    check_headers(errors)

    print(f"Checked {len(pages)} pages, {link_count} internal links, {len(outbound)} distinct outbound links.")
    for url in sorted(outbound):
        print(f"  outbound: {url} ({len(outbound[url])} pages)")
    if errors:
        print(f"\n{len(errors)} problem(s):", file=sys.stderr)
        for message in errors:
            print(f"  {message}", file=sys.stderr)
        return 1
    print("OK: no broken internal links, no external requests.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
