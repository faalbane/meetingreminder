# Putting MeetingReminder in the Mac App Store

Everything here is ready except what only the account holder can do. Allow about ten minutes, plus Apple's review.

## Before you start

- [ ] The Apple Developer membership of NextUp Technologies LLC (team KG995F45CM) is active.
- [ ] In App Store Connect, under Business, the Free Apps agreement is accepted.
- [ ] Xcode > Settings > Accounts shows that team.
- [ ] The newest run of **App Store version** on this repository's Actions page is green. It builds this project,
      checks that it is sandboxed, and starts it.

## Submit

1. App Store Connect > Apps > + > New App. Platform macOS, name **NextUp Meeting Reminder**, language English (U.S.),
   bundle ID `co.nextuptechnologies.meetingreminder` (register it when asked), SKU `meetingreminder-mac`.
2. Open `AppStore/MeetingReminder.xcodeproj`, choose the MeetingReminder scheme, then Product > Archive.
3. In the Organizer: Distribute App > App Store Connect > Upload.
4. Paste the texts from `LISTING.md` and add the pictures from `screenshots`.
5. App Privacy: **Data Not Collected**. Privacy policy: https://nextuptechnologies.co/mac-privacy#meetingreminder
6. Age rating: answer None everywhere. Price: Free. Encryption is already answered in Info.plist.
7. Paste the review notes from `LISTING.md`, choose the build, and press Submit for Review.

## What this version does differently

The project compiles the same source with `APPSTORE`. That
- runs the app in the App Sandbox with only these rights: your calendars, after you allow it;
- hides "Check for updates" and the tip jar, because the store handles both (guidelines 2.4.5 and 3.1.1).

## Already checked

- No private API, no network connections, no downloaded code.
- The icon has every size up to 1024 pixels.
- Each permission text says what the app does with it.
- "Open at login" uses `SMAppService` and is off until someone turns it on (guideline 2.4.5).

## Watch for in review

- The store has other apps with similar names. If Apple objects to **NextUp Meeting Reminder**, change only the store name.
- "More apps by NextUp Technologies" opens a web page that sells licenses for other apps. This app has nothing to
  unlock, so guideline 3.1.1 should not apply. If a reviewer disagrees, hide the link with
  `#if !APPSTORE` in its three places: the menu and About (`Menus.swift`) and Settings (`NextUpViews.swift`).
