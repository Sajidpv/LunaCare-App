# LunaCare addendum: pregnancy, doctor visits, ASHA worker

Adds to `SPEC.md` and `SPEC-PMOS.md`; where silent, they apply (tokens, voice, privacy, no network, encryption). **A. Pregnancy** (§§1–9), stage `pregnant` only. **B. Doctor visits and ASHA** (§§10–11), every profile. This lifts the "baby-growth content" deferral in SPEC §12, but the clinical review it asked for is still required before release. Source tags like [N-mov] are listed in §15. Pages in part A use the existing `pregnancy` colour scope.
## 1. Rules (not negotiable)
- **Never:** diagnose; name a medicine or dose; give calorie or weight targets, or weight-gain figures; mention, ask or hint at the baby's sex anywhere, including name lists, colours, folk tests or scan notes. Indian law bans advertising anything about determining sex before birth [IN-law]. Use "baby" and "they".
- **Never reassure.** No tool says "normal", "fine", "healthy", "on track", "false labour" or "not yet", shows a green tick or a target, or stays silent in a way that reads as "OK". Tools may only raise concern, never lower it.
- **Less, changed or no movement means contact the hospital now, whatever any count shows.**
- Danger signs are one tap away on every pregnancy screen, never collapsed behind content, never dismissible. No reminders, streaks, badges, "missed" wording or celebration copy.
- Development text is general. Every week page ends: "Sizes are averages. Babies differ. Your own scan and doctor know more than this page."
## 2. Danger signs (shared component `WhenToCall`)
Pinned on Today and at the top of every pregnancy page: "**When to call** Bleeding, waters leaking, strong pain, bad headache, or the baby moving less: contact your hospital now." Tapping opens the full sheet. It has "Call 108 (ambulance)", "Call 112 (emergency)" and, if saved in §11, "Call {hospital}". `tel:` opens only on tap.

**Go to hospital now, day or night** [ICMR][ASHA6][N-help][N-prem][N-bleed][N-mov]
- Any bleeding from the vagina.
- Water leaking or gushing from the vagina, at any week. Use a pad, not a tampon, and note the colour. Green, brown or smelly fluid is urgent.
- The baby is moving less than usual, moving differently, or you cannot feel them.
- Before 37 weeks: regular tightenings, period-like pains, or back pain that is unusual for you.
- Severe tummy pain, or pain that does not ease with rest.
- Severe headache, blurred vision or flashing lights; sudden swelling of the face, hands or feet.
- A fit, fainting, chest pain, or sudden breathlessness or breathlessness at rest.
- Fever, or feeling hot and shivery.

"**Call 108 or 112** for a fit, fainting, bleeding that soaks a pad, severe pain, or if you feel the baby is coming now."
**Call your doctor today:** vomiting that does not stop; itching all over; burning or very little urine; discharge that smells or looks different [ICMR][N-help]. **Low mood or worry that affects your day:** tell your doctor, or call Tele-MANAS on 14416 or DISHA on 1056 [KL-help]. In danger, call 112.
Last line: "If you are worried and it is not on this list, call anyway. Do not wait until morning." [N-mov]
## 3. Turning content off, and loss
- **Settings → Pregnancy pages:** three switches: "Show weekly baby pages", "Show sizes", "Show food ideas". The same choice ("Hide these pages") is at the foot of every week page. Hiding needs one tap, asks no reason and gives a neutral toast, "Hidden. You can turn this back on in Settings."
- With baby pages off, Today shows only the week line (with its own "Hide the week" switch), appointments, `WhenToCall` and tools she opens herself. The app never infers a loss from logs or silence, never asks "How is the baby?", and never prompts for a missing entry.
- **Stop pregnancy mode** (SPEC §4.5) stays one neutral button with no question about why. On stop: baby pages, tools and the 40-week row go at once; food and week settings are kept, so nothing reappears uninvited. One sheet follows: "Remove upcoming pregnancy appointments?" listing them, nothing preselected, plus "Reminders already added to your phone's calendar must be deleted there." Add the quiet link "If this pregnancy has ended".
- **"If this pregnancy has ended"** (also in Settings → Pregnancy pages; never opened automatically):
  > We are sorry. You do not need to record anything here.
  > The cause of a miscarriage is often not known.
  > The feelings can take longer than the body to settle. Both are worth care.
  > **Go to hospital now or call 108** for bleeding that soaks a pad, severe tummy pain, pain in the shoulder, fever, or feeling faint. Call your doctor if bleeding or pain worries you.
  > Periods may take some weeks to return, and some months to become regular.
  > Talking can help: your doctor, someone you trust, DISHA 1056, or Tele-MANAS 14416.

  [N-loss][N-mis][KL-help]; the first two and last lines are product wording. "Delete pregnancy notes" (Settings) removes movement and contraction records after a normal confirm. Without it they are kept and hidden.
## 4. Week pages
The week is completed weeks since the first day of the last period (`pregnancyProgress.week`, unchanged). Open on the current week; "Earlier" and "Later" browse. Layout: week heading, size line, baby text, "For you" text, `WhenToCall`, average note, source link. Weeks 5–19 are measured head to bottom and 20–40 head to heel; week 20 says so, because the number jumps. Comparisons are NHS ones, kept only where the food is familiar in Kerala; no comparison elsewhere. Size and comparison obey "Show sizes".

Text below is final English. All from the NHS week pages [N-wk], reworded, unless tagged.
| Wk | Size | Baby | For you |
|---|---|---|---|
| 0–3 | none | Weeks are counted from the first day of your last period, so the first weeks pass before most people know they are pregnant. | If you think you are pregnant, register at your nearest health centre early. The first check-up is due within 12 weeks. [IN-anc] |
| 4 | none | A tiny group of cells is settling in the womb, inside a sac of fluid that cushions it. | Your body may not look or feel different yet. |
| 5 | 2 mm, a sesame seed | The brain, spinal cord and heart are beginning to form. The heart starts to beat at about this time. | A late period is often the first sign. |
| 6 | 6 mm, a pea | Small buds appear that will become arms and legs. The places for the ears can be seen. | Sickness, tiredness and sore breasts are common. |
| 7 | 10 mm, a grape | The brain grows fastest now, so the forehead looks large. Arm buds are getting longer. | You may need to pass urine more often. |
| 8 | 16 mm | Arms and legs are lengthening. The placenta is attaching to the wall of the womb. | Bloating is common. Small, frequent meals can ease sickness. [NIN] |
| 9 | 22 mm | Eyelids, mouth and tongue are taking shape. Hands and feet show ridges where fingers and toes will be. | Your breasts may be growing. A comfortable bra helps. |
| 10 | 30 mm | Small jerky movements can be seen on a scan. The jaw already holds the beginnings of milk teeth. | You will not feel these movements yet. |
| 11 | 4.1 cm, a fig | Fingers and toes are separating, with tiny nails. | Not registered yet? This is a good week to go. [IN-anc] |
| 12 | 5.4 cm | The organs and muscles are in place and growing. Soft tissue is hardening into bone. | The placenta is taking over the work of feeding the baby. |
| 13 | 7.4 cm | Movements are becoming less random. Some babies suck their thumb. | You may need to pass urine less often for a while. |
| 14 | 8.5 cm | The head is more in proportion. The baby swallows a little of the fluid around them and passes it as urine. | Sickness may start to ease. The second check-up window opens now. [IN-anc] |
| 15 | 10.1 cm, an apple | Fine soft hair covers the body. The eyes can sense light, and hearing is beginning. | You may feel a pulling at the sides of the bump. Strong pain is different: call. |
| 16 | 11.6 cm | The baby can make a fist, and the face makes small random expressions. | First movements are usually felt between 16 and 24 weeks. [N-mov] From now, avoid lying flat on your back for exercise. [N-ex] |
| 17 | 12 cm, a pomegranate | Fingerprints are forming. Loud sounds can make the baby react. | The womb is rising, so the bump may start to show. |
| 18 | 14.2 cm | Swallowing and sucking reflexes are developing. | Ask about the detailed scan, usually at 18 to 20 weeks. [ICMR] First movements can feel like bubbles or a flutter. |
| 19 | 15.3 cm | Adult teeth are forming behind the milk teeth. | Joints are looser now. Move steadily and avoid falls. |
| 20 | 25.6 cm, now measured head to heel | A white, greasy layer covers and may protect the skin. | In a first pregnancy, movements may not be felt until after 20 weeks. [N-mov] |
| 21 | 26.7 cm, a carrot | Sleeping and waking times are starting. Sounds from outside can be heard. | Your balance is changing. Take care on wet floors and steps. |
| 22 | 27.8 cm, a sweet potato | The baby practises breathing movements. Taste buds are developing. | Stretch marks may appear. They are common. |
| 23 | 28.9 cm, a large mango | Arms and legs are in proportion. Movements are getting stronger. | Breasts may leak a little early milk. |
| 24 | 30 cm, a corn cob | The baby is growing steadily and moving more. | **If you have never felt the baby move by now, contact your hospital.** [N-mov] The repeat pregnancy sugar test is due between 24 and 28 weeks. [CHO] |
| 25 | 34.6 cm | A loud noise may make the baby jump. You may feel hiccups as small, regular jerks. | Feet may swell by evening. Sudden swelling of the face or hands needs a hospital now. |
| 26 | 35.6 cm, a cucumber | The eyelids open at about this time. | The bump shifts your balance and you may tire sooner. Rest in the daytime. |
| 27 | 36.6 cm, a cauliflower | Fat is filling out the skin, and the organs are maturing. | Constipation is common. Fruit, vegetables and water help. [NIN] |
| 28 | 37.6 cm | The heartbeat can be heard with a stethoscope. | By about now you know your baby's own pattern of movement. [RCOG] The third check-up window opens. [IN-anc] Go to sleep on your side, left or right. If you wake on your back, just turn. [N-sleep] |
| 29 | 38.6 cm | The next weeks are for growing and maturing. | You may get breathless on stairs. Breathlessness at rest needs a hospital now. |
| 30 | 39.9 cm, a cabbage | The eyes can now focus. | Sleep may be broken, with vivid dreams. |
| 31 | 41.1 cm, a coconut | The baby sucks their fingers and starts to know familiar voices. | Talk or sing if you like. |
| 32 | 42.4 cm | Many babies are head down by now. | Movements should **not** become fewer from here to the birth. Fewer means call now. [N-mov] |
| 33 | 43.7 cm, a pineapple | Bones are hardening. The skull stays soft and flexible for the birth. | You may feel the womb tighten now and then. Before 37 weeks, regular tightenings mean hospital now. |
| 34 | 45 cm | There is less room, but the baby still shifts. You may see the bump change shape. | Settle your transport, hospital bag, money and who will come with you. [ASHA6] |
| 35 | 46.2 cm | The womb is snug, but movements should stay as strong and as frequent as before. | Ribs may feel sore as the baby presses up. |
| 36 | 47.4 cm | The baby can suck and is practising for feeding. | The fourth check-up window opens. [IN-anc] A little urine may leak when you cough or laugh. If you are not sure it is urine, call. |
| 37 | 48.6 cm | Most babies are head down. | The bump may drop lower. Read "Signs of labour" with your family. |
| 38 | 49.8 cm | Most of the fine body hair has gone. | Keep going to check-ups. Blood pressure and urine still matter. |
| 39 | 50.7 cm | A tougher layer of skin is forming. | You may see a sticky, pink-stained discharge, called a "show". Bright bleeding means hospital now. |
| 40 | 51.2 cm | It is tight inside, but the baby should keep their usual pattern of movement. | Many babies do not arrive on the due date. If you have not seen your hospital this week, contact them for a plan. |
| 41+ | none | Growth has slowed, and the skin may look dry at birth. | **Contact your hospital today if you have not already.** After 41 weeks some risks start to rise, and they may suggest extra checks or starting labour. [N-wk][WHO] |

From day 287 (41 weeks) the week 41+ line also shows on Today. The existing message at 294 days stays.
## 5. Movements page (`/weeks/moves/`)
Users ask for a "kick counter". The evidence does not support a target: NHS says there is no set number and no need to count [N-mov], RCOG advises against routine kick charts [RCOG], and WHO recommends daily counting only in research [WHO-mov]. So this is a **note of what she felt**, never a test. An Indian training manual gives a daily figure [CHO]; it is deliberately not shown because it conflicts with the others and could falsely reassure.

**Before 24 weeks:** text only: "Movements usually start between 16 and 24 weeks. Once you feel them regularly, less or different means call. If you have felt none by 24 weeks, contact your hospital." No counter.
**From 24 weeks**, in this order:
1. Permanent red-edged button: **"Less than usual, different, or none"** → full-screen: "**Contact your hospital now.** Do not wait, count, eat, drink or lie down to check first. Go even if it is night, and even if this happened before and was fine." Call buttons as §2. No way to "count instead" on this screen; Back is allowed.
2. Question before each session: "Are the movements usual for your baby today?" **Yes** → counter. **No** or **Not sure** → the screen above.
3. Counter: one large "Felt a movement" button (at least 96 px), number of taps, start time, Undo, "Finish". No goal, ring, timer pressure or comparison. Fixed line above it: "A count cannot show that your baby is well. If something feels different, stop and call now."
4. Finish with 0 taps → the contact screen. Any other number → "Saved. This number does not tell you whether your baby is well. You know your baby's pattern best. Less or different: call now."
5. History: date, start time, minutes, taps, note. No averages, charts, trend, colours or "usually".

Learn text: "There is no correct number. What matters is your baby's own pattern. Babies are often busier in the afternoon and evening, and sleep for 20 to 40 minutes at a time, rarely more than 90. A sleep is never a reason to delay calling when you are worried. Do not rely on a home heartbeat device." [RCOG][N-mov]
## 6. Tightenings (contraction) timer (`/weeks/timer/`)
**Before 37 weeks + 0 days, or dates missing or invalid:** opens on "**Do not time these first.** Before 37 weeks, regular tightenings, period-like pain, unusual back pain or leaking water need a hospital now." [N-prem] Call buttons, then a small link "I am already in touch with the hospital, open the timer". The warning stays above the timer.
**Timer:** one button, "Tightening started" / "It stopped". Rows: start time, length, gap from the previous start. Undo and delete a row. Every tap is saved at once, so locking, reload or auto-lock loses nothing.
**Alerts** (`contractionAlert`, pure): first match, shown full width, and once shown it stays until a new session.
| Condition | Text |
|---|---|
| Before 37 weeks or dates unknown | the preterm warning, always |
| A tightening longer than 120 s, fired live while running | "This one is longer than 2 minutes. Contact your hospital now." |
| 6 or more starts within any 10 minutes | "These are very close together. Contact your hospital now." |
| Last 3 starts each 5 minutes apart or less | "These are coming about every 5 minutes or closer. Contact your hospital now." |
| None of these | "This timer cannot tell whether you are in labour. Call whenever you are unsure, or if your hospital told you to come sooner." |

Limits are from [N-lab]; "last 3" is a product choice. Always visible: "**Do not wait for the timer** if your waters break, you bleed, the baby moves less, the pain does not go away between tightenings, or you live far from the hospital. If you feel like pushing, call 108 or 112." ("Pain between" and "live far" are product cautions for review.)
**Signs of labour** page: tightenings that get longer, stronger and closer; a sticky "show"; backache; waters breaking as a trickle or a gush. "Practice tightenings are usually painless and do not build up, but you cannot always tell. Calling is never a bother." If waters break: contact the hospital at once, even with no pain. [N-lab]
## 7. Check-ups (`/weeks/checks/`)
"Your hospital's dates come first. You may be asked to come more often."
| Visit | Window | Usually includes |
|---|---|---|
| 1 | as early as possible, by 12 weeks | Registration and Mother and Child Protection card; blood pressure and weight; blood tests including haemoglobin, blood group, sugar, HIV, syphilis and hepatitis B; urine test |
| 2 | 14–26 weeks | Blood pressure, haemoglobin, urine; detailed scan usually at 18–20 weeks; sugar test again at 24–28 weeks if the first was clear |
| 3 | 28–34 weeks | Blood pressure, haemoglobin, urine; the baby's growth and heartbeat |
| 4 | 36 weeks to birth | The same, plus the baby's position and your birth plan |

[IN-anc][ICMR][CHO]. Notes under the table:
- "These four are the least. WHO suggests eight contacts: by 12 weeks, then 20, 26, 30, 34, 36, 38 and 40 weeks." [WHO]
- "In the second and third trimester you can also go to the free check-up day at government facilities on the 9th of every month (PMSMA)." [PMSMA]
- "Ask at your first visit which tetanus (Td) vaccine you need." [Td] "Take tablets only as your doctor or health centre gives them, and tell them about any medicine or herbal product you use." "In Kerala, Family Health Centres register pregnancies and refer women to a delivery centre after 28 weeks. Ask by then where you will give birth." [KL-FHC]

Each row: calendar window from her dates, "Add a date" (creates a `Plan`, kind `appointment`, with `slot`), "Done", "What was said" (creates a §10 visit). A passed window with nothing added reads "You can still go. Contact your health centre." Never "missed". `.ics` export per SPEC §6 with neutral titles. If the due date is edited, windows move, but dates she chose do not.
**Birth plan list** (tick list, all optional): place of birth; another hospital if needed; transport day and night; who comes with me; someone who may give blood; money; Mother and Child Protection card and test reports; care for children at home; phone numbers. [CHO][ASHA6]
## 8. Food and movement in pregnancy (`/weeks/food/`)
Opens with: "General ideas, not treatment. If you have diabetes, high blood pressure, thyroid, kidney or heart problems, a multiple pregnancy, or cannot keep food down, follow your doctor or dietitian." Do **not** reuse the PMOS meal list or Strength A: Strength A includes lying on the back.
### 8.1 Food
"You do not need a special diet or to eat for two. Aim for variety across the week." [N-diet] "From the second trimester, three meals and two snacks suit many people." [CHO] "If you feel sick, eat small amounts 4 to 6 times a day." [NIN]
| Group | Vegetarian | Also |
|---|---|---|
| Pulses and protein | parippu, sambar, cherupayar, kadala, vanpayar, soya, paneer, curd, nuts | well-cooked egg, chicken, mathi, ayala, other small fish |
| Green and other vegetables | cheera, muringayila, beans, carrot, mathanga, vendakka | same |
| Grains and starch | matta rice, chapati, idli, dosa, puttu, ragi | same |
| Milk foods | boiled or pasteurised milk, curd, buttermilk | same |
| Fruit | guava, orange, nellikka, banana, mango | same |

**Day ideas** (rotate by week): idli, sambar, an orange; puttu, kadala curry, a banana; matta rice, parippu, cheera thoran, curd; matta rice, sambar, beans thoran, *or* fish curry cooked through; chapati, cherupayar curry, carrot; ragi with milk; kanji, cherupayar, muringayila thoran. Snacks: guava, nuts, boiled kadala, buttermilk.
**Helpful habits:** Lemon, nellikka, guava or orange with a meal helps the body take iron from plant foods. Have tea and coffee well away from meals and iron tablets. Use iodised salt. Drink water through the day. [NIN][CHO]
**Leave out** [N-avoid][NIN]
- Alcohol, including toddy; all tobacco; liver.
- Shark (sravu), swordfish and marlin. Keep oily fish such as mathi and ayala to 2 portions a week. Raw or runny eggs, duck and quail eggs included. Raw or undercooked meat, fish and shellfish. Milk that is not boiled or pasteurised, and foods made from it.
- Tea or drinks made with liquorice root (irattimadhuram). Ask your doctor before any herbal or Ayurvedic product.

**Limit caffeine:** NHS advises no more than 200 mg a day. A cup of instant coffee has about 100 mg and a cup of tea about 75 mg. [N-avoid] **Kitchen safety:** Wash fruit, vegetables and hands. Keep raw meat and fish apart from cooked food. Reheat until steaming hot. [N-diet]
Do not add a line on papaya or any other traditional food belief: no authoritative source was found either way (§15).
### 8.2 Moving
"Ask your doctor first if you have bleeding, a health condition, a multiple pregnancy, or have been told to rest. Otherwise being active is generally safe." [N-ex]
- "New to it? Start with about 10 minutes of walking a day and build up slowly. NHS suggests working towards 150 minutes a week, in any size of pieces. You should be able to talk while you move." [N-ex] "Good choices: walking, swimming, pregnancy yoga with a trained teacher who knows you are pregnant." [N-ex]
- "Avoid: lying flat on your back for more than a few minutes, especially after 16 weeks; games where you may fall or be hit on the bump; scuba diving; hard exercise in the heat; heavy lifting." [N-ex][NIN] "Drink water, do not exercise on an empty stomach, and rest for about 2 hours in the daytime when you can." [N-ex][CHO]
- **Always above the list:** "Stop if you feel unwell, dizzy, too hot or uncomfortable. For bleeding, leaking water, chest pain, fainting, regular tightenings, or the baby moving less: hospital now."

No plan table, minutes target, tick or progress bar.
## 9. Where pregnancy appears
- **Today** (stage pregnant): week line and 40-week row; `WhenToCall`; "This week" (two lines, opens the week page); next appointment; buttons "Movements" (from 16 weeks) and "Tightenings timer" (from 20 weeks; earlier, a link to `WhenToCall`); "Check-ups"; "Food and moving".
- Non-pregnant profiles reaching a `/weeks/` address see "This page is for pregnancy mode" and nothing else, for loss and family privacy. `WhenToCall` numbers stay in Safety.
- **Discreet mode:** the entry is "Notes"; page titles, buttons, notifications and `.ics` titles contain no pregnancy, baby, kick, labour, ASHA or doctor wording. The pinned line becomes "Something feels wrong or different? Get help now" and still opens the full sheet in one tap. Paths are neutral for the same reason. Once she opens a page, health wording is shown in full so that safety text is never blurred. The Hide button covers every screen, including a running timer, which keeps running.
- **Doctor summary:** optional "Pregnancy notes" switch, off by default: week, due date and its basis, check-ups done, bleeding or pain logged. Movement notes only if ticked separately, printed with "Self-recorded. Not an assessment of the baby."
# Part B: for every profile, any stage
## 10. Doctor visits (`/visits/`)
Entry points: Kit ("Doctor visits"), Settings, check-ups (§7), doctor summary page. Records only: the app does not interpret tests or advice.
**Visit sheet.** Only the date is required. Fields: date (today or earlier); doctor; hospital or clinic (both suggest from saved contacts and earlier visits); reason; what was said; tests advised, each with a "done" tick and an optional note; next visit date. Placeholder for tests: "Write only what you want to keep." No photo or file attachments: say "Keep paper reports safely; this app does not store pictures."
**Next visit:** saving a next date creates or updates one linked `Plan` (`kind: 'appointment'`), so the date lives in one place and appears in Calendar and Today. "Add to phone calendar" exports `.ics`; default title "LunaCare reminder", never the doctor or reason. Deleting a visit asks whether to remove its linked appointment too.
**Questions to ask next time:** a list per profile, add at any time from the visits page or Today's "More". Tick when asked, or move to the visit as part of "what was said". Unticked ones stay.
**History:** newest first, search by text, filter "Tests still to do". Tap to edit; delete has Undo. A neutral notice on Today only when the next visit is within 3 days, or tests advised are still open the day before a visit.
**Doctor summary:** a "Doctor visits" section with its own switch: last 5 visits (date, place, reason, what was said), open tests, next date, unasked questions. Off until ticked, like every other extra (SPEC §2.9), with each visit removable from the preview, because one doctor may not need to see another visit. It replaces nothing; the three editable questions remain and are followed by hers. **Minors:** same screens. Family: a visit belongs to the profile it was made in; the sheet shows the name at the top.
## 11. ASHA worker and health contacts (`/contacts/`)
**Contacts** per profile: role (ASHA worker, JPHN, health centre, hospital, doctor, ambulance, other), name, phone, optional place and note. "Call" uses `tel:`. "Copy from another profile" for families sharing one ASHA. Contacts are typed by hand; the phone's address book is never read. No built-in directory.
**What an ASHA can help with** (short text, one tap from the contact):
> ASHA workers link families with the health centre. They can: tell you about health services near you and help you reach them; help with pregnancy registration, check-ups before and after birth, and children's vaccines; talk with you about preparing for birth, feeding a baby and contraception; go with a pregnant woman or a child to a health facility when needed; visit after a birth to check on the baby; help with small health problems and tell you when to see a doctor.

[PIB][ASHA6][KL-GO] "The JPHN is a public health nurse who works with ASHA workers in your area." [KL-GO] "They are not an emergency service. **In an emergency call 108 or 112 first.**" Do not claim visit frequency, payment, supplies, menstrual counselling or home medicines: local practice varies or was not confirmed.
**Log:** date, contact, type (I told them / they visited / phone call / I visited the centre), what I told them, what they advised, optional next date (linked `Plan`, as §10). Newest first. Optional tick "health centre informed".
**To tell the ASHA:** a tick list, e.g. "New address", "Vaccine date for the baby". Sharing or logging can move ticked items into the log entry. Suggestions are never generated from health data.
**Send a message:** only by tapping "Prepare a message". Opens the existing share sheet with a fully editable preview. Default text, containing no health detail: "Hello {name}, this is {my name}. Could you please call or visit when you are free?" She may tick items from the list to add them, **nothing preselected**. Then Share, WhatsApp or Copy. Opening those does not create a log entry; ask "Did you send it?" → "Add to log" / "No". Nothing is ever sent, scheduled or logged automatically.
Privacy note, once: "Your ASHA may know your family and neighbours. Share only what you are comfortable with." **Doctor summary:** ASHA log is left out unless ticked.
## 12. Data model (additive, schema stays 1)
```ts
// Profile (optional; absent = all shown). Kept when pregnancy mode stops.
pregView?: { baby: boolean; sizes: boolean; food: boolean; week: boolean };
birthPlan?: string[];                         // ticked birth-list ids
// Plan (optional)
slot?: 'v1' | 'v2' | 'v3' | 'v4' | 'scan' | 'sugar'; done?: boolean;

export interface MovementNote { id: string; profileId: string; date: ISODate; time: string;   // local 'HH:MM'
  minutes: number; taps: number; note?: string; }
export interface TighteningRun { id: string; profileId: string; date: ISODate;
  rows: { s: number; e?: number }[]; }        // epoch ms: gaps must survive midnight; display in local time
export interface Contact { id: string; profileId: string; name: string; phone?: string; place?: string; note?: string;
  role: 'asha' | 'jphn' | 'centre' | 'hospital' | 'doctor' | 'ambulance' | 'other'; }
export interface Visit { id: string; profileId: string; date: ISODate; doctor?: string; place?: string;
  reason?: string; said?: string; tests: { name: string; done: boolean; note?: string }[]; planId?: string; }
export interface AshaEntry { id: string; profileId: string; date: ISODate; contactId?: string;
  type: 'told' | 'visited' | 'call' | 'centre'; told?: string; advised?: string; informed?: boolean; planId?: string; }
export interface AskItem { id: string; profileId: string; list: 'doctor' | 'asha'; text: string; done: boolean; order: number; }
```
- New `AppData` arrays and `KINDS`: `movements`, `tightenings`, `contacts`, `visits`, `ashaLog`, `asks`. All are ordinary encrypted `records`.
- **Backup:** add all six to the `later` list in `backup.ts`, so older files restore; add sections, validators, `backupCounts`, and in `addAsNewProfiles` renew `planId` and `contactId`. A `planId` or `contactId` with no match is dropped on import, not an error. If a build has reached real users by then, bump to schema 2 with an identity migration, so older apps refuse the file rather than drop data silently.
- **Limits:** taps 0–999, minutes 0–1440, rows ≤ 200 with `e ≥ s` and ascending starts, tests ≤ 30, names/places ≤ 80, reason ≤ 200, long text ≤ 1000, test and ask text ≤ 200, phone `^[+0-9 ()-]{3,20}$` with every other character removed before building `tel:`. Deleting a profile deletes all six kinds and linked plans.
- Logic files: `src/lib/pregnancy/weeks.ts` (band for a week, no text), `tightenings.ts`, `checks.ts`; `src/lib/visits.ts`. Strings go in a separate lazy bundle (`en-preg.ts`, `ml-preg.ts`) to hold the 200 kB first load.
## 13. Malayalam (draft; needs a native clinical reviewer before release)
Everything above is translated in `ml-preg.ts` in the SPEC §8 register. Safety strings first:
| en | ml |
|---|---|
| Contact your hospital now. | ഉടൻ ആശുപത്രിയുമായി ബന്ധപ്പെടുക. |
| Less than usual, different, or none | പതിവിലും കുറവ്, വ്യത്യാസം, അല്ലെങ്കിൽ അനക്കമില്ല |
| Are the movements usual for your baby today? | ഇന്ന് കുഞ്ഞിന്റെ അനക്കം പതിവുപോലെയാണോ? |
| A count cannot show that your baby is well. | എണ്ണം നോക്കി കുഞ്ഞിന് സുഖമാണെന്ന് പറയാൻ കഴിയില്ല. |
| Do not wait until morning. | രാവിലെ വരെ കാത്തിരിക്കരുത്. |
| Waters leaking or gushing | വെള്ളം പോകുക (ഫ്ലൂയിഡ് ലീക്ക്) |
| Before 37 weeks | 37 ആഴ്ചയ്ക്ക് മുമ്പ് |
| Felt a movement | അനക്കം അറിഞ്ഞു |
| Tightening started / It stopped | മുറുക്കം തുടങ്ങി / നിന്നു |
| Check-ups | ചെക്കപ്പുകൾ |
| Hide these pages | ഈ പേജുകൾ മറയ്ക്കുക |
| Doctor visits / Questions to ask | ഡോക്ടറെ കണ്ടത് / ചോദിക്കാനുള്ളത് |
| What was said / Tests advised / Next visit | ഡോക്ടർ പറഞ്ഞത് / പറഞ്ഞ ടെസ്റ്റുകൾ / അടുത്ത വിസിറ്റ് |
| ASHA worker / To tell the ASHA | ആശാ വർക്കർ / ആശയോട് പറയാനുള്ളത് |
## 14. Build order, tests, acceptance
**Order:** 1) §12 types, validators, backup, logic, unit tests. 2) `WhenToCall`, content switches, stop flow. 3) Part B. 4) Weeks, check-ups, food. 5) Movements and timer last, only once 2 is done. If time runs short, ship without 5 rather than with weaker wording.
**Unit:** every week 0–43 returns exactly one band; week text exists in both languages; sizes hidden everywhere when off. Timer: 120 s no alert and 121 s alert; 5 vs 6 starts in 600 s; gaps of 300 vs 301 s; 2 vs 3 starts; midnight; an open row; day 258 vs 259; missing dates act as preterm; an alert never clears itself. Movements: 23w6d vs 24w0d; 0 taps, "No" and "Not sure" all reach the contact screen. Check-up windows from LMP and due date agree; day 286 vs 287. Old backups without the six arrays restore; new ones round-trip, plain and encrypted; id renewal keeps visit–plan and log–contact links; dangling links drop. Phone cleaning blocks `tel:` injection. After stopping, status is `none` and no pregnancy text renders on any route.
**String scan (en, ml):** in part A no "boy", "girl", "gender", sex, "normal", "false labour", kcal, BMI, medicine names, mg other than the caffeine line, "missed" or "congratulations"; discreet keys contain no pregnancy, baby, labour, ASHA or doctor words.
**E2E:** `WhenToCall` visible without scrolling at 360×740 on every `/weeks/` route, en and ml, 200% text; timer survives reload and PIN lock; one tap hides baby pages; no share, call or log happens without a tap; the default ASHA message contains no health data; raw IndexedDB with a PIN shows no doctor, phone or note; zero outside requests; axe clean.
**Acceptance:** no path through the movement or timer tools ends in a reassuring message; a gynaecologist reviews §§2–8, a dietitian §8.1, and a Kerala health worker §§7 and 11, before public release.
## 15. Sources (About → "Where this comes from"; opened 22 Dec 2026)
- **[N-wk]** NHS Best Start in Life, week-by-week pages 4–41: nhs.uk/best-start-in-life/pregnancy/week-by-week-guide-to-pregnancy/
- NHS, under nhs.uk/pregnancy/: **[N-mov]** keeping-well/your-babys-movements; **[N-sleep]** keeping-well/reducing-the-risk-of-stillbirth; **[N-diet]** keeping-well/have-a-healthy-diet; **[N-avoid]** keeping-well/foods-to-avoid; **[N-ex]** keeping-well/exercise, and best-start-in-life/pregnancy/exercising-in-pregnancy; **[N-help]** common-symptoms/pregnancy-symptoms-you-need-to-get-help-for; **[N-bleed]** related-conditions/common-symptoms/vaginal-bleeding and stomach-pain; **[N-prem]** labour-and-birth/premature-labour-and-birth; **[N-lab]** labour-and-birth/signs-that-labour-has-begun. **[N-loss]**, **[N-mis]** nhs.uk/conditions/miscarriage/afterwards and /symptoms.
- **[RCOG]** Your baby's movements in pregnancy, rcog.org.uk (patient information).
- **[WHO]** Antenatal care news release, 7 Nov 2016, and **[WHO-mov]** ANC recommendations summary (anc.pdf), who.int.
- **[IN-anc]** MoHFW/NHM SBA quality protocol posters, nhm.gov.in, and **[ASHA6]** ASHA Module 6, hbnc-hbyc.mohfw.gov.in. **[CHO]** NHSRC, Care During Pregnancy and Childbirth, CHO manual. It gives visit 3 as 28–36 weeks; 28–34 is used, as in the other three Indian sources. **[ICMR]** Standard Treatment Workflow, normal pregnancy. **[Td]** NHM Td operational guidelines. **[PMSMA]** pmsma.mohfw.gov.in.
- **[NIN]** ICMR-NIN Dietary Guidelines for Indians 2024, guideline 2. Its energy and weight figures are deliberately left out.
- **[PIB]** ASHA roles, PIB release 1606212. **[KL-GO]** Kerala ASHA order, ashasoft.kerala.gov.in. **[KL-FHC]** Aardram FHC order 2017, dhs.kerala.gov.in. **[KL-help]** 1056 and 14416: Onmanorama, 11 May 2025; 108 and 1056: ernakulam.nic.in/helpline; 112: sdma.kerala.gov.in. Recheck all numbers at release.
- **[IN-law]** MoHFW public notice on section 22 of the PC-PNDT Act.

**Limits of the check:** pages were read through a summarising tool, not word for word; recheck safety wording against the originals. The NHS pages are UK advice; hospital routes were adapted to 108/112.
**Could not open, so not used:** ACOG (fetal growth, exercise warning signs); the MCP card 2018 and CHO maternal booklet on nhm.gov.in; the Kerala NAM ASHA handbook; the NHM "About ASHA" page.
**Not verified, left out of user text:** papaya, pineapple and other traditional food beliefs; raw sprouts; DISHA and Tele-MANAS hours for this section; how often Kerala ASHA workers visit; 102 ambulance; pelvic floor instructions. NHS statements that babies can breathe or survive at 24, 27 or 36 weeks are omitted because they could delay care.
**Written for this app, not from a source:** Kerala dish lists and day ideas (built from the cited food groups), local names for fish and liquorice, wet-floor and bra tips, screen wording.
