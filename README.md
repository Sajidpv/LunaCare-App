# LunaCare

A private period tracker and planner for women in Kerala, in English and Malayalam. An installable web app: no account, no server, no analytics, no ads. The plan is in `SPEC.md`, `SPEC-PMOS.md`, `SPEC-PREG.md`, `SPEC-CUP.md`, `SPEC-EXTRA.md` and `SPEC-CONTRA.md`.

## What it does

- Periods, estimates, daily notes, a daily list, family profiles, PCOS/PCOD (PMOS) tracking, backup, PIN and discreet mode.
- **Next period** as one likely day, then the range it could start in and how long it usually lasts.
- **Daily pregnancy chance** (Low, Medium, High, estimated ovulation) up to the next period, on Today and the calendar. A rough calendar estimate with its limits written beside it; hidden in discreet mode and wherever it cannot be estimated. Low does not mean safe.
- **Calendar dates**: tap one to log it, mark a period as started or ended, change or delete it, or add a plan.
- **Contraception** (adults; Settings → Contraception): one method at a time, with its dates, figures and warning signs. Dates and daily levels follow the method: hidden, pack break days, or shown without counting it. Without a method, `hormonal` works as before.
- **Sex notes** (off until an adult adds them; never shown in discreet mode): protected or not, condom, broke, emergency contraception, then "Worried about pregnancy?" steps and a test date.
- A daily check-in, health notes built only from the doctor-warning rules, charts of what was logged and short Learn notes.
- **What I use** (pad, cup, tampon, cloth, period underwear): one-tap change entries, optional reminder times, stock, cup amounts, boil and replacement rows, and an overdue notice for a cup or tampon. Adults get a menstrual cup guide and, sometimes, a quiet card that can be put away for good; under-18s and unknown ages get a plain page about all products.
- **Perimenopause notes** and **body notes** (cervical mucus, waking temperature): off until she turns them on. They are notes only and estimate nothing.
- **Symptoms**: a short list and a searchable picker.
- **Pill pack**: 21, 28 or continuous, with the pack day and a question about an unmarked pill. It never says what to do about a miss beyond asking a leaflet, pharmacist or doctor.
- **Pregnancy** (profiles in pregnancy mode): week-by-week pages, danger signs one tap away, a note of the baby's movements, a tightenings timer, the four check-ups with a birth plan list, and food and movement ideas. Pages can be hidden, and stopping the mode removes them.
- **Doctor visits**: what was said, tests advised, next visit, questions to ask.
- **ASHA worker and health contacts**: contacts typed by hand, a log, a list of things to tell, and a message that is only sent when she sends it.
- **Medicines**: what her doctor gave, with purpose, prescriber, dates, schedule (every day, weekdays, every N days, during period, as needed), before or after food, taken or skipped, history, a low-stock notice and calendar reminders. The app never names, suggests or doses a medicine.

## Run

Needs Node 22.

```sh
npm ci
npm run dev        # http://localhost:3000
npm run build      # static site in out/, with the Content-Security-Policy and offline file list added
npm run icons      # only after changing public/icons/icon.svg
```

The service worker and the policy exist only in the built `out/`, not in `npm run dev`.

## Test

```sh
npm run typecheck
npm run lint
npm test           # unit tests, in three time zones
npm run build
npm run e2e        # Playwright against out/ on 127.0.0.1:4173; needs `npx playwright install chromium` once
```

`npm run e2e` also measures the JavaScript each route loads (limit 200 kB gzip), runs axe, and writes screenshots to `screenshots/`. The size figure leaves out link prefetching, which happens after the page is up.

## Deploy

The built app is a folder of plain files, `out/`. Any static host can serve it. The host must give it an **https** address of its own (not a sub-folder), or the PIN, offline use and installing will not work.

Before you start: put this project in a Git repository (GitHub or GitLab), or build it on your computer with `npm ci && npm run build`.

### Vercel

1. Sign in at vercel.com and choose **Add New → Project**.
2. Pick your repository.
3. Framework: Next.js. Build command: `npm run build`. Do not leave the default: the second half of this command adds the security policy and the offline file list.
4. Output directory: `out`. Set the Node.js version to 22 in the project settings.
5. Press **Deploy**. Leave Analytics and Speed Insights off.

### Netlify

1. Sign in at netlify.com. To upload without Git, build on your computer and drag the `out` folder onto the **Deploys** page.
2. With Git: **Add new site → Import an existing project**, pick the repository.
3. Build command: `npm run build`. Publish directory: `out`. Add the environment variable `NODE_VERSION` = `22`.
4. Press **Deploy**. Leave analytics and script injection off.

### Cloudflare Pages

1. Sign in at dash.cloudflare.com and open **Workers & Pages → Create → Pages**.
2. Connect the repository, or choose direct upload and upload the `out` folder.
3. Build command: `npm run build`. Output directory: `out`. Add the environment variable `NODE_VERSION` = `22`.
4. Press **Save and Deploy**. Turn off Web Analytics, Rocket Loader and email obfuscation: they add scripts, which the app's policy blocks.

These steps were written without deploying to any of the three; menu names may differ.

### After any of them

- Open the address on a phone, check that it installs and opens with the network off.
- Use one permanent address. Data is stored per address, so moving the app leaves it behind unless she makes a backup first and restores it.
- If the host lets you set headers: `Cache-Control: no-cache` for `sw.js` and the HTML files, `Content-Security-Policy: frame-ancestors 'none'` and `X-Content-Type-Options: nosniff`.

## Release note

A backup made by this version may be refused by an older copy of the app: update the app first, then restore.

An older copy that does open a new backup ignores the contraception and sex notes, and **loses them if it saves the data again**.

## Saving

A write is sent to the database in the same moment as the tap (`write` in `src/lib/store.ts`), and "Saved" is shown only once it has finished. `tests/e2e/reload.spec.ts` taps and reloads at once, 60 times each way. With a PIN on, a row is encrypted before it is sent, which takes a few milliseconds; a phone that kills the app inside that moment loses that one tap, and no "Saved" message will have appeared.

## Privacy model

- Records are kept in IndexedDB on the phone. The app makes no request to any other site; the policy limits connections to its own address. The host still sees ordinary web server logs when the app's files are downloaded.
- Language, theme and discreet mode are also kept in `localStorage`, to avoid a flash on opening.
- With a PIN on, records are encrypted (AES-GCM) with a key wrapped by the PIN and by a recovery code. Settings such as language and the chosen profile's random id are not encrypted.
- Backups are files she keeps, encrypted with a passphrase unless she chooses otherwise.
- Sharing, calendar reminders and the printed doctor summary leave the app only when she asks, and are then outside its control.

## Limits

- A six-digit PIN stops someone who picks up the phone. It does not stop spyware, someone who knows the PIN, or a skilled person with a copy of the data.
- Without the PIN or recovery code the data cannot be opened. Clearing the browser's data erases it. Some browsers, iOS Safari in particular, can remove stored data of sites that are not installed.
- No alerts while the app is closed. Reminders are added to the phone's own calendar.
- Hiding the app in the recent-apps picture is best effort. Opening a file picker or share sheet delays auto-lock for up to 5 minutes.
- Discreet mode changes wording and colour in the app. The installed icon still shows the blossom.
- Not built from `SPEC-CONTRA.md`: patch and ring changes are not tracked, so a late change is not detected; the copper T check-up date does not move to an earlier first period; after an emergency pill the next date is not marked rough.
- The method engine (`src/lib/cycle/method.ts`) is downloaded only for people with a method record (`cycle/hook.ts`). The size test varies by several kB between runs.
- Estimates come from her own dates. They are not contraception or diagnosis.
- Pregnancy pages give general information. The movement note and the timer can only raise concern: neither can show that the baby is well or whether labour has started.
- The timer and counter do not alert while the app is closed, and the phone may pause the screen.
- Week sizes are averages. UK (NHS) advice was adapted to Indian numbers, and the source pages were read through a summarising tool, not word for word.
- At very large text sizes in Malayalam, the end of the "When to call" box needs a little scrolling.
- Medicine reminders in the phone calendar do not change when the medicine is edited; delete and add them again.

## Reviews still required before release

- **A gynaecologist:** `SPEC-CONTRA.md` §§2–6 (method figures, warning signs, emergency contraception, late and lapsed rules).
- A native Malayalam clinical reviewer: `src/i18n/ml-contra.ts`.

- **A gynaecologist:** every pregnancy page: week texts, danger signs, movement note, timer limits (including "last 3 starts", "pain between tightenings" and "you live far"), check-ups, loss page.
- A dietitian: pregnancy food page. A Kerala health worker (ASHA/JPHN): check-up and ASHA wording.
- A native Malayalam **clinical** reviewer: all pregnancy text, safety lines first.
- Checking safety wording against the original sources, and re-checking 108, 112, 1056 and 14416.

- A gynaecologist: the health note levels, the cup guide, period product times, pill pack and perimenopause wording and the Learn notes. The text was checked against the source summaries in `SPEC-CUP.md` §10 and `SPEC-EXTRA.md` §7, not against the live pages.
- A gynaecologist or paediatrician: the first-period window and advice (`src/lib/firstPeriod.ts`).
- A gynaecologist: every estimate, fertile, pregnancy, PCOS/PCOD (PMOS) and warning text.
- A dietitian (food page) and a physiotherapist (movement page).
- A native Malayalam editor: all Malayalam text, which has not been reviewed.
- A trademark and name check for "LunaCare".
- Re-checking the helpline numbers (Tele-MANAS 14416, 112).
- Testing on real Android and iPhone devices: installation, offline use, calendar files, sharing, printing, PIN and backup. Only desktop Chromium has been tested.

## Not in this version

Push notifications and any sync or partner sharing (they need a server); biometric unlock; decoy PIN; per-profile PINs; ovulation confirmed from temperature or test strips; photos of medical reports; PDF generation without the print dialog; import from other apps; Hindi and Tamil; home-screen widgets.
