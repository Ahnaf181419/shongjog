# First-aid drafts waiting for a clinician

**Nothing in this folder is in the app.** These are 110 draft passages. No clinician has checked them. They stay here until someone qualified signs them, one by one.

| File | What it is |
|---|---|
| `sign-off.md` | The sheet a reviewer reads and fills in |
| `drafts.json` | The full drafts: Bangla, English, keywords, source, exact quote, notes |

## Who should sign

- A registered doctor (BMDC) who has done emergency, child or community health work.
- Childbirth and newborn rows: a doctor or midwife who delivers babies.
- Snakebite rows: a doctor who treats snakebite in Bangladesh.
- Suicide and violence rows: a mental health or protection specialist.
- Signal, storm, fire and building rows: BMD, the fire service or a disaster officer. A doctor alone is not enough.

The person who wrote a draft must not sign it.

## How to review

1. Open `sign-off.md`. Start at the top: priority 1 is what can kill in minutes.
2. Read the notes under the table. They show where WHO, IFRC, UNICEF and CDC disagree, and which lines have no source.
3. Read the Bangla aloud. Would a frightened person with little schooling follow it?
4. Open the source link if you doubt a fact. The exact quote is in `drafts.json`. It supports the key fact, not every line.
5. Fill in your name, the date, and `OK` or the change you want.

Rejecting a row is fine. A missing passage is safer than a wrong one.

A script compared the quotes with their source pages on 24 December 2026. It could not open cdc.gov, which refuses scripts, so **check the 24 CDC quotes by hand**.

## What signing means

You are saying: this Bangla and English text is safe to read to someone in an emergency in Bangladesh today. It covers that exact text only. If a word changes later, it needs a new signature.

## How an approved passage gets into the app

1. Copy the reviewer's changes into `drafts.json`, in both languages. For each approved row set `"status": "approved"` and add `"reviewer": "Full name, qualification"` and `"review_date": "YYYY-MM-DD"`.
2. Run `python3 tools/review_drafts.py check`, then `sheet`. `sheet` stops if the page has answers that are not in `drafts.json` yet.
3. Run `python3 tools/review_drafts.py promote`. It prints only approved passages and writes nothing.
4. A person pastes that output into `tools/corpus.json` and `assets/data/corpus.json`, then rebuilds and checks the knowledge base as in [the corpus guide](../guides/corpus.md).
5. Run `flutter test test/unit/content_safety_test.dart test/unit/review_drafts_test.dart`. The first blocks known dangerous phrases. The second blocks any draft that reached the app without a signature.
6. Record the sign-off in [the medical review checklist](../guides/medical-review-checklist.md).
