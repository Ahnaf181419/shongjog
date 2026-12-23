# Medical review checklist

> **No clinician has reviewed this text yet.** The changes below were made by an
> AI agent working from its knowledge of published first-aid guidance; the
> source documents were not opened during the edit. Do not describe the content
> as medically reviewed until every row is signed.

"Corpus" is `assets/data/corpus.json` (mirrored in `tools/corpus.json`), "card"
is `assets/data/cards.json`, "tip" and "triage" are the `homeTip*` and `triage*`
strings in `lib/l10n/app_bn.arb` and `app_en.arb`. Every change is in both Bangla
and English. Read the full Bangla text in the file before signing.
`test/unit/content_safety_test.dart` pins the key facts.

## Changed items

| # | Where | Old | New | Guidance relied on | OK? (initials) |
|---|---|---|---|---|---|
| 1 | Tip 6 | 1 tsp sugar + ½ tsp salt per litre | 6 level tsp sugar + ½ level tsp salt per 1 litre safe water | WHO home-made ORS | |
| 2 | Corpus `ors_recipe_basic`, card `ors` | Did not say level spoons | Level spoons; never add extra salt | WHO home-made ORS | |
| 3 | Corpus `ors_infant` | "A full cup after every stool" for all ages | Under 6 months 1-2 tsp often, breastfeed, see a doctor; 6 months to 2 years ¼-½ cup; over 2 years ½-1 cup | WHO diarrhoea treatment plan A | |
| 4 | Corpus `water_chemical` | "A tiny amount of bleach", add more if no smell | 5-6% plain bleach: 2 drops per litre, 4 if cloudy; stir, 30 min; repeat once; otherwise boil | CDC / EPA emergency disinfection | |
| 5 | Corpus `water_solar`, cards `water`, `drought` | Cloth straining offered as if it made water safe | Strain, then sun or boil; straining alone is not safe | WHO household water treatment | |
| 6 | Corpus `diarrhea_cholera` | Hospital after 24 h; rice water "a good alternative" | Hospital immediately, ORS on the way; salted rice water only if there is no ORS | WHO cholera | |
| 7 | Corpus `diarrhea_management`, card `diarrhea` | Doctor only for blood or after 24 h | Adds: hospital now if watery stools keep coming, limp, or cannot drink | WHO diarrhoea danger signs | |
| 8 | Corpus `snakebite_first_aid` / `_donts`, card, triage | "Wrap loosely with a cloth bandage" | Keep still, rings off, loose splint, no tight tie, no cutting, hospital now | WHO snakebite | |
| 9 | Corpus `bleeding_pressure`, card, triage | Call 999 only after 10 min | Call at once if heavy; keep pressing | IFRC / ERC bleeding | |
| 10 | Corpus `bleeding_burn`, cards `burn`, `fire_incident`, triage | 10-20 min, "lukewarm", remove what is stuck to the skin | 20 min cool running water; jewellery and loose clothing off; never pull off anything stuck; no ice or home remedies | ERC / IFRC burns | |
| 11 | Corpus `cyclone_during` | "No candles, gas is safe" | Torch; no candles or flame; gas stove and cylinder off | Fire safety | |
| 12 | Corpus `cyclone_preparation` | Nonsense phrase for go-bag | Go-bag contents; leave when told to evacuate | IFRC cyclone messages | |
| 13 | Corpus `flood_safety` | Listed "তলানি" (dregs) as high ground | Roof, upper floor or high place | Wording error | |
| 14 | Tips 12, 18 | Lie down on low ground; wait for abnormal waves | Go to a shelter or upper floor; not low ground; do not wait | IFRC cyclone / storm surge | |
| 15 | Corpus `drowning_rescue`, card `drowning`, triage | Press the body to drain water; CPR "for 30 seconds" | Never drain; 5 rescue breaths, then 30:2 until breathing or help | ERC drowning | |
| 16 | Corpus `drowning_child` | Two fingers for every child | Two fingers under 1 year only; one hand heel if older; one third of chest depth | ERC paediatric life support | |
| 17 | Corpus `cpr_adult`, card `cpr`, triage | 110-120/min, 5 cm, call 999 last; child "press gently" | 100-120/min, 5-6 cm, call first; child press firmly, one third depth; 5 breaths first for a child or drowning | ERC basic life support | |
| 18 | Corpus `choking_adult`, card `choking`, triage | Abdominal thrusts first; "press" the back; one child step with abdominal pressure | 5 back blows, then 5 abdominal thrusts, repeat; CPR if unconscious; under 1 year and pregnancy use the chest | ERC choking | |
| 19 | Triage routing | Conscious + not breathing went to CPR | Goes to choking | ERC choking | |
| 20 | Corpus `fever_management`, card `fever`, tip 17 | No NSAID warning; cold compress; hospital only above 40°C (tip) | Paracetamol only, no ibuprofen, aspirin or diclofenac; ordinary water; doctor above 102°F or after 3 days | WHO dengue | |
| 21 | Corpus `fever_danger_signs` | "Red marks on the head", "asthma" | Red spots, nose or gum bleeding, breathing difficulty | WHO dengue warning signs | |
| 22 | Corpus `heat_exhaustion`, card `heatwave` | "Give plenty of water" to anyone; hospital if not better | Sips only if fully alert; confusion, fits or fainting: 999 at once, keep cooling | ERC / WHO heat stroke | |
| 23 | Corpus `cold_hypothermia` | Sweet drink for anyone | Only if fully alert | ERC hypothermia | |
| 24 | Corpus `cold_exposure`, card `cold_wave` | Close the house and keep it warm | Never burn coal or wood in a closed room | Carbon monoxide safety | |
| 25 | Corpus `ors_warning_signs`, `food_poisoning`, card `recovery_position` | Silent on unconscious people | Nothing by mouth if unconscious; recovery card adds 999 and CPR if breathing stops | IFRC first aid | |
| 26 | Corpus `infant_feeding` | ORS if breast milk is low | Feed more often, get help; ORS is not food; formula with boiled water from a cup; no extra water under 6 months | WHO infant feeding in emergencies | |
| 27 | Corpus `elderly_medication` | Pack medicines in water bottles | Dry, original packs, labelled sealed container; never water bottles | Medicine storage | |
| 28 | Corpus `pregnancy_emergency` | Bleeding: lie down, legs up | 999 at once, lie on the left side; waters broken: go to hospital | WHO pregnancy danger signs | |
| 29 | Corpus `animal_bite` | Observe the animal for 10 days | Do not delay the vaccine; watch from a distance if possible | WHO rabies | |
| 30 | Corpus `electrical_shock_response`, `post_flood_mold` | No limit on moving wires or mixing bleach | Keep away from high-voltage lines; never mix bleach with cleaners | IFRC / CDC | |
| 31 | Card `landslide` | "Act quickly to rescue anyone trapped" | Tell 999; do not go onto the slide | Secondary slide risk | |
| 32 | Tip 1 | ORS "prevents" waterborne illness | ORS treats diarrhoea | WHO ORS | |

Spelling-only fixes: corpus `infant_hygiene`, `emotional_calm`; card `chemical_disaster`.

## Questions for the reviewer

1. Infant chest compressions and thrusts say **two fingers**. The newest
   guidelines may prefer two thumbs with the hands around the chest. Which should
   an untrained rescuer be told?
2. Is keeping a snake-bitten limb **low** right for Bangladesh, or should the text
   only say keep it still?
3. Is one repeat of the bleach dose with another 30 minutes acceptable for local
   bleach, given how much bleaching **powder** is used here?
4. Is lying on the left side the right single instruction for bleeding in pregnancy?

## Sign-off

| Name | Qualification | Date | Rows approved | Rows to change |
|---|---|---|---|---|
| | | | | |
