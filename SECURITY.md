# Security policy

## Supported versions

Only the latest release of chaos-alert gets security fixes.

## Reporting a vulnerability

Report it privately through GitHub's
[private vulnerability reporting](https://github.com/paxel/chaos-alert/security/advisories/new)
(the repository's **Security** tab, **Report a vulnerability**). Do not open a public issue, pull
request or discussion for it.

Describe what an attacker gains, for example: another app that reads or changes the nights,
the alarms or the settings; an alarm that can be silenced or stopped from ringing from outside
the app; a file or input that crashes the app; data that leaves the device without the user
asking for it. Include the app's version, the Android version and the steps to reproduce it.

The report and its fix are discussed in that advisory, which stays private until a release with
the fix is out.

## What is already checked

The repository is held to the standard of [paxel/gates](https://github.com/paxel/gates): CodeQL,
OpenSSF Scorecard, SonarQube Cloud, the OSV gate on every locked dependency, the alert gate
before every release, strict Dart analysis, a coverage ratchet and weekly fuzzing. Their
findings are the repository's code scanning alerts and the SonarQube Cloud project's issues; a
report does not need to repeat them. Every release carries a build provenance attestation, its
Sigstore bundle and an SBOM.
