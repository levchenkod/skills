# Changelog

All notable changes to this repo are documented here. Format follows
[Keep a Changelog](https://keepachangelog.com/), versioning follows [SemVer](https://semver.org/).

## [Unreleased]

### Added

- `pr-history-cleanup` skill (0.1.0): proposes a regrouped commit history for a PR branch, applies it with a backup ref, checks the final tree is unchanged and the remote has not diverged, then force-pushes with a lease. Two approval gates: the shape and the push.
- `rexplore` skill (0.1.0): map-repository writes a structured actor graph (`repo-map.json`), visualise-repository turns it into an interactive HTML with scenarios, how-tos and gap analysis.
- `init-conventions` skill (0.1.0): interviews the user one question at a time about code conventions and writes `docs/conventions/*.md` plus an `AGENT.md` router.
- `unvibe` skill (0.1.0): plan-only cleanup analysis for prototype-quality code.


## [0.1.0] - 2026-10-11

### Added
- Initial repo structure.
