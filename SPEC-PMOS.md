# LunaCare addendum: body signs (PCOS / PCOD, now called PMOS) and daily list

Adds to `SPEC.md`; where this file is silent, SPEC.md applies (tokens, voice, privacy, tests, no network). Two parts: **A. Body signs** (opt-in, §§1–6) and **B. Daily list** (for everyone, §7). The condition is written **"PCOS / PCOD (now called PMOS)"** on first use per screen, then "PMOS" (polyendocrine metabolic ovarian syndrome).

## 1. What Body signs may and may not do
- It records signs, shows them back, prepares facts for a doctor, and offers general food and movement ideas.
- **Never:** diagnose, score, estimate risk, or say "you may have PMOS". No symptom quiz, result screen or percentage. Signs are never combined into one verdict.
- **Never:** call any diet or food "best", "PCOS-friendly", "good/bad", "hormone balancing" or a cure. Evidence does not favour one diet composition over another [G 3.3.1].
- **Never:** calorie figures, BMI, target weight, weight-loss goals or praise, fasting or meal skipping, foods to cut out, supplements, herbal remedies, medicines.
- No streaks, badges, missed targets, or reminders about food or weight.
- Because users ask for "best", answer it plainly: "No single diet or exercise has been shown to be best. What helps is something balanced that you can keep doing."

## 2. Turning it on
Off by default. Entry points: Settings → Cycle settings → "Track body signs (PCOS / PCOD, now called PMOS)", and one quiet link at the end of Cycles. Never prompted by logged data: an automatic prompt would act as a diagnosis.
Opt-in sheet:
1. "This helps you keep notes for a doctor. It cannot tell you whether you have PMOS."
2. "Has a doctor told you that you have it?" Yes / No / Prefer not to say. Changes wording only; in the doctor summary only if ticked.
3. "Are you 18 or older?" Yes / No. **Adult content requires Yes.** No answer, No, or stage `firstPeriods` = teen content.
4. Adults: choose signs. Weight and waist are off and last: "Optional. Skip these if you prefer."

Turning the module off hides it and keeps the data; "Delete body signs data" is separate.

| Situation | Behaviour |
|---|---|
| Adult, `cycling` | Full module |
| Teen (rule above) | Teen version (§6) |
| `pregnant` | Tracking, food and plans hidden. One card: "Food and exercise needs change in pregnancy. Follow the advice of your doctor or midwife." Data kept; returns when the mode ends |
| Discreet mode | Entry reads "Notes"; PMOS and sign names appear only after opening it |

## 3. Tracking
**Automatic, from existing periods:** cycles in the last 12 months, longest gap, cycles under 21 and over 35 days, days since last period. Shown as facts with: "The 2023 international guideline calls cycles irregular when they are under 21 or over 35 days, or fewer than 8 in a year, once three years have passed since the first period." [G 1.1.1] Never "yours are irregular". Show the "fewer than 8" part only if logs go back ≥ 12 months. If `hormonal`, hide the counts and say why. This differs on purpose from SPEC §4.7 (general FIGO rule, > 38 days); do not change those flags.

**Weekly check-in** (about 30 seconds; one per week, editable; blank weeks stay blank):
| Sign | Input |
|---|---|
| Acne; unwanted hair (face, chest, belly, back); hair thinning on the scalp; dark, velvety skin patches (neck, underarms, groin) | Not noticed / A little / A lot, relative to what is usual for her. No photos, no scoring pictures |
| Snoring with unrefreshing sleep, or daytime sleepiness | No / Sometimes / Often |
| Meal habits | Tick what happened most days: regular meals, vegetables, a protein food, water. No tally or score |
| Movement | Other minutes this week (steps of 10) and strength days 0–7; minutes from the daily list are added and shown separately |
| Weight (kg), waist (cm) | Only if chosen |

Mood, sleep hours, pain and acne symptom come from the daily log. Weight has one source: the check-in writes `DayLog.weightKg` for that date.
**View:** "Last 12 weeks", one row per sign, cells empty / half / full strand (Weave marks, in `--ink`, not crimson), with text values for screen readers and "Show as table". Weight/waist: a plain line; no arrows, trend words or norms.

## 4. When to suggest a doctor
A static, always-visible list, not computed from logs (SPEC §4.7 flags continue separately):
- No period for more than 90 days, or cycles that stay far apart.
- Hair growth, hair loss, severe acne or dark skin patches that are new or bother you.
- Loud snoring with tiredness in the day. Trying to get pregnant with irregular cycles.
- Low mood or worry most days for two weeks, or thoughts about food or weight that take over the day.
- **Soon:** quickly worsening hair growth, or a deepening voice.
- "If you feel unsafe or might hurt yourself, call Tele-MANAS on 14416 (free, day and night) or 112." `tel:` opens only on tap. Re-verify the number at release.

"Other conditions can cause the same signs. A doctor can check with questions, an examination and sometimes blood tests or a scan."
**Doctor summary** gains an optional "Body signs" section (off by default): §3 cycle facts, latest and highest level of each sign with month first logged, sleep, average movement, waist/weight only if separately ticked, and three editable questions ("Could something else be causing this?", "Which tests do I need?", "What should be rechecked, and when?"). Footer: "Self-recorded notes, not a diagnosis."

## 5. Adult content: Food and Movement pages
Each opens with: "General ideas, not treatment. If you have diabetes, kidney, heart or joint problems, are breastfeeding, or have had an eating disorder, ask a doctor or dietitian first." The Food page always shows a "Hide food content" switch.

### 5.1 Food
"Rough picture of a meal: about half vegetables, a quarter protein, a quarter rice or another grain. Rice is fine." Plate drawing with parts labelled in text. Portions follow hunger; no grams.
| Part | Vegetarian | Also |
|---|---|---|
| Vegetables | thoran, avial, cheera, beans, vendakka, kumbalanga in ozhichu curry | same |
| Protein | parippu, sambar with plenty of dal, kadala, cherupayar, curd, paneer, soya | mathi, ayala, egg, chicken |
| Grain or starch | matta rice, chapati, puttu, idli, dosa, ragi, kappa | same |
| Fruit and extras | banana, papaya, guava, orange, a small handful of nuts | same |

Meal ideas (order rotates by week, never by data). Breakfast: puttu with kadala curry; idli, sambar and a vegetable; appam with egg curry *or* vegetable stew and cherupayar. Lunch: matta rice, sambar, thoran, curd; matta rice, cheera, mathi curry *or* parippu. Evening: boiled kadala; fruit and nuts; sundal; buttermilk. Dinner: chapati, dal, vegetables; kanji with cherupayar and thoran; dosa with sambar.
Easy habits: eat at regular times; add one vegetable to a meal you already make; choose water or whole fruit more often than sweet drinks; include some protein at each meal; share the same food as the family. "Festival and restaurant food is part of normal eating."

### 5.2 Movement
"For adults, the guideline suggests at least 150 to 300 minutes a week of moderate activity, or 75 to 150 of vigorous activity, plus muscle strengthening on 2 non-consecutive days. Any amount is better than none." [G 3.4.3] Moderate = "you can talk but not sing". No mention of weight; no exercise type presented as superior.
| Day | Beginner | Regular |
|---|---|---|
| Mon | Walk 10 min | Brisk walk 30 min |
| Tue | Strength A, 1 round (about 10 min) | Strength A, 2–3 rounds (20 min) |
| Wed | Walk 10 min | Cycling, dancing or swimming 40 min |
| Thu | Rest or gentle stretching | Brisk walk 30 min |
| Fri | Strength A, 1 round | Strength A, 2–3 rounds (20 min) |
| Sat | Walk or dance at home 15 min | Walk, badminton or dance 50 min |
| Sun | Rest | Rest or easy yoga |

Beginner is 35 aerobic minutes: "Add about 5 minutes to a walk each week if it feels comfortable." Regular is 150 minutes plus 2 strength days (the guideline minimum).
**Strength A** (home, no equipment): sit to stand from a chair × 8; wall push-up × 8; glute bridge × 10; backpack row × 8 each side; standing heel raise × 10; rest 1 minute between moves. Two or three plain sentences per move, line drawings [H]; no before/after imagery. Rainy day: marching on the spot, stairs, dancing. During periods: "Move as much or as little as feels right."
**Safety stops**, above every plan, never collapsed: "Stop and get medical help now (112) for chest pain, fainting, or severe breathlessness. Stop and see a doctor for sharp or worsening joint pain, or dizziness that keeps returning. Warm up for 5 minutes. Drink water and avoid the midday heat. After illness, surgery or birth, start with Beginner once a doctor agrees."
"Done" on a day creates an `exercise` tick in the daily list (§7) with those minutes. Unticked days show nothing.

## 6. Teen version (under 18, unanswered, or `firstPeriods`)
- "Irregular periods, spots and mood changes are common in the first years. This page cannot tell you if something is wrong. It can help you talk to an adult you trust and a doctor."
- Tracks only acne, unwanted hair, sleep, mood and movement minutes. **No weight, waist, meal habits, hair-thinning, skin patches, plate or meal ideas.** Also hide `weightKg` in the standard log sheet and Cycles chart for these profiles (data kept).
- Cycle line: irregular cycles are expected in the first year; 1 to 3 years after the first period, see a doctor if cycles are often under 21 or over 45 days; after the first year, if any gap is over 90 days; or if there is no first period by 15 [G 1.1.1]. Never show adult thresholds.
- Food: "You do not need a special diet. Do not skip meals." Regular family meals with variety.
- Movement: "About 60 minutes a day of anything active, with activities that strengthen muscles and bones on at least 3 days a week" [G 3.4.3]: walking to school, sport, dance, cycling, skipping. No table or levels. Same safety stops.
- Doctor list adds: "Tell an adult you trust if you are worried about food, weight or your body."

## 7. Daily list (everyone, any day)
**Purpose:** a short to-do list whose ticks also record the time, so she can see what she did and when.
**Placement:** Today, after "How is today?", as "Today's list": up to 5 rows, then "Show all". It can be hidden in Settings. The timeline sits in the Calendar's selected-day panel. Route `daily/` holds "Edit list" and history, linked from both.
```
Today's list                    Edit      Friday 8 January
[ + ] Water          2 times, 10:40 am     7:30 am  Iron tablet
[ + ] Meal           Breakfast, 8:15 am    8:15 am  Breakfast: puttu, kadala
[ + ] Pad change     2:10 pm              10:40 am  Water
[ ✓ ] Iron tablet    7:30 am               2:10 pm  Pad change
[ + ] Rest                                 5:30 pm  Exercise: walk, 20 min
```
- One tap adds a tick at the current local time; toast "Water, 10:40 am" with Undo and "Edit". Edit sets time (any past time, today or earlier), and by type: meal (breakfast / lunch / snack / dinner, "What did you have?" free text), exercise (what, minutes), rest or sleep (minutes), others a note. All details optional.
- Repeatable items use `+` and show a count and last time; once-a-day items use a tick box. The timeline sorts by time and also shows the day's flow, pain and mood without a time. Tap a row to edit or delete.
- **History:** last 7 or 30 days, filter by item: dates with times, plus one neutral line ("Usually between 8 and 9 am") only with ≥ 5 ticks. No percentages, streaks, goals, completion rings, comparison, or "missed". Unticked items simply disappear at midnight. Water has no target; meals have no calories, amounts or ratings.
- **Built-in items:** water, meal, exercise, rest, sleep, pad change, bath or self-care. Custom items ≤ 15 per profile, name ≤ 40, shown every day / on period days / on chosen weekdays; reorder with Up and Down buttons.
- **Medicines are Kit items**, not copies: they appear in the list from Kit and ticking writes `DayLog.doses` with the actual time (stock logic unchanged).
- **Pad change** covers pad, tampon, cup or period pants (label editable) and may be linked to a supply, reducing its stock by 1; Undo restores it. Fact line: "Usually changed every 4 to 6 hours, sooner if full. A cup or tampon follows its own instructions." The count never raises a health flag; the `soaking` toggle does that.
- **Period-day preset**, offered once on a first logged period and in Edit, never applied silently: water, meals, pad change, rest, warm compress ("warm, not hot, with cloth between"), gentle walk or stretch. She ticks which to add; they show on period days only (per SPEC §4.4 displayed period).
- **Stages:** teen: same list, but meal free text is off and exercise has no plan link. Pregnant: period preset, pad change and the exercise link are hidden. Discreet: "Pad change" reads "Change", "Period days" reads "Marked days".
- **Reminders:** SPEC §6 limits apply. Chosen times may be exported to the phone's calendar as daily events with neutral titles; the app says it cannot alert while closed. When open, due items just appear in the list. No reminder is offered for meals or weight in the PMOS module.
- **Doctor summary:** daily-list data is left out unless ticked, and then only exercise minutes and medicine times.

## 8. Data model changes (additive; schema stays v1 because nothing has shipped)
```ts
// Profile, both optional. Absent bodySigns = module off, age unknown
bodySigns?: { enabled: boolean; adult?: boolean; told?: 'yes' | 'no' | 'skip'; track: SignId[];
  showWeight: boolean; showWaist: boolean; hideFood: boolean; level: 'beginner' | 'regular' };
daily?: { hidden: boolean; presetOffered: boolean };
export type SignId = 'acne' | 'hairGrowth' | 'hairThinning' | 'skinPatches';
export interface CheckIn { id: string; profileId: string; weekStart: ISODate;   // always Monday; one per profile+week
  signs: Partial<Record<SignId, 0|1|2>>; sleepy?: 0|1|2; meals: ('regular'|'vegetables'|'protein'|'water')[];
  otherMin?: number; strengthDays?: number; waistCm?: number; }
export type RoutineKind = 'water'|'meal'|'exercise'|'rest'|'sleep'|'change'|'care'|'custom';
export interface RoutineItem { id: string; profileId: string; kind: RoutineKind; name?: string;   // name overrides label
  repeat: boolean; show: 'daily' | 'period' | number[];                          // number[] = weekdays 0–6
  order: number; supplyId?: string; archived?: boolean; }                        // archive, so history keeps names
export interface RoutineTick { id: string; profileId: string; itemId: string; date: ISODate;
  time: string;                                                                  // local 'HH:MM'; never a UTC timestamp
  minutes?: number; meal?: 'breakfast'|'lunch'|'snack'|'dinner'; note?: string; }
// DayLog.doses becomes { itemId: string; time: string; at?: string }[]          // time = scheduled, at = actual 'HH:MM'
```
`CheckIn`, `RoutineItem` and `RoutineTick` are new kinds in `records`: encrypted, backed up, validated, restored and deleted like the rest. Limits: minutes 0–1440 per tick, `otherMin` 0–3000, strength 0–7, waist 40–200 cm, note ≤ 200. Missing new fields are valid on import; with real user data already present, bump to schema 2 with an identity migration. Weekly movement = `otherMin` + exercise-tick minutes.
Pure logic: `src/lib/bodysigns.ts` (`isTeen` = stage `firstPeriods` or `bodySigns` present without `adult: true`; `cycleFacts`, `summary`, `visibleContent`) and `src/lib/daily.ts` (`itemsFor(date)`, `timeline(date)`, `usualTime`).

## 9. Copy keys (`bodysigns.*`, `daily.*`; ml needs native and clinical review)
| en | ml |
|---|---|
| Body signs | ശരീരത്തിലെ മാറ്റങ്ങൾ |
| PCOS / PCOD (now called PMOS) | PCOS / PCOD (ഇപ്പോഴത്തെ പേര് PMOS) |
| This cannot tell you whether you have PMOS. | നിങ്ങൾക്ക് PMOS ഉണ്ടോ എന്ന് ഇതിന് പറയാൻ കഴിയില്ല. |
| No single diet or exercise has been shown to be best. | ഏറ്റവും നല്ലത് എന്ന് തെളിയിക്കപ്പെട്ട ഒരു പ്രത്യേക ഡയറ്റോ വ്യായാമമോ ഇല്ല. |
| Acne / Unwanted hair / Hair thinning / Dark skin patches | മുഖക്കുരു / അമിത രോമവളർച്ച / മുടി കൊഴിച്ചിൽ / ചർമ്മത്തിലെ കറുത്ത പാടുകൾ |
| Not noticed / A little / A lot | ഇല്ല / കുറച്ച് / കൂടുതൽ |
| Food / Movement | ഭക്ഷണം / വ്യായാമം |
| Stop and get medical help now | ഉടൻ നിർത്തി വൈദ്യസഹായം തേടുക |
| You do not need a special diet. Do not skip meals. | പ്രത്യേക ഡയറ്റ് ആവശ്യമില്ല. ഭക്ഷണം ഒഴിവാക്കരുത്. |
| Today's list / Edit list | ഇന്നത്തെ ലിസ്റ്റ് / ലിസ്റ്റ് മാറ്റുക |
| Water / Meal / Exercise / Rest / Sleep / Pad change / Self-care | വെള്ളം / ഭക്ഷണം / വ്യായാമം / വിശ്രമം / ഉറക്കം / പാഡ് മാറ്റി / സ്വയം പരിചരണം |
| Breakfast / Lunch / Snack / Dinner | പ്രാതൽ / ഉച്ചഭക്ഷണം / ലഘുഭക്ഷണം / അത്താഴം |
| What did you have? | എന്താണ് കഴിച്ചത്? |

## 10. Sources (About → "Where this comes from"; links open only on tap)
- **[G]** Teede HJ et al. Recommendations From the 2023 International Evidence-based Guideline for the Assessment and Management of Polycystic Ovary Syndrome. *J Clin Endocrinol Metab* 2023;108(10):2447–2469. doi:10.1210/clinem/dgad463.
- **[N]** Teede HJ et al. Polyendocrine metabolic ovarian syndrome, the new name for polycystic ovary syndrome. *Lancet* 2026;407(10545):2329–2339 (online 12 May 2026). doi:10.1016/S0140-6736(26)00717-8. Monash University describes a three-year transition and full adoption in the 2028 guideline; keep all names visible until then.
- Beside them: "The plate, meal ideas, weekly plans and daily list were written for this app. They are general ideas, not taken from the guideline, and are not medical advice."

Checked 22 Dec 2026: both citations and the cycle, diet and activity recommendations. **Not checked, from general knowledge:** plate proportions, meals, strength moves, safety stops, voice-deepening item, pad-change and warm-compress lines. A dietitian, physiotherapist and gynaecologist should review these before public release.

## 11. Build placement
- **Task 1:** no change to work in progress.
- **Task 2:** §8 types, validators, both logic files and tests; daily list on Today, timeline, history, edit and preset; opt-in, check-in, 12-week view; teen, pregnancy and discreet gating; strings. [H] item labels.
- **Task 3:** Kit medicine and supply links, `.ics` for list items, Food and Movement pages, doctor list and summary section, About sources, delete-body-signs action, E2E and axe. [H] strength drawings, food and plan tables.

**Tests:** unknown age = teen; `firstPeriods` overrides adult; counts at 20/21/35/36 days; "fewer than 8" hidden under 12 months of logs; week key across a year boundary; Regular plan sums to 150; plan minutes counted once; ticks at 23:59 and 00:00 stay on their local day; tick, undo and edit restore stock; archived items keep their history; old backups restore.
**Acceptance:** Body signs absent until opted in; no route, including by direct URL, shows weight, meal ideas or plans to a teen or pregnant profile; a string scan (en, ml) finds no calorie, BMI, weight-loss, fasting, supplement, cure, streak or "missed" wording, and "best" only in the "no single diet" line; safety stops visible on every plan without a tap; nothing says or implies she has PMOS; a list item is logged with its time in one tap and appears in that day's timeline after reload.
