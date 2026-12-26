# Meeting Reminder

A countdown to your next meeting that rings before it starts and opens the call in one click.

<img src="docs/alert.png" width="560" alt="The countdown while it rings: four minutes to the daily standup, with buttons for OK and Join">

It reads the calendars you already have on your Mac, from Google, Outlook, iCloud and others. Free, for macOS 14 and
later, on Apple silicon and Intel.

## Install

1. Download `MeetingReminder.dmg` from the [latest release](https://github.com/faalbane/meetingreminder/releases/latest).
2. Open it and drag MeetingReminder into Applications.
3. Open it and let it read your calendars. It lives in the menu bar and has no Dock icon.

Or with Homebrew: `brew install --cask faalbane/nextup/meetingreminder`

**No meetings in it?** Google and Outlook calendars have to be added to your Mac once: System Settings > Internet
Accounts, with Calendars turned on. Meetings that show up in Apple's Calendar app also show up here.

## Using it

- **The countdown** is in the menu bar and in a small floating window. Drag the window where you like it.
- **Click the window** to see today and tomorrow. Escape closes it again.
- **It rings** five minutes before a meeting and once more when it starts, three times each. OK stops it, and so does
  joining the meeting.
- **It makes no sound** during another meeting, it only lights up. A call counts from your click on Join. When it runs
  over, it counts for as long as your microphone is in use, two hours at most. An entry of more than four hours, like a
  day in the office, counts only if you joined it.
- **It waits** while your screen is locked, and rings when you are back.
- **Join** opens the call: Zoom, Google Meet, Teams, Webex, FaceTime, Slack, GoTo, RingCentral, Whereby, Discord and
  Jitsi. For any other link the button says "Open link" and you see the website it leads to.
- **Open at login** is a switch in Settings that starts it with your Mac. Without it, nothing rings after a restart
  until you open the app.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/day-dark.png">
  <img src="docs/day-light.png" width="400" alt="The meetings of today and tomorrow, each with its time, calendar color and a Join button">
</picture>

Settings are in the menu bar menu, or behind the gear in the window. There you choose how early it rings, the sound, and
which calendars count. Turn off "Show meeting titles" before you share your screen: the countdown and the list stay, but
nobody sees what your meetings are about.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/settings-dark.png">
  <img src="docs/settings-light.png" width="480" alt="Settings for the alerts and the countdown">
</picture>

## Privacy

Nothing leaves your Mac. There is no account and no tracking, and Meeting Reminder never connects to the internet. It asks
for one permission, to read your calendar, and it never changes anything in it.

- macOS keeps your calendars up to date, as it does for the Calendar app. Meeting Reminder only asks it to look for news.
- Join opens the meeting's link in your browser or in the app for that call.
- To tell whether a call is still going on, it asks macOS whether the microphone is in use. It cannot hear anything.
- If you use [MeetingLens](https://nextuptechnologies.co/mac#meetinglens) and turn on its switch in Settings, joining a
  meeting passes the title to MeetingLens, which is another app on your Mac.
- "Check for Updates…" and the links in the menu and in Settings open a page in your browser.

## Build it yourself

You need Xcode 16 or later.

    swift test
    packaging/build_app.sh                # dist/MeetingReminder.app
    swift run MeetingReminder --demo      # a made-up day, and your own calendar is left alone

[MIT license](LICENSE)

---

## Agent Onboarding & Contributor Reference

> **Agent Quick Start:** Read this `README.md` before editing code. See `AGENTS.md` and `CLAUDE.md` for universal contributor norms.

### Overview & Live Status
- **Repository:** `faalbane/meetingreminder` (Public, default branch `main`)
- **Primary Stack:** Swift / Apple macOS or iOS, Shell scripts
- **Live URLs / Domains:** Use only endpoints explicitly documented in this repository or its workflows (none fabricated).

### Repository Map
| Path | Role |
|---|---|
| `AppStore` | Mac App Store build and sandbox checks |
| `LICENSE` | Repository directory or file |
| `Package.swift` | Swift Package Manager manifest |
| `README.md` | Primary repository overview and agent onboarding |
| `Resources` | Repository directory or file |
| `SECURITY.md` | Documentation file |
| `Sources` | Swift package source files |
| `Tests` | Swift package test files |
| `docs` | Project documentation and design notes |
| `packaging` | Release packaging and smoke-check scripts |

### Local Setup & Verification
```bash
swift build
swift test
packaging/release.sh --dry-run
AppStore/check.sh
```

### Environment & Secrets (Names Only)
Never commit, print, echo, or paste real secret values.

**GitHub Actions Secret Names:**
- None currently configured in GitHub Actions secrets (`gh secret list` returned none).

**Detected Environment Variable Names:**
- None detected in top-level manifests or `.env.example`.

### CI/CD, Deployment & Rollback
- `appstore.yml` (App Store version): triggers on push, pull_request.
- `ci.yml` (CI): triggers on push, pull_request.
- **Rollback:** Never force-push `main`. Roll back by reverting the offending commit on `main` (`git revert --no-edit <sha> && git push origin main`).

### Persistent State Guardrails & Contributor Rules
- Never commit `.env` files, API keys, credentials, or production user data.
- Keep persistent state outside deploy/build output directories when deploying to hosts or VMs.
- Run local verification checks before pushing, and update this `README.md` whenever architecture, commands, workflows, or env/secret names change.
- Keep documentation and user-facing text free of em dashes and en dashes.
