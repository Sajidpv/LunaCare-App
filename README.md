# LunaCare for web, Android and iOS (Flutter)

A port of the Next.js app in `/home/claude/period-app`, with the same design, words, features and data. How it is built and what is left: `PORT_PLAN.md`.

Needs Flutter 3.50 or later (Dart 3.14.4). `.fvmrc` pins 3.50.4: run `fvm install` once, then use `fvm flutter` for the `flutter` commands below. The scripts in `tool/` pick the pinned version up by themselves.

```sh
flutter run -d chrome          # or an Android or iOS device
tool/check.sh                  # analysis and tests
flutter test --platform chrome test/data/web_db_test.dart   # the real IndexedDB
tool/build_web.sh              # build/web, ready for a host
node tool/serve.mjs            # serves it on http://127.0.0.1:4180 with the host's rules
node tool/e2e/shell.mjs        # addresses, guards, history, splash, offline (needs build/web)
node tool/e2e/compat.mjs       # data of the Next.js build, both ways
tool/e2e.sh                    # the web app's end-to-end tests (needs build/web and its node_modules)
node tool/e2e/speed.mjs        # first download and start-up time; fails above 4 MB
node tool/compare.mjs          # every screen beside the Next.js build, as picture sheets
```

Hosting: upload everything in `build/web`, **including the hidden file `.htaccess`** (Apache) or `_headers` and `_redirects` (Netlify, Cloudflare Pages). It needs https and an address of its own, not a sub-folder. Existing users keep their data only if the address stays exactly the same.

Do not use plain `flutter build web`: it leaves out the security policy, the 404 and 403 pages and the offline list.

## Release list

Run on the build machine before each release:

- `TZ=Asia/Kolkata tool/check.sh`, then the same with `America/Los_Angeles` and `Pacific/Kiritimati`
- `flutter test --platform chrome test/data/web_db_test.dart`
- `tool/build_web.sh`, then `tool/e2e/shell.mjs`, `tool/e2e/compat.mjs`, `tool/e2e.sh` and `tool/e2e/speed.mjs`

Still open, and not possible on the machine this was built on:

- [ ] Update from the live Next.js site on a real phone, keeping its data
- [ ] Android build and iOS build
- [ ] Final application id and signing (now `com.lunacare.lunacare`, debug key)
- [ ] TalkBack and VoiceOver on real devices (order and names are only tested in Chrome)
- [ ] Clinical and Malayalam language reviews
