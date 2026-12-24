# Shongjog (সংযোগ)

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter) ![Dart](https://img.shields.io/badge/Dart-%5E3.12.0-0175C2?logo=dart) ![Android](https://img.shields.io/badge/Android-arm64--v8a-3DDC84?logo=android) ![Gemma](https://img.shields.io/badge/Gemma%204-on--device-4285F4?logo=google)

*"it works when the internet doesn't."*

[![Download APK](https://img.shields.io/badge/Download-APK-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Ahnaf181419/shongjog/releases/latest)

Shongjog is an offline-first Bangla emergency companion for Bangladesh, covering **12 hazard types** and **13 first-aid topics**. **Gemma 4 runs entirely on-device** via LiteRT-LM over Bangla passages that each name their source, so guidance is available in airplane mode. Voice input uses the phone's own speech recogniser, which on many phones needs internet for Bangla. Online it adds the official warnings of the Bangladesh Meteorological Department, live weather and world disaster feeds; with no internet at all it forms a Bluetooth / Wi-Fi Direct mesh carrying text, media and full-duplex voice calls between nearby phones.

Targets Android `arm64-v8a` only — local model inference requires it.

---

## Table of Contents

- [Download](#download) · [Features](#features) · [Quick Start](#quick-start)
- [Firebase Setup (required to build)](#firebase-setup-required-to-build)
- [Building](#building) · [Testing](#testing) · [Architecture](#architecture)
- [Configuration](#configuration) · [Documentation](#documentation) · [Contributing](#contributing)

---

## Download

Grab the latest APK from [**Releases**](https://github.com/Ahnaf181419/shongjog/releases/latest).

- Requires an **arm64-v8a** Android device (nearly all phones from the last several years), **minSdk 26**.
- Not on the Play Store — allow "Install from unknown sources" for your browser or file manager.
- The offline AI model (Gemma 4 E2B, **2.47 GB**; keep ~3 GB free) downloads only when you choose it. Quick cards, the triage wizard and the offline directory work without it.

---

## Features

### AI (Chat + 7 modules)

| Module | Path | Offline |
|---|---|---|
| Chat — grounded Bangla Q&A over the RAG corpus | Gemma 4 on-device | ✅ |
| AI Family Disaster Planner | Gemma 4 on-device | ✅ |
| AI Emergency Kit Generator | Gemma 4 on-device | ✅ |
| AI Risk Assessment | Gemma 4 on-device | ✅ |
| AI Situation Summary | Gemma 4 on-device | ✅ |
| AI Shelter Brief | Gemma 4 on-device | ✅ |
| AI Safety Re-Ranking (weighs live hazard proximity) | Gemma 4 on-device | ✅ |
| AI Damage Scanner (photo → damage type + severity) | Gemini vision | ☁ |

Every on-device module falls back to a deterministic result rather than an error.

### Core

- **Offline RAG** — 48 Bangla chunks across 22 topics, each tagged to a named source (WHO, BDRCS, CDC, MoDMR, IFRC, UNICEF, BMD). **Not yet reviewed by a clinician.** Keyword search finds the passage and shows it word for word before any AI text.
- **Voice** — Bangla STT through the phone's recogniser, with locale resolution and failure classification; Bangla TTS (bn-BD, bn-IN fallback), opt-in auto-read.
- **Bilingual** — Bangla-first with a complete English locale behind a toggle.
- **Shelter map** — GPS ranking of shelters, cached tiles, OSRM turn-by-turn routing, Nominatim/Overpass search. No Google Maps dependency. **The app ships no shelter list yet:** earlier builds carried invented locations, which were removed. A verified list is needed before shelters show offline.
- **Mesh comms** — text, images, video, voice notes and **full-duplex 8 kHz voice calls** over `nearby_connections` (P2P_CLUSTER) with a GMS-free Wi-Fi Direct fallback. Multi-hop SOS relay (dedup, 5-hop cap, 1-hour TTL) is unit-tested, but has not been proven across three real phones.
- **Triage wizard and guided first aid** — pure-Dart decision tree to 8 first-aid routes, then one spoken step at a time. No model involved.
- **Official warnings** — the Bangladesh Meteorological Department's own warnings for up to five places, checked in the background, with an all-clear.
- **Live hazard feeds** — GDACS, NASA EONET, USGS, Open-Meteo weather / marine surge / air quality. All key-less, all fail soft.
- **Safety net** — 25 quick cards, slide-to-confirm 999 dialer, 22-entry offline directory. SOS, danger and "I'm safe" messages go by SMS to family and saved contacts, with GPS when available, and need a cell signal but no internet. SOS also goes to 999, but we found no confirmation that 999 reads SMS, so **always call**.
- **Your choice** — names and questions go online only after a yes. Export, restore and delete your data, on the phone and online.
- **Coordinator console** — Firestore-backed live safe/danger counts, danger list, approvals with an unchangeable log, warnings to chosen districts, CSV export.

---

## Quick Start

```bash
git clone https://github.com/Ahnaf181419/shongjog.git
cd shongjog
flutter pub get
# → add android/app/google-services.json (see below) before building
flutter run -d <arm64-device-id> --release
```

### Prerequisites

| | |
|---|---|
| SDK | Flutter 3.x · Dart `^3.12.0` |
| Android | compileSdk 36 · targetSdk 36 · **minSdk 26** · Kotlin JVM 17 · AGP 9.x |
| Hardware | Physical **arm64-v8a** device required for inference |
| Storage | ~3 GB free for the model download |

> **x86_64 emulators run the UI only.** The APK ships arm64 libs exclusively, so every LiteRT-LM call fails on an emulator and the app degrades to corpus answers. Any model-bearing work needs real hardware.

---

## Firebase Setup (required to build)

**A fresh clone will not compile without this step.** `android/app/build.gradle.kts` applies the `com.google.gms.google-services` plugin, which needs `android/app/google-services.json` at build time. That file is **gitignored** — it is per-developer and never committed.

1. Create a Firebase project, add an Android app with applicationId **`dev.hackathon.shongjog`**.
2. Download `google-services.json` into `android/app/`.
3. Enable **Anonymous** sign-in (Authentication → Sign-in method), and **Email/Password** for coordinators ([how to make one](docs/operations/admin-access.md)).
4. Create a **Firestore** database.
5. Paste [`firestore.rules`](firestore.rules) into Firestore → Rules and publish.

> Step 5 is not optional. The rules enforce ownership binding and restrict access to safety reports (which carry name, phone and live GPS). The repo file is the source of truth, but **rules deploy from the console — committing them changes nothing until they are pasted**.

Firebase powers the coordinator panel and cloud-key delivery only. All init is wrapped in try/catch: with no network, or no Firebase project at all, the app still boots and the entire offline path works.

---

## Building

```bash
# Verified release build — this is the supported path
bash scripts/build_release.sh          # macOS/Linux; on Windows use Git Bash or WSL
```

The script builds, then **inspects the resulting APK** through 11 gates, and after them the Play bundle and the signature: LiteRT-LM libs present for arm64, arm64-only ABI, R8 stripped no MediaPipe/protobuf classes, Firebase wired, notification plugin packaged, **no API key compiled into `libapp.so`**, POST_NOTIFICATIONS declared, `<queries>` present for the speech recogniser, TTS, camera and file pickers, and the notification icon surviving resource shrinking.

Those gates exist because each one is a bug that shipped once. A missing `<queries>` block silently broke four features at once — Android 11 package visibility hides those services without raising an error.

```bash
flutter run                            # UI-only work on an emulator
flutter run -d <device> --release      # inference on real hardware
flutter build appbundle --release      # Play Store bundle
```

> The script stops when `android/key.properties` (your signing key) is missing. `ALLOW_DEBUG_SIGNING=1` builds a debug-signed APK for your own tests; never publish that one.

---

## Testing

```bash
flutter analyze --no-fatal-infos       # no errors, no warnings
flutter test
(cd test/rules && npm ci && npm test)  # database rules, needs Node and Java
flutter test test/unit/                # unit only
flutter test test/widget/              # widget only
```

Coverage includes WCAG contrast ratios, 1.5× text scaling, Bangla numeral conversion, STT locale resolution, admin layout under stress, mesh path-traversal resistance, mesh link stability, Firestore access control, and the tier-fallback chain.

---

## Architecture

```
lib/
├── app/         MaterialApp, routing, theme, MainShell, startup gate
├── core/        singletons — modelManager, connectivity, auth, notifications
├── rag/         retrievers, prompt builder, rumour checker
├── knowledge/   KB loader (passages, cards, search words)
└── features/    chat · voice · mesh_comm · shelter · triage · safe_beacon
                 planner · damage_scanner · admin · hazards · weather …
```

**Dependency rule:** `core/`, `rag/` and `knowledge/` do not depend on screens in `features/`, and can be unit-tested without a device. Code that needs a plugin sits behind an adapter that hands plain types inward.

### Load-bearing rules

1. **Engine registration** — `FlutterGemma.initialize(inferenceEngines: [LiteRtLmEngine()])` must run before any model call. `flutter_gemma` 1.x registers no engine on its own.
2. **Model format** — `.litertlm` only. The repo's lone `.task` is a web/WASM build the Android runtime cannot open.
3. **Singleton access** — go through `modelManager` (implements `LocalLlm`). Never call `FlutterGemma.getActiveModel()` from UI code.
4. **Context window** — `maxTokens` is exactly `1024`; `.litertlm` refuses to allocate tensors below it. Reply cap is `maxOutputTokens: 256`.
5. **Session lifecycle** — one session per query, closed in a `finally`. Native sessions hold a KV cache; leaking them exhausts memory in a handful of questions.
6. **Answer order** — the text from a named source first and at once, then AI below it: cloud when online and allowed, otherwise on-device Gemma. Nothing goes to the cloud before the user says yes. Household facts go to the cloud only if the user turns that on in Settings.

### Generation tiers

```
shelter-shaped query → pure-Dart haversine ranker (microseconds, no model)
        ↓
FIRST   verified passage or first-aid card, word for word, with its source
        nothing found → says so, and offers 999
        ↓ below it, marked as AI
CLOUD   gemini-3.1-flash-lite → -preview → gemma-4-26b-a4b-it   (online, with consent)
PHONE   Gemma 4 E2B on-device          (90s ceiling)
```

The verified text and the phone's own AI need no network.

---

## Configuration

### Cloud AI key

The published APK ships with **no key compiled in** — a `--dart-define` key is a plaintext literal in `libapp.so` that one `grep` recovers from any public download, and Dart obfuscation renames symbols, not string constants. Instead the app fetches a key at launch from Firestore `config/cloud_ai` (readable by signed-in clients, writable by none) and caches it in Android Keystore via `flutter_secure_storage`.

Set `geminiApiKeys` (array) or `geminiApiKey` (string) on that document. Blanking it revokes the key on every installed device at next launch, with no new release. A build gate fails the release if a key is ever found in the binary.

For local development only, `.env` / `--dart-define=GEMINI_API_KEY=…` still works as a last-resort fallback.

### Preferences

| Setting | Source |
|---|---|
| Theme (System/Light/Dark) | `lib/core/theme_controller.dart` |
| Language (বাংলা / English) | `lib/core/locale_controller.dart` |
| Model variant | auto by RAM tier — ≤4 GB low, ≤8 GB mid → **E2B**; >8 GB high → **E4B**. Overridable in Settings. |
| Mesh media → gallery | opt-in, default off |

### Key files

| Path | Purpose |
|---|---|
| `firestore.rules` | Access control — **paste into the console to take effect** |
| `scripts/build_release.sh` | Build + 10-gate APK verification |
| `android/app/proguard-rules.pro` | Load-bearing R8 `-keep` rules for MediaPipe/Protobuf/ODML |
| `android/app/src/main/AndroidManifest.xml` | 19 permissions + `<queries>` for speech, TTS, camera, pickers |
| `assets/data/corpus.json` | 48 Bangla chunks, 22 topics |
| `assets/data/search_words.json` | Synonyms, stop words and endings for offline search (Bangla, English, Banglish) |
| `assets/shelter/cyclone_shelters.geojson` | Shelter locations (empty until a verified list is added) |
| `assets/data/emergency_directory.json` | 22-entry emergency directory |
| `lib/l10n/app_bn.arb`, `app_en.arb` | UI strings |
| `training/`, `eval/` | LoRA SFT dataset (179 examples) + 50-query eval harness |

---

## Documentation

Full docs live in [`docs/`](docs/) — start at [`docs/PROJECT-STATUS.md`](docs/PROJECT-STATUS.md).

- [`docs/architecture.md`](docs/architecture.md) — technical architecture
- [`docs/design.md`](docs/design.md) — design system, tokens, accessibility
- [`docs/prd.md`](docs/prd.md) — product requirements
- [`docs/kaggle-writeup.md`](docs/kaggle-writeup.md) — hackathon submission writeup

## Contributing

See [`docs/CONTRIBUTING.md`](docs/CONTRIBUTING.md). Conventional commits; `flutter analyze` clean and the full suite green before pushing.

## License

MIT — see [`LICENSE`](LICENSE).

---

## Screenshots

<table>
  <tr>
    <td><img src="docs/screenshots/0.jpeg" width="280"></td>
    <td><img src="docs/screenshots/1.jpeg" width="280"></td>
    <td><img src="docs/screenshots/2.jpeg" width="280"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/3.jpeg" width="280"></td>
    <td><img src="docs/screenshots/4.jpeg" width="280"></td>
    <td><img src="docs/screenshots/5.jpeg" width="280"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/6.jpeg" width="280"></td>
    <td><img src="docs/screenshots/7.jpeg" width="280"></td>
    <td><img src="docs/screenshots/8.jpeg" width="280"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/9.jpeg" width="280"></td>
    <td><img src="docs/screenshots/10.jpeg" width="280"></td>
    <td><img src="docs/screenshots/11.jpeg" width="280"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/12.jpeg" width="280"></td>
    <td><img src="docs/screenshots/13.jpeg" width="280"></td>
    <td><img src="docs/screenshots/14.jpeg" width="280"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/15.jpeg" width="280"></td>
    <td><img src="docs/screenshots/16.jpeg" width="280"></td>
    <td><img src="docs/screenshots/17.jpeg" width="280"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/18.jpeg" width="280"></td>
    <td><img src="docs/screenshots/19.jpeg" width="280"></td>
    <td><img src="docs/screenshots/20.jpeg" width="280"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/21.jpeg" width="280"></td>
    <td><img src="docs/screenshots/22.jpeg" width="280"></td>
    <td><img src="docs/screenshots/23.jpeg" width="280"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/24.jpeg" width="280"></td>
    <td><img src="docs/screenshots/25.jpeg" width="280"></td>
    <td><img src="docs/screenshots/26.jpeg" width="280"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/27.jpeg" width="280"></td>
    <td></td>
    <td></td>
  </tr>
</table>
