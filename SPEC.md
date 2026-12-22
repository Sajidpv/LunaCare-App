# LunaCare (ലൂണകെയർ): build specification

Private period tracker for women in Kerala. English + Malayalam, installable PWA, all data on the device.
**Name:** LunaCare, first called Thinkal. Internal ids keep `thinkal` (database, encryption labels, `localStorage` keys, `BroadcastChannel`, cache and `.ics` UIDs) so existing data still opens; backup import accepts `app: "thinkal"`. The new name is less discreet on a home screen than the old one; the Hide cover is still titled "Calendar". Before public launch the owner should check the name for trademark conflicts.
**Not negotiable:** no ads, paywall, account, server, analytics or third-party request. Every function reference is functional only; never copy another product's text, layout or branding.

## 1. Design plan

### 1.1 Idea
Kerala women already mark dates on the paper wall calendar, and the *thazhapaya* (screwpine mat) is woven in rows. The signature element is **the Weave**: each cycle is one woven row, aligned at day 1. Bleeding days are thick crimson strands; the current cycle is the unfinished row at the bottom. Different cycle lengths are visible at a glance, and the expected period is a *range of open strands*, never a falsely exact date.

**Self-review.** First draft was the category default: pink, a circular day ring, moon phases, petals. Rejected because it could be any tracker and because a ring implies every cycle is the same length. Replaced by the Weave and a monsoon-teal ground with hibiscus crimson reserved *only* for bleeding. The moon stays in the name, never in the artwork.

### 1.2 Principles
1. Boldness is spent on the Weave only. No gradients, no decorative illustration, no shadows except on sheets.
2. Crimson means bleeding, green means a raised pregnancy chance, amber means attention. Nothing else uses them.
3. Logged = solid. Estimated = open outline. State never depends on colour alone.
4. Left-aligned content. Sections sit directly on the ground, separated by space; a surface is used only for something you can act on.
5. Avoid: all-caps labels, eyebrow labels, middle-dot meta strings, "→" on buttons, emoji as icons, identical rounded cards, fade-up entrances.
6. Motion: once per cold open the current row weaves in left to right (450 ms). Other motion only answers a tap (sheet 220 ms, strand fills when logged 180 ms). `prefers-reduced-motion`: none.

### 1.3 Colour tokens (all listed pairs measured ≥ 4.5:1 for text, ≥ 3:1 for controls)
| Token | Light | Dark | Use |
|---|---|---|---|
| `--bg` | #E9F0EE rain | #0E2324 | page |
| `--surface` | #FBFDFC | #173234 | sheets, actionable panels |
| `--sunk` | #DCE7E4 | #0A1B1C | input wells, segmented track |
| `--ink` | #14302F | #E6F1EE | text |
| `--muted` | #48625F | #A3BCB7 | secondary text |
| `--line` | #C2D2CE | #2C4A4B | dividers, idle strands (decorative only) |
| `--control` | #6B8480 | #7A9691 | input and outline-button borders |
| `--primary` / `--on-primary` | #0F5C5A / #FFFFFF | #7FCFC4 / #08302E | actions, today marker, focus ring |
| `--period` / `--on-period` | #B3203F / #FFFFFF | #FF8296 / #3D0512 | logged bleeding |
| `--period-soft` | #F6D5DA | #56232F | expected range fill (with dashed `--period` edge) |
| `--fertile` / `--fertile-ink` | #CFE3B4 / #3C5A14 | #38501F / #CFE8A8 | medium, high and ovulation days |
| `--warn` / `--warn-ink` | #FFE3A3 / #5A3D00 | #4F3B0C / #FFDF94 | attention, destructive confirm |

Discreet mode sets `--period`→`--primary` value, `--on-period`→`--on-primary`, `--period-soft`→`--sunk`. Theme: system / light / dark via `data-theme` on `<html>`, applied by an inline pre-paint script.

### 1.4 Type
One family, **Anek Malayalam Variable** (`@fontsource-variable/anek-malayalam/wdth.css`): designed as a Latin + Malayalam pair, with weight 100–800 and width 75–125%. Width is the personality: expanded for statements, condensed for dense figures. Fallback `"Noto Sans Malayalam", system-ui, sans-serif`. Never synthesize italics; never letter-space Malayalam.

| Role | Size/line | Weight | Width |
|---|---|---|---|
| statement (Today sentence) | 32/38 (ml 27/38) | 650 | 112% |
| title | 23/30 (ml 21/30) | 650 | 106% |
| heading | 18/26 | 600 | 100% |
| body | 16/25 (ml 16/27) | 400 | 100% |
| small | 14/21 | 450 | 100% |
| figure (calendar dates) | 17/22 | 550 | 85%, `tabular-nums` |

Sizes in rem; layout must survive 200% text zoom. Nothing under 13 px.

### 1.5 Space, shape, layout
Spacing 4, 8, 12, 16, 24, 32, 48. Radius: 4 strands/day cells, 10 inputs and buttons, 20 top corners of sheets. Tap targets ≥ 48×48 (calendar cells ≥ 44). Gutter 20. Content max 560 px. At ≥ 900 px: tab bar becomes a left rail, content becomes two columns (Weave/calendar left, details right, max 1040). Bottom bar uses `env(safe-area-inset-bottom)`. Minimum supported width 320.
Icons: `lucide-react`, 22 px, stroke 1.75, always with a text label except header icons (which have `aria-label`).
App icon: three woven strands, one crimson, on teal; no blood drop, no flower.

## 2. Screens

Tabs: **Today, Calendar, Cycles, Kit**. Header on every tab: profile name (opens switcher), Hide button, Settings icon.

```
TODAY                              CALENDAR
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ Anju ▾            Hide   ⚙   │   │ Anju ▾            Hide   ⚙   │
│                              │   │ ‹  January 2027         ›     │
│ Next period around 13 Jan    │   │ S  M  T  W  T  F  S          │
│ Could start 6–20 January     │   │ ▓▓▓▓▓▓▓▓▓▓▓▓ logged (joined) │
│ In about 17 days. Steady     │   │ ┆6┆7┆8┆9┆10┆  expected       │
│ over your last 6 cycles.     │   │ 12M 13H 14★   daily chance   │
│                              │   │ [22] today   • has notes     │
│ ▓▓▓▓▓┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄   28    │   │ Key: Logged Likely L M H ★   │
│ ▓▓▓▓┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄  30    │   │                              │
│ ▓▓▓▓▓┄┄┄┄┄┄┄┄┄│▯▯▯▯▯   day 14│   │ Fri 8 January                │
│                              │   │ Expected period              │
│ [  Period started today  ]   │   │ [ Log this day ]             │
│   Started on another day     │   │                              │
│                              │   │ Check a date  (clash check)  │
│ How is today?                │   │ Kochi trip, 7–9 Jan          │
│ Flow  Pain  Mood  More       │   │ Likely to overlap            │
│ [notices, max 2]             │   │ [ Add a plan ]               │
├──────────────────────────────┤   ├──────────────────────────────┤
│ Today  Calendar  Cycles  Kit │   │ Today  Calendar  Cycles  Kit │
└──────────────────────────────┘   └──────────────────────────────┘

CYCLES                             KIT
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ Usually 28 days              │   │ Today's medicines            │
│ Shortest 27, longest 30      │   │ [✓] Iron tablet   9:00 am    │
│ Period usually 5 days        │   │                              │
│ [Weave, last 12, tap = edit] │   │ Supplies                     │
│ What you log most            │   │ Pads       6 left  (−) (+)   │
│  Cramps   days 1–2, 5 cycles │   │ Running low: buy before 6 Jan│
│ Temperature / Weight [chart] │   │ Spent this month  ₹240       │
│ Leave days   3 this year     │   │ [Jul..Dec bars]              │
│ [ Make a doctor summary ]    │   │ [ Add item ] [ Add purchase ]│
└──────────────────────────────┘   └──────────────────────────────┘
```

### 2.1 Today
- Primary button by state: `Period started today` → while bleeding `Period ended today` (secondary: `Still bleeding`). One tap, then a toast with **Undo** for 8 s. "Started on another day" opens a date picker (max today).
- Weave: last 3 completed cycles (or fewer) plus the current row. SVG; columns = clamp(max(longest shown length, current expected window end day), 28, 45). Longer rows are cut at 45 with the real number at right. Cells: period = full-height crimson; idle = alternating thin over/under strands in `--line`; expected = open dashed cells; today = vertical `--primary` post. `role="img"` with a full-sentence `aria-label`.
- Statement copy comes from `status.kind` (§4.4). Every estimate shows the word "likely", "about" or "estimate".
- Quick log chips save immediately. `More` opens the full log sheet.
- Notices (max 2, priority: doctor flag, medicine due, low stock, upcoming plan clash, backup older than 60 days, install prompt). Dismissible; doctor flags return only if the underlying data changes.
- **First-periods card** (stage `firstPeriods`): replaces fertile content. Rotating plain facts: gaps vary for the first years; 21–45 days is common; what to pack in a school bag; how often to change a pad (every 4–6 hours); tell an adult you trust; see a doctor if no period for 90 days, bleeding over 7 days, a pad fills in 1–2 hours, or no first period by 15. Works with zero periods logged.
- **Pregnancy mode**: Weave replaced by a 40-week row; "Week 14, day 3" + estimated due date; appointments (Plans) and Kit remain; period, fertile and late messages are off. Persistent line: "Bleeding, strong pain or less movement: contact your doctor or hospital now."

### 2.2 Log sheet (any date ≤ today)
Flow (none, spotting, light, medium, heavy) with a separate toggle "A pad fills within 1–2 hours"; pain 0–3 (none, mild, strong, stops me from doing things); symptoms (cramps, headache, back pain, bloating, breast tenderness, nausea, acne, tiredness, diarrhoea, constipation, discharge change, cravings); mood (calm, happy, low, irritable, anxious, tired; multi); sleep hours; temperature; weight; intimacy (hidden unless enabled in Settings; never available for `firstPeriods`; protected / unprotected); note (≤ 1000 chars); leave taken (half / full). Light, medium or heavy on a day outside any period asks: "Did a period start on this day?" Yes / No, just this day. Spotting never creates a period.

### 2.3 Calendar
Week starts Sunday (setting: Monday). Swipe or buttons change month; arrow keys move days, PageUp/Down months (`role="grid"`). Logged runs are joined strands across the week. The selected day panel is below. Period edit sheet: start, end, delete, "Leave this cycle out of estimates".
**Clash check:** name, from, to → Likely / Possible / Unlikely / Too far to estimate, plus the expected range and one line of preparation advice. Saved plans recompute automatically. Never suggests medication to delay periods; says "Ask a doctor well before the date if you want to discuss options."

### 2.4 Cycles
Figures and Weave of the last 12; symptom patterns (reported only when logged in ≥ 2 cycles, "days 1–2, in 5 of 6 cycles"); temperature and weight line charts, hand-written SVG, one series each, gaps left as gaps, plus a "Show as table" toggle; leave days per month and year. **Doctor summary** (own route, print stylesheet, `window.print()` for paper/PDF, A4, one page where possible): name only if ticked, last period date, last 6 cycles with start/length/bleeding days, range, flow and pain, symptoms, medicines, temperature/weight if ticked, notes only if ticked, flags as neutral facts. Intimacy is excluded unless ticked. English or Malayalam selectable.

### 2.5 Kit
Items: medicine (dose text, times, days: every day / during period, optional stock) or supply (stock count, low level). Ticking a dose records it on the day and decrements stock; unticking restores. No dosing advice. Purchases in ₹ with a month total and 6-month bars.

### 2.6 Settings
Profiles (≤ 8); cycle settings (stage, usual cycle length, usual period length, "Always use my own numbers", hormonal contraception, show fertile estimate, show intimacy); PIN; auto-lock; discreet mode; language; theme; units (°C/°F, weight kg); calendar reminders; backup and restore; install help; About and safety; delete profile; **Delete all data** (type DELETE / tick box in ml, then native-style confirm sheet).

### 2.7 Onboarding (≤ 4 steps, every step after language skippable)
1. Language. 2. "Everything stays on this phone" + plain warning (§5.4). On iOS Safari outside standalone: **recommend installing before adding data**, since the home-screen app keeps its own separate storage. 3. Name (or nickname) and stage: "I have periods" / "First periods, or waiting for them" / "I'm pregnant". 4. Last period start (or "I don't remember") and usual cycle length (or "Not sure").

### 2.8 Hide and lock
- **Hide:** header button on all screens (and `Esc` pressed twice). Instantly covers everything with an ordinary full-screen month calendar with today's date and no health content; `document.title` becomes "Calendar". Its "Today" button returns; if a PIN is on, it asks for the PIN. First use explains this once.
- Cover the screen on `visibilitychange: hidden` so app-switcher thumbnails are blank (best effort; say so). Auto-lock after 0 / 1 / 5 min hidden (default 1) and on every reload when PIN is on.
- Switching profile does not need the PIN; Settings states that anyone with the PIN can see every profile.

### 2.9 Sharing
Only from an explicit tap, and always through an editable preview of the exact text. Buttons: `Share` (`navigator.share`), `WhatsApp` (`whatsapp://send?text=`, not wa.me, so health text is not placed in a web URL), `Copy`. Nothing is preselected beyond the expected range.

## 3. Data model (`src/lib/types.ts`)

```ts
export type ISODate = string;            // 'YYYY-MM-DD', a calendar day with no timezone
export type Stage = 'cycling' | 'firstPeriods' | 'pregnant';
export interface Profile { id: string; name: string; createdAt: string; stage: Stage;
  typicalCycle?: number;                 // 15–90
  typicalPeriod?: number;                // 1–14
  alwaysUseTypical: boolean; hormonal: boolean; showFertile: boolean; showIntimacy: boolean;
  pregnancy?: { basis: 'lmp' | 'dueDate'; date: ISODate; startedOn: ISODate };
  pastPregnancies: { from: ISODate; to: ISODate }[];   // breaks cycle calculations
  dismissed: Record<string, string>; }   // noticeId -> data signature
export interface Period { id: string; profileId: string; start: ISODate; end?: ISODate;
  bleedThrough?: ISODate;                // last day confirmed by "Still bleeding"
  excludeCycle?: boolean; }              // leave the cycle starting here out of estimates
export type Flow = 'none' | 'spotting' | 'light' | 'medium' | 'heavy';
export interface DayLog { id: string; profileId: string; date: ISODate; flow?: Flow; soaking?: boolean;
  pain?: 0|1|2|3; symptoms: SymptomId[]; moods: MoodId[]; sleepH?: number; tempC?: number; weightKg?: number;
  intimacy?: 'protected' | 'unprotected'; leave?: 'half' | 'full'; note?: string;
  doses: { itemId: string; time: string }[]; }          // one DayLog per profile+date
export interface KitItem { id: string; profileId: string; kind: 'medicine' | 'supply'; name: string; dose?: string;
  times: string[]; when?: 'daily' | 'period'; stock?: number; lowAt?: number; archived?: boolean; }
export interface Purchase { id: string; profileId: string; date: ISODate; label: string; paise: number; }
export interface Plan { id: string; profileId: string; title: string; start: ISODate; end: ISODate;
  kind: 'plan' | 'appointment'; }
export interface Prefs { lang: 'en' | 'ml'; theme: 'system' | 'light' | 'dark'; discreet: boolean; weekStart: 0 | 1;
  tempUnit: 'C' | 'F'; autoLockMin: 0 | 1 | 5; activeProfileId?: string; lastBackupAt?: string; onboarded: boolean; }
```

### 3.1 Storage
IndexedDB database `thinkal`, two stores (a small wrapper in `lib/db.ts`; Dexie was dropped to meet the 200 kB first-load limit):
- `meta` (`key`): plaintext `prefs`, `schemaVersion`, `security`, `rev`.
- `records` (`id`): `{ id, payload }` where payload is `{ p: Entity }` or `{ iv, ct }`. No kind, date or profile is indexed, so nothing leaks beside a ciphertext.

On open/unlock, load everything into an in-memory store (`useSyncExternalStore`); ten years of daily logs is only a few thousand small records. Writes update memory, then go through **one serial write queue**; on failure roll memory back and show "Couldn't save. Your phone may be out of space." Each write bumps `rev` and posts to `BroadcastChannel('thinkal')`; other tabs reload from disk. Call `navigator.storage.persist()` after the first period is saved. App data migrations are pure functions `migrate[n]` over decrypted entities, shared by the database and by import. If IndexedDB cannot open, show a blocking explanation, not an empty app.

Validation: a hand-written validator per entity (`validate.ts`), used on import and in forms. Limits: temp 34–43 °C, weight 20–300 kg, sleep 0–24, names ≤ 40, dates 1950-01-01 … today (plans up to +5 years).

## 4. Prediction engine (`src/lib/cycle/`, pure, no Date.now inside; `today` is always a parameter)

### 4.1 Dates
`ISODate` strings only. Convert with `Date.UTC(y, m-1, d) / 86400000` to an integer day number; do arithmetic on integers. `todayLocal()` (UI only) uses `getFullYear/getMonth/getDate`. Never `new Date('YYYY-MM-DD')` with local getters, never `toISOString()` on local dates. Recompute `today` on focus and at local midnight.

### 4.2 Saving periods
- `start ≤ today`; `end ≥ start`; reject lengths > 30 days as an entry error.
- New range overlapping an existing one, or with a gap of ≤ 1 clear day (`start ≤ prev.end + 2`, and symmetric for the following one): propose a merge into the union; never store overlaps.
- Start < 15 days after the previous start, not merged: ask "Same period / A separate period / Only spotting". "Separate" is stored; its interval is not used for estimates but counts in the flags.
- Starting a new period while an older one is open: set the old end to `min(max(bleedThrough ?? 0, start + p − 1), newStart − 3)` (so the two do not merge), never before its own start, and tell the user it can be edited.

### 4.3 Estimate
Intervals: sort starts; `L[i] = S[i+1] − S[i]`.
*Usable* if 15 ≤ L ≤ 90, `excludeCycle` is false, and the interval does not touch a past pregnancy. Take the last **6** usable, `n` = count.
```
prior  = typicalCycle ?? (stage == 'firstPeriods' ? 32 : 28)
m      = alwaysUseTypical && typicalCycle ? typicalCycle
       : n == 0 ? prior
       : n <= 2 ? round((sum(L) + prior * (3 − n)) / 3)
       : round(median(L))                          // round half up; even n = mean of middle two
h      = n >= 3 ? clamp(ceil(1.5 * mean(|L − m|)), 2, 10)
       : n >= 1 ? 4 : typicalCycle ? 5 : 7
if stage == 'firstPeriods': h = max(h, 5)
p      = n periods with an end: median of last 6 lengths in 1–14 ; else typicalPeriod ?? 5 ; clamp 2–10
spread = max(L) − min(L)
confidence = no periods: 'none' | n < 3: 'rough' | spread > 9: 'irregular' | else 'steady'
```
`spread > 9` follows the upper end of FIGO's normal shortest-to-longest variation (7–9 days). The user sees *why*: "Rough, from 1 cycle so far".

Forecast `k = 1..K`: `center₁ = lastStart + m`; if `today > center₁ + h` use `center₁ = today` (late); `centerₖ = center₁ + (k−1)·m`; `hₖ = min(14, ceil(h·√k))`; window = `[center − hₖ, center + hₖ]` for the *start*. The first window never begins before `lastStart + 15`; when late, it starts today. K = the largest k ≤ 6 for which `2hₖ + p < m`, minimum 1.

**Daily pregnancy chance** (`lib/cycle/chance.ts`), for every day from today to the day before the next likely start (`center` of window 1); past `center` and not yet late, to the window's end. `ovulation = center − 14`. Levels: period days show as period; Ovulation (estimated) on `ovulation`; High on `ovulation − 2..−1`; Medium on `ovulation − 5..−3` and `+1`; Low on every other day. Shown from the first period on; with n < 3 it is labelled "Rough: assumes a {m}-day cycle, can be off by a week or more", with a link to enter her usual cycle length. Hidden, with a one-line reason, when: `showFertile` off, under 18 or `firstPeriods`, pregnant, hormonal contraception, perimenopause, late, lapsed, or spread > 9. Hidden with no line in discreet mode. Beside every level: "Low does not mean safe. Do not use this to prevent pregnancy." Levels are always written or marked with a symbol, never colour alone.

### 4.4 Status (first match wins)
| kind | Condition | Statement |
|---|---|---|
| `pregnant` | stage pregnant | Week W, day D |
| `none` | no periods | "Add your last period to see an estimate." |
| `bleeding` | open period and `today ≤ max(start + 9, bleedThrough + 1)` | "Period, day N" |
| `confirmEnd` | open period, beyond that | "Has your period ended?" (Yes, on… / Still bleeding) |
| `lapsed` | `today − lastStart > 90` | "It has been N days since your last period." No forecast; doctor flag |
| `late` | `today > lastStart + m + h` | "N days later than expected", N = today − (lastStart + m) |
| `due` | today inside window 1 | "Your period could start any day now." then the likely day and range |
| `upcoming` | else | "Next period around 8 January. Could start between 6 and 10 January." |

**Wording.** A forecast is shown as one likely day first ("Next period around 13 January"), then "Could start between 6 and 20 January. Usually lasts about {p} days." The range is for the *first day*, never the length. Calendar: likely period days `center..center+p−1` are marked strongly; the lighter possible-start range is drawn for window 1 only; later windows keep their range in the day details.

**Calendar date actions** (`DayActions.tsx`), only those valid for the date, each change with Undo. Today or past: Log this day; Period started this day (not inside a period); Period ended this day (the latest period started by then: open, up to 30 days; already ended, within 15 days of its start); inside a period: Change dates, Delete this period, and for the latest one within 30 days, Still bleeding (remove end date). Today or future: Add a plan. Future dates show the estimate and level only. Merge, very-close and length rules are those of saving. A period form closes once its dates are stored, after any question.

An open period older than its expected length is drawn to `max(bleedThrough, min(today, start + p − 1))`; never invent an end date in storage. Late text for `cycling`: "Stress, illness, travel or weight change can shift a period. If pregnancy is possible, take a test." For `firstPeriods`: "Gaps are common in the first years." If n < 3, `late` adds "This estimate is still rough."

### 4.5 Pregnancy
`lmp`: age = today − LMP, due = LMP + 280. `dueDate` (preferred when a doctor gave one): LMP = due − 280. Valid when age is 0–301 days; after 294 days the text says to contact the hospital. Leaving the mode is one neutral button, "Stop pregnancy mode", asks no reason, shows no celebratory or sad copy, and appends to `pastPregnancies` (from LMP to today). Estimates restart with the first new period and intervals after it.

### 4.6 Clash
For each k: core = `[center, center + p − 1]`, wide = `[center − hₖ, center + hₖ + p − 1]` (k = 1 uses its adjusted window). Also treat a current open period `[start, max(today, start + p − 1)]` as core. Intersects any core → `likely`; any wide → `possible`; otherwise plan end > last wide end → `tooFar`; otherwise `unlikely`. No forecast → `noData`. Invalid if end < start or end < today.

### 4.7 Doctor flags (`flags.ts`)
Wording is "Worth mentioning to a doctor" (`mention`) or "See a doctor soon" (`soon`); never a diagnosis, never a named disease. Uses raw intervals (including < 15 and > 90), except those user-excluded or touching a pregnancy. Skip flags 1–3 when `hormonal`.
| # | Rule | Level |
|---|---|---|
| 1 | ≥ 2 of last 6 intervals < 24 or > 38 (`cycling`); < 21 or > 45 (`firstPeriods`) | mention |
| 2 | spread > 9 over ≥ 4 intervals (`cycling` only) | mention |
| 3 | > 90 days since last start, not pregnant | soon |
| 4 | confirmed bleeding > 8 days (`cycling`), > 7 (`firstPeriods`); once = mention, twice in last 6 = soon | — |
| 5 | `soaking` logged on any day in the last 2 cycles | soon |
| 6 | pain = 3 in ≥ 2 of the last 3 cycles | mention |
| 7 | spotting outside periods on ≥ 3 days in the last 60 | mention |
| 8 | pregnant and any flow or spotting logged | contact now |

Code comment for `flags.ts`: adult ranges are from FIGO 2018 (Munro, Critchley, Fraser, Int J Gynaecol Obstet 143:393–408, doi:10.1002/ijgo.12666): frequency 24–38 days, duration ≤ 8 days, shortest-to-longest variation ≤ 7–9 days. Adolescent ranges are from ACOG Committee Opinion 651 (2015): 21–45 days, ≤ 7 days, evaluate at 90 days without a period, a pad or tampon every 1–2 hours, no menarche by 15. The "≥ 2 of 6" counts, flags 6–7 and pain rule are product choices to avoid alarm, not clinical criteria.
Always reachable in About and safety: "Filling a pad every hour, fainting, or severe sudden pain: go to a hospital now or call 112."

> **Reviewer note:** the FIGO figures were checked against the MSD/Merck Manual table. The 21–45, 90-day and 7-day adolescent figures were checked in a secondary article; the "1–2 hours" and "by 15" figures, 32-day adolescent prior and the first-periods facts are from general knowledge of ACOG 651. A gynaecologist should review §4.7 and the health copy before public release.

## 5. Privacy and security

### 5.1 PIN off
Records are plaintext in the browser's storage. UI says: "Anyone who can unlock this phone can open LunaCare."

### 5.2 PIN on: encrypted
One 6-digit PIN for all profiles (six digits only; four is too weak).
- Random 256-bit data key (DEK). Each record: AES-GCM, fresh random 96-bit IV per write, `additionalData = "thinkal:1:" + id`.
- KEK = PBKDF2-HMAC-SHA-256, 16-byte random salt, **600,000** iterations (OWASP's current recommendation; store the count so it can rise). KEK wraps the DEK with AES-GCM; a successful unwrap is the PIN check, so no PIN hash is stored.
- **Recovery code:** 20 random Crockford base32 characters (100 bits), shown once in groups of 4, confirmed by retyping the last group. It wraps the same DEK using its own salt and the same KDF. Normalise case, spaces, O/0, I/L/1.
- `security = { v:1, iterations, pin:{salt,iv,wrapped}, recovery:{salt,iv,wrapped}, fails, nextTryAt }`. DEK lives only in memory as a non-extractable key after unlock (re-import; keep raw bytes only during setup/change and zero them).
- Turn on/off and changes: drain the write queue, compute all new payloads **first**, then replace records and `security` in **one** IndexedDB transaction. Never await WebCrypto inside an IndexedDB transaction. A failure leaves the old state intact. Change PIN = rewrap DEK only (requires current PIN).
- Wrong PIN: after 5 failures wait 30 s, doubling to 15 min. Never auto-erase.
- No `crypto.subtle` (non-HTTPS): PIN option is disabled with a reason.

### 5.3 Forgotten PIN
Lock screen: "Forgot PIN" → enter recovery code → set new PIN (new recovery code issued). Without the code the data **cannot** be opened by anyone, including us. The only path left is "Erase and start again", then restore a backup file if there is one. Say this *before* the PIN is set.

### 5.4 Honest limits (shown in PIN setup, short form)
"The PIN keeps out people who pick up your phone. It is only six digits, so someone with technical skill and a copy of the phone's data could guess it. It cannot protect against spyware, or someone who knows the PIN." The attempt delay is a UI deterrent only.

### 5.5 Backup
JSON envelope: `{ app:"thinkal", format:1, schema:1, exportedAt, encrypted, kdf?, iv?, data }`, file `thinkal-YYYY-MM-DD.json`. Default: protected with a passphrase of ≥ 10 characters (same KDF, whole payload AES-GCM). Unprotected is possible after a warning. PIN and recovery wraps are never exported. Restore: size cap 20 MB, parse, validate everything, show counts, then **Replace all** (offer a backup first) or **Add as new profiles** (new IDs; respects the 8 limit). Atomic; unknown newer schema is refused; error names the first bad field. Prefs restore except security.

### 5.6 No network
CSP `<meta>` directly after charset, injected post-build with SHA-256 hashes of inline scripts: `default-src 'self'; script-src 'self' <hashes>; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; connect-src 'self'; object-src 'none'; base-uri 'none'; form-action 'none'`. `<meta name="referrer" content="no-referrer">`. No `next/image` optimisation, no telemetry in scripts (`NEXT_TELEMETRY_DISABLED=1`), no `console` output of user data.

## 6. Reminders
A web app without a push server cannot reliably notify while closed. The UI says: "LunaCare can't send alerts when it is closed. Add reminders to your phone's calendar instead."
- `.ics` (`ics.ts`, RFC 5545: CRLF, 75-**octet** folding that never splits a UTF-8 character, escaped text, DTSTAMP UTC): expected-period all-day event across window 1 with an alarm 2 days before; medicine times (floating local time, `RRULE:FREQ=DAILY`); plans/appointments. Stable UIDs and a rising SEQUENCE. DTEND is exclusive.
- Event titles are neutral by default ("LunaCare reminder"), editable, with a note that the phone's calendar may sync to an online account and that dates do not update by themselves: export again after logging.
- In-app: notices on open (§2.1). Do not request notification permission.

## 7. PWA
- `app/manifest.ts` (`dynamic = 'force-static'`): name and short_name "LunaCare", description "Private planner", `display: standalone`, `start_url: "/"`, `id: "/"`, portrait-friendly but no orientation lock, theme/background #FFF0F5, icons 192, 512, maskable 512, plus apple-touch 180. Generate PNGs from one SVG with `sharp` (dev only).
- `public/sw.js`, hand-written, with `scripts/postbuild.mjs` listing **every** file of `out/` (HTML, JS, CSS, woff2, RSC `.txt`) + content hash version. Install: precache all. Fetch: same-origin GET, cache first, `ignoreSearch: true` (needed for `?_rsc=`), navigations fall back from `/path` to `/path/index.html`, then `/index.html`. Activate: delete old caches. Never cache or see user data.
- Updates: do not `skipWaiting` automatically; show "New version ready. Refresh" and act on tap, only when no sheet is open.
- Install: use `beforeinstallprompt` on Android/desktop; on iOS show illustrated steps (Share, Add to Home Screen); in in-app browsers (WhatsApp, Instagram) say "Open in Chrome or Safari". Do not show when standalone. Offer after the first period is logged and in Settings.
- State that browsers can clear site data if storage is very low or the user clears it, and that iOS Safari may remove data from sites not installed and unused for a while; hence install and backups.

## 8. Copy and language
- All strings in `src/i18n/en.ts` and `ml.ts`; `ml` is typed as `Record<keyof typeof en, string>` so a missing key fails the build. Simple `{name}` interpolation; whole sentences, never concatenated fragments (Malayalam word order differs). Dates via `Intl.DateTimeFormat('en-IN' | 'ml-IN', { timeZone: 'UTC' })` on UTC-built dates; Western digits in both (`-u-nu-latn`). `<html lang>` follows the setting.
- Voice: a sensible older cousin. Short, direct, no euphemism, no shame, no cheerfulness about symptoms, no exclamation marks. Never "hygiene problem", "dirty", "impure", "that time". Do not assume marriage, a partner, sex, or a wish for children. Use "you", not "ladies" or "girls".
- Malayalam: everyday spoken register, not Sanskritised. Use പീരിയഡ്സ് in the interface and ആർത്തവം in the doctor summary. Respectful നിങ്ങൾ (often dropped). Keep English loanwords people really use (പാഡ്, ഡോക്ടർ, ബാക്കപ്പ്, പിൻ). Buttons may wrap to two lines; never truncate.

| en | ml |
|---|---|
| Today / Calendar / Cycles / Kit | ഇന്ന് / കലണ്ടർ / സൈക്കിൾ / കിറ്റ് |
| Period started today | ഇന്ന് പീരിയഡ്സ് തുടങ്ങി |
| Period ended today | ഇന്ന് പീരിയഡ്സ് കഴിഞ്ഞു |
| Next period around {date} | അടുത്ത പീരിയഡ്സ് ഏകദേശം {date}-ന് |
| Estimate only. Do not use this to prevent pregnancy. | ഇത് ഒരു ഏകദേശ കണക്ക് മാത്രം. ഗർഭം ഒഴിവാക്കാൻ ഇത് ഉപയോഗിക്കരുത്. |
| Everything stays on this phone. | എല്ലാ വിവരങ്ങളും ഈ ഫോണിൽ മാത്രം. |
| Worth mentioning to a doctor | ഡോക്ടറോട് പറയുന്നത് നല്ലതാണ് |
| Undo / Save / Delete | തിരികെ മാറ്റുക / സേവ് ചെയ്യുക / ഡിലീറ്റ് ചെയ്യുക |

Discreet mode uses a parallel key set (`discreet.*`): "Period started today" becomes "Day 1 today", "Next period around" becomes "Next date around". A native Malayalam speaker must review `ml.ts` before release, health strings first.

## 9. Files
```
next.config.ts            output 'export', trailingSlash true, images.unoptimized
scripts/icons.mjs  scripts/postbuild.mjs (CSP hashes, SW precache list)
public/sw.js  public/icons/*
src/app/layout.tsx  page.tsx (Today)  calendar/  cycles/  doctor/  kit/  settings/  welcome/  manifest.ts  not-found.tsx  globals.css
src/lib/types.ts  dates.ts  validate.ts  ics.ts  backup.ts  share.ts
src/lib/cycle/  periods.ts (merge/save rules)  estimate.ts  status.ts  clash.ts  flags.ts  pregnancy.ts  patterns.ts
src/lib/crypto.ts         pure WebCrypto wrappers
src/lib/db.ts  store.ts  migrate.ts
src/i18n/en.ts  ml.ts  index.tsx
src/components/ui/        Button Sheet Toast Segmented Chips Field DateField Stepper Switch
src/components/           Weave MonthGrid LogSheet PeriodSheet LineChart BarChart LockScreen HideCover Notices AppShell InstallHelp
tests/unit/*.test.ts      tests/e2e/*.spec.ts
```
Stack: Next 16, React 19, TypeScript strict (use the newest version Next 16 supports; fall back to 5.x if 7 fails), lucide-react, CSS Modules + tokens in `globals.css` (no Tailwind, no component library, no chart library, no state library). Dev: vitest, fake-indexeddb, @playwright/test, @axe-core/playwright, sharp. All pages are client-rendered from the store; server HTML is a neutral shell with no hydration mismatch (render data only after mount). Use native `<dialog>` for sheets (focus trap, Esc, focus return). Before using a Next API, read `node_modules/next/dist/docs/`; do not rely on memory.

## 10. Unit tests (vitest; run the suite under TZ=Asia/Kolkata, America/Los_Angeles, Pacific/Kiritimati)
1. dates: leap day, year boundary, DST weeks, round trip of 10,000 days.
2. estimate, no periods → `none`; one period, no typical → m 28, h 7; typical 35 → m 35, h 5; `firstPeriods` → m 32, h 7.
3. L=[30] → m = round((30+56)/3) = 29, h 4. L=[28,30,27] → m 28, h 2, steady. L=[26,34,29,41] → m 32, h 8, irregular, no daily chance.
4. 8 cycles: only the last 6 used. L of 14 or 91 ignored; 15 and 90 used. `excludeCycle` and pregnancy intervals ignored. `alwaysUseTypical` wins.
5. status: every row of §4.4, both sides of each boundary (window end vs +1; 90 vs 91 days; day 10 vs 11 open).
6. late: center₁ = today, later centres shift, N counted from the original centre.
7. forecasts: hₖ growth, K limit (h 2, p 5, m 28 → 6; h 7 → 2).
8. periods: overlap merge, adjacency gap 1 vs 2, two-sided merge, < 15-day question, auto-close of an open period, future start rejected, > 30 days rejected.
9. daily chance: a level for every day to the next likely start, the levels around ovulation, shown when rough, hidden for each blocking condition with the right reason.
10. clash: likely, possible, unlikely, tooFar, noData, during an open period, when late, single-day plan.
11. flags: each rule at threshold and one below; suppressed when hormonal; pregnancy bleeding.
12. pregnancy: LMP and due-date paths agree; day 280, 294, 301; intervals after stopping.
13. crypto: round trip, wrong PIN fails, recovery code works and is normalised, AAD swap between records fails, IVs differ, interrupted enable leaves plaintext readable. (Lower iterations by injection.)
14. backup: plain and encrypted round trip, wrong passphrase, truncated file, bad field named, newer schema refused, 8-profile limit, `__proto__` keys harmless.
15. ics: folding with Malayalam, escaping, exclusive DTEND, stable UID.
16. i18n: same placeholders in en and ml, no empty strings, discreet strings contain no "period", "flow", "bleeding" or Malayalam equivalents.

## 11. Acceptance criteria
- `npm run typecheck && lint && test && build && e2e` all pass; `out/` works from any static host at a domain root.
- E2E at 360×740 on the built `out/`: onboard → log → estimate visible → reload keeps data; set PIN → reload → locked → wrong → right; forgotten PIN via recovery code; backup, delete all, restore gives identical state; clash; Hide; offline reload of every route after first load; delete all empties IndexedDB.
- E2E records zero requests to any other origin, and with a PIN on, a raw IndexedDB dump contains no name, note or date from the records.
- axe: no serious or critical issues on every route, light and dark, en and ml. Full keyboard use, visible focus, 200% text, 320 px width without horizontal scroll.
- Screenshots reviewed for each tab at 360 and 1280, both themes and languages, against §1.2.
- Logging a period start takes one tap from open. First load JS ≤ 200 kB gzip.
- Every estimate, fertile and pregnancy view carries its safety line.
- README: run, test, deploy, privacy model, limits, and the reviews still required.

## 12. Deferred (state in README, do not stub in the UI)
Push notifications and any sync or partner sharing (need a server); biometric unlock (WebAuthn PRF support is uneven); decoy PIN; per-profile PINs; ovulation confirmed from temperature or test strips; contraceptive pill schedules; baby-growth content and perimenopause mode (need clinical review); PDF generation without the print dialog; import from other apps; Hindi and Tamil; home-screen widgets.

## 13. Build tasks (sequential, Sonnet; items marked [H] are simple enough for Haiku)
**Task 1: foundation and logic.** Scaffold and config, tokens and font, §3 types, dates, validate, all of `cycle/`, crypto, db, store, migrate, backup, ics, unit tests 1–15, i18n plumbing. [H] icon SVG and PNG script. *Done when* tests pass in all three time zones and the build exports. No screens beyond a token preview, removed in task 2.

**Task 2: core experience.** UI primitives, AppShell, onboarding, Today with Weave, log and period sheets, Calendar with clash check, Cycles with charts and patterns, first-periods and pregnancy states, profile switcher, all `en` and `ml` strings for these. [H] symptom/mood label lists and first-periods facts in both languages. *Done when* the main E2E flow passes and screenshots have been reviewed and corrected.

**Task 3: the rest, then hardening.** Kit, doctor summary and print, sharing, Settings, PIN/lock/recovery/Hide/discreet, backup and calendar-reminder screens, service worker, manifest, install help, CSP post-build, About and safety, remaining strings, test 16, all E2E and axe, performance. [H] README, not-found page, install step illustrations. *Done when* every line of §11 is verified by running it, with failures reported, not hidden.

Rules for builders: this spec wins over habit; if it is wrong or impossible, make the smallest safe change and report it. Do not add features. Do not weaken health wording, CSP or tests to get a pass.

## 11. Family additions
- Profiles (≤ 8) have an optional relation and birth month/year. A birth date under 18 turns off intimacy, fertile days, weight and adult PMOS content.
- The switcher shows each person's next estimate (not in discreet mode). Anyone with the PIN sees every profile.
- First period (stage `firstPeriods`, nothing logged): a window of months, never a date (`lib/firstPeriod.ts`).
- Family check: one saved event (`Plan.family`) checked against every profile.
- Every view with an estimate carries a safety line.
- Colour scopes (`lib/section.ts`): pregnancy and first-period stages, and the PMOS pages.
- Schema stays 1: all new fields are optional, so older backups import unchanged.
