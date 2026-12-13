<p align="center">
  <img src="assets/icon/icon.png" width="128" alt="chaos-alert icon"/>
</p>

<h1 align="center">chaos-alert</h1>

<div align="center">

[![CI](https://github.com/paxel/chaos-alert/actions/workflows/ci.yml/badge.svg?branch=summer)](https://github.com/paxel/chaos-alert/actions/workflows/ci.yml)
[![Security](https://github.com/paxel/chaos-alert/actions/workflows/security.yml/badge.svg?branch=summer)](https://github.com/paxel/chaos-alert/actions/workflows/security.yml)
[![CodeQL](https://github.com/paxel/chaos-alert/actions/workflows/codeql.yml/badge.svg?branch=summer)](https://github.com/paxel/chaos-alert/actions/workflows/codeql.yml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/paxel/chaos-alert/badge)](https://scorecard.dev/viewer/?uri=github.com/paxel/chaos-alert)
[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=paxel_chaos-alert&metric=alert_status)](https://sonarcloud.io/summary/new_code?id=paxel_chaos-alert)
[![Coverage Dart core](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fpaxel%2Fchaos-alert%2Fsummer%2F.github%2Fbadges%2Fcoverage-dart-core.json)](coverage-floors.toml)
[![Coverage Flutter app](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fpaxel%2Fchaos-alert%2Fsummer%2F.github%2Fbadges%2Fcoverage-flutter-app.json)](coverage-floors.toml)
[![Fuzz](https://github.com/paxel/chaos-alert/actions/workflows/fuzz.yml/badge.svg?branch=summer)](https://github.com/paxel/chaos-alert/actions/workflows/fuzz.yml)
[![Release](https://img.shields.io/github/v/release/paxel/chaos-alert)](https://github.com/paxel/chaos-alert/releases)
[![License](https://img.shields.io/badge/license-MIT%20OR%20Apache--2.0-blue)](LICENSE-MIT)

[![F-Droid repository](https://img.shields.io/badge/F--Droid-paxel.github.io-1976D2?logo=f-droid)](#get-it)

</div>

<p align="center">
  <b>Goes to bed with you. Wakes you with chaos.</b><br/>
  Android only. Everything stays on your phone — no account, no internet, no tracking. Free.
</p>

---

Your alarm always sounds the same, so you sleep right through it. And
"just ten more minutes" on the sofa turns into midnight again.

chaos-alert nags you to bed when it's time, gives you one word to remember,
and wakes you with a sound you have never heard coming. To turn the alarm
off, you recall last night's word. A wrong pick only drops out, and the
app keeps count of how well you remembered.

## What it does

- **Bedtime nag** — at your bedtime a quiet full-screen popup asks: *Are
  you in bed?* Bedtime is worked out from tomorrow's first alarm and how
  much sleep you want. Not yet? Snooze it — 10 minutes, or 30 min, 1 h,
  2 h when you're out. Fell asleep without answering? The app takes the
  popup's time as your bedtime and doesn't wake you. Each popup also
  makes its case first: one of 300 lines about sleep, dreams, puffy eyes,
  the Matrix and fairy tales.
- **I'm in bed early** — the main screen has a button for that in the
  six hours before bedtime. Lying awake for a while? The word waits: the
  nag still comes and asks *Want the word now?*, or tap *Show the word*
  when you're ready to sleep.
- **A word for the night** — say *Yes* and you get one word, shown once
  with its language. Remember it. Settings picks the lists it comes from,
  as many as you like: English (simple or less common), German (simple or
  hard), Latin and French; each night takes a random one of them.
- **The chaos alarm** — every ring picks something random: an alarm sound,
  a notification sound, a song from your music starting somewhere in its
  first half, a sound from a folder you picked, or a mix of instruments the
  app makes itself. Switch each source on or off on the Sounds page. Quiet
  at first, louder after 10 seconds. A new surprise after every snooze.
- **The quiz** — four kinds, chosen in Settings:
  - *First letters* (the default): three rounds of four big tiles, each
    round one letter more of the word's beginning; a tap answers. The
    whole word shows at the end.
  - *Whole word*: last night's word among four; tap one to mark it, then
    OK.
  - *Broken teeth*: four words of the same length with the same letters
    missing; tap one to mark it, then OK.
  - *Type it* (the hardest): type the word into a big field. Up to two
    typos pass, and there is no second try; either way the word shows
    next to what you typed.

  The right answer stops the alarm; a wrong one drops out and the alarm
  keeps ringing while you try again. A night with wrong picks counts as failed, shaded by how
  many it took, and shows your streak and the month as a calendar. Five
  failures in a row bring a gentle hint. *Results* in the menu shows the
  streak, the totals and every month's calendar.
- **I'm awake** — awake before the alarm? In the six hours before it, a
  button on the main screen takes you to the quiz, and in the last hour a
  silent notification too. The alarm still rings, with a plain turn-off
  that marks when you got up; or tap *I'm up* to end the night and turn
  off that morning's alarms. Snoozed by mistake? *I'm awake* stays, and
  the right word ends the alarm there and then.
- **Alarms** — repeating on weekdays or once on a date; switch them on and
  off, edit, delete. Reminder alarms that shouldn't move your bedtime get
  their wake-up switch turned off.
- **Vacations** — enter the dates once; repeating alarms and the nag stay
  quiet, one-time alarms still ring.
- **Time in bed** — a week or month of bars, coloured by how the quiz went
  and dimmed where you lay awake in bed, with your average time in bed,
  average time asleep and average bedtime; or a year with one bar per
  month, its average night.

## Get it

**F-Droid** (automatic updates): add the repository to the F-Droid app —
*Settings → Repositories → +* — and scan this code:

<p align="center">
  <img src="docs/fdroid-repo-qr.png" width="240" alt="QR code for the F-Droid repository"/>
</p>

or enter the address by hand:

```
https://paxel.github.io/fdroid/repo?fingerprint=2BC56445C8941E060DDD47E3B6D94BDB961D5C0B3854F754520FD181A4F858E8
```

Already have cat(a)log from there? Then it's the same repository — just
refresh F-Droid and search for *chaos-alert*.

**Without F-Droid**: download the file ending in `arm64-v8a.apk` from the
[download page](https://github.com/paxel/chaos-alert/releases), open it and
allow the installation when the phone asks.

On first start the app asks for a few permissions, one by one — exact
alarms, notifications, full-screen popups, no battery optimisation, music,
and display over other apps. Without the first five an alarm might not
ring, so the app shows a red banner as long as one is missing. The last one
is optional: it lets the alarm open its quiz by itself while you use the
phone; without it the alarm still rings and shows as a notification.

## Questions, problems, ideas

Write us: [github.com/paxel/chaos-alert/issues](https://github.com/paxel/chaos-alert/issues).

---

*For developers:* `packages/chaos_core` holds every rule of the night in
pure Dart (`dart test`); the app is Flutter with a small Kotlin layer for
alarms and playback (`flutter analyze && flutter test`). The full
specification is [issue #1](https://github.com/paxel/chaos-alert/issues/1).

*License:* Apache-2.0 or MIT, at your option ([LICENSE-APACHE](LICENSE-APACHE),
[LICENSE-MIT](LICENSE-MIT)). The English word lists come from SCOWL and
12dicts; the German, Latin and French ones from Lexique, FrequencyWords,
Wiktionary and the DCC Latin Core Vocabulary, under CC BY-SA 4.0; see
[assets/WORDS-LICENSE.txt](assets/WORDS-LICENSE.txt).
