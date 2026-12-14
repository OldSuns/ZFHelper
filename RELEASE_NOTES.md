# Highlights

- Added exam schedule querying with offline account-scoped SQLite persistence, paginated new-Zhengfang AJAX parsing, custom exam endpoint paths in advanced login settings, empty-result confirmation, and in-place recovery if local exam storage becomes unreadable.
- Replaced the Grades tab with an Academic destination (`学业` / `考试与成绩`) that switches smoothly between Exams (default) and Grades, unified term/filter/search controls and anchored popover menus across both views, and defaulted both views to the current or latest term.
- Hardened shared academic snapshot synchronization, UTC exam timestamp serialization, and account/school removal readiness checks while preserving all LXY fixed-dark theme and release-channel invariants.

## Installation

- Android 13+: install the signed APK over the previous signed LXY edition, or use its in-app update checker. Version 0.2.6 uses Android build number 17 and preserves the existing application identity and local data locations; do not uninstall the existing app first.
- LXY checks only LXY releases. This channel distributes signed APKs only and does not take GitHub's Latest designation.
