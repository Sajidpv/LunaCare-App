# LunaCare addendum: perimenopause mode, pill packs, body notes, longer symptom list
Build after the cup work. Adds to `SPEC.md`; where this file is silent, SPEC.md applies. Letters in [ ] are sources (§7); "product choice" is ours, not medical guidance. Checked against the code on 22 December 2026: `SYMPTOMS` has 15 entries, `customSymptoms`, `energy`, `tempC`, `hormonal` and medicine schedules already exist. Extend them; do not build second versions.
**Out of scope:** symptom checker, chatbot, community, partner sync, push, anything needing a server; scores, risk levels, stages of menopause, ovulation confirmed from temperature or mucus, treatment, HRT, supplement or dosing advice.
## 1. Data model (all optional, schema stays 1)
```ts
interface Profile { peri?: { on: boolean; since: ISODate; confirmedGap?: ISODate }; // stage stays 'cycling'
  bodyNotes?: { mucus: boolean; basal: boolean } }
interface DayLog { mucus?: 'dry' | 'sticky' | 'thick' | 'wet' | 'stretchy'; basal?: boolean } // basal: tempC was taken on waking
interface KitItem { when?: /* existing */ | 'pack'; for?: /* existing */ | 'contraception';
  pack?: { type: '21' | '28' | 'continuous'; inactive?: 0 | 2 | 4 | 7 } }             // needs `start`; size is 28, or 21+7
```
- `peri` is a setting, not a fourth `Stage`, so existing `stage === 'cycling'` checks keep working. Turning it off keeps `peri` with `on: false`.
- Validate every field; `when: 'pack'` without `pack` and `start` is invalid. Older backups import unchanged. A backup using the new symptom ids or `pack` is refused by an older app version (as with earlier additions); say "Update the app first" in release notes.
## 2. Perimenopause mode
**Opt-in:** Settings → Cycle settings → "Perimenopause notes". Adults only: hidden for a birth date under 18, `firstPeriods` and `pregnant`; age unknown asks "Are you 18 or older?". Never suggested from age or logs, since that would act as a diagnosis. Opening text: "Periods can change for some years before they stop. This helps you keep notes for a doctor. It cannot tell you whether you are in perimenopause." Background: menopause is usually at about 45 to 55 [N1]; an Indian guideline estimates an average of 46 [I]; it can come earlier.
**What changes when on**
- Today and the log sheet put hot flushes, night sweats, poor sleep, sleep hours, mood and joint pain first. Hot flushes and night sweats are day symptoms (yes / no), not counts.
- Forecast engine unchanged. Under it: "Dates are less certain while periods are changing." Fertile days are off (new reason `peri`).
- Flags `cycleLength` and `variation` are off, because change is expected [N2]; `noPeriod` drops from soon to mention (product choice, clinician to confirm). `longBleeding`, `soaking`, `severePain` and `spotting` stay. `health.ts` `checkedRules` must match.
- Cycles tab gets a "Changes" section: gap between periods over 12 months, bleeding days per period, days per month with each noted symptom, average sleep. Bars plus "Show as table". Facts only, no trend verdict. Hide gap facts when `hormonal`.
- Doctor summary: optional block with the same facts, last bleeding date and HRT only if she entered it as a medicine.
**See-a-doctor rules**
| Rule | Level and source |
|---|---|
| `afterTwelve`: any bleeding, even spotting or once, after 12 months without | soon [N2, N3]; the Indian guideline asks for prompt evaluation [I] |
| Bleeding heavier than before | always-visible text [N2]; `soaking` and `longBleeding` flags as now |
| Palpitations | always-visible text [N2] |
| On HRT and still irregular or heavier bleeding or spotting after 6 months | always-visible text [N2] |
| Symptoms bother you, or you want to know your options | always-visible text [N2] |

`afterTwelve`: a flow other than `none`, or a period start, dated ≥ 12 calendar months after the last logged bleeding day, with no pregnancy between. Empty logs are not proof, so ask once: "Was there really no bleeding from {from} to {to}?" "Yes, none" sets `confirmedGap` and raises the flag; "I didn't log it" offers to add dates; closing leaves the question on Today. When `hormonal`, the level is mention (product choice). Copy: "Bleeding after 12 months without a period should be checked by a doctor, even a little or only once. It is often not serious, but it needs a check." Do not name cancer in the notice; the Learn page may say a check can find serious causes early [N3].
**12 months reached:** a neutral, dismissible card: "No bleeding logged for 12 months. Without hormonal contraception, this is how menopause is defined. A doctor can confirm it. See a doctor about any bleeding after this." [N1] No celebration.
**Pregnancy line:** "Pregnancy can still be possible. Ask a doctor about contraception." (the Indian guideline covers contraception in perimenopause [I]).
## 3. Pill pack reminder (Kit → Add medicine)
- Purpose "Contraception" shows the schedule "Pill pack" with three choices and "Check your leaflet or ask your doctor or pharmacist which one you have":
| Choice | Due | Basis |
|---|---|---|
| 21 days, then 7 off | pack days 1–21; none on 22–28 | [P1] |
| 28 days, a tablet every day | every day. Optional count of inactive tablets (7, 4 or 2) only labels them | [P1]; progestogen-only packs also have 28 with no break [P3] |
| No breaks | every day, "as your doctor told you" | Speak to a doctor, nurse or pharmacist before starting this [P1] |
- She enters the first day of the current pack. `packDay = diffDays(date, start) mod 28 + 1`; extend `dueOn` and `nextDue`. Row text "Day 9 of 28". On the last day off: "New pack starts tomorrow". "Started a new pack today" resets `start` and archives nothing; past doses stay as recorded.
- Stock counts tablets, −1 per dose through the existing path; low-stock notice as now.
- **Not marked by the next day:** "Yesterday's pill is not marked." Buttons "I took it" (records it) and "I missed it" (records `skipped`). Then: "What to do depends on your pill and how many you missed. Read the leaflet, or ask a pharmacist or doctor today." [P2] Never say take two, how late is allowed, whether she is protected, or whether to use emergency contraception; the leaflet line is the only answer. Same text for vomiting or a double dose.
- On save, if `hormonal` is off, ask "Also turn on 'I use hormonal contraception'?" Never switch it silently.
- Reminders: SPEC §6 limits, neutral title. `.ics` for 21/7: one event per pack, `FREQ=DAILY;COUNT=21`, UID ending in the pack number, for 6 packs (first pack uses the days left); other types `FREQ=DAILY`. Say "Export again after 6 packs or if your pack day changes."
- In the doctor summary only if ticked. Discreet mode: purpose reads "Health", schedule "Pack". Not offered in pregnancy; existing items stay visible with "Ask your doctor about this medicine."
## 4. Body notes: cervical mucus and waking temperature
- Off by default; same gate as intimacy (`cycling`, not under 18). Two switches with the fixed line: **"Notes only. Do not use these to prevent pregnancy or to find safe days."** Repeat it on the log fields, chart and summary.
- **Mucus:** Dry / Sticky / Thick, white / Wet / Clear, stretchy. Plain words only, never "fertile" or a colour from the fertile palette. Learn text: it often gets clearer and wetter around ovulation [D]; infection can make it hard to judge [S].
- **Temperature:** reuse `tempC` with the tick "Taken on waking, before getting up". How: the same time and same way each morning [M]. Illness, fever and some medicines change it [M].
- Accept and show two decimals: the usual rise is under 0.3 °C [M]. `toF` in the log sheet and the Cycles page now rounds to one decimal; use two for basal readings.
- Chart: basal readings only, period days shaded, gaps left open, mucus as a text row below, "Show as table". No cover line, ovulation mark, smoothing or comment on a rise. **Must not feed** `estimate`, `fertile`, `status`, `clash` or `flags`; a test enforces it.
- Why no claims: about 1 in 4 people using fertility awareness become pregnant within a year of typical use [M]; it is unreliable with irregular cycles, including perimenopause [S].
- Always-visible line: "See a doctor if discharge changes in colour, smell or texture, or comes with itching, soreness, pelvic pain, or pain when passing urine." [D]
## 5. Longer symptom list
`src/lib/symptoms.ts`: `SYMPTOM_GROUPS`. Existing ids stay; bold ids are new and are appended to `SYMPTOMS`. Drawn from NHS PMS and menopause lists [N2, R] and discharge page [D].
| Group (en / ml) | Ids, with en / ml for the new ones |
|---|---|
| Pain / വേദന | cramps, headache, backPain, legPain, breastTenderness, **pelvicPain** Pelvic pain / അടിവയറ്റിൽ വേദന, **jointPain** Joint pain / സന്ധിവേദന, **muscleAches** Muscle aches / പേശിവേദന |
| Stomach / വയർ | bloating, nausea, diarrhoea, constipation, cravings, **appetiteChange** Change in appetite / വിശപ്പിലെ മാറ്റം |
| Energy and sleep / ഊർജ്ജവും ഉറക്കവും | tiredness, poorSleep, dizziness, **brainFog** Hard to focus or remember / ശ്രദ്ധക്കുറവ്, മറവി |
| Heat and heartbeat / ചൂടും ഹൃദയമിടിപ്പും | **hotFlush** Hot flushes / ദേഹത്ത് പെട്ടെന്ന് ചൂട്, **nightSweats** Night sweats / രാത്രി വിയർപ്പ്, **palpitations** Palpitations / നെഞ്ചിടിപ്പ് |
| Skin and hair / ചർമ്മവും മുടിയും | acne, **greasyHair** Greasy hair / എണ്ണമയമുള്ള മുടി, **drySkin** Dry or itchy skin / വരണ്ട ചർമ്മം, ചൊറിച്ചിൽ, **hairThinning** Hair thinning / മുടി കൊഴിച്ചിൽ |
| Vagina and urine / യോനിയും മൂത്രവും | dischargeChange, **vaginalDryness** Vaginal dryness / യോനിയിൽ വരൾച്ച, **itching** Itching or soreness / ചൊറിച്ചിൽ, നീറ്റൽ, **painPeeing** Pain when passing urine / മൂത്രമൊഴിക്കുമ്പോൾ വേദന, **peeOften** Passing urine often / കൂടെക്കൂടെ മൂത്രമൊഴിക്കൽ, **urineLeak** Urine leaks / മൂത്രം അറിയാതെ പോകൽ, **painfulSex** Painful sex / ബന്ധപ്പെടുമ്പോൾ വേദന |
- `painfulSex` only where intimacy is shown. Anxiety and low mood stay in Mood; do not duplicate.
- **Layout:** quick check-in keeps its short list: up to 8 used most in 90 days, filled from the first 8 ids (perimenopause order when on), and "All symptoms". That opens a picker: search box at the top, chosen chips under it, then collapsed groups with a count of chosen items, then "Your own".
- **Search:** in memory, NFC, lower case, trimmed, substring over the label and `symptom.alias.*` (loaded language; the ml aliases include common English and Manglish words such as "hot flash", "thalavedana"). No match: "Not in the list" and "Add '{text}' as your own". Search text is never stored.
- No reply to a selection: choosing symptoms never shows a cause, advice or result. The fixed lines of §2 and §4 sit in their groups whether or not anything is chosen.
- Patterns, insights and doctor summary iterate `SYMPTOMS` already; show the top 8 and "Show all". Keep unknown-to-group ids visible under "Other" so none can be lost.
## 6. Strings and tests
New files `en-mode.ts`, `ml-mode.ts`, group `mode` in `index.tsx`, both added to `i18n.test.ts`; `<Strings need>` on log, picker, Cycles, Kit, doctor and settings. Labels above use `symptom.{id}` and `symGroup.{id}`. Malayalam needs native review, health lines first.
| key | en | ml |
|---|---|---|
| peri.title | Perimenopause notes | ആർത്തവവിരാമത്തിന് മുമ്പുള്ള മാറ്റങ്ങൾ |
| peri.intro | This helps you keep notes for a doctor. It cannot tell you whether you are in perimenopause. | ഡോക്ടറെ കാണിക്കാൻ കുറിപ്പുകൾ സൂക്ഷിക്കാനാണിത്. നിങ്ങൾ ഈ ഘട്ടത്തിലാണോ എന്ന് ഇതിന് പറയാനാവില്ല. |
| peri.askGap | Was there really no bleeding from {from} to {to}? | {from} മുതൽ {to} വരെ രക്തസ്രാവം ഒട്ടും ഉണ്ടായില്ലേ? |
| peri.gapYes / gapNo | Yes, none / I didn't log it | അതെ, ഉണ്ടായില്ല / കുറിക്കാൻ വിട്ടുപോയി |
| flag.afterTwelve | Bleeding after 12 months without a period should be checked by a doctor, even a little or only once. | 12 മാസം പീരിയഡ്സ് ഇല്ലാതിരുന്ന ശേഷം രക്തസ്രാവം ഉണ്ടായാൽ, കുറച്ചാണെങ്കിലും ഒരിക്കൽ മാത്രമാണെങ്കിലും, ഡോക്ടറെ കാണിക്കണം. |
| pack.title / pack.21 / pack.28 / pack.cont | Pill pack / 21 days, then 7 off / 28 days, a tablet every day / No breaks | ഗുളിക പാക്ക് / 21 ദിവസം, പിന്നെ 7 ദിവസം ഇടവേള / 28 ദിവസം, എല്ലാ ദിവസവും ഗുളിക / ഇടവേളയില്ലാതെ |
| pack.day / pack.new | Day {n} of {total} / New pack starts tomorrow | {total}-ൽ {n}-ാം ദിവസം / പുതിയ പാക്ക് നാളെ തുടങ്ങും |
| pack.missed | What to do depends on your pill and how many you missed. Read the leaflet, or ask a pharmacist or doctor today. | എന്ത് ചെയ്യണമെന്നത് ഗുളികയും എത്രയെണ്ണം വിട്ടുപോയി എന്നതും അനുസരിച്ചിരിക്കും. ഒപ്പമുള്ള ലഘുലേഖ വായിക്കുക, അല്ലെങ്കിൽ ഇന്ന് തന്നെ ഫാർമസിസ്റ്റിനോടോ ഡോക്ടറോടോ ചോദിക്കുക. |
| body.caution | Notes only. Do not use these to prevent pregnancy or to find safe days. | കുറിപ്പുകൾ മാത്രം. ഗർഭം ഒഴിവാക്കാനോ സുരക്ഷിത ദിവസങ്ങൾ കണ്ടെത്താനോ ഇത് ഉപയോഗിക്കരുത്. |
| mucus.dry / sticky / thick / wet / stretchy | Dry / Sticky / Thick, white / Wet / Clear, stretchy | വരണ്ടത് / ഒട്ടുന്നത് / കട്ടിയുള്ള വെള്ള / നനവുള്ളത് / തെളിഞ്ഞ്, വലിയുന്നത് |
| body.basal | Taken on waking, before getting up | ഉണർന്ന ഉടൻ, എഴുന്നേൽക്കുന്നതിന് മുമ്പ് എടുത്തത് |
| sym.search / sym.all / sym.none | Search symptoms / All symptoms / Not in the list | ലക്ഷണം തിരയുക / എല്ലാ ലക്ഷണങ്ങളും / പട്ടികയിൽ ഇല്ല |
| discreet.peri.title / discreet.pack.title | Health notes / Pack | ആരോഗ്യ കുറിപ്പുകൾ / പാക്ക് |

Tests: (1) peri: hidden for under 18, first periods, pregnant; flags changed as in §2 only while on. (2) `afterTwelve`: one day short, exactly 12 months, 29 February, spotting only, pregnancy between, unanswered, "I didn't log it", hormonal. (3) Pack: days 1, 21, 22, 28, 29; date before start; restart mid-pack; undo restores stock; ics counts, partial first pack and stable UIDs. (4) Missed-pill strings in both languages contain no digits. (5) Adding mucus and basal data changes no output of estimate, fertile, status, clash or flags. (6) Every `SYMPTOMS` id is in exactly one group and has en and ml labels; search finds by alias in both languages. (7) Backup: old file, round trip, `pack` without `start` refused. (8) E2E with axe at 360 and 320 px in both languages; offline; no other origins; first-load limit kept.
## 7. Sources (opened 22 December 2026, some as recent stored copies)
- **N1** nhs.uk/conditions/menopause-and-perimenopause/what-are-menopause-and-perimenopause. **N2** nhs.uk/conditions/menopause/symptoms. **N3** nhs.uk/symptoms/post-menopausal-bleeding. **I** Indian Menopause Society guideline, PMC7688016 (part read). **R** nhs.uk/conditions/pre-menstrual-syndrome. **D** nhs.uk/symptoms/vaginal-discharge
- **P1** and **P2** nhs.uk/contraception/methods-of-contraception/combined-pill: how-to-take-it, missed-or-extra-pill. **P3** same site, progestogen-only-pill/how-to-take-it. **M** Mayo Clinic, Basal body temperature. **S** StatPearls, NBK546661
- **Open:** no ACOG page on perimenopause was found; an "under 45" doctor rule and a safe gap length in perimenopause are not sourced, so neither is a rule; mucus labels are plain-language groupings, not a clinical scale; Indian pill leaflets were not checked. A gynaecologist must review §§2–4.
