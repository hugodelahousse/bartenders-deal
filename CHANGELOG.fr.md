# Changelog (français)

The French release notes: `CHANGELOG.md`, line for line, for the App Store's French "What's New"
(Nouveautés). `scripts/whats-new --lang fr <version>` prints a section ready to paste.

How to keep it:
- Every line added under **Unreleased** in `CHANGELOG.md` gets its French line here, in the same
  PR. The listing check holds both to the same sections and the same number of lines, and this
  one to the App Store copy's French rules (`docs/l10n/fr-style.md`, no stock phrases).
- Releasing: rename **Unreleased** here too, in the same commit as `CHANGELOG.md`.
- Versions before French (1.1.0 and earlier) have no section here.

## Unreleased

- Last Word parle français: l'app, ses recettes et ses ingrédients suivent la langue de votre
  iPhone, avec les doses en centilitres. La recherche trouve cocktails et ingrédients par leur nom
  français ou anglais.
- Les recettes que vous tapez, scannez sur une carte ou importez d'une page peuvent être en
  français.
