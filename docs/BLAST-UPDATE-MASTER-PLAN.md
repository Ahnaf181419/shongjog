# SHONGJOG 2.0 — সংযোগ ককপিট (The Cockpit Update)

> **The Big Blast Update — Master Plan.** Synthesized 2026-12-22 from a full-repo audit
> (feature inventory, UI/UX audit, performance audit, backlog scan) + market research
> (FEMA, Life360, Zello, Google Personal Safety, Android haptics guidance, Flutter
> showcase apps incl. Eloquent — Google's own Gemma/LiteRT-LM Flutter reference app).
> Evidence citations point to files/lines in this repo as of commit `903676c`.

---

## The Vision

**From:** an emergency *toolkit* you open in a crisis.
**To:** a **state-adaptive life-safety companion** that is alive every day, belongs to
your household, and when the worst hour comes it *removes everything that isn't saving
your life*.

The three strategic insights this plan is built on:

1. **The #1 retention mechanic in this category is the household graph, not the hazard.**
   Life360: 100M MAU, 5 opens/day — because the app holds *your people*, not content.
   Shongjog can do the one thing Life360 cannot: **family check-in over mesh + SMS when
   the network is dead.** That is the wedge. That is what makes this app *theirs*.

2. **Bangladesh's killers are flood and cyclone, and nobody serves alerts well for
   low-literacy Bangla users.** Google does earthquakes (AEAS is live in BD). BMD's app
   is weather-only. FFWC flood warnings have no mainstream app surface. The alert layer
   is the only feature with *self-generated re-engagement* — it is the heartbeat.

3. **Crisis UX demands "two UIs, one app"** (Yerkes–Dodson: complex/unfamiliar tasks
   collapse first under arousal; Lupien: novelty + unpredictability = stress).
   Crisis mode is not a new design — it is the same app the user already knows,
   **radically simplified: 3 giant targets. সাহায্য চাই / আমি ঠিক আছি / আশ্রয়.**
   Familiarity is the anti-panic feature. Your `design_showcase/` cockpit concept
   had the right instinct — implement it with *restraint: remove, don't add.*

---

## Executive summary of what the audit found

**Strengths (keep, don't touch):** AAA-verified token system with locked hue and
semantic ink/fill separation (`theme.dart`), 972 passing tests, pure-Dart RAG core,
real fallback tiers, 35 finished screens, unusually honest engineering comments.

**Critical defects (Phase 0):** cold start is network-hostage (up to tens of seconds
black screen on 2G); 2.47 GB model download dies when backgrounded; chat history is
one non-atomic write away from silent loss; **voice input is not actually offline**
(Vosk is a stub; `speech_to_text` is online-only) while the README/PRD still claim
offline voice; situation-summary "AI module" never calls a model.

**Premium gaps:** motion maturity 6/10 (no springs, no shared transitions, zero
`RepaintBoundary`, zero `TickerMode`); default **Google violet leaks onto Home** via
undefined M3 `tertiary*` color roles (`home_screen.dart:568-595`); 3 infinite
animations ignore `disableAnimations`; LLM answers render as chat prose instead of
sourced cards (Google's Eloquent — same stack, Top-20 App Store — renders answers as
structured, source-cited cards).

**Dead/stickiness gaps:** 6 dead files including a *fully built* AirQualityCard never
mounted and a proactive intelligence engine never wired (the Settings "insights"
toggle controls nothing); no household profile, no alert layer, no check-in loop.

---

# PHASE 0 — Trust & Foundation *(~1 week — fix the lies, leaks, and jank)*

Nothing premium is possible on a foundation that lies or loses data. Every item here
is a defect fix, not a feature.

### 0.1 Make the app honest (the product's core claim)
| What | Where | Action |
|---|---|---|
| Voice input is online-only but sold as offline | `vosk_stt_provider.dart:44-60`, README, PRD §164/§222 | Fork `vosk_flutter` with `compileSdk 35` (4 options already documented in the file header) OR integrate **sherpa-onnx** (maintained, offline Bangla models) as the STT provider. Until shipped: change copy to "অনলাইনে ভয়েস" and mark the offline STT row as "আসছে" — never ship a claim the code can't cash. |
| Situation summary never calls the model | `situation_summary_service.dart:98-108` (prompt built, discarded, `// ignore: dead_code`) | Wire `modelManager.generate()` behind the existing deterministic path; demote the module name if not. |
| Docs drift in both directions | `docs/PROJECT-STATUS.md`, `advisor-plans/README.md` | One-hour reconciliation sweep: planner/SOS-composer/race-guard are DONE but marked pending; SMS queue + slide-to-confirm tests are DONE; inventory counts wrong. |

### 0.2 Stop losing user data
- **Atomic chat persistence** (advisor-plan 009): temp-file + rename in `chat_store.dart`
  and `mesh_chat_store.dart`; append-only log instead of O(n²) full-file rewrite per
  message. Today a crash mid-write silently returns `[]` — the user loses their entire
  history with no error. *Data loss in a life-safety app is the worst bug class there is.*
- Cap chat history (persist last ~200 turns, send last ~10 to cloud) — bounds RAM, disk,
  and per-turn cloud latency.

### 0.3 Make it fast (cold start is network-hostage)
- **`runApp()` first** (`main.dart:103-147`): Firebase init, anonymous auth, Firestore
  key fetch, device registration currently *await before first frame* — seconds-to-30s
  of black screen on flaky rural 2G, the target network. Move all of it into the
  splash's 1600 ms window / background tasks with reactive status chips. Keep the
  offline catch-all semantics.
- **Switch the 2.47 GB model download to `background_downloader`** — it's already in
  `pubspec.yaml` and *never imported*. The hand-rolled `HttpClient` loop
  (`model_manager.dart:302-372`) dies on background/screen-lock. Add cancel +
  Wi-Fi-only guard + metered-network warning. This is the worst first-use flow in the app.
- **Lazy tab mounting + deferred GPS**: `main_shell.dart:361-368` builds all 5 tabs on
  frame one; the offstage Shelter tab fires a *location permission dialog from an
  invisible tab* while 3 home cards race concurrent GPS fixes. Guard `_buildTab` with
  a visited-set; trigger map init on first visibility; one shared position provider
  fanning out to weather/marine/AQ/map (one prompt, one fix).
- **`RepaintBoundary` + `TickerMode`**: zero of either in the app. Wrap the glow tile,
  pulse dots, user marker, message bubbles; stop the map pulse ticker while offstage.
  One-line wrappers; kills whole-screen repaints at 30-120 Hz.

### 0.4 Kill the visual bugs
- **Fill the undefined `ColorScheme` roles** (`theme.dart:398-418`): `tertiary`,
  `tertiaryContainer`, `onTertiaryContainer`, `errorContainer`, `onErrorContainer` are
  never set, so `_SafeBeaconTile` on Home renders in Flutter's default **Google violet** —
  off-brand on the most-seen screen. Map tertiary → the success/teal family (the "I'm
  safe" tile is semantically safe = green anyway).
- **Fix 3 infinite animations ignoring `disableAnimations`** (mesh tile glow, offline
  dot pulse, shelter pulse) — accessibility violation of the app's own design doc.
- **Wire or delete the dead 6**: mount `AirQualityCard` on Home (it's complete, 316
  lines, never mounted); revive `intelligence_engine` + proximity notifications as the
  Cockpit brain in Phase 1 or delete them; remove the lying "insights" toggle or make
  it control the revived engine.

**Phase 0 exit criteria:** airplane-mode cold start < 2 s on a 2 GB RAM device;
`flutter analyze` clean; chat survives a kill-mid-write; zero off-palette pixels on
Home; no claim in the README the code can't cash.

---

# PHASE 1 — The Cockpit: state-adaptive app shell *(~2 weeks)*

The signature feature. The app's entire surface reorganizes around a
**`ThreatState`** — `peace / watch / warning / crisis` — derived from:

- Live hazard feeds (GDACS/USGS/EONET — already fetched, currently only displayed)
- Open-Meteo weather thresholds (already fetched)
- Manual/admin broadcast triggers (already built — Firestore broadcasts)
- Seasonal calendar (cyclone season Mar–May / Sep–Nov)

### 1.1 `ThreatStateService` (new, `lib/core/`)
Pure-Dart state machine + ChangeNotifier. Inputs already exist in the codebase; this
is the missing brain. **Revive the dead `intelligence_engine.dart` +
`proximity_notification_service.dart` as its inputs** — they were built for exactly
this and never wired.

### 1.2 Home becomes the Cockpit
- **peace**: today's dashboard (weather, hazards, tips, household card) — richer, but
  re-ordered around *the household* (Phase 2), not generic info.
- **watch** (e.g. cyclone signal 1-4, heavy rain warning): persistent banner strip,
  prep-checklist card surfaces, shelter distance becomes prominent.
- **warning/crisis**: **radical subtraction** — the cockpit collapses to 3 giant
  targets (সাহায্য চাই / আমি ঠিক আছি / আশ্রয়) + one line of "what to do now"
  guidance. Same layout skeleton, same colors, same voice — *familiarity is the
  anti-panic feature*. No new affordances invented in the moment of crisis.
- Transition: `AnimatedSwitcher` fade-through, never slide-in-your-face.

### 1.3 Voice reads the state
TTS announces state changes (opt-in, respects existing `pref_auto_read`):
"ঘূর্ণিঝড় সতর্কতা জারি হয়েছে — এখনই আশ্রয়কেন্দ্রের দূরত্ব ২.৪ কিলোমিটার।"

**Phase 1 exit criteria:** state flows from feeds → UI in < 60 s; crisis mode shows
3 targets and nothing else; reduced-motion + TalkBack respected; every state change
has haptic + optional voice + visual redundancy.

---

# PHASE 2 — "বাড়ি" (Household): the stickiness core *(~2 weeks)*

The proven #1 category mechanic, adapted to Bangladesh: **the app holds my people,
my place, my plan, my blood type.**

### 2.1 Household profile (extend `profile_screen.dart` + planner's `family_profile.dart`)
- Members: name, relation, age, **walks-with-help?** (evacuation planning), medical
  needs, blood group. Photo, voice label. All offline.
- The planner/kit/risk modules already collect most of this — make the household the
  **single source** they read from, and make their outputs *persist as the household's
  plan* (today the generated plan is a dead-end result screen).

### 2.2 "আমি ঠিক আছি" 2-tap check-in (extend `safety_status_screen.dart`)
Today's safe-beacon is a screen you must navigate to. Make it:
- A Home card + notification quick action: **one tap → GPS + mesh broadcast + SMS to
  every household contact** (the SmsQueue already exists and persists).
- Household members' last check-ins (time + "ঠিক আছে"/"বিপদে") shown on the Home
  household card — offline via mesh, online via Firestore (coordinator panel already
  receives safety reports — surface them back to the family).

### 2.3 Personalized everything
- Chat prompt already injects district; inject household facts: "আপনার ৩ মাসের
  শিশু আছে" → ORS answers change. This is the "feels like mine" moment in the AI.
- Shelter ranker already weighs proximity; add household walking ability.

### 2.4 Seasonal readiness loop (streak-lite — research says daily streaks are wrong here)
- Cyclone-season checklist (12 items, voice-narrated), progress ring on the household
  card, weekly 10-second spoken Bangla tip (revives the dead insights engine), drill
  reminders tied to national drill days. Ring, not streak — no daily payoff to lose.

**Phase 2 exit criteria:** a user with a household profile gets measurably different
answers, shelter ranking, and crisis-mode copy than a default user; check-in works
end-to-end in airplane mode via mesh; the plan they generate is saved, shareable,
and re-openable.

---

# PHASE 3 — Alert Mode: the heartbeat *(~2 weeks)*

The only self-reactivating retention loop — and the empty market position
(BD flood/cyclone alerts for low-literacy users).

### 3.1 Warning ingestion
- BMD warnings + FFWC flood forecasts (scrape/RSS/CAP where public) + existing GDACS
  feeds → the `ThreatStateService` from Phase 1.
- **Full-screen spoken alert**: severity + source + time + **কী করবেন (what to do
  now)** — an alert without an action is noise. Full-screen takeover, strongest
  reserved haptic pattern, TTS reads it aloud, countdown-free (never rush a user in
  distress — per design doc §2).
- Alert trust is sacred (Google killed AEAS in Brazil over one false alarm): every
  alert shows source + timestamp; dedupe; severity-gated.
- **SMS fallback channel** when data is down (FEMA's text-to-43362 pattern).

### 3.2 SOS upgrades (pattern-copy from Android Personal Safety — cheap, high value)
- Power-button ×5 trigger → spoken countdown → cancel window → auto-SMS with
  location to household + 999 handoff.
- **Lock-screen medical card**: blood group, allergies, medications, household
  contact — readable while the phone is locked (responder-facing). This is the single
  highest-leverage personalization in the space: it works when you can't.

**Phase 3 exit criteria:** a real BMD cyclone signal surfaces in < 5 min; alert
screen passes the wet-hands/shaking-hands test (3 targets, 48dp+, read-aloud);
medical card visible on lock screen; false-positive rate ~0 (severity gating).

---

# PHASE 4 — Premium craft layer *(~2 weeks)*

The $10k-tier feel. Systematic, not sprinkled.

### 4.1 Motion system (currently 6/10, zero tokens)
- Add **motion tokens** to `ShongjogTheme`: duration scale (fast 150 / base 250 /
  slow 350 / sheet 400 ms), one spring family (`Cubic(0.2, 0, 0, 1)` ease-out +
  spring physics for the pill nav), interruptible everywhere.
- Replace default `MaterialPageRoute` with the **fade-through** transition the design
  doc already specs but the code never implemented.
- Signature moments (3, no more): waterline splash (exists — refine), cockpit state
  morph, SOS confirm. **Rive** for the SOS knob and empty states if time allows.
- Kill the fake-typewriter latency penalty: reveal per-word at ~12 ms or cap the
  typewriter at 1.5 s — today a 300-grapheme Bangla answer types for ~10 s *after*
  the model already answered.

### 4.2 Haptics as a designed layer
Current `HapticService` maps 6 events to 4 generic API calls. Upgrade per Android
haptics guidance: clear/tactile feedback for taps, one **strong reserved pattern**
for SOS + incoming alerts only (importance-frequency rule), sequences for
check-in confirm. Degrade silently on weak actuators (cheap rural devices!).

### 4.3 Structured answer cards (the Eloquent pattern)
- Chat answers render as **cards**: steps, warnings, source badge ("সূত্র: WHO"),
  999 footer. Not prose blobs. The RAG corpus already carries source tags —
  render them.
- Answer actions: পড়ুন (read aloud — exists), শেয়ার (share as SMS/mesh message to
  household — trivial with existing mesh), "সহজভাবে বলুন" (explain simply —
  deferred PROJECT-STATUS item).

### 4.4 Voice-first polish
- Onboarding: ≤3 screens, voice-guided in Bangla, ends with one success
  ("আপনার এলাকা সেভ হয়েছে"), zero typing required.
- Every screen readable aloud; every empty state speaks and suggests one action.
- STT: if sherpa-onnx/Vosk ships (Phase 0.1), voice input finally works in airplane
  mode — the original thesis, finally true.

### 4.5 Hygiene sweep
- 28 off-palette `Color(0xFF…)` sites → tokens; 225 inline `fontSize` → text theme;
  350 magic-number `SizedBox` → spacing scale (add `space1..space8` to
  `ShongjogTheme`). Dead tokens (`heroPanel`, `micWell`, `numeralChip`) — wire into
  the Home hero or delete.
- Semantics labels on core screens (advisor-plan 006 — largest doc-vs-code gap;
  the product claims low-literacy/visually-impaired users).
- `material_ui` migration (105 files import the deprecated path) — mechanical sweep,
  schedule last, after the fun stuff.

**Phase 4 exit criteria:** 60 fps scroll on a 2 GB device; every transition
interruptible; SOS haptic is unmistakable; answers are cards with sources; a
first-time low-literacy user completes onboarding without typing.

---

# PHASE 5 — Community & recovery *(post-blast, sequenced next)*

- **Volunteer layer**: Bangladesh's Cyclone Preparedness Programme has **55,000
  volunteers** — the coordinator panel already mirrors their workflow. Volunteer
  mode: damage/needs reporting with photos → review-then-publish to the panel
  (Hatay'ı Yaşat's proven Flutter/Firestore pattern, 1,600 self-submitted listings,
  3 years of sustained engagement), FCM notify.
- **Safety Check** (dead-man's switch) for volunteers / lone travel: pick duration →
  no check-in → auto-escalation to household via SMS.
- **Blood donor / mutual-aid registry** (offline-first neighborhood groups) — real
  unmet need, heavy moderation risk; only after the volunteer layer exists.
- **Funding path** (research-verified): B2G CPP/DDM integration (the 55K-volunteer
  sale), UN *Early Warnings for All* (by 2027, BD is priority), telecom zero-rating
  + CSR alerting, GSMA/USAID/Elrha humanitarian innovation grants, parametric
  micro-insurance front-end. Position Shongjog as the **volunteer + coordinator
  platform**, citizen app as free top-of-funnel. (Not consumer subscriptions —
  the segment can't and shouldn't pay.)

---

## What we deliberately do NOT build

| Not building | Why |
|---|---|
| Shake/earthquake detection | Android AEAS already live in BD; don't fight the OS |
| Daily streaks, leaderboards, points | Gamifying life-safety trivializes it; no daily payoff exists |
| Generic social feed | Moderation burden nobody can staff; Zello needed channel moderators |
| Consumer subscriptions | Segment can't pay; wrong incentive for a life-safety product |
| More chat features beyond the corpus | The bounded, sourced corpus is the *moat* — don't dilute it |
| iOS this cycle | All resources on the arm64 Android target where the users are |

---

## Sequencing & effort

| Phase | Theme | Effort | Ships value |
|---|---|---|---|
| 0 | Trust & foundation | ~1 wk | App stops lying/losing data/being slow |
| 1 | Cockpit (adaptive shell) | ~2 wk | The wow; app feels alive |
| 2 | Household (বাড়ি) | ~2 wk | The stickiness; app feels *theirs* |
| 3 | Alerts + SOS | ~2 wk | The heartbeat; self-reactivating |
| 4 | Premium craft | ~2 wk | The $10k feel |
| 5 | Community | later | The scale story + funding |

Phases 1+2 can interleave (household card lands inside the cockpit). Phase 0 is
non-negotiable first — premium paint on a foundation that drops chat history is
polish on a lie.

## North-star metrics to judge the blast update

1. **Airplane-mode cold start** < 2 s on a 2 GB RAM device
2. **Time-to-sos** from any screen ≤ 2 taps + slide
3. **D30 retention** with a household profile created (vs without) — the single
   number that proves the thesis
4. **Alert → action** time: from BMD signal to user moving toward shelter
5. **Zero**: data-loss bugs, off-palette pixels, unmet README claims

---

## Appendix: audit evidence index

- Performance: network-blocked first frame `main.dart:103-147`; foreground 2.47 GB
  download `model_manager.dart:302-372` (background_downloader declared, never
  imported); 5 tabs eagerly mounted `main_shell.dart:361-368`; 0 RepaintBoundary /
  0 TickerMode repo-wide; typewriter adds ~10 s post-answer latency
  `typewriter_text.dart:27,77-85`.
- Trust: Vosk stub `vosk_stt_provider.dart:44-60`; discarded LLM prompt
  `situation_summary_service.dart:98-108`; non-atomic chat writes `chat_store.dart:67-73`.
- Visual: undefined tertiary roles `theme.dart:398-418` → violet leak
  `home_screen.dart:568-595`; 3 unguarded infinite animations; dead tokens
  `heroPanel`/`micWell`/`numeralChip` zero call sites.
- Dead code: `air_quality_card.dart` (316 lines, never mounted);
  `intelligence_engine.dart`, `user_profile.dart`, `notification_service.dart`,
  `proximity_notification_service.dart` (never imported); insights toggle
  (`pref_show_insights`) reads/writes nothing; `triage/shongjog_l10n.dart` dead.
- Research sources: fema.gov mobile app; Wikipedia (Life360, Zello, EEW, Yerkes–Dodson,
  CPP); support.google.com (Personal Safety); flutter.dev showcase (Eloquent,
  Hatay'ı Yaşat); developer.android.com haptics principles; gdacs.org. Items marked
  [kv] in the research memo are knowledge-verified, not re-fetched.
