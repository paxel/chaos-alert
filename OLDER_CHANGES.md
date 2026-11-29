# Older changes

Versions before the current one.

## [0.8.0] - 2026-11-08

### Added
- "Show the word" on the main screen once you are in bed, so the word comes when you are ready to sleep.
- "I'm up" on the main screen after the early quiz: it ends the night and turns off the rest of that morning's wake-up alarms.
- The timeline tells time in bed apart from supposed sleep: the time lying awake at either end is drawn in a dimmer colour, and a new line shows the average asleep.
- A "Type it" quiz, the new hardest: type the word in; up to two typos pass, with no second try.
- A "Words" setting: Simple words that are easier to picture, or the less common ones as before.
- With "Display over other apps" allowed, a ringing alarm opens its quiz by itself while you use the phone. Setup asks for it, on a phone set up before once after the update; without it the alarm still rings as a notification.

### Changed
- "I'm in bed" shows up six hours before bedtime and no longer shows the word; the bedtime nag still comes and asks "Want the word now?".
- "I'm awake" shows up six hours before the alarm. The right word no longer turns the alarm off: it still rings, with a plain turn-off that marks when you got up.
- "I'm awake" stays on the main screen while the alarm is snoozed; the right word there ends the alarm at once.
- A wrong pick on the ringing alarm no longer snoozes it: the quiz goes on without that option while the alarm keeps ringing.

- The app's data no longer goes into Android's backup or a transfer to a new phone; a new phone or a reinstall starts empty.

### Fixed
- Opening the app while an alarm rings, from its notification or its icon, shows the alarm's quiz at once instead of the main page.

### Security
- Other apps can no longer make the app re-arm its alarms; only the phone's own reboot, update, clock and time-zone broadcasts do.

## [0.7.0] - 2026-10-24

### Added
- A "Broken teeth" quiz: four words of the same length with the same letters missing.
- A Sounds page in Settings with a switch for every sound source: alarm sounds, notification sounds, songs and generated sounds.
- Generated sounds: random mixes of instruments, made new for every alarm and on from the start.
- Folders of your own as sound sources, each with its own switch, subfolders included.

### Changed
- The "Easier quiz" switch in Settings is now a "Quiz" setting with three choices; the earlier choice is kept.
- Songs leave out audiobooks, podcasts and anything over 20 minutes.

### Fixed
- An unanswered bedtime nag no longer shows up again after the morning alarm, and a second nag no longer piles up on the first.

## [0.6.0] - 2026-10-07

### Changed
- The letter quiz shows the first letters as big tiles, two by two, that answer on tap.
- The time-in-bed bars span exactly from the earliest bedtime to the latest wake-up, with lines at the latest bedtime and the earliest wake-up to compare against.

## [0.5.0] - 2026-10-06

### Added
- An "Easier quiz" switch in Settings brings back picking the whole word from four.

### Changed
- The quiz now asks for the word's first letters in three rounds, one letter more each time, and shows the whole word at the end.

### Fixed
- After "I'm awake", no nag pops up right away anymore, and "I'm in bed" waits for the evening.
- A nag that already showed no longer pops up again after a restart or when the alarm is snoozed from its notification.

## [0.4.0] - 2026-10-05

### Added
- The ringing alarm's notification has a Snooze button, so the alarm can be silenced without the app screen.
- An event log under About lists what the app and Android did in the last 7 days, with a Copy button for bug reports.

### Fixed
- Snooze stops the alarm sound first, before anything else happens.
- "I'm in bed", a nag's Yes or a late nag after the night's morning started no longer start the next night early and hand out its word.

## [0.3.0] - 2026-10-04

### Added
- The bedtime nag now argues before it asks: each popup brings one of 300 lines about sleep, dreams, puffy eyes, the Matrix and fairy tales, none repeating until all were shown.
- F-Droid keeps the three versions before the current one in its archive, so you can go back after a bad update.

### Changed
- F-Droid now ships the 64-bit build only; the 32-bit APK stays available on the GitHub release page.

### Fixed
- The app's icon and feature graphic no longer go missing in F-Droid after a cat(a)log release.

## [0.2.0] - 2026-10-02

### Added
- "I'm awake" button on the main screen and a silent notification in the hour before the first wake-up alarm; the right word turns off that morning's wake-up alarms.

### Changed
- A wrong word now snoozes the alarm and drops out of the next try; only the right word turns the alarm off.
- Nights with wrong picks show in three shades of red, and the page after the right word shows how many tries it took; if the fifth miss in a row ends without an answer, the hint appears on the main screen.
- The quiz marks a word with a tap and answers with a separate OK button; the buttons are taller and further apart.
- The time-in-bed view fits its hours to the nights shown, so daytime sleep fits too.

## [0.1.0] - 2026-10-01

### Added
- Bedtime nag: a full-screen popup at the earliest wake-up alarm minus your sleep length, with Yes, a default snooze and 30 min, 1 h or 2 h, plus an optional soft chime.
- "I'm in bed" button on the main screen during the three hours before bedtime.
- A less common English word to remember, shown once when you go to bed.
- Alarms that play a random alarm sound, notification sound or song, low at first and louder after 10 seconds, with a new sound after every snooze.
- Turning the alarm off by picking last night's word from four; a wrong pick shows the right word, your streak, totals, the last 30 nights and, after five misses in a row, a hint.
- Repeating and one-time alarms with a wake-up switch; alarms can be switched off, edited and deleted.
- Vacations as date ranges that silence repeating alarms and the bedtime nag.
- Week and month timeline of time in bed with average time in bed and average bedtime.
- Settings for sleep length, snooze lengths, alarm timeout, both volume levels and the chime.
- A first-start setup that asks for each permission, and a banner when one goes missing.
- App icon: a black chaos star with a red alarm clock.
- About page with the version, source code, feedback links and open-source licenses.
