# RemoteLink — agent notes

Flutter/Dart melos workspace: `apps/desktop`, `apps/mobile` (with iOS + Apple Watch targets), and pure-Dart `packages/*`.
Standing rules (from `docs/BACKLOG.md` §0): nothing under `packages/` imports Flutter; wire codes in `rl_protocol` are append-only.

## Agent skills

### Issue tracker

Issues live in GitHub Issues on Ahmed1shehab/RemoteLink, via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` at the root plus `docs/adr/`. See `docs/agents/domain.md`.

## Working a ticket

- Tickets are GitHub issues under parent #10. Read the issue (`gh issue view <n>`), then its plan item in `docs/research/2026-12-consensus-plan.md`; UI work follows `docs/design/DESIGN_DECISIONS.md`.
- Stay inside the ticket. No drive-by refactors, no renames outside the files the ticket needs, no new dependencies unless the ticket says so.
- User-facing strings go in both `l10n/*_en.arb` and `*_ar.arb`, then regenerate localizations.
- Write the tests the acceptance criteria name. Before finishing, run the checks for what you touched:
  - `dart format` on changed files
  - `dart analyze --fatal-warnings` in each touched package/app
  - `dart test packages/<pkg>` for touched packages; `cd apps/<app> && flutter test` for touched apps
  - or everything: `tool/verify.sh`
- Commit on your branch with a plain-English message that says what now works, ending with `Refs #<issue>`. Do not push, do not open a PR, do not merge.
- If something in the ticket is impossible or wrong, stop and say so in your final reply instead of guessing.
