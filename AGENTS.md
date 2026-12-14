# AGENTS.md

For coding agents working in this repository. The human-facing docs come first: [README.md](README.md),
[CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md). The ground rules in `CONTRIBUTING.md`
apply to agents too — no networking, folder paths only, never see what's typed, keys go to the dialog's
app alone.

## Build, test, run

```bash
swift test                 # the whole gate; run it before saying anything is done
scripts/build-app.sh       # builds "Right Folder.app" into ./build
open "build/Right Folder.app"
```

Sign with a **stable** certificate, not ad-hoc:

```bash
SIGN_IDENTITY="Your Local Development" scripts/build-app.sh
```

macOS ties the Accessibility grant to the code signature. An ad-hoc signature changes identity on every
build, so the app has to be authorized again each time; a fixed certificate keeps the grant.

## Where the work is written down

- **`docs/agent-tasks/<task>/`** — the task package. `spec.md` is what was agreed and how it's judged
  (numbered acceptance criteria); `plan.md` is the phases and the AC → task → test map; `entry.md` is the
  persistent entry: status, branch, decisions, handoff notes, next step. Read `entry.md` first when
  resuming, and update it when the state changes.
- **`docs/receipts/<date>-<workflow>-<name>.md`** — one completion receipt per finished fix: symptom,
  root cause, what changed, the evidence that it works, and how far the authorization went (a receipt
  saying "not committed" is not a commit).
- Commit these with the change they describe, and correct them when a requirement is revised later.

## What CI rejects

`.github/workflows/ci.yml` greps the source for networking, event taps, keyboard monitors, screen capture,
Apple Events and file access, and fails the build on any hit. It also fails on entitlements, a build
without the hardened runtime, or a build that links a networking or scripting framework. Read the three
regex lists in that file before adding an API that looks close to the line.

## Tests

`swift test` must stay green. Tests never send a key, open a dialog, read your Finder windows or put a
window on screen: they use made-up folders, recorded window data and views rendered off screen. When a fix
changes user-visible behaviour, add a test that fails without the fix, and say in the receipt that you
checked both ways.

## Git

- Commit, merge, push and delete branches **only when asked**, and name the branch you touched.
- Keep commits small; the message says what changed and why (see `CONTRIBUTING.md`).
- Never rewrite pushed history, and never commit anything from `build/`.
