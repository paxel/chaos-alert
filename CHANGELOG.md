# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.0.0]

### Added
- German (simple and hard), Latin and French word lists; the "Words" setting selects any number of lists, each night's word comes from a random one of them, and the bedtime screen names its language ([chaos-1001](https://github.com/paxel/chaos-alert/issues/21)).
- The typing quiz takes a plain letter for an accented one: "e" for "é", "a" or "ae" for "ä", "ss" for "ß" ([chaos-1001](https://github.com/paxel/chaos-alert/issues/21)).
- *Results* in the menu: the failure streak, the totals and a calendar of every month, Monday to Sunday in columns, each night coloured by its result ([chaos-1002](https://github.com/paxel/chaos-alert/issues/22)).
- A Year view on the timeline: one bar per month from its average bedtime to its average end with its average time in bed, and the year's averages over all its nights ([chaos-1003](https://github.com/paxel/chaos-alert/issues/23)).

### Changed
- The page after a failed morning shows the month as a calendar instead of the last 30 nights in a row ([chaos-1002](https://github.com/paxel/chaos-alert/issues/22)).

### Internal
- Flutter packages to their newest releases (package_info_plus 10.2.2, url_launcher 6.3.3, sqlite3 3.9.2 in the core, test 1.33.0 and the indirect packages) ([chaos-1000](https://github.com/paxel/chaos-alert/issues/17)).
- The app imports `material_ui`, which Flutter 3.50 moved Material into ([chaos-1000](https://github.com/paxel/chaos-alert/issues/17)).
- Android build: Gradle 9.3.1 → 9.9.3, Android Gradle Plugin 9.1.0 → 9.5.3, Kotlin 2.4.0 → 2.4.21, androidx core-ktx 1.15.0 → 1.18.0 ([chaos-1000](https://github.com/paxel/chaos-alert/issues/17)).
- Workflow actions: actions/setup-java v6.2.0 → v6.3.0, google/osv-scanner-action v2.7.0 → v2.7.1, SonarSource/sonarqube-scan-action v8.4.1 → v8.5.1, github/codeql-action v4.39.3 → v4.39.5 ([chaos-1000](https://github.com/paxel/chaos-alert/issues/17)).

---

Historical changes have been moved to [OLDER_CHANGES.md](OLDER_CHANGES.md).
