# Security of LunaCare

Reviewed 24 December 2026: this Flutter port and the Next.js app (`../period-app`). This was a reading of the code with some tests, against the OWASP Top 10 and OWASP MASVS as far as they apply to an app with no server and no account. It was not a penetration test, and the screens still being ported were not reviewed.

## Copying

**Code that runs on someone's device, and what is on their screen, cannot be protected from being copied.** A web app's code is downloaded to the browser, an Android or iOS app can be unpacked, and a person or an AI tool can redraw a design from screenshots. Obfuscation makes reading the code slower; it does not stop it, and it does nothing against copying the look. What protects the product is legal: `LICENSE`, the copyright notice, a registered name and logo, and complaints to the stores about clones. LunaCare holds no secret keys, so there is none to steal from the app.

Done: web builds are compiled and minified with no source maps; Android and iOS release scripts obfuscate Dart names and keep the symbols out of the package; R8 is on for Android. Not done on purpose: blocking developer tools, anti-debugging, root detection. They are easy to get round and can harm accessibility.

## Checked

| Area | OWASP / MASVS | Result |
|---|---|---|
| Stored data and PIN | A02 / STORAGE, CRYPTO, AUTH | AES-256-GCM with random IVs, record id bound in; PBKDF2-SHA-256, 600,000 rounds, random salt; 100-bit recovery code; waits after 5 wrong PINs |
| Injection, XSS | A03 / CODE, PLATFORM | Next.js: one `dangerouslySetInnerHTML`, a constant. No `eval`. Policy allows only hashed inline scripts. Calendar export escapes text |
| Backup import | A08 | 20 MB limit, every field checked and unknown keys dropped, iteration count capped, profile and id checks |
| Addresses | A01 | Guards on every route; no address is taken as a parameter; only `tel:`, `whatsapp:`, `https:` are opened; no web links into the phone apps |
| Network | A05 / NETWORK | No server calls. Android release has no INTERNET permission, cleartext off. Fonts and engine are served by the app itself |
| Logs, clipboard, keyboard | STORAGE | Logs only in debug builds; clipboard only when she taps copy; keyboard learning off in all fields, suggestions off in PIN fields |
| Dependencies | A06 | `npm audit`: 0 findings. `flutter pub outdated`: direct packages current, no advisory shown |

## Fixed in this review

- **Medium:** Android release was always signed with the debug key. It now uses `android/key.properties`, and `tool/build_android.sh` stops without it.
- **Medium (Next.js):** no host sent security headers, so the app could be framed. Added `public/_headers`, `public/.htaccess`, `vercel.json`. **The live site needs a new deploy.**
- **Low:** rows replaced when the PIN is turned on could stay readable in free space of the phone's SQLite file. `secure_delete` is on. (Does not reach what flash storage or an older copy still holds.)
- **Low (Android):** the recent-apps list could show a page. Turned off on Android 13 and later.
- **Low:** an id in a crafted backup could add lines to an exported calendar file. Line breaks are removed (both apps).
- Hardening: R8 and resource shrinking set explicitly, obfuscated build scripts, `LICENSE`, copyright meta tag.

Tests: `test/security/`, and `tests/unit/security.test.ts` in the Next.js app.

## What remains

- **High, by design:** a 6-digit PIN can be tried offline by someone who copies the database (a million tries; hours on a fast graphics card). The waiting time only slows guessing in the app, and moving the clock gets round it. A longer passphrase, or a key held by Android Keystore / iOS Keychain, would fix this; both need a decision (the first changes the design, neither exists on the web).
- **Medium, by design:** without a PIN, data is stored unencrypted. Easy PINs such as 123456 are accepted.
- **Medium:** hosts that ignore both `_headers` and `.htaccess` (the Flutter web build on Vercel or GitHub Pages) get the policy from the page but no frame protection.
- **Low:** a backup without a passphrase is plain text. Backup files passing through the share sheet or file picker can leave a copy in the app's cache.
- **Low:** screenshots and, before Android 13, the recent-apps picture are not blocked. `FLAG_SECURE` would block both, and also her own screenshots: ask first.
- **Low:** Gradle wrapper has no `distributionSha256Sum`.
- **Legal:** `tool/postbuild.dart` removes `NOTICES.Z`, so the web build carries no third-party licence notices. Keep it or publish the notices.
- **When porting the doctor summary:** `Device.printHtml` takes HTML. Every name and note put into it must be escaped (`HtmlEscape`), with a test.

## Not verified

- Android and iOS builds: not possible here. So the Gradle changes, R8, `MainActivity.kt` and the signing setup are untested. After the first release build, check: open, set a PIN, make and restore a backup, print. (Dart obfuscation keeps enum names, which stored data uses; checked with the Dart compiler.)
- The headers on a real host, and a new Flutter web build after these changes.

## Releasing

1. Make `android/key.properties` with `storeFile` (path from `android/app`), `storePassword`, `keyAlias`, `keyPassword`. Never commit it or the keystore.
2. `tool/build_android.sh` or, on a Mac, `tool/build_ios.sh`; web: `tool/build_web.sh`.
3. Keep `symbols/` for each release, private.

## Reporting a problem

Tell the owner of the app privately. Do not put a real user's data in the report.
