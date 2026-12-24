# Shongjog: project status

**Updated 2026-12-24.** This page says what is true today, including what is not proven. Older milestones are in [CHANGELOG.md](CHANGELOG.md).

**Not ready for public release.** The app is built and passes its automatic checks. The points under "Before release" are open.

## What the app does now

| Area | State |
|---|---|
| Warnings | Official warnings of the Bangladesh Meteorological Department for up to five places, checked about every 15 minutes, also when the app is closed. Second source: GDACS. Three loudness levels, an all-clear, and steps for this household. |
| Family | One household for the plan, kit, risk and reminders. "Are you OK?" by SMS. Pairing by code, so that a "safe" from nearby phones can be proven. |
| SOS | Press and hold, spoken countdown, repeated location until it is ended. |
| Assistant | Text from a named source or a first-aid card first, also without internet. AI text comes below it, is marked, and can be reported. |
| Guided first aid | One spoken step at a time, with a beat for chest compressions. |
| Your data | Export, restore and delete on the phone; delete what is online; a page that says what goes online. Names and questions go out only after a yes. |
| Coordinator console | Warnings to chosen districts, how many phones they reached, photos with damage reports, CSV export, and a log that nobody can change. |

## Checked automatically

- `flutter analyze` without errors or warnings, and the full test suite. CI runs both on every push except to `main`.
- The database rules against a local emulator (`test/rules`), as a citizen, another citizen and an admin.
- `scripts/build_release.sh` inspects every release build. Size: about 33 MB for one phone.
- The offline search against 50 questions kept apart for testing. The right text comes first for 22 of the 40 questions it should answer and is among the first three for 30 of them. All 10 off-topic questions are refused. The aim is 32 and 38.

## Not proven

- **Nothing here has been tried on a real phone since these changes.** That covers alarm sound, warnings with the app closed on phones that limit background work, SMS, the microphone, Bangla speech, the widget, TalkBack, scanning a code, and restoring a backup.
- SOS relay over three real phones.
- The AI model on the phone. An emulator cannot run it.

## Before release

- A clinician has not reviewed the 48 passages, the 25 cards or the drafts in [review/](review/). Until then nobody may call them verified.
- A native speaker has not reviewed all Bangla texts.
- There is no shelter list. Earlier builds had invented places, which were removed.
- The new database rules have to be put live, with an admin account. Steps: [operations/admin-access.md](operations/admin-access.md).
- A signing key. Without it, builds are signed for testing only.
- The gaps marked `[TO FILL]` in the [privacy policy](privacy/privacy-policy.md) and the [Play Store papers](play/play-console.md), and a lawyer's view on the terms of the online AI.
- Written consent of the weather office for using its warnings. The free weather service is for non-commercial use only.

## Numbers

| | |
|---|---|
| Passages with a named source | 48 in 22 topics |
| First-aid cards | 25, without a source on record |
| Numbers in the emergency directory | 22 |
| Shelters | 0 |
| Android | 8.0 (API 26) and newer, `arm64-v8a` only |
| AI model on the phone | Gemma 4 E2B, 2.47 GB, downloaded only when chosen |
