# Changelog

All notable changes to this addon are listed here.
Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.7.0] - 2026-12-12

The first version under version control. It gathers a day of prototyping.

### Added
- Numbers: every quest in the log holds a numbered spot until it is turned in or abandoned. Its items carry the number on their bag and bank buttons, in Bagnon and in the default bags and bank.
- Tooltips: a numbered item shows its quest's number, zone and name.
- Quest log: each quest title starts with its number, with a banker icon when one of the quest's items is in the bank.
- Marks: a quest item that matches no quest in the log is marked `X` (safe to destroy), `!` (keep, a quest still uses it) or `?` (unknown), with the reason in its tooltip.
- Checklist: `/fqi` lists every numbered quest with its items and where they are, and the unmatched quest items grouped by mark.
- Bank: closing the bank warns about quest items left in it. Bank contents are read from Bagnon when it has them.
- Matching: items come from QuestieDB (with or without Questie), from the quest's objective text, and from what a quest giver hands over on accept. Leftovers of a finished quest are remembered.
- Debugging: errors are caught and logged, and `/fqi dump` shows the addon's state and log for bug reports.
