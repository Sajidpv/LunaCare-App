# LunaCare addendum: sex notes, contraception and method-aware estimates
Adds to `SPEC.md` and `SPEC-EXTRA.md`; those apply where this is silent. [ ] = source (§11); **PC** = product choice, not medical guidance. Checked against the code on 22 December 2026.
**Already there, extend it:** `DayLog.intimacy`, `showIntimacy`, `hormonal`, `KitItem.when: 'pack'`, `for: 'contraception'`, `unmarkedPill`, spotting flow and flag, `chance.ts`.
**Never:** the word "safe" for a day, method or level; "protected" as a verdict; recommending or ranking a method; pill counts, doses or missed-pill steps; using the app's fertile days as a method.
## 1. Rules for every method
1. One main method at a time, with a start date; changing it ends the old one. Condoms are logged per day and may sit beside any method.
2. Every method view ends with: **"No method is 100%. If you think you may be pregnant, take a test."** Figures below are NHS typical use over a year [E].
3. If the method is late, past its date or in doubt, the app never falls back to a reassuring line: it says it cannot tell and names who to ask.
4. Changing method: "Ask the clinic what to use during the change." Only condoms also protect against HIV and other infections [W2].
5. In the first 7 days after starting a method: "Ask your provider when it starts to work" instead of the figure (**PC**).
## 2. What each method does to the app
Period column: **Cycle** = engine unchanged. **Break** = no cycle forecast; show the pack's break days as "A bleed is likely". **None** = no date, no late or lapsed state.
Chance column: **Levels** = daily levels as now. **Cycle only** = same levels and colours, titled "Your cycle, without counting your method", with the method line above. **Line** = method line only; no levels, colours or ovulation. **Hidden** = one-line reason.
| Method (id) | Period | Ovulation / chance | Method line | After stopping |
|---|---|---|---|---|
| None (`none`), withdrawal | Cycle | Levels | Withdrawal is less reliable [W2]; NHS does not recommend it [NF] | – |
| Condom (`condom`) | Cycle | Levels | About 18 in 100 become pregnant in a year; 21 with internal condoms [E] | Pregnancy possible at once [H] |
| Combined pill (`pillCombined`) | Break: days 22–28, or the last n inactive tablets; None if no breaks | Line | About 9 in 100 [E] | A withdrawal bleed is likely; ovulation can take some months [H] |
| Patch, ring | Break: days 22–28 [PA, RI] | Line | About 9 in 100 [E] | As combined pill [H] |
| Progestogen-only pill (`pillPop`), not sure which (`pillUnsure`) | None | Line | About 9 in 100 [E] | Fertility returns within a short time [H] |
| Chhaya (`chhaya`, non-hormonal [FC]) | Cycle, `h` at least 7 (**PC**); "Chhaya can delay periods" [A] | Hidden: "Chhaya can move your dates" | No figure (not in [E]) | Returns quickly [FC] |
| Injection, Antara (`injection`) | None | Line until 28 days after due, then Hidden | About 6 in 100 [E] | Often 7–10 months [M1]; up to a year [IN] |
| Implant (`implant`) | None | Line | Fewer than 1 in 100 [E] | Returns quickly, often within days [H] |
| Hormonal IUD (`ius`) | None | Line | Fewer than 1 in 100 [E] | Straight away [S2] |
| Copper T (`copper`) | Cycle | Cycle only | Fewer than 1 in 100 [E] | Straight away [M2, C1] |
| Tubectomy, vasectomy (`sterilF`, `sterilM`) | Cycle | Levels until she ticks "A doctor confirmed it", then Cycle only | "Meant to be permanent, but it can fail" [SC] | Ask a doctor |
| Fertility awareness (`fertilityAware`) | Cycle | Levels | About 24 in 100 [E]. "LunaCare's estimate is not a fertility awareness method." Not for irregular periods [NF] | – |
| Breastfeeding (`lam`) | None until the first period | Hidden until it ends | About 2 in 100, only while all §3 conditions hold [NF] | Ends by itself, see §3 |
| Something else (`other`) | Cycle | Hidden | "Ask your provider how well it works" | – |

Why Copper T keeps its levels: it has no hormones [C2], so cycle dates still mean something, while the method line carries the pregnancy chance. "Cycle only" rows never show "Low chance of pregnancy" as a day label; use `contra.cycle.*` ("Early or late in cycle", "Near ovulation", "Ovulation (estimated)").
`showFertile` off, under 18, pregnant, peri, late, lapsed and irregular still hide levels as today, whatever the method; the method line stays.
## 3. Dates, late and lapsed
| Method | Dates and reminders | Late or lapsed, and what the app says |
|---|---|---|
| Pills | Existing pill pack | Any pill unmarked or skipped in the last 7 days (**PC**): replace the line with "A pill is not marked, so the usual figure may not apply." + existing `pack.missed` + link to §5 |
| Patch | Change every 7 days, 3 patches, then 7 days off [PA] | Change overdue or patch came off: leaflet or pharmacist; emergency contraception may be needed [PA] |
| Ring | In for 21 days, out for 7 [RI] | As patch [RI] |
| Chhaya | Twice a week for 3 months (first day of period and 3 days later), then weekly on the first weekday [A, CH]. Two existing `weekdays` items: the first ends when the second starts. She checks both against her card | Unmarked pill: "Use condoms and ask your ASHA, CHO or doctor today what to do." Period more than 15 days late: "Take a pregnancy test" [A, FC] |
| Injection | Next date = last + 3 months, editable to match the MPA card. For Antara: may be given 2 weeks early to 4 weeks late [M1, AL]. Reminders at −14, −3 and 0 days | Day 1–28 late: "You can still have it now. Go this week." After day 28: line removed, "Use condoms. The clinic will first check for pregnancy" [M1, U]. Other brands: no grace, "Ask the clinic" |
| Implant | Replace-by date from her card; prefill 3 years [FI]. NHS says 5 [HU], so never assume more than the card | Past date: "Past its replace-by date. Use condoms until you are seen" (**PC**). Same for IUDs |
| Hormonal IUD | Replace-by date required, no prefill: 3 to 8 years by type [S2] | As above |
| Copper T | CuT 380A 10 years, Cu 375 5 years [M2, CH]; prefill by type, editable. Check-up at 6 weeks or after the first period, whichever is first [M2]. Reminders 60 and 7 days before replace-by (**PC**) | As above; not felt or different strings, see §4 |
| PPIUCD | Tick "Put in after a birth". 6-week visit [PP]. About 5–10 in 100 come out in the first 3 months [PP]: show this once with "If it comes out, use condoms and go back" | As Copper T |
| Tubectomy | Visits at day 7 and at 6 weeks or after the first period [CH]. "Keep using contraception until the clinic says you can stop" (NHS: at least 7 days [SF]) | Missed period: test now, see a doctor if positive; ectopic risk is higher [SC] |
| Vasectomy | Semen test 3 months after; another method until it is confirmed [CH] | Not ticked by 3 months + 14 days: remind once |
| Breastfeeding | Asks the birth date. Conditions: baby under 6 months, no period yet, no formula or solids, feeds at least every 4 hours by day and 6 by night [NF] | Any condition untrue, or 6 months reached: "This no longer works as contraception. Choose another method with your ASHA or doctor." |

**String check:** sources differ. NHS Wales: a few times in the first month, then after each period [C1]; the Indian manuals: not necessary [M2, PP]. So it is off by default, offered as "Remind me after each period, if my clinic told me to". Not offered before the 6-week PPIUCD visit, when strings may not have come down [PP].
## 4. Side effects and warning signs
Log sheet section "Method effects", shown only with a current method and `showContra`. Reuse existing symptoms; `effects` holds only what is missing: `strings` (can't feel, or feel different), `cameOut`, `site` (pain, swelling or pus at the injection or implant place), `smellyDischarge`, `fever`, `bleedAfterSex`, `lowDrive`, `weightUp`. Never say the method caused a symptom.
| Method | Offered first | Text that is always visible |
|---|---|---|
| Copper T | cramps, back pain, spotting, heavy flow, soaking | Periods can be heavier, longer or more painful, often easing after 3–6 months [C1, C2] |
| Hormonal IUD | spotting, cramps, headache, acne, breast tenderness, mood | Irregular bleeding for 3–6 months, then lighter or none; see a doctor if irregular or heavy after 6 months [S1] |
| Implant | spotting, heavy flow, headache, acne, `site` | Bleeding may be lighter, heavier, longer or stop. See a clinic if it bothers you, the place looks infected or the implant moved [IM] |
| Injection | spotting, no bleeding, `weightUp`, headache, mood, `lowDrive`, `site` | Irregular bleeding is common at first; about half have no periods after a year [M1]. Bone density falls while using it and recovers after [M1]: ask the clinic |
| Combined pill, patch, ring | spotting, headache, nausea, breast tenderness, mood | Bleeding between periods is common in the first months; ask if it goes on past 3 months [CP, PS] (pill and patch pages) |
| Progestogen-only pill | spotting, acne, mood | Periods can be lighter, more frequent or stop [PO] |
| Chhaya | delayed or light periods | Longer gaps and lighter bleeding are common [A] |
| Emergency pill | headache, nausea, cramps, spotting | Usually mild [EP, W1]. Vomited within 2–3 hours: call a pharmacist or doctor now [EP, X] |

**Urgent boxes** (always visible on the method page, not only when logged):
- **IUD, both kinds. Same-day care:** lower tummy pain that painkillers do not help or that worsens, fever, smelly discharge, very heavy bleeding, possible pregnancy, strings missing or different [C2, S1]. Strings: "Use condoms until it is checked. If you had sex in the last days, ask about emergency contraception." [C2]
- **Combined pill, patch, ring:** pain or swelling in one leg: doctor today. With breathlessness or chest pain: 112 [BC].
- **Any IUD, implant or sterilisation with a missed period and tummy pain or unusual bleeding:** "This can be a pregnancy outside the womb. See a doctor today." Sudden strong pain, fainting, very pale: 112 [EC].
**Flag changes (`flags.ts`, `health.ts` together):**
| Flag | Change |
|---|---|
| `cycleLength`, `variation` | off for hormonal methods (as now), Chhaya and LAM |
| `noPeriod`, `late`, `lapsed` | off when Period = None or Break; Chhaya uses the 15-day rule |
| `spotting` | days within 6 months of starting an IUD, or 3 months of pill, patch, ring, implant or injection, do not count (**PC**); after that, as now |
| `soaking`, `longBleeding`, `severePain` | unchanged for everyone; the method never lowers a level |
| new `strings` (also `cameOut`) | soon |
| new `coilSigns`: IUD and `fever`, `smellyDischarge` or pain 3 in the last 7 days | now |
| new `ectopic`: implant, IUD or sterilisation, period late, and pain ≥ 2, `pelvicPain` or spotting in the last 7 days. If Period = None, needs a "Could you be pregnant?" yes | now |
| new `bleedAfterSex`: logged once | mention; should be checked by a doctor [B] |
## 5. After unprotected sex, a broken condom or a missed pill
Shown as a neutral row "Worried about pregnancy?" after saving such a day, and always on the method page. Not shown when "Trying for a baby" is on, or with a current IUD, implant, confirmed sterilisation or in-date injection. "Not now" hides it for that date.
| Days since sex | Text |
|---|---|
| 0–3 | "Emergency contraception works better the sooner it is used. Go today." Levonorgestrel pill: within 3 days (72 hours) [EM]. Ulipristal pill or copper IUD: within 5 days (120 hours) [EM]. The copper IUD is the most effective [EM, W1] |
| 4–5 | "There may still be time. Go to a doctor or health centre now." Ulipristal works better than levonorgestrel on these days [X] |
| Over 5 | "It is late for emergency contraception. Take a pregnancy test on {date}." with "a doctor can tell you if anything is still possible" |

- Only the date is stored, so on days 3 and 5 say "It may be the last day; the hours matter."
- "Tell them which contraception you use: it can affect some emergency pills" [PA, S1]. "Ask which kinds are available near you." No dose, brand or price. Not meant as a regular method [W1].
- "If you did not agree to this, a doctor can help today, whatever you decide. In danger, call 112." WHO advises against a copper IUD after assault [W1], so tell the doctor; the app does not ask or record why.
- Missed pill: the row links here; `pack.missed` stays free of digits (existing test). WHO counts missed pills, late injections and a lost IUD or implant as reasons to ask [W1].
**Pregnancy test date.** From the first day of a missed period; if she cannot tell when it is due, 21 days after the last unprotected sex [T]. After emergency contraception: if no bleed within 3 weeks [X]. Negative but still unsure: repeat after a few days; negative again and no period: doctor [T].
`testFrom`: with a Cycle forecast that is not rough, `center + 1`; otherwise last unprotected day + 21; after `ec`, `ec date + 21`. One neutral notice on that day, dropped if a period (not spotting) starts first.
**Emergency pill logged:** next period may come early, late or be irregular, so for this cycle hide levels (reason `ec`), mark the forecast rough and leave the cycle out of estimates (**PC**). Copper IUD chosen as emergency contraception: offer to save it as the method.
## 6. Spotting
- Spotting never starts a period, moves a forecast or clears `testFrom`. After unprotected sex add: "Spotting is not proof of a period. Keep the test date."
- With a hormonal method, light or heavier bleeding asks "Save as a bleed?" It is stored as a `Period` so the calendar works, shown as "Bleed", and never used for cycle length.
- Break-day bleeds are withdrawal bleeds, not cycles. After stopping, intervals that touch a hormonal method, LAM or Chhaya use are not usable. A bleed starting within 7 days of the end does not restart estimates (**PC**, editable). Levels return after the first later period, marked rough; until then: "You can become pregnant before your first period returns."
## 7. Data model (all optional, schema stays 1)
```ts
type MethodId = 'none' | 'withdrawal' | 'condom' | 'pillCombined' | 'pillPop' | 'pillUnsure' | 'chhaya' | 'injection' | 'implant'
  | 'ius' | 'copper' | 'patch' | 'ring' | 'sterilF' | 'sterilM' | 'fertilityAware' | 'lam' | 'other';
interface MethodUse { id: string; method: MethodId; start: ISODate; end?: ISODate; kind?: 'antara' | 'cu380a' | 'cu375';
  shots?: ISODate[]; due?: ISODate; replaceBy?: ISODate; afterBirth?: boolean; birth?: ISODate; confirmed?: ISODate;
  checked?: ISODate; strings?: boolean; itemIds?: string[] }          // itemIds: Kit pill items
interface Profile { contra?: { uses: MethodUse[]; show: boolean; adult?: boolean; trying?: boolean; onCalendar?: boolean } } // uses ≤ 30
interface DayLog { sex?: { by?: ('condom' | 'method')[]; broke?: boolean }; ec?: 'pill' | 'iud'; effects?: EffectId[] }
```
- `intimacy` stays the main value. Withdrawal alone saves `unprotected`. `atRisk = intimacy === 'unprotected' || sex.broke`. More than one time in a day: the riskier answer wins; no count is stored.
- `hormonal` stays required and is written from the method on save (true for combined, POP, unsure, injection, implant, IUS, patch, ring), so older code keeps working. `hormonal: true` with no method keeps today's behaviour plus one prompt: "Which method?"
- Validate: starts ≤ today; `end ≥ start`; one use without `end`; `due` and `replaceBy` up to 15 years ahead (the current +5-year date limit is too short for CuT 380A); `kind` matches method; `shots` sorted, ≤ 80.
- Older app versions ignore unknown fields, so a new backup still opens there but **loses these notes if saved again**; say so in release notes. Do not add ids to `SYMPTOMS`: older versions refuse the file.
**Engine:** new pure `src/lib/cycle/method.ts`: `methodState(profile, logs, today) → { use, state: 'starting' | 'on' | 'late' | 'lapsed' | 'unconfirmed', period: 'cycle' | 'break' | 'none', chance: 'levels' | 'cycleOnly' | 'line' | 'hidden', break?: {from,to} }`. `estimate`, `status` (new kinds `break`, `noDates`), `chance` (new reasons `method`, `chhaya`, `lam`, `ec`, `afterStop`, `methodLate`), `clash` and `flags` read it. Direct `forecast` callers to route through one helper: Outlook, Kit page, Weave, CycleHome, Reminders, Calendar. Clash with Period = None: `noData` and "Your method can change bleeding, so no date".
## 8. Screens
- **Settings → Contraception** (own page `/method`): current method, dates, line, always-visible texts, urgent box, "Changed or stopped", past methods. Picker is alphabetical per language, no "best" order.
- **Log sheet:** Sex: None logged / Protected / Unprotected; then "Condom", "My method", "Condom broke or slipped"; "Emergency contraception taken". Then Method effects.
- **Today:** the method line replaces the chance card when chance = line; tapping opens `/method`. Due rows use existing notice slots. **Calendar:** break days as open strands; injection and replace-by dates as plan dots; sex mark (small outline dot, "Private note") only if `onCalendar`.
- **Kit:** saving a pill as "Contraception" offers to set the method, replacing `pack.hormonal`; Chhaya offers its two items.
## 9. Who sees it, and privacy
- **Under 18, `firstPeriods`:** no sex notes, method page or §5 row. Pill packs stay, since a doctor may prescribe them. About page, for every age: "Worried about pregnancy? Talk to a doctor, nurse or an adult you trust today; sooner gives more choices." Unknown age: "Are you 18 or older?", stored in `contra.adult`.
- **Pregnant:** module hidden, the current use paused and no reminders. With an IUD, implant or sterilisation in the last use: "Tell your doctor today that you have this" (contact now). After pregnancy mode stops, ask once for the method; never suggest one.
- **Sex notes are hidden by default** (`showIntimacy` false) and separate from `contra.show`. Turning either on without a PIN: "Anyone who opens this phone can read this. Set a PIN?" Set PIN / Not now; asked once. Say that anyone with the PIN sees every profile.
- Never in: Share text, family check, profile switcher, ASHA log, insights, `.ics` titles or notes. `.ics` title is always "Health date", and exporting is her choice.
- **Doctor summary:** two ticks, "Contraception" and "Sex notes", both off each time. Method effects follow the first.
- **Discreet mode:** method line, §5 row, sex marks and chance lines are not shown; page title "Health notes"; due rows say "A health date is due". Hide cover unchanged.
- Backup includes these notes; the unprotected-file warning adds "including private notes on sex and contraception". Settings: "Delete all sex notes" (confirm; clears `intimacy`, `sex`, `ec`).
## 10. Strings and tests
New `en-contra.ts` / `ml-contra.ts`, group `contra`, loaded only by its screens. Malayalam needs native and clinical review.
| key | en | ml |
|---|---|---|
| contra.title | Contraception | ഗർഭനിരോധനം |
| contra.which | Which method do you use now? | ഇപ്പോൾ ഏത് മാർഗമാണ് ഉപയോഗിക്കുന്നത്? |
| contra.never100 | No method is 100%. If you think you may be pregnant, take a test. | ഒരു മാർഗവും 100% ഉറപ്പല്ല. ഗർഭിണിയാണെന്ന് സംശയം തോന്നിയാൽ ടെസ്റ്റ് ചെയ്യുക. |
| contra.line | With typical use, about {n} in 100 become pregnant in a year. | സാധാരണ ഉപയോഗത്തിൽ, ഒരു വർഷത്തിൽ 100-ൽ ഏകദേശം {n} പേർ ഗർഭിണിയാകും. |
| contra.lineLow | Fewer than 1 in 100 become pregnant in a year. | ഒരു വർഷത്തിൽ 100-ൽ ഒരാളിൽ താഴെ മാത്രം ഗർഭിണിയാകും. |
| contra.cycleTitle | Your cycle, without counting your method | നിങ്ങളുടെ സൈക്കിൾ, ഗർഭനിരോധന മാർഗം കണക്കിലെടുക്കാതെ |
| contra.noDates | Your method can change or stop bleeding, so no date is shown. | ഈ മാർഗം രക്തസ്രാവം മാറ്റുകയോ നിർത്തുകയോ ചെയ്യാം. അതിനാൽ തീയതി കാണിക്കില്ല. |
| contra.break | Break days: a bleed is likely | ഇടവേള ദിവസങ്ങൾ: രക്തസ്രാവം ഉണ്ടാകാം |
| contra.shotDue | Next injection: {date} | അടുത്ത കുത്തിവയ്പ്പ്: {date} |
| contra.shotLate | The date has passed. You can still have it now. Go this week. | തീയതി കഴിഞ്ഞു. ഇപ്പോഴും എടുക്കാം. ഈ ആഴ്ച തന്നെ പോകുക. |
| contra.lapsed | This may no longer be working. Use condoms and see the clinic. | ഇത് ഇനി ഫലിക്കണമെന്നില്ല. കോണ്ടം ഉപയോഗിക്കുക, ക്ലിനിക്കിൽ കാണിക്കുക. |
| contra.strings | Can't feel the strings, or they feel different | നൂൽ തൊട്ടറിയാനാവുന്നില്ല, അല്ലെങ്കിൽ വ്യത്യാസം തോന്നുന്നു |
| contra.coilUrgent | Strong tummy pain, fever, smelly discharge or very heavy bleeding: see a doctor today. | കഠിനമായ വയറുവേദന, പനി, ദുർഗന്ധമുള്ള സ്രവം, അമിത രക്തസ്രാവം: ഇന്നുതന്നെ ഡോക്ടറെ കാണുക. |
| contra.ectopic | A missed period with tummy pain or unusual bleeding: see a doctor today. | പീരിയഡ് വരാതിരിക്കുകയും വയറുവേദനയോ അസാധാരണ രക്തസ്രാവമോ ഉണ്ടാകുകയും ചെയ്താൽ ഇന്നുതന്നെ ഡോക്ടറെ കാണുക. |
| sex.broke | Condom broke or slipped | കോണ്ടം പൊട്ടി അല്ലെങ്കിൽ ഊരിപ്പോയി |
| ec.row | Worried about pregnancy? | ഗർഭധാരണത്തെക്കുറിച്ച് ആശങ്കയുണ്ടോ? |
| ec.soon | Emergency contraception works better the sooner it is used. Go today. | അടിയന്തര ഗർഭനിരോധനം എത്ര നേരത്തെ ഉപയോഗിക്കുന്നുവോ അത്രയും ഫലപ്രദം. ഇന്നുതന്നെ പോകുക. |
| ec.test | Take a pregnancy test on or after {date}. | {date} മുതൽ ഗർഭപരിശോധന നടത്താം. |
| ec.spotting | Spotting is not proof of a period. Keep the test date. | നേരിയ രക്തക്കറ പീരിയഡ് ആണെന്നതിന് തെളിവല്ല. ടെസ്റ്റ് തീയതി മാറ്റേണ്ട. |
| contra.pin | Anyone who opens this phone can read this. Set a PIN? | ഈ ഫോൺ തുറക്കുന്ന ആർക്കും ഇത് വായിക്കാം. പിൻ സജ്ജമാക്കണോ? |
| discreet.contra.title / discreet.contra.due | Health notes / A health date is due | ആരോഗ്യ കുറിപ്പുകൾ / ഒരു ആരോഗ്യ തീയതി അടുത്തു |

Tests: (1) Table test: each `MethodId` gives the §2 period and chance values, and none + no history equals today's output exactly. (2) Injection: due −14, 0, +28, +29; month ends (30 November + 3 months); other brand has no grace. (3) Expiry on, day after; 10-year date passes validation. (4) Break window for 21/7, 28 with 7, 4, 2, 0 inactive, and patch and ring; none for no-breaks. (5) LAM ends at 6 months, at a logged period and at each untrue condition. (6) Intervals touching a hormonal use never reach `estimate`; restart after stopping; bleed on day 7 and 8. (7) EC text for days 0, 3, 4, 5, 6; hidden for excluded methods and "Trying"; `testFrom` in all three cases; spotting does not clear it. (8) Flags at and one below each threshold; `soaking` never lowered. (9) No en or ml string in the group contains "safe", "protected" as a verdict, "guarantee" or "സുരക്ഷിത"; no dose units. (10) Under 18, firstPeriods, pregnant and unknown age. (11) Privacy: sex, `ec` and method never appear in share text, `.ics`, switcher, or a summary with ticks off; discreet DOM contains none. (12) Backup: old file, round trip, `hormonal: true` without method, bad date names the field. (13) E2E with axe at 360 and 320 px, both languages and themes, offline.
## 11. Sources (opened 22 December 2026, mostly as recent stored copies; long PDFs read in part)
NHS pages are under nhs.uk/contraception/ unless noted; "m/" = methods-of-contraception/.
- **E** choosing-contraception/how-well-it-works-at-preventing-pregnancy. **HU** choosing-contraception/how-it-is-used. **EM** emergency-contraception. **EP** m/emergency-contraceptive-pill-morning-after-pill/side-effects. **C2** m/iud-coil side-effects and what-is-it. **S1** m/ius-hormonal-coil/side-effects-and-risks. **IM** m/contraceptive-implant/side-effects-and-risks. **IN** m/contraceptive-injection/what-is-it. **CP** m/combined-pill/side-effects. **PO** m/progestogen-only-pill/side-effects-and-risks. **PA**, **PS** m/contraceptive-patch how-to-use-it, side-effects-and-risks. **RI** m/vaginal-ring/how-to-use-it. **NF** m/natural-family-planning. **SF**, **SC** m/female-sterilisation recovery, complications
- **T** nhs.uk/pregnancy/trying-for-a-baby/doing-a-pregnancy-test. **EC** nhs.uk/conditions/ectopic-pregnancy. **BC** nhs.uk/conditions/blood-clots. **B** nhs.uk/symptoms/vaginal-bleeding-between-periods-or-after-sex. **C1**, **S2** 111.wales.nhs.uk Intrauterinedevice(IUD), Intrauterinesystem(IUS). **H** www2.hse.ie contraceptive-methods-and-fertility
- **W1**, **W2** who.int fact sheets emergency-contraception, family-planning-contraception. **X** cdc.gov/contraception/hcp/usspr/emergency-contraception
- India: **M1** nhm.gov.in Injectable_Contraceptive_MPA manual; **AL** nhm.gov.in Antra_client_leaflet; **U** india.unfpa.org faq_providers_english (Antara); **A** hbnc-hbyc.mohfw.gov.in Asha_Booklet_2017; **CH** nhsrcindia.org Family Planning Booklet for CHO; **M2** platform.who.int, India IUCD manual 2014; **PP** nhm.gov.in PPIUCD Reference Manual; **FC** FOGSI Centchroman brochure; **FI** FOGSI implant statement, April 2025
**Not verified, so left out of the app:** Chhaya failure rate; Indian emergency pill time window and which types are sold in India; implant availability in Kerala; a self-care rule for a missed Chhaya pill beyond "ask today" (the ASHA and FOGSI texts differ); migraine advice for combined methods; diaphragm; legal rules on minors; helplines other than 112. MoHFW's 2016 pill and 2018 IUCD manuals could not be opened, and no ACOG page was read.
**Conflicts kept visible:** implant 3 or 5 years; vomiting 2 hours (NHS, WHO) or 3 (CDC); levonorgestrel 3 days (NHS) or up to 5 with less effect (WHO, CDC); string checks. A gynaecologist must review §§2–6 before release.
