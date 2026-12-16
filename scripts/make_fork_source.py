#!/usr/bin/env python3
"""Build the SideStore/AltStore source for the local-history fork.

Stateless: the whole source is rebuilt from the repository's published GitHub
releases on every run, so nothing has to be committed back to the repo. Only
releases tagged `lh-<version>` that carry an .ipa are listed.

Used by .github/workflows/fork-release.yml:

    gh api "repos/$REPO/releases?per_page=100" > releases.json
    python3 scripts/make_fork_source.py --releases releases.json \
        --repo owner/Opaline --bundle-id io.github.owner.opaline-localhistory \
        --pages-url https://owner.github.io/Opaline --out site
"""
import argparse
import html
import json
import re
import shutil
from pathlib import Path
from urllib.parse import quote

TAG_PREFIX = "lh-"
APP_NAME = "Opaline (Local History)"
MIN_OS_VERSION = "12.0"
TINT_COLOR = "FF0000"
SUBTITLE = "Opaline with watch history kept on your device"
DESCRIPTION = (
    "A fork of Opaline (github.com/verback2308/Opaline), the lightweight "
    "YouTube client for iOS 12+, that keeps your watch history on the device "
    "instead of in your YouTube account. What you watch, and how far you got, "
    "is saved locally and listed under Library → History; nothing about it "
    "is reported to YouTube unless you turn that on in Settings → History. "
    "It also adds local playlists, marked in gold, that work with or without "
    "an account and can be sorted or ordered by hand, saved YouTube "
    "playlists that stay in sync with their owner, and a compact list "
    "layout you can pick for each part of the app. "
    "Everything else is upstream Opaline: SponsorBlock, Return YouTube "
    "Dislike, downloads, no ads."
)
SCREENSHOTS = ["recommendations", "player", "channel", "subscriptions", "settings"]


def caption(notes):
    """First changelog line, de-markdowned and clipped for the news card."""
    for line in notes.splitlines():
        text = re.sub(r"^[-*]\s+|^#+\s*", "", line.strip())
        text = re.sub(r"\*\*(.+?)\*\*", r"\1", text).strip()
        if text:
            return text if len(text) <= 120 else text[:117].rstrip() + "…"
    return "Update available — see what's new."


def releases_with_ipa(releases):
    for rel in releases:
        tag = rel.get("tag_name", "")
        if rel.get("draft") or rel.get("prerelease") or not tag.startswith(TAG_PREFIX):
            continue
        ipa = next(
            (a for a in rel.get("assets", []) if a["name"].endswith(".ipa")), None
        )
        if ipa:
            yield rel, ipa


def build_source(releases, repo, bundle_id, pages_url):
    owner = repo.split("/")[0]
    raw = f"https://raw.githubusercontent.com/{repo}/main"
    versions, news = [], []
    ordered = sorted(
        releases_with_ipa(releases),
        key=lambda pair: pair[0].get("published_at") or "",
        reverse=True,
    )
    for rel, ipa in ordered:
        version = rel["tag_name"][len(TAG_PREFIX):]
        notes = (rel.get("body") or "").strip() or "See the release on GitHub."
        date = rel.get("published_at") or rel.get("created_at")
        versions.append({
            "version": version,
            "date": date,
            "localizedDescription": notes,
            "downloadURL": ipa["browser_download_url"],
            "size": ipa["size"],
            "minOSVersion": MIN_OS_VERSION,
        })
        news.append({
            "title": f"{APP_NAME} {version}",
            # `release-<version>` is what the app's own update check looks for.
            "identifier": f"release-{version}",
            "caption": caption(notes),
            "date": date,
            "tintColor": TINT_COLOR,
            "appID": bundle_id,
            "url": rel["html_url"],
        })

    app = {
        "name": APP_NAME,
        "bundleIdentifier": bundle_id,
        "developerName": owner,
        "subtitle": SUBTITLE,
        "localizedDescription": DESCRIPTION,
        "iconURL": f"{pages_url}/icon.png",
        "tintColor": TINT_COLOR,
        "category": "entertainment",
        "minOSVersion": MIN_OS_VERSION,
        "screenshots": [
            f"{raw}/screenshots/app/iphone/dark/{name}.jpeg" for name in SCREENSHOTS
        ],
        "appPermissions": {
            "entitlements": [
                "application-identifier",
                "com.apple.developer.team-identifier",
                "get-task-allow",
            ],
            "privacy": {},
        },
        "versions": versions,
    }
    if versions:
        latest = versions[0]
        # Older AltStore builds read the latest version from these root keys.
        app.update({
            "version": latest["version"],
            "versionDate": latest["date"],
            "versionDescription": latest["localizedDescription"],
            "downloadURL": latest["downloadURL"],
            "size": latest["size"],
        })

    return {
        "name": APP_NAME,
        "identifier": f"{bundle_id}.source",
        "subtitle": SUBTITLE,
        "description": DESCRIPTION,
        "website": f"https://github.com/{repo}",
        "iconURL": f"{pages_url}/icon.png",
        "tintColor": TINT_COLOR,
        "apps": [app],
        "news": news,
    }


def landing_page(source, pages_url):
    source_url = f"{pages_url}/apps.json"
    app = source["apps"][0]
    latest = app.get("version")
    ipa = app.get("downloadURL")
    esc = html.escape
    add_link = f"sidestore://source?url={quote(source_url, safe='')}"
    alt_link = f"altstore://source?url={quote(source_url, safe='')}"
    latest_html = (
        f'<p>Latest: <b>{esc(latest)}</b> · <a href="{esc(ipa)}">download the IPA</a></p>'
        if latest else "<p>No release published yet.</p>"
    )
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{esc(APP_NAME)}</title>
<style>
  :root {{ color-scheme: light dark; }}
  body {{ font: 17px/1.5 -apple-system, system-ui, sans-serif; max-width: 34rem;
         margin: 2.5rem auto; padding: 0 1.25rem; }}
  img {{ width: 96px; height: 96px; border-radius: 22px; }}
  .button {{ display: block; text-align: center; padding: .8rem 1rem; margin: .6rem 0;
            border-radius: 12px; background: #e00; color: #fff; text-decoration: none;
            font-weight: 600; }}
  .button.secondary {{ background: transparent; color: inherit; border: 1px solid #8886; }}
  code {{ word-break: break-all; font-size: .9em; }}
</style>
</head>
<body>
<img src="icon.png" alt="">
<h1>{esc(APP_NAME)}</h1>
<p>{esc(DESCRIPTION)}</p>
{latest_html}
<a class="button" href="{esc(add_link)}">Add source to SideStore</a>
<a class="button secondary" href="{esc(alt_link)}">Add source to AltStore</a>
<p>Or add it by hand (Sources → +):<br><code>{esc(source_url)}</code></p>
<p><a href="{esc(source['website'])}">Source code</a> · GPL-3.0</p>
</body>
</html>
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--releases", required=True, help="gh api releases JSON")
    parser.add_argument("--repo", required=True, help="owner/name")
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--pages-url", required=True, help="no trailing slash")
    parser.add_argument("--icon", default="source/icon.png")
    parser.add_argument("--out", default="site")
    args = parser.parse_args()

    releases = json.loads(Path(args.releases).read_text(encoding="utf-8"))
    pages_url = args.pages_url.rstrip("/")
    source = build_source(releases, args.repo, args.bundle_id, pages_url)

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    (out / "apps.json").write_text(
        json.dumps(source, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    (out / "index.html").write_text(landing_page(source, pages_url), encoding="utf-8")
    shutil.copyfile(args.icon, out / "icon.png")
    count = len(source["apps"][0]["versions"])
    print(f"Wrote {out}/apps.json with {count} version(s) for {args.bundle_id}")


if __name__ == "__main__":
    main()
