# Code Cards

Hand-built Android APK, no Gradle (`build.sh`), modelled on `apk-quickfilm`. Package `pl.codecards`, minSdk 29, Java 11 source level. WebView page in `app/assets`, bridge `Android` in `MainActivity`. Only the internet permission, used by `Feed.java` for one fixed address. No third-party libraries.

- **The app and its content are separate.** New cards go into `cards/` and `feed/` (`bash cards/feed.sh`), and the installed app downloads them from main: no new version. Never change `app/assets/packs/` without a new version (`bash cards/feed.sh bundle`), or the signed APK no longer equals its source. Raise the version for a new question type or a fix.
- **No result is typed by hand.** `cards/run.R` runs every card; `tests/cards_test.sh` fails when a pack differs from what the code gives. Format: `cards/FORMAT.md`.
- **Card ids are permanent.** Progress is keyed by them. Never renumber or reuse one; new fields in the progress file must be readable by `Logic.readBackup`.
- Only invented data in cards: the repo is public.
- `bash tests/run.sh` before every push. Test names are sentences. CI adds an emulator run (`tests/smoke.sh`).
- Copilot Free writes cards (`cards.yml`, his choice 2026-12-23). AI-written code runs only in the job without secrets. Its branches are merged after a person or Claude has read the explanations.
- **When he says "check the new cards":** read each open `Cards:` issue's last comment and its branch `cards/idea-N`; compare every sentence (`why`, notes, what ifs) with what R gives and correct it; run `bash cards/feed.sh` and the tests; put the cards on main (that is what sends them to his phone); close the issue; tell him what was corrected. Of Copilot's first five, one was false and two unclear.
- The Copilot token: the app's Settings keeps it on the phone (`Token.java`, the no-backup folder; the page only sees its last four characters). His copy is in the private `apk-signing-keys/apk-code-cards/copilot.env`; when he asks for it, give it to him from there. Never put it in this repo.
- The emulator test runs on the image without Play services. Measured 2026-12-23 on `google_apis`: `am_kill … depends on provider com.google.android.gms/.fonts.provider.FontsProvider in dying proc com.google.android.gms.persistent`, so the app vanished in the middle of a test. On a phone the same can happen when Play services restart; saved progress stays, unsaved typing is lost.
- Releases: the APK is built and signed outside CI, committed as `dist/CodeCards-<version>.apk` with `dist/release-key-sha256.txt`; CI checks it is this source and this key, tests it and releases it once per version. Never commit `*.keystore` or `signing.env`.
- Plan: ggplot2, tidymodels, Python, JavaScript, DAX, M (the last two need Power BI on his computer).
- State plainly what was not tested on a phone. Plain English.
