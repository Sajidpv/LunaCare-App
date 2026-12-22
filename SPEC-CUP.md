# LunaCare addendum: what I use (pad, cup, tampon, cloth, period underwear) and the cup guide
Adds to `SPEC.md`; where this file is silent, SPEC.md applies (tokens, voice, privacy, tests, no network). Letters in [ ] are the sources in §10. "Product choice" marks our decision, not medical guidance. A gynaecologist and a native Malayalam speaker must review §5 and §8 before release.
## 1. Rules
- Every product is a fine choice. Never call pads dirty, unsafe, old-fashioned or wasteful. Mention cost and waste once, as facts.
- No brand names, shop links, streaks, or "days without pads" counts. No popup ever promotes the cup.
- The app never says a cup is safe *for her*. It gives facts and says who should ask a doctor.
- Reminders to take out a cup or tampon are safety messages: they are separate from the promotion and stay when it is dismissed.
## 2. Who sees what
`cupMode(profile, periods, today)` in `src/lib/products.ts`, first match wins:
| Case | Result |
|---|---|
| Birth date under 18, or stage `firstPeriods`, or answered "No" to 18+ | `neutral`: no card, no "Thinking of trying"; only the plain product page (§6) |
| Stage `pregnant` | `off`: no card or change tracking. The guide can still be read |
| Age unknown and 18+ not answered | `neutral`, until answered in the "What I use" sheet |
| Adult | `full` |
- A birth date always wins over the 18+ answer. **Card conditions** (all true): `full`; `using` includes `pad` and not `cup`; at least 2 periods logged; 1–7 days since the last period ended; no doctor flag showing; no pregnancy ended in the last 6 weeks [N2]; not dismissed. It is the lowest-priority notice and counts towards the maximum of 2.
- **Dismissal:** "Not now" hides it for 180 days; a second "Not now", or "Don't show again", hides it for good. Opening the guide counts as "Not now". The guide always stays reachable from Kit.
## 3. Data model (all optional, schema stays 1, older backups import unchanged)
```ts
export const PRODUCTS = ['pad', 'cup', 'tampon', 'cloth', 'underwear'] as const;
export type ProductId = (typeof PRODUCTS)[number];
interface Profile { products?: {
  using: ProductId[];                                // more than one allowed; [] = prefers not to say
  adult?: boolean;                                   // asked only when no birth year
  remindH?: Partial<Record<ProductId, number>>;      // absent = off, whole hours; limits in §4
  supply?: Partial<Record<'pad' | 'tampon', string>>; // KitItem id
  cup?: { startedOn?: ISODate; boiledOn?: ISODate; replaceOn?: ISODate; askAmount?: boolean };
  washable?: Partial<Record<'cloth' | 'underwear', { replaceOn?: ISODate }>>; } }
interface RoutineTick { product?: ProductId; supplyId?: string; out?: boolean; amountMl?: number }
```
- Reuse the existing `change` routine and its ticks; do not add a store kind. No `product` on an old tick = "Changed", product unknown; never guess it.
- `supplyId` on the tick records which stock was used, so undo returns it to the right item even if the setting changed. `addTick`: `products.supply[product] ?? item.supplyId` (the fallback applies only when product is `pad` or absent). `removeTicks`: `tick.supplyId ?? routine.supplyId`. Cup, cloth and underwear never reduce stock.
- `out: true` = taken out and nothing put in; ends the timer. `amountMl`: cup only, 0–100, whole number.
- Card state uses `profile.dismissed.cupCard`: `later:YYYY-MM-DD`, then `never`.
- `validate.ts`: validate each field (unique `using`, `replaceOn` up to today + 15 years, other dates ≤ today). `backup.ts`: "Add as new profiles" must remap `products.supply.*` and `tick.supplyId`; a missing target drops the link, not the import.
## 4. Tracking per product
| Product | One tap on Today / Daily | Reminder: default when switched on, allowed | Also |
|---|---|---|---|
| Pad | "Pad changed" | 6 h; 2–8 (sources: 4–6 h [N3], 8 h at most [U]) | Stock −1, low-stock notice |
| Tampon | "Tampon changed" / "Taken out" | 6 h; 2–8 (4–8 h, never over 8 [F2]) | Stock −1. Overdue notice at 8 h |
| Cup | "Cup emptied" / "Taken out", optional mL | 8 h; 2–12 (sources differ: 4–6 h [N3], 6–12 [U], 8–12 [F1]; never over 12 [F1, Y]) | Overdue notice at 12 h; boil; replacement date |
| Cloth | "Cloth changed" | none by default; 2–8 (no sourced interval found) | "Washed" note; replacement about 1 year, no formal guidance [U] |
| Period underwear | "Changed" | 6 h; 2–8 (about 4–6 h [N3]) | Replacement date from the label |
- One product: one tap saves, then Undo toast. Several: a sheet with one large button per product, last used first. Time can be edited, as today.
- **Status line** (only on period days or while a cup or tampon is in): "Cup emptied 5 h ago, at 9:10 am". Compute from local date + time of the last tick, across midnight.
- **Overdue notice** (cup or tampon, last tick not `out`, limit passed, tick < 48 h old): high priority, just below doctor flags; cannot be dismissed, only answered with "Emptied now", "Taken out" or "Already out, I forgot to log". Works with reminders off.
- **Reminders:** SPEC §6 limits apply. The sheet says the app cannot alert when closed and offers "Add to phone calendar" (one `.ics` timed event, neutral title) or setting a phone alarm. Before sleep with a cup: the line "Under 12 hours is fine. If you may sleep longer, use a pad." [Y]
- **Boil:** from the day a period ends until marked done or the next period starts, one quiet Kit row "Boil your cup", button "Done" sets `boiledOn`.
- **Replacement:** she enters the date from the packet; no default. Sources disagree: 2–4 years [J], 5–10 years [U]. Kit notice from 30 days before.
- **Amount:** off by default. Shown as a daily total in the log and, if ticked, in the doctor summary. No "normal" range and no flag; clinicians may find how often and how full useful [Y].
- Insights (Cycles): changes per period day by product, small bars plus "Show as table"; needs 2 periods of data. No comparison between products.
## 5. Cup guide: content (`/cup/`, lazy route; full version for adults)
Order on the page: short intro, good and less good, ask a doctor first, **TSS panel (always open, never collapsed)**, size, how to steps, problems, where to get one, sources and date checked.
- **What the evidence says.** A review of 43 studies with 3,319 participants found leakage similar to or lower than usual products; about 73% wanted to continue. Most studies were small or of limited quality [L]. Say "good evidence so far, with limits".
| Good | Less good |
|---|---|
| Can stay in up to 12 h, day or night [F1, J] | Takes practice: 2–5 months in studies [L] |
| Reused for years; estimated purchase cost over 10 years about 5% of 12 pads a period [L] | Costs more at the start than one pack of pads |
| Far less plastic waste [L, J] | Needs clean hands, water, and a way to boil it [F1, U] |
| Nothing to throw away each time | Leaks happen, above all early on [C, J]; about 1 in 5 felt discomfort at first insertion [L] |
- **Ask a doctor first if you:**
  - have an IUD (Copper-T or hormonal). A cup can interfere with the strings and position [F1]. Studies on it coming out disagree [I].
  - gave birth recently. Do not use a cup or tampon before the 6-week check [N2]. Not for bleeding after pregnancy or during an infection [F1].
  - have had toxic shock syndrome. Having it once makes it more likely again [N1].
  - have a dropped womb (prolapse), or cups will not fit [C].
  - have pain, or a latex allergy: choose silicone [F1], and a silicone allergy rules out silicone cups (allergy cases reported [L]). Everyone: stop and see a doctor for itching, rash, pain, swelling or discomfort [F1].
- **Toxic shock syndrome (TSS): rare but dangerous.** Can happen with tampons and cups [N1]; five cup cases were found in the review, and the true rate is unknown [L].
  - Signs, often sudden: high fever or shivering, muscle aches, vomiting or diarrhoea, a rash like sunburn or sandpaper, dizziness or fainting, confusion [N1, F2]. A rash can be harder to see on brown skin [N1].
  - **Do now:** take the cup or tampon out, go to a hospital or call 112, and say you were using it. (NHS separates urgent from emergency signs; sending everyone to hospital is a product choice, as India has no equivalent line in this app.)
  - Lower the risk: wash hands, follow the packet, do not leave it in longer than recommended [N1]. A button "Call 112" uses `tel:112`.
- **Size.** Usually two sizes. Smaller: no vaginal birth. Larger: after a vaginal birth [U, C]. Some makers go by light or heavy flow [F1]. Packets differ, so follow the size chart on yours, or ask a doctor or nurse. A size that leaks may be too small [J].
- **Steps** (one step per screen, large text, Back / Next, "Step 2 of 5"; line drawings of cup and hand only, with alt text)
1. *Put in:* pass urine and wash your hands [Y]. Wash the cup [F1]. Squat or sit [J]. Fold it into a C [Y]; water or water-based lubricant on the rim helps [C]. Slide it in at an angle, not straight up [J]. Let it open and run a finger around it to check [Y]. Stop if it hurts [C].
2. *Take out:* wash hands, squat, bear down gently, **pinch the base to release the suction**, then ease it out [Y]. Do not pull by the stem alone [C].
3. *Empty and clean each time:* pour out, wash with water and mild unscented soap, rinse [C]. No clean water: wipe it [J], wash when you can. Carry a bottle of water into a public toilet.
4. *After each period:* wash, then boil as the packet says. Guides differ: 1–2 minutes [F1], 5–10 minutes [U]. Do not leave the pan unattended.
5. *Store:* let it air dry; keep it in its cotton bag somewhere cool and dry [C, U]. Do not share a cup [Y].
- **Problems**
| Problem | Try |
|---|---|
| Leaks | Check that it opened. Empty sooner on heavy days [C]. Clean the small holes [Y]. Try a larger size [J]. A liner is fine while you learn [Y] |
| Hard to take out | It cannot be hurried. Relax, squat, bear down, pinch the base [Y]. About 9% found removal difficult in studies [L] |
| Still cannot get it out | See a doctor or go to a hospital the same day, before 12 hours. Some people in case reports needed this [L] |
| Hurts | Take it out. If pain continues, see a doctor [F1, C] |
| Hard to pass urine or strong side pain | Take it out and see a doctor. Rare cases of urinary problems got better after removal [L] |
| Not for you | That is fine. Go back to what suits you, or use both |
- **"Does it affect virginity?"** "No. A cup or tampon does not change whether you have had sex. The look of the hymen cannot show it either" [W, U, Y]. Add: "If putting it in is hard or painful, stop and ask a doctor." State only the fact; never repeat the myth as a heading.
- **Free cups in Kerala** (dated, "as of January 2026, may have changed"): Haritha Keralam Mission, with HLL Lifecare, announced 1.69 lakh cups through selected schools, colleges and Kudumbashree groups in 152 local bodies [K1, K2]. The older Thinkal programme began in Alappuzha with HLL and Kudumbashree training [K3]. Copy: "Ask your Kudumbashree group, ASHA worker or panchayat whether cups are available near you." Do not promise a free cup.
## 6. Under 18 / first periods: neutral page
Title "Period products, explained". Opening line "Good to read with a parent or an adult you trust." Same order and weight for all five products: what it is, how often to change, what to do after. Then the TSS panel, the virginity fact, and "If you want to try a tampon or cup, talk to a parent and a doctor or nurse first" (product choice). No pros and cons table, cost, waste, free cups, steps or card. The products setting and change tracking work as usual.
## 7. Screens
- **Settings → Cycle settings → "What I use"** and the same row at the top of Kit → Supplies. Text label first ("Pads, cup"), then Edit opens a sheet: five multi-select chips with icon and name; 18+ question only if age is unknown; per chosen product a collapsed section (reminder, stock link, dates). Save / Cancel. Nothing chosen = everything behaves as now. Not added to onboarding.
- **Today:** change button uses the product's words; status line; card from §8 (`cup.card.*`): title, two sentences, one primary button, two quiet text buttons.
- **Kit:** supplies, "Boil your cup" row, replacement date, link "About menstrual cups" (adults) or "Period products, explained" (others).
- **Guide `/cup/`:** Back button; section list at the top; "I use a cup now" adds `cup` to `using` and keeps `pad`. Teal action colour; TSS panel uses `--warn` with an icon and heading, not colour alone.
- **Discreet mode:** no card; setting reads "Supplies I use"; the notice reads "Time to check"; guide opens only from Kit as "Notes".
## 8. Strings (`src/i18n/en-cup.ts`, `ml-cup.ts`; register both in `index.tsx` and in `i18n.test.ts`, add `cup\.` to `KEEPS_PLAIN`)
Remaining guide text in §5 uses keys `cup.good.*`, `cup.less.*`, `cup.ask.*`, `cup.step.*`, `cup.fix.*`, `cup.src.*`. `daily.changeFact` is replaced by `prod.fact.{product}`.
| key | en | ml |
|---|---|---|
| prod.title | What I use | ഞാൻ ഉപയോഗിക്കുന്നത് |
| prod.pad / cup / tampon / cloth / underwear | Pad / Menstrual cup / Tampon / Cloth / Period underwear | പാഡ് / മെൻസ്ട്രൽ കപ്പ് / ടാംപൺ / തുണി / പീരിയഡ് അണ്ടർവെയർ |
| prod.hint | Choose one or more. You can change this any time. | ഒന്നോ അതിലധികമോ തിരഞ്ഞെടുക്കാം. എപ്പോൾ വേണമെങ്കിലും മാറ്റാം. |
| prod.adult | Are you 18 or older? | നിങ്ങൾക്ക് 18 വയസ്സ് തികഞ്ഞോ? |
| prod.did.pad / did.tampon / did.cup / did.cloth / did.underwear / prod.out | Pad changed / Tampon changed / Cup emptied / Cloth changed / Changed / Taken out | പാഡ് മാറ്റി / ടാംപൺ മാറ്റി / കപ്പ് ഒഴിച്ചു / തുണി മാറ്റി / മാറ്റി / പുറത്തെടുത്തു |
| prod.last | {what}, {n} h ago, at {time} | {what}, {n} മണിക്കൂർ മുമ്പ്, {time} |
| prod.over.cup | It has been {n} hours. Take the cup out and empty it now. | {n} മണിക്കൂറായി. ഇപ്പോൾ കപ്പ് പുറത്തെടുത്ത് ഒഴിക്കുക. |
| prod.over.tampon | It has been {n} hours. Take the tampon out now. | {n} മണിക്കൂറായി. ഇപ്പോൾ ടാംപൺ പുറത്തെടുക്കുക. |
| prod.forgot | Already out, I forgot to log | നേരത്തെ എടുത്തു, കുറിക്കാൻ മറന്നു |
| prod.amount / boil / replace | Amount in mL (optional) / Boil your cup / Replace on (see the packet) | അളവ്, mL (നിർബന്ധമില്ല) / കപ്പ് തിളപ്പിക്കുക / മാറ്റേണ്ട തീയതി (പാക്കറ്റ് നോക്കുക) |
| cup.card.title | Thinking of trying a cup? | കപ്പ് പരീക്ഷിച്ചാലോ എന്ന് തോന്നുന്നുണ്ടോ? |
| cup.card.body | Some people like that it lasts up to 12 hours and is reused for years. It takes practice, and it is not for everyone. | 12 മണിക്കൂർ വരെ ഉപയോഗിക്കാം, വർഷങ്ങളോളം വീണ്ടും ഉപയോഗിക്കാം എന്നതാണ് ചിലർക്ക് ഇഷ്ടം. ശീലമാകാൻ സമയമെടുക്കും, എല്ലാവർക്കും ചേരണമെന്നില്ല. |
| cup.card.open / later / never | See how it works / Not now / Don't show again | എങ്ങനെയെന്ന് കാണുക / ഇപ്പോൾ വേണ്ട / ഇനി കാണിക്കേണ്ട |
| cup.tss.title | Rare but dangerous: toxic shock syndrome | അപൂർവം, പക്ഷേ അപകടകരം: ടോക്സിക് ഷോക്ക് സിൻഡ്രോം |
| cup.tss.signs | Sudden high fever or shivering, muscle aches, vomiting or diarrhoea, a rash, dizziness, fainting or confusion. | പെട്ടെന്നുള്ള കടുത്ത പനി അല്ലെങ്കിൽ വിറയൽ, പേശിവേദന, ഛർദ്ദി അല്ലെങ്കിൽ വയറിളക്കം, ചർമ്മത്തിൽ തടിപ്പ്, തലകറക്കം, ബോധക്ഷയം, ആശയക്കുഴപ്പം. |
| cup.tss.act | Take the cup or tampon out. Go to a hospital now or call 112. Say you were using it. | കപ്പ് അല്ലെങ്കിൽ ടാംപൺ പുറത്തെടുക്കുക. ഉടൻ ആശുപത്രിയിൽ പോകുക, അല്ലെങ്കിൽ 112 വിളിക്കുക. അത് ഉപയോഗിച്ചിരുന്നു എന്ന് പറയുക. |
| cup.iud | If you have a Copper-T or other IUD, ask your doctor before using a cup. | കോപ്പർ-ടി പോലുള്ള IUD ഉണ്ടെങ്കിൽ കപ്പ് ഉപയോഗിക്കുന്നതിന് മുമ്പ് ഡോക്ടറോട് ചോദിക്കുക. |
| cup.virgin | A cup or tampon does not change whether you have had sex. | കപ്പോ ടാംപണോ ഉപയോഗിക്കുന്നത് കന്യകാത്വത്തെ ബാധിക്കില്ല. |
| cup.teen.title / cup.teen.adult | Period products, explained / Good to read with a parent or an adult you trust. | പീരിയഡ്സ് സമയത്ത് ഉപയോഗിക്കുന്നവ / അമ്മയോടോ അച്ഛനോടോ വിശ്വാസമുള്ള മുതിർന്ന ഒരാളോടോ ഒപ്പം വായിക്കുന്നത് നല്ലതാണ്. |
| discreet.prod.title / discreet.prod.over.cup | Supplies I use / Time to check. {n} hours. | ഉപയോഗിക്കുന്ന സാധനങ്ങൾ / നോക്കാൻ സമയമായി. {n} മണിക്കൂർ. |
## 9. Tests
1. `cupMode`: 17 y 11 m, 18 y, unknown age unanswered / Yes / No, birth date under 18 with `adult: true`, `firstPeriods`, `pregnant`.
2. Card: each condition alone blocks it; days 0, 1, 7, 8 after the end; first "Not now" 179 / 180 days; second is permanent; dismissing never hides the overdue notice.
3. Timer: across midnight; tampon 7 h 59 / 8 h; cup 11 h 59 / 12 h; `out` stops it; 48 h cut-off; runs in all three time zones.
4. Stock: pad and tampon reduce their own item; cup does not; undo after the link changed returns to the original; old tick without `product` or `supplyId` still undoes.
5. Backup: old file without these fields; round trip; import as new profiles remaps links; bad product, 101 mL, reminder of 13 h for cup or 9 h for tampon are rejected with the field name.
6. Boil row appears after the end date, goes after Done, returns after the next period. Replacement notice at 31 / 30 days.
7. i18n: existing checks cover the new files; no brand names; the card and guide contain none of "dirty", "hygiene problem", "harmful".
8. E2E at 360×740: choose pad + cup → log both → Undo → reload; adult card → guide → "I use a cup now"; under-18 profile has no card and `/cup/` shows the neutral page; TSS panel visible without a tap. axe in both themes and languages; offline reload of `/cup/`; first-load limit still met.
## 10. Sources (opened 22 December 2026; some were read as recent stored copies)
- **F1** FDA, Menstrual Cups: fda.gov/medical-devices/menstrual-product-options-facts-and-safe-use/menstrual-cups. **F2** FDA, The Facts on Tampons: fda.gov/consumers/consumer-updates/facts-tampons-and-tampon-safety
- **N1** NHS, Toxic shock syndrome: nhs.uk/conditions/toxic-shock-syndrome. **N2** NHS, tampons after giving birth (names cups too): nhs.uk/common-health-questions/pregnancy/how-soon-can-i-use-tampons-after-giving-birth. **N3** NHS Inform Scotland, Choosing period products: nhsinform.scot (Healthy living, Periods)
- **L** van Eijk et al., Lancet Public Health 2019, systematic review: PMC6669309. **I** Bowman and Thwaites 2023, cups and IUD expulsion: PMC9863186. **J** JAMA Patient Page, menstrual cups: jamanetwork.com/journals/jama/fullarticle/2821547
- **U** UNICEF, Guide to menstrual hygiene materials, 2019 (inee.org copy). **W** WHO and UN statement on virginity testing, 17 October 2018: who.int
- **Y** Center for Young Women's Health, Menstrual Cups: youngwomenshealth.org/guides/period-cups. **C** Cleveland Clinic: health.clevelandclinic.org/menstrual-cup
- **K1** Deshabhimani, 18 January 2026. **K2** NewsBytes, 20 January 2026 (both press; no official scheme page found). **K3** Kerala Local Self Government Department, Kudumbashree page, 23 July 2019: lsgkerala.gov.in

**Not verified, so left out or left open:** an ACOG patient page or NHS England how-to page on cups (not found); a change interval for cloth, and sun-drying advice; age-based cup size (one clinic only, not used); a safe cup-volume threshold for heavy bleeding, so flag 5 stays based on pads; how to apply for a free Kerala cup and whether stock remains; vaginismus advice; inspecting a cup for damage. "Costs more at the start", carrying water, watching the pan and "it cannot be hurried" are common sense, not sourced.
