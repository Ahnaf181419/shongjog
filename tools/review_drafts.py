#!/usr/bin/env python3
"""Look after the unreviewed first-aid drafts in docs/review/drafts.json.

  python3 tools/review_drafts.py check      validate every draft
  python3 tools/review_drafts.py sheet      rewrite docs/review/sign-off.md
  python3 tools/review_drafts.py promote    print approved drafts as corpus JSON

This script never writes to assets/. A person pastes the promoted JSON in.
"""
import json
import sys
from datetime import date
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent.parent
DRAFTS = ROOT / "docs/review/drafts.json"
SHEET = ROOT / "docs/review/sign-off.md"
CORPUS = ROOT / "assets/data/corpus.json"

DOMAINS = {
    "WHO": "who.int", "BDRCS": "bdrcs.org", "MoDMR": "modmr.gov.bd",
    "BMD": "bmd.gov.bd", "UNICEF": "unicef.org", "CDC": "cdc.gov",
    "IFRC": "ifrc.org",
}
TEXT_FIELDS = ("id", "topic", "bn", "en", "source_org", "source_title",
               "source_url", "source_quote", "status")
WORDS = range(60, 121)


def on_domain(url, domain):
    parts = urlsplit(url)
    host = parts.hostname or ""
    return parts.scheme == "https" and (host == domain or host.endswith("." + domain))


def is_past_date(value):
    try:
        return date.fromisoformat(value) <= date.today()
    except (TypeError, ValueError):
        return False


def problems(items, corpus_ids):
    """Every reason these drafts are not fit to show a reviewer or promote."""
    out, seen = [], set()
    for n, item in enumerate(items):
        def bad(why, name=item.get("id") or f"item {n}"):
            out.append(f"{name}: {why}")

        for field in TEXT_FIELDS:
            if not isinstance(item.get(field), str) or not item[field].strip():
                bad(f"{field} is missing")
        if not isinstance(item.get("notes"), str):
            bad("notes is missing")
        if item.get("id") in seen:
            bad("id is used twice")
        if item.get("id") in corpus_ids:
            bad("id is already in the live corpus")
        seen.add(item.get("id"))
        if item.get("priority") not in (1, 2, 3):
            bad("priority must be 1, 2 or 3")
        for field in ("bn", "en"):
            count = len(str(item.get(field, "")).split())
            if count not in WORDS:
                bad(f"{field} has {count} words, needs 60 to 120")
        for field, least in (("keywords_bn", 3), ("keywords_en", 1)):
            words = item.get(field)
            if not isinstance(words, list) or len(words) < least or \
                    not all(isinstance(w, str) and w.strip() for w in words):
                bad(f"{field} needs at least {least}")
        if len(str(item.get("source_quote", "")).split()) >= 50:
            bad("source_quote must be under 50 words")
        domain = DOMAINS.get(item.get("source_org"))
        if domain is None:
            bad("source_org is not on the allowed list")
        elif not on_domain(str(item.get("source_url", "")), domain):
            bad(f"source_url is not an https page on {domain}")
        if item.get("status") not in ("unreviewed", "approved"):
            bad("status must be unreviewed or approved")
        elif item["status"] == "approved":
            if not str(item.get("reviewer") or "").strip():
                bad("approved without a reviewer name")
            if not is_past_date(item.get("review_date")):
                bad("approved without a real review_date (YYYY-MM-DD)")
    return out


def sheet(items):
    def cell(text):
        return " ".join(str(text).split()).replace("|", "\\|")

    lines = [
        "# Sign-off sheet",
        "",
        "Made from `drafts.json` by `python3 tools/review_drafts.py sheet`. Do not edit the text here.",
        "Nothing on this page is in the app. Priority 1 is first because it matters most.",
        "Some rows have open questions. They are in the notes under the table: read them before you sign.",
        "",
        "| Priority | Id | Topic | Bangla text | Source | Reviewer name | Date | OK / change |",
        "|---|---|---|---|---|---|---|---|",
    ]
    for item in sorted(items, key=lambda i: i["priority"]):
        link = f"[{cell(item['source_org'])}: {cell(item['source_title'])}](<{item['source_url']}>)"
        signed = " | |"
        if item["status"] == "approved":
            signed = f" {cell(item['reviewer'])} | {item['review_date']} | OK"
        lines.append(f"| {item['priority']} | {item['id']} | {cell(item['topic'])} | "
                     f"{cell(item['bn'])} | {link} |{signed} |")
    lines += ["", "## Notes for the reviewer", ""]
    lines += [f"- **{i['id']}**: {cell(i['notes'])}" for i in items if i["notes"].strip()]
    return "\n".join(lines) + "\n"


def answers(text):
    """What a reviewer typed on the sheet: id -> [name, date, OK or change]."""
    rows = [line.split("|") for line in text.splitlines() if line[:3] in ("| 1", "| 2", "| 3")]
    return {row[2].strip(): [c.strip() for c in row[-4:-1]] for row in rows}


def unsaved(old, new):
    """Rows whose name or date on the old sheet would be lost."""
    fresh = answers(new)
    return [i for i, a in answers(old).items() if any(a) and fresh.get(i, [])[:2] != a[:2]]


def promoted(items):
    """Approved drafts only, in the exact shape of assets/data/corpus.json."""
    return [{
        "id": i["id"], "topic": i["topic"], "lang": "bn",
        "source": f"{i['source_org']} {i['source_title']}",
        "text": i["bn"], "keywords_bn": i["keywords_bn"], "text_en": i["en"],
        "source_en": f"{i['source_org']} {i['source_title']}",
        "keywords_en": i["keywords_en"],
    } for i in items if i["status"] == "approved"]


def self_test():
    good = {
        "id": "x", "topic": "t", "priority": 1, "bn": "ক " * 60, "en": "a " * 60,
        "keywords_bn": ["ক", "খ", "গ"], "keywords_en": ["a"], "source_org": "WHO",
        "source_title": "T", "source_url": "https://www.who.int/x",
        "source_quote": "q", "status": "unreviewed", "notes": "",
    }
    signed = {"status": "approved", "reviewer": "Dr A", "review_date": "2026-01-02"}
    assert problems([good], set()) == []
    assert problems([{**good, **signed}], set()) == []
    assert promoted([good]) == [] and len(promoted([{**good, **signed}])) == 1
    for change in (
        {"source_url": "https://who.int.evil.com/x"}, {"source_url": "http://who.int/x"},
        {"source_url": "https://evil.com/who.int"}, {"source_org": "Blog"},
        {"bn": "ক " * 59}, {"en": "a " * 121}, {"source_quote": "q " * 50},
        {"keywords_bn": ["ক"]}, {"priority": 4}, {"status": "ok"}, {"notes": None},
        {**signed, "reviewer": " "}, {**signed, "review_date": "soon"},
        {**signed, "review_date": "9999-01-01"},
    ):
        assert problems([{**good, **change}], set()), change
    blank = sheet([good])
    filled = blank.replace("| | | |", "| Dr A | 2026-01-02 | OK |")
    assert filled != blank and unsaved(filled, blank) == ["x"] and unsaved(blank, blank) == []
    assert unsaved(filled, sheet([{**good, **signed}])) == []
    assert problems([good, good], set()) and problems([good], {"x"})


def main(command):
    self_test()
    items = json.loads(DRAFTS.read_text(encoding="utf-8"))
    live = {c["id"] for c in json.loads(CORPUS.read_text(encoding="utf-8"))}
    found = problems(items, live)
    if found:
        print("\n".join(found), file=sys.stderr)
        return 1
    if command == "check":
        print(f"OK: {len(items)} drafts, {len(promoted(items))} approved")
    elif command == "sheet":
        fresh = sheet(items)
        lost = unsaved(SHEET.read_text(encoding="utf-8"), fresh) if SHEET.exists() else []
        if lost:
            print("Refused: the sheet has answers that are not in drafts.json yet. "
                  "Copy them over, or clear those cells: " + ", ".join(lost), file=sys.stderr)
            return 1
        SHEET.write_text(fresh, encoding="utf-8")
        print(f"Wrote {SHEET.relative_to(ROOT)}")
    else:
        ready = promoted(items)
        if not ready:
            print("Refused: no draft is approved with a reviewer name and date.", file=sys.stderr)
            return 1
        print(json.dumps(ready, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in ("check", "sheet", "promote"):
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1]))
