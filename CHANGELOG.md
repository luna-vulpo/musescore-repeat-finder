# Changelog

All notable changes to Repeat Finder are listed here.
Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), versions: [SemVer](https://semver.org/).

## [1.0.0] – 2026-12-02

First public release. Requires MuseScore Studio 4.4+, tested on 4.7.7.

### Added
- Detection of simple repeats (`X X` → `|: X :|`) and repeats with 1st/2nd
  endings (`X Y X Z` → `|: X [1. Y] :| [2. Z]`).
- Bar comparison on all staves and voices: pitch, duration, ties.
- Automatic repeat barlines and voltas; duplicate bars are removed.
- Lyrics of the removed copy move to the next verse line under the first copy.
- Proposal list with checkboxes and warnings before applying.
- Whole change as one undo step.
- Safety rules: skip passages cut by ties, slurs, hairpins or pedal lines;
  key/time signature changes; existing repeats; rests-only passages.
- English interface, Polish when the system language is Polish.

[1.0.0]: https://github.com/luna-vulpo/musescore-repeat-finder/releases/tag/v1.0.0
