# Changelog

All notable changes to the TAD Framework will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [4.0.14] - 2026-12-09

Patch release: the framework changes made since 4.0.13 (a tiny form of the simple tier and a one-page rule, the project map Cora keeps, test first and real-path acceptance with a built-vs-designed check, the late-November harness fixes, and small fixes of 2026-12-07/08). Shipped as the 4.0.13 public base plus an allow-list of framework files.

- **Tiny tier, one page, time and tokens** The simple tier has a tiny form (one Blake and one run reviewer for a change of one file and a few lines); whatever Cora asks the human to approve or accept fits on one page; the close line of a matter records its time and tokens. In `.agents/skills/cora/SKILL.md`, `.agents/skills/cora/references/conductor-protocol.md` and `.tad/templates/review-contract.md`.
- **Project map** Cora keeps a project map (`.tad/project-knowledge/project-map.md` in each project, from the new template `.tad/templates/project-map-template.md`) and updates it at the close of each matter; the session-start hook `.tad/hooks/startup-health.sh` says when the map is older than the project's changes; `AGENTS.md` has the read line. The close step is in `.agents/skills/cora/SKILL.md` and `.agents/skills/cora/references/conductor-protocol.md`.
- **Test first, real-path acceptance, built vs designed** Test first is the default for anything a program runs or parses (a `test_first:` line the run reviewer checks); acceptance runs the real path; the completion report carries `## Built vs designed`, checked by the run reviewer. In `.agents/skills/blake/SKILL.md`, `.agents/skills/gate/SKILL.md`, `.agents/skills/cora/SKILL.md`, `.agents/skills/alex/references/handoff-creation-protocol.md`, `.tad/skills/tdd-enforcement/SKILL.md`, `.tad/templates/review-contract.md`, `.tad/templates/handoff-a-to-b.md`; the `tdd_enforcement` switch is retired from `.tad/config.yaml`.
- **Harness fixes of late November** The removed Codex flag is replaced by `--sandbox workspace-write` in the live instruction files (`.agents/skills/blake/references/cross-model-invocation.md`, `.tad/guides/cross-model-invocation.md`, `.tad/cross-model/capabilities.yaml` and others); a new read-only `release-verify.sh agents-size` mode warns when `AGENTS.md` grows past 24,576 bytes; the Known Gaps detail of `AGENTS.md` moved to `docs/MULTI-PLATFORM.md`; corrections in the runtime ledgers `.tad/runtime-compat/*.md`, `INSTALLATION_GUIDE.md` and `ROADMAP.md`.
- **Small fixes of 2026-12-07/08** `.tad/hooks/lib/component-health-check.sh` falls back to the template baseline only in the framework source repo (target projects are unchanged); `.tad/hooks/lib/state-surface-check.sh` runs under the stock `/bin/bash` 3.2; `.tad/templates/completion-report.md` has the `## Test first` and `## Built vs designed` sections.
- **Corrections to the 4.0.13 note** The 4.0.13 release note is unchanged; its corrections are in `docs/releases/v4.0.14-release.md` (section "Corrections to the 4.0.13 note").
### Known

- Carried as known: the three pack-meta P1 findings of the 4.0.12 review; the `ac2.12` sequence of `.tad/tests/installer-data-safety-fixture.sh`, not re-run in 4.0.14; red at 4.0.13; the light acceptance of the test-first and built-vs-designed rules (Gate 4 CONDITIONAL); `ci/tad-tests.yml` is still held.

## [4.0.13] - 2026-11-23

Patch release: fixes for what 4.0.12 left open (upgrade release notes, pack files left stale by upgrades, the structural check after a fresh install) and an automatic check of the bug-fix evidence. Shipped as the 4.0.12 public base plus an allow-list of framework files.

- **Upgrade release notes** Every bullet of a CHANGELOG section now starts with a bold lead, the form the installer's "What changed:" reader prints (4.0.12 and 4.0.11 had none, so an upgrade printed `no release notes`). New release gate `.tad/hooks/lib/release-verify.sh release-notes <repo_root> <version>` reads the reader's own pattern from `tad.sh` and fails a release whose new section has no line the installer reads; listed in `.agents/skills/alex/references/publish-protocol.md` step3d2 and `.agents/skills/release-runbook/references/publish-ops.md` §2.4a; tests in `.tad/tests/release-verify-fixture.sh`.
- **Pack files left stale by upgrades** `tad.sh` now replaces a pack file under `.agents/skills/` whose bytes equal any file of any TAD release (matched by content only, with no path: its git blob id is a row of `.tad/provenance/framework-released.tsv`) when the pack meta would have kept it; user-edited files and emptied files are kept as before, and when the ledger cannot be read nothing changes and one warning line says so. This fixes the three `.agents/skills/web-ui-design/` files (`SKILL.md`, `DESIGN-TEMPLATE.md`, `references/brand-tokens.md`) that every upgrade from 4.0.11 kept at their 4.0.11 copies; the cause was the installer's pack merge, not the pack source. Fixture cases `pm.released`, `pm.released-fail`, `pm.released-fail4`, `pm.released-noledger` in `.tad/tests/installer-data-safety-fixture.sh` (the two `-fail` cases fail the write in a `migrated` and in a `fresh_install` pack; the upgrade stops and the project is restored).
- **Structural check after a fresh install** `release-verify.sh structural` no longer fails on `.tad/migrations/genesis.yaml`, the anchor the installer writes at a fresh install; it prints an info line for it, and every other target-only or missing file still fails.
- **Bug-fix sequence** One sequence for every bug fix (reproduce first, save the failing output, fix, re-run the same case, the run reviewer re-runs it): `.tad/templates/review-contract.md` §10 BF1–BF5, Cora's triage in `.agents/skills/cora/SKILL.md` and `.agents/skills/cora/references/conductor-protocol.md`, and the `*bug` path in `.agents/skills/alex/references/bug-path-protocol.md`.
- **Bug evidence checked** `.tad/hooks/lib/gate3-check.sh` decides itself whether a matter is a bug fix and then fails it when the run verdict's `## Bug evidence` lacks a passing before and after row; reruns may be `not-run` with a reason, which goes to Gate 4. Marks on a handoff: a `*bug` `## Reproduction` section, a `- **Bug fix**:` line in the Epic's `## Requirement`, or a `bug_repro:` line in the completion report. On the simple tier the run reviewer passes the task's address `.tad/evidence/journal/conductor-simple-<date>.md:<n>` as the handoff, n being the line number of the task's `request:` line (Cora names it in the dispatch); the script reads that one line and checks no AC table there, and the `bug_fix:` field on that line (or a `bug_repro:` line in the completion report) marks the task; a journal passed without `:<n>`, or a line n that is not a `request:` line, fails. Unmarked handoff and Epic matters print and exit exactly as before; an unmarked simple task prints one `SIMPLE task` line and exits 0. The run prompts in `.tad/templates/review-contract.md` §5, `.agents/skills/cora/references/conductor-protocol.md` step_Y6 and `.agents/skills/cora/SKILL.md` name the address. Tests in `.tad/tests/gate3-check-fixture.sh`.
- **Corrections to the 4.0.12 note** The 4.0.12 release note is unchanged; its corrections are in `docs/releases/v4.0.13-release.md` (section "Corrections to the 4.0.12 note").
### Known

- The three pack-meta P1 findings of the 4.0.12 review stay open; the `ac2.12` sequence of `.tad/tests/installer-data-safety-fixture.sh` stays red as carried; `ci/tad-tests.yml` is still held.

## [4.0.12] - 2026-11-17

Patch release: the framework changes made on two machines since the previous release (the Mac and a second machine), shipped as the public base plus an allow-list of framework files. Working notes and process records are not part of this release.

### Fixed

- (Mac, EPIC-20261116-pack-meta-read-guards) `tad.sh` pack-meta reads: a 0-byte `.tad-pack-meta.yaml`, or one without `sync_policy` or `baseline_source`, no longer aborts an install or an upgrade. A `PACK-META-EMPTY` pre-check names 0-byte metas before the backup is taken; `--fork-pack` refuses a meta without `sync_policy` (exit 1, nothing changed); `--list-packs` and `--unfork-pack` no longer abort. New installer cases `pm.empty`, `pm.nopolicy`, `pm.nobaseline` and `pm.maint` in `.tad/tests/installer-data-safety-fixture.sh`.

### Added

- (Mac, EPIC-20261109-report-upgrades) The README install line no longer needs `--platform`, and the README has a "First thing: a real run" section. Pack counts come from the registry through `.tad/scripts/pack-counts.sh` and `.tad/scripts/pack-categories.tsv` (`.tad/tests/pack-counts-fixture.sh`).
- (Mac) `bash .tad/tests/run-all.sh --no-git` runs the no-git subset; `.tad/scripts/check-path-refs.mjs` walks the tree without git (`.tad/tests/check-path-refs-nogit-fixture.sh`), with its allow-list in `.tad/scripts/path-refs-allowlist.txt`.
- (Mac) Handoff template §8.7 failure paths with gate checks, `.tad/templates/review-contract.md` and `.tad/tests/failure-path-fixture.sh`; §8.8 research truth check; `cora-check.sh judge-first` with `rubric_ac:`, and `cora-check.sh rounds` (`.tad/hooks/lib/cora-check.sh`, `.tad/tests/cora-check-judge-rounds-fixture.sh`).
- (Mac) `.tad/scripts/harness-precheck.sh` and `.tad/scripts/tad-tmp.sh` (temporary copies named per dispatch and removed by name), with `.tad/tests/harness-precheck-fixture.sh` and `.tad/tests/tad-tmp-fixture.sh`.
- (second machine) The `design-foundation` pack: `.agents/skills/design-foundation/` with design tokens and `.agents/skills/design-foundation/tools/check-token-parity.sh`; listed in `AGENTS.md`, not in `.tad/capability-packs/pack-registry.yaml`. Web UI design template and brand-token changes (`.agents/skills/web-ui-design/references/brand-tokens.md`), `.tad/templates/design-tokens-template.md`, and a web-frontend example.
- (second machine) `.tad/hooks/lib/component-health-check.sh` (its project-owned baseline file is not shipped; each project makes its own); `.tad/tests/intent-route-test.sh` with `.tad/tests/fixtures/intent-route-samples.json`, wired into `.tad/tests/run-all.sh`.

### Changed

- (Mac) Installer snapshot keep rule; environment-sanitising blocks; Cora, Blake and gate skill and protocol text (`.agents/skills/cora/references/conductor-protocol.md`, `.agents/skills/gate/SKILL.md`).
- (second machine) Hook-timeout consistency across `.tad/hooks/lib/hook-timeout-test.sh`, `.codex/hooks.json` and `.cursor/hooks.json`; version-sweep gaps closed in `.tad/hooks/lib/release-verify.sh` with `.agents/skills/release-runbook/references/publish-ops.md`; `.tad/hooks/startup-health.sh`; step-gate checker lens naming and conductor-protocol text; sign-off layer text.

### Not in this release

- Working notes and process records (`docs/pm/`, `.tad/active/` and other project-owned directories) keep their public copies; thirteen moves of working notes into the archive are not shipped as deletions; project-knowledge pattern updates stay out; two files outside both sources (a CI workflow file and a review benchmark record) are held. See the release note.

### Known

- Shipped unfinished, as they are: the skill-availability chain; the row-4 self-test chain (`.tad/tests/self-test.sh`, frozen); the session-state split (design only, no code).

## [4.0.11] - 2026-11-04

Installer diagnostics patch (EPIC-20261102-v4011-failure-naming).

### Added

- Failed framework writes are named: `INSTALL-WRITE-FAILED step=<step> file=<path> reason=<system text>` before the rollback; other exits print `INSTALL-EXIT ... reason=not captured`.
- A stage that failed verification or the swap is kept in the rollback snapshot (`KEPT-STAGE:`).
- The rollback ends with `PROJECT-STATE`, `ACTION-NEEDED`, `RECOVER-FROM`, built from a read-only audit of the restore.

### Fixed

- Recovery copies that existed before the run no longer make a fully restored project `partial`; snapshot-entry failures count in `failed=`; `MANUAL-RECOVERY` prints only when action is needed.
- A rollback whose snapshot never completed no longer deletes project files.
- `aw.*` installer cases are version-independent real upgrades and run by name in `run-all.sh`.
- Six entries that were red on 4.0.10 (`check-path-refs`, `installer-data-safety-fixture` `ac2.8` and `fx.k`, `backup-lifecycle-fixture:caps`, `tad-update-fixture:post-update` and `release-gates`) were stale tests or stale references. Five are fixed in the tests and pass by name. `release-gates` can only pass at release time, so `run-all.sh` runs it only with `TAD_TEST_RELEASE=1`; its gate 2 now accepts the version check's patch advisory when a triage record exists, as the release protocol does. On the release tree the full run had every other entry green, and `release-gates` passed when rerun after that fix. Three stale tests stay excluded and named by `run-all.sh`: `gate-exercise`, `yolo-recovery.test`, `yolo-round.test`. Details in `docs/releases/v4.0.11-release.md`.
- `bash .tad/tests/run-all.sh --quick` (about 20 minutes) runs the default entries plus a subset of installer cases for the write and rollback paths, `tad-update-fixture:states` and the backup retention case; every entry prints its time.

### Known

- The cause of the 4.0.10 downstream failures is not yet known. Open: `TICKET-20261102-migrate-rescue-atomicity`, `TICKET-20261102-hooks-json-rollback-gap`.

## [4.0.10] - 2026-11-01

Hotfix release (EPIC-20261101-v4010-hotfix, from TICKET-20261101-installer-atomicity-rollback): two downstream upgrades to 4.0.9 were damaged by the installer's non-atomic writes and a rollback that restored nothing. This release fixes the write path, the rollback and the version stamp, and adds the injected-failure regression cases that prove them. Two named exclusions are recorded in the Epic and unchanged here: the migrate-path user-data rescue copies and one rollback coverage gap (`.codex/hooks.json`) are follow-up tickets.

### Fixed

- **Framework writes are atomic.** Every framework-surface write in the installer now stages in the same directory, byte-compares against the source, and renames into place; a write failure at any point leaves the previous file intact instead of truncated or half-copied. The project-knowledge seed copies are converted too, and the fresh-install seed copy no longer overwrites a project-owned README (it creates only when missing, like the upgrade and migrate branches already did).
- **Rollback restores, verifies and reports honestly.** Rollback no longer stops at the first failed restore: it works through the whole set, byte-verifies each restored file, and ends with a `ROLLBACK-RESULT:` line (full / partial / none with counts). When the result is not full it prints a MANUAL-RECOVERY block naming the durable backup under `~/.tad-backups` — never a consumed or partial copy presented as complete.
- **The version stamp is written last.** `version.txt` is stamped only after every surface verifies, so a failed install or upgrade never leaves the version face ahead of the files; any write error stops the run at the first failing point instead of running on and rolling back.
- **Pack-meta generation no longer aborts installs on projects with their own skill directories.** A source-existence guard skips (with a named log line) skill directories that have no upstream counterpart, instead of failing the whole install — and instead of writing the header-only meta file the old error suppression used to produce.

### Added

- **Installer data-safety regression cases aw.1–aw.4 plus aw.2b** in `.tad/tests/installer-data-safety-fixture.sh`: injected write failures (a `cp` shim armed only inside the target tree, with per-phase witness logging) assert that originals stay intact, that rollback restores and accounts for every entry — including when the first manifest entry is the one that fails — and that the version face never advances on a failed run. The cases are wired into publish-protocol step3f as the required installer-atomic transcript.

## [4.0.9] - 2026-11-01

Basket patch release: one five-phase Epic (EPIC-20261031-v409-basket, every Gate 4 verdict CONDITIONAL with p0 = 0) plus the release-run items its tickets registered.

### Added

- **Live-state three-check gate on the surplus scan surface.** Before a scanned candidate may be ranked, its reader report must carry a live-state source status, a human-prerequisite status, and on-disk cited paths; any check that cannot be established demotes the candidate to needs-human with the reason named. Narrative text can no longer drop a candidate ahead of the field layer — it is recorded as a signal field only (`stale_text_signal`).
- **Refresh diff alarms.** Each new surplus plan is diffed item-by-item against the previous one; eligibility flips are named in a dedicated alarm section instead of changing silently.
- **Scan replay set.** A 12-row replay corpus (the AC8 seven-row set plus the three recorded scan failure shapes and two positive controls) re-runs the classification block verbatim with a hash anchor; any drift in the block fails closed.
- **Second observable surface rule.** Probe-class mechanisms must expose a machine-readable product surface (fields or report files), not only log output — landed as a gate-design rule with this release's scan sidecar and replay report as its first instances.

### Changed

- **Pack fleet triaged on discriminative evidence.** All 26 registered capability packs were re-verified against tightened fixtures: 22 hold `verified-discriminative`, 2 are `no-discriminative-power` pending fixture rebuilds, 1 sits under observation, 1 was deregistered (file retained). Two June-era "no delta" verdicts were overturned as loose-fixture artifacts.
- **Criteria-form repairs.** Expected-evidence wording now distinguishes output-form from locator-form premises; checker output vocabularies are reconciled against the literal strings criteria cite before delivery; counting criteria must pin their counting surface.
- **Small-fix batch.** The surplus workflow declares its runtime requirements up front and probes them at zero cost before any agent starts; the workflow survives harnesses without the newer globals; long evidence files are written in verified segments.

## [4.0.8] - 2026-10-28

Measurement-and-reliability patch release. One Epic (EPIC-20261027-r4-batch, five phases, every Gate 4 verdict CONDITIONAL with p0 = 0) plus the three tickets its distillation filed, executed the same day: the measurement layer (judge cases, incident fields, tiering cross-checks), the code-metrics accounting form on the Gate 3 evidence surface, the adopted 甲/乙 items, and the gate3-check.sh false-negative fix.

### Added

- **Judge-case set v1 (provisional).** `.tad/eval/judge-cases/` holds recorded failure cases and controls for replaying a judge (criteria, prompt or model) change against known outcomes: 2 failure cases, 2 controls at v1 (three seed cases removed as unfit). The first replay through this channel caught 0/2 with false-alarm 0/2, and a standing caveat (P1-4) is on record: scores from a replay this size are a smoke signal, not a measurement, and any citation of them must carry that qualification.
- **Should-have-blocked layer.** Incident records gain a field naming the layer that should have caught the escape (Gate, check, or review), so escape analysis accumulates by layer instead of by anecdote.
- **Sample production line and criteria pre-declaration.** Replay and evaluation work now pre-declares its criteria and assertion layers before running, and evidence claims carry a strength label (`recomputed` / `disk-read` / `reported`, with the negative-evidence labels beside them).
- **State-surface trust marks and standing AC dry-run.** State surfaces mark which of their statements are disk-verified; an AC dry-run is a standing step when a handoff is authored, not an improvisation at the gate.
- **Standing routing verification （借4, limited form).** `.tad/brain-index.md` routing is now verified on a standing basis against a frozen question set: first round Recall@3 8/8 (every expected entry ranked first), false alarms 0/5, against a pre-registered pass line of ≥6/8 and ≤3.
- **Two fail-closed hard forms (F-S2).** Where a checker meets a malformed date cell or a broken anchor it now stops loudly (a BLOCK line with exit 1; an ERROR with exit 2) instead of passing over the row.

### Changed

- **Code metrics, accounting only (Phase 3).** Two 0BSD tools (crapper, mutator; six-language closed enumeration: Clojure, Java, Go, TypeScript, Rust, Python) are wired to record — never to judge — on the Gate 3 evidence surface. No endorsed thresholds, not a criterion; the dryer tool was excluded. The canonical checklist gained exactly one line. No pilot site has been selected yet.
- **Adopted 甲/乙 items (Phase 4).** Empty-veto handling （甲1), the change-of-person continuation brief （甲3), decision narrowing （甲4), and 乙1–乙4 landed as designed; 甲2 was judged and not stood up. The second judge-case replay produced one false alarm (1/2), judged at Gate 4 as reviewer over-application; the case carries a known-gap note (CTL-01) in the set's INDEX.
- **Tiering rule lives where it is used (T-2).** The tiering suggestion rule's executable text moved into the handoff-creation protocol; the tiering log's header keeps the accounting format and points back (the protocol wins on conflict). A standing self-check sentence in the same protocol requires any chain whose write set or step order hits the replay-trigger class to name its replay step, freeze, isolation and reading rules up front — three chains in the R4 batch imported that obligation three different ways, one of them at the Gate 3 door.

### Fixed

- **gate3-check.sh systematic false negatives (T-1).** The checker reported missing evidence on complete review files four times in one batch. Six location/normalisation fixes, classification semantics untouched: a dispatch header before the front matter is tolerated (dispatch keys and blank lines only, at most 4 lines, a key line required); the AC table is also found in its Form B header shape; verdict column names `结果`/`证据` are recognised; a list-form Real paths section is harvested into rows (a missing status marker stays UNEXPLAINED, never a silent pass); a conditional-row id suffix is split as the author pre-signalled; status cells wrapped in `**…**` are normalised — the last one had hidden two real FAIL rows. Regression: the batch's run files now settle line by line (three pairs exit 0), six deliberate-deletion negative controls all fail loudly, and a legacy `---`-first pair's output is byte-identical to before. The pre-fix script is kept beside it as `gate3-check.sh.bak-20261028-t1`.
- **Framework text pack (T-3).** The tiering log header defines its `corr` and `review` row types (the forms already in use); a pointer addendum beside a falsified path claim in the Phase 1 design names the real surface; a note in the canonical checklist separates the two senses of "pilot" (code-metrics pilot list vs Gate 2 pilot unit); the Gate 3 section head count is corrected 9 → 10 items and synced to the gate SKILL (entry-set drift check empty); the acceptance guide §10 names the delivery record's carrier (the verify-output citation row in the delivering chain's completion report Evidence section).

### Known gaps

- The judge-case set is v1 provisional: 2 failure cases is a floor form, and replay results through it carry the P1-4 qualification above (first replay caught 0/2).
- One named residual in the checker: the Phase 5 pair still exits 1 with exactly one explained line, `UNEXPLAINED AC19 条件行` — a self-invented conditional-row status (`不触发`) that no current text defines. The classification layer was deliberately not bent for it; the path out is a conditional-row form in the review contract first, the checker following the text.
- Code-metrics pilot: the six-language list, licences and command forms are on disk; no pilot site has been chosen (the user's / project seats' call).
- T-1b is filed, not executed: a Gate 2 mechanical line (handoff first line `---` with `dispatch_id` inside the front matter; §9.1 in Form A) so new contracts converge at production time instead of relying on the checker's tolerance, which stays for in-field files only.
- The D9 candidate worktree (`.worktrees/tad-yolo2-candidate`) has a ruling on record (archive-compress, 2026-10-28) but is not executed: it waits for the cloud-sync thaw or a specific approval, and stays frozen until then. It is not part of the release tree.

## [4.0.7] - 2026-10-24

Minor-feature patch release. Two Epics: the one-sentence TAD update with its backup lifecycle (EPIC-20261022-tad-update-flow, 16 commits f794fbe4..c27a4625) and Cora owning route and spend (EPIC-20261023-cora-route-judgement), plus two follow-up fixes to the Cora skill (paid run, Down 1 lead-in).

### Added

- **Backup lifecycle (EPIC-20261022-tad-update-flow, Phase 3).** A release-file ledger (`.tad/provenance/framework-released.tsv`, regenerated by `.tad/scripts/gen-framework-provenance.sh`, gate `release-verify.sh framework-provenance`) records the git blob id of every file TAD ever released or generated. `.tad/scripts/tad-backups.sh` classifies backed-up files against it (released, TAD report, regenerated, still in the project, a released TAD file the project edited, or differs), moves old backups to a holding area (`~/.tad-backups/<project>/holding/`, nothing is deleted by a cap), and clears held items only on a listed yes, re-measuring each held item from its files at the moment of deletion (anything changed since the list is kept): the next update's check screen shows `Will clear: <n> held backups (<size>)` and the one yes clears them after the update succeeds; "清掉" clears on demand; every deletion is one line in `holding/deletions.log`.
- **Salvage.** "看备份" lists the TAD files the project edited; each diff is written to a local file the human opens himself (no file content is printed), and one yes absorbs a file into `.tad/project-knowledge/salvage/`. Never into `AGENTS.md`.
- **Caps.** `.tad-backup/` keeps the two newest target versions, `AGENTS.md.pre-tad.*` the newest two, the retention victims of the backup root and the pre-4.0.5 legacy group's backups are held instead of deleted.
- **Project files.** The update report says `Project files: unchanged (<n> existing files checked)` over every file except `.git/` and `node_modules/`; a changed file outside TAD's areas is named, added files are listed, and the project's own edits inside TAD files are listed with a pointer to the backup copy.

### Changed

- **One-sentence TAD update (EPIC-20261022-tad-update-flow, Phase 1).** `/tad-update`, the OpenCode command and Cora ("升级 TAD") run the same two lines: `/bin/bash .tad/scripts/tad-update.sh --check`, then the printed `To apply:` line `/bin/bash .tad/scripts/tad-update.sh --yes --platform <platforms>`. One confirmed run updates every platform in the list; `--platform a,b` is accepted by the installer and the helper. The installer pins `/bin/bash` for every nested bash level at entry (a Homebrew bash 5.3 exits 139 in the migration engine).
- **Changed-only backup.** After a successful run the backup holds only the pre-run bytes of the files the update changed or removed, over the TAD framework files and these surface roots: `.agents/skills`, `.claude/skills`, `.claude/agents`, `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, `.codex/hooks.json`, `.opencode/commands/tad-update.md`, `.opencode/plugins/tad-hooks.ts`, `.cursor/hooks.json`, plus `.claude/commands`, `.claude/workflows` and `.tad/brain-index.md` (every other existing file is checked before and after, see "Project files" below); if that cannot be built completely the full copy stays and the report says why.
- **Update report.** Printed at the end of a run and saved as `update-report.tsv` in the backup: versions, platforms, skill entries, process files (`.tad/` zero-touch dirs, `NEXT.md`, `PROJECT_CONTEXT.md`) unchanged or each path added/changed/removed, backup size, and which roots the change list covers.
- **File ownership.** `AGENTS.md` has a "File Ownership (TAD vs project)" section. An `AGENTS.md` that matches a copy TAD ever released is replaced without a `.pre-tad` copy; one with other text is kept as `AGENTS.md.pre-tad.<time>` and named on the report. The three projected files (OpenCode command, OpenCode plugin, Cursor hooks) are replaced when they match any released copy.
- **After this update (Phase 2).** The installer's report ends with a block saying which instruction files and update skills to re-read now, how many other skills changed, which harness needs a new session (from the measured table `.tad/runtime-compat/live-reload.tsv`; `unknown` when it cannot know, `not measured` for Codex) and the bold leads of the release's CHANGELOG bullets. New `update-report.tsv` keys: `reread`, `new_session`, `new_session_not_measured`, `what_changed`. The three command texts act on the block and relay it without asking follow-ups.
- **Update reminder.** At session start, at most one line per project per day when a newer TAD exists; one network call per day per user, bounded to about 2.3 s, off with `.tad/active/update-reminder.off`. It never starts an update. Reach per harness is stated in `AGENTS.md` and `docs/MULTI-PLATFORM.md`.
- **Final paths only, no colour when piped.** The apply log no longer prints a backup path the run later removes (the final `Backup:`, `Change list:` and `Report file:` lines carry the paths), and colour codes are off when stdout is not a terminal or `NO_COLOR` is set.
- **First hop.** A project on 4.0.6 or earlier updates with its old helper and skill (PATH `bash`, one `--platform codex`); the new installer re-executes itself under `/bin/bash`. Full Claude Code refresh and "升级 TAD" to Cora start from the next update.

- **Cora owns route and spend (EPIC-20261023-cora-route-judgement).** `.agents/skills/cora/SKILL.md` section "Route and spend: result first": the result he asked for is the goal; tier, depth, path changes and spend are Cora's call, recorded in one line. Fixed floor (independent check before done, carried serious problems, stop list). The estimate is a guide: twice it is Cora's own re-route checkpoint, three times the estimate he last saw is a stop. Down 1 to 3 and Up 4 to 8 act only on a signal on disk. A premise's condition (c) is judged by class and checked by the consistency lens. One end line per matter: `Route: ... | Spend: ... | Why: ...`.
- **Paid run means billed separately.** A paid run needing his confirmation is one billed separately in real money (an API key, a paid service, a metered external account). Model sessions under his subscription plans (Claude Code, Cursor, OpenCode, Codex) are ordinary work under Cora's judgement, named in the plan and the end line (`; plan sessions: <what>`). Human ruling 2026-10-24.
- **Down 1 lead-in.** The trigger list now reads "no Down 2 on a no-patch trigger", so Down 1's own recorded case (a Gate 2 round whose open P0s name only test, fixture or harness files) holds.

### Known gaps (open P1s from the Epics' gate reports)

- Update flow: absorbing an edited TAD file copies any secret it contains into `.tad/project-knowledge/salvage/` (per-item yes, diff seen locally first); `released` rows of a held item are bound by the stored digest only; `classify` echoes its path arguments raw (not on any relayed flow); the `.tad/brain-index.md` minute stamp shows as a changed TAD path on every update; the first check screen does not say how many backup files will move; "看备份" does not see an edit in an older in-project backup; the same-yes clear on the next upgrade's check screen ran only in fixtures; node 24.7.0 segfaults intermittently in `tad-install-fixture` (pre-existing); Codex not measured, Cursor and OpenCode live behaviour measured once each.
- Cora route judgement: Up 7 (a carried P1 on a deletion, security or data path gets one hardening rework) has no scope and raises spend; the acceptance message lists every `decided:` line with no cap or order; a decided narrowing of what a report promises may touch the Requirement text (the skill does not say who may edit it); stop reason 2 does not itself name a missing reviewer; the dispatch count undercounts retries and files without the header. No live Cora matter has run the new rules yet.

### First upgrade into 4.0.7

A project on 4.0.6 or earlier updates with its old `/tad-update` and its old helper (one confirmed run, PATH `bash`). The new installer re-executes itself under `/bin/bash`. The full flow (one sentence "升级 TAD", changed-only backup, report, reminder, backup lifecycle) starts from the next update after that.

## [4.0.6] - 2026-10-21

Patch release. Cora and the design loop, fixed from real use in three projects (EPIC-20261021-cora-loop-fixes, commits 1aa6db58, fbd8d749, 18d15b99, 9db6a6ef). No installer change.

### What changed

- **Design loop rules (Phase 1).** Look first before designing; a design step asks for decisions, not code; no rule-on-rule fixes; a convergence stop so a patch chain ends in a re-plan instead of running on. The Gate 2 re-plan rules are scoped off the shared design-fix step.
- **Clarification playback check (Phase 2).** Cora checks the one-line-per-block playback before the human confirms it.
- **Disk-based dispatch count.** `cora-check.sh dispatches` counts dispatches from the files on disk, so the guard no longer depends on Cora's own tally.
- **Why not me.** Cora states why a piece of work is not hers or the subagent's before handing it to the human, so work is not pushed onto the human by default.
- **Gate 4 record.** One Gate 4 report shape across all copies; `cora-check.sh gate4-record` checks it.
- **Resume from disk.** Cora resumes an Epic from what is on disk, not from memory of the conversation.

### Upgrading

Run `bash tad.sh --platform claude-code` (or `codex|opencode|cursor`) from your project, or the installer from a checkout with `--source`. `4.0.5-to-4.0.6.yaml` removes and renames nothing.

### Known gaps (open P1s from the Epic's gate reports)

- Look-first has no path when a subagent cannot see the human's browser (partly covered by Why not me).
- `repeat_class_p0` and `enumerate_p0` rest on reviewer judgment; a single local defect forces a re-plan.
- Resume's `cora-check.sh dispatches` exits 2 on Epics whose Budget has no `estimate <N>`, with no fallback sentence.
- `gate4-record` and the playback check accept filler content; the disk dispatch count is a floor when files are overwritten.
- `AGENTS.md` "How a piece of work goes" still says the tier comes after playback; the release-check rows cannot pass in a clone (untracked TICKET, gitignored session-state).
- On macOS with Homebrew bash 5.3.x first on PATH, the installer can occasionally exit 139 (a crash inside that bash's locale reset, not in TAD). Nothing is half-installed. Run the same command again, or use `/bin/bash tad.sh` (or pipe to `/bin/bash -s --` instead of `bash -s --`).
- The first live Cora run on a downstream project after release is the real test of the new rules.

## [4.0.5] - 2026-10-20

Patch release. Installer fixes only, found when a downstream project (买卖) was upgraded from 4.0.3 to 4.0.4. No change to Cora, Alex, Blake, the gates or the reviewer rules. Change: `tad.sh`, its fixture, one shipped script line and three protocol lines (EPIC-20261020-installer-fixes, commits 8528b948 and 951e71e3).

### What changed

- **Post-install skill-link check.** After an install or update the installer looks at every entry under `.claude/skills/` and `.agents/skills/` (except `_archived*`) and reports each one that does not resolve to a regular `SKILL.md` (broken link, not a directory, no `SKILL.md`). It only reports; it never fails the run and never deletes. It runs after the stale-link prune, so links removed a moment earlier are not listed.
- **Accurate backup folder names and a per-file manifest.** The in-project backup folder now names the real versions (`<from>-to-<to>`); a 4.0.3 to 4.0.4 run used to write removed files into `.tad-backup/4.0.3-to-4.0.3/`. The deprecation backup uses `<from>-to-<to>-deprecations`, so it cannot collide with the migration backup. Each backup carries `changes.tsv`, one row per file the installer added, changed or removed, taken from a snapshot of the write surface before and after the run, and a `removed.txt` list for removals.
- **Retention keeps the last pre-upgrade backup.** A group of backups is trimmed to the newest 2 complete backups plus the newest complete backup whose version differs from the newest one's (at most 3 survive). Repeated same-version `--force` runs can no longer delete the only backup taken before a version change (the 4.0.3 framework backup in the 买卖 project was lost to three such runs).
- **Readable backup directory for non-ASCII project names.** The home-level backup directory for a project whose folder name has non-ASCII characters is now `<readable name>-<8-character hash of the project path>` instead of a run of underscores, so projects stay told apart. If an older all-underscore group of the same project exists, it is mentioned in a read-only notice and left alone.
- **Rulings file is optional.** Three shipped protocol lines referred to `.tad/project-knowledge/rulings/human-rulings.md`, which new and old projects do not have. They now say "if it exists". The installer does not create the file.
- **Dangling path fixed.** A citation in `.tad/project-knowledge/principles.md` still pointed at an Epic file that had been archived; it now points at `.tad/archive/epics/`.

### Upgrading

Run `bash tad.sh --platform claude-code` (or `codex|opencode|cursor`) from your project, or the installer from a checkout with `--source`. `4.0.4-to-4.0.5.yaml` removes and renames nothing. Backups from earlier versions keep their old folder names and have no `changes.tsv`.

### Known limits

- The full test suite was not re-run on a machine with free disk space (the build machine had about 1 GB free and an earlier run was killed with exit 139); the new fixture cases and the real-run checks on one throwaway project passed. Linux was not exercised.
- Installer fixes only; the 4.0.4 limits (protocol not yet observed in a real session, browser-driven Gate 4 not exercised) still apply.

## [4.0.4] - 2026-10-19

Patch release. Cora now clarifies a request by breaking it into blocks, and every review path uses at least two reviewers with different lenses. The gates have written conditions, the builder never signs Gate 3, and Gate 4 is an AI real run. The Full Layer 2 review brakes accepted on 2026-10-18 are merged in as limits inside the new review rules. The lighter Cora flow shipped in 4.0.3 is not repeated here.

### What changed

- **Cora clarifies by decomposition.** She does not announce a problem type. She splits the request into blocks and asks only the blocks that are still unclear, one block at a time. Each block gets at most 4 questions. Each question has concrete options with a recommended one marked, and "other". Cora gives her own professional view and its reason before the options. If you hand a question back ("what do you suggest"), she answers with her recommendation instead of asking again. When you say "just do it", she plays the requirement back one line per block, in your words, and you confirm before work starts. The result goes in the Epic's requirement section (simple tier: the journal line), with the Q to A log and the assumptions. Common request types have small decomposition tables (`cora/references/decomposition-tables.md`, method in `cora/references/requirement-clarification.md`). If the requirement turns out wrong mid-run, she stops and re-asks only that block.
- **`/alex` uses the same method.** Direct `/alex` follows the same clarification rules as Cora. The old Socratic inquiry protocol (`alex/references/socratic-inquiry-protocol.md`) and the `tad-elicit` skill are removed, along with `.tad/tasks/requirement-elicitation.md` and `.tad/templates/elicitation-methods.md`.
- **One reviewer contract, two or more lenses everywhere.** `.tad/templates/review-contract.md` is loaded by every review, verification and acceptance dispatch. It sets the header and its self-consistency rule, what a finding must contain (location, scenario, what it blocks, what was checked, kind, origin), the P0 rule, and that an empty review is allowed with no minimum number of findings. Every review stage on every path (Cora tiers, direct `/alex`, `/blake`, express handoffs, `*bug`) uses at least two reviewers with different lenses; the old task_type tiers and the express single-reviewer exception are retired. The simple tier uses two light reviewers (consistency and run). Gate 2 uses a consistency lens plus a risk lens chosen by the change (security, data, money, user-visible UI, platform, domain), or a `fit` lens when none applies. Only a P0, FAIL or PARTIAL blocks; a P1 is carried and listed to the human. Rounds converge rather than run to a fixed cap: round 3 with an open P0 stops reviewing and looks upstream at the premise.
- **Gate 1 has conditions.** What the human gets and does not want. A done/not-done check for every deliverable. The decisions for the human, the premise and the size, and an estimate. `.tad/hooks/lib/gate1-format-check.sh` checks the format and rejects placeholders. The content is confirmed by the human (the per-block playback) and by an Alex subagent that confirms it can design from it.
- **Gate 3: reviewers re-run, the script only checks evidence, the builder never signs.** Gate 3 has one run reviewer and one consistency reviewer on the diff, plus a domain reviewer when security, data or money is hit. The run reviewer re-runs every acceptance command and every real path by hand in one throwaway copy of the project, reading each command first, and writes the verdict. `.tad/hooks/lib/gate3-check.sh` executes nothing from the handoff: it checks that every AC row and real path is accounted for (run, or not-run with a reason) through one status classifier. Scripted execution of handoff commands was dropped by the human after three review rounds found escapes through a deny list, an allowlist and an OS sandbox in turn.
- **Gate 4 is an AI real run.** An Alex subagent that took no part runs, from the user's side, what the user will do with the result (a real run, or driving a browser, with screenshots or run logs as evidence) and judges it against the requirement. No human is added to acceptance. Only what AI cannot do (a real device, a payment, the human's own account login) goes to the human, with the reason. The human receives the verdict plus 3 to 5 lines of evidence.
- **Full Layer 2 review brakes, merged** (`TASK-20261017-FULL-LAYER2-REVIEW-BRAKES`, accepted 2026-10-18). Kept as limits inside the review contract's round rule: the round count includes R1, is persisted before dispatch, and is never reset by recovery, compact, `*ralph-reset` or a new task ID (only a re-plan restarts it); no round 4 without a re-plan; a standing `BLOCKED_RISK` veto for unresolved serious out-of-scope risk, checked before dispatch, after every report and before completion; `ESCALATED_TO_ALEX`, `BLOCKED_STATE`, `BLOCKED_RISK`, `ABORTED` and `NOT_RUN` are never clean completion, and Gate 3/4 refuse them; a finding keeps its original severity and is closed only when a reviewer of that lens (never the builder) recognizes it as fixed, pre-existing or dismissed with proof. The brakes' Group 0/1/2 reviewer chain, its pass criteria (P1=0, P2≤10, 70% coverage), and Gate 4 human approval were superseded by the rules above.
- **Escape log.** Every defect found after acceptance gets one line, "found by whom / which gate should have caught it" (`.tad/templates/escape-log.md`), so the flow is adjusted from real escapes.
- The Epic and handoff templates, `completion-report`, the gate skill, Blake's own review, Ralph Loop docs and Alex's dispatch mode say the same thing as the Cora skill.

### Upgrading

Run `bash tad.sh --platform claude-code` (or `codex|opencode|cursor`) from your project, or the installer from a checkout with `--source`. `4.0.3-to-4.0.4.yaml` deletes the retired files when they are unmodified: `.agents/skills/tad-elicit/SKILL.md`, `.agents/skills/alex/references/socratic-inquiry-protocol.md`, `.tad/tasks/requirement-elicitation.md`, `.tad/templates/elicitation-methods.md` (a locally edited copy is kept and reported). Existing Epics keep working. New Epics use the requirement section from the new template.

### Known limits

- Not used in a real session yet. The new clarification method, the reviewer lenses and the Gate 4 real run were reviewed and gated as protocol, but no fresh Cora session has been observed running them. Browser-driven Gate 4 was not exercised. Linux was not exercised.
- The merged brakes were reconciled by text; no Layer 2 run has exercised the merged rules yet. `.tad/ralph-config/loop-config.yaml` still carries the older `priority_groups` block (spec-compliance, code-reviewer, test-runner); the skill and the review contract are the authority.
- An update from 4.0.3 may leave an empty `.agents/skills/tad-elicit/` directory, and on Claude Code a `.claude/skills/tad-elicit` entry pointing at it; this was not checked on a real update (the pre-tag check is a fresh install).
- Release rule recorded by the human (2026-10-16): before the tag, the release archive shape (`git archive` of the release commit) was installed end to end into one throwaway project (see the release note). One real download install from GitHub right after the tag is still open at release time.
- Known assumption: after Cora began marking a recommended option, the human chose it 10 of 10 times, which may be anchoring. This is watched in normal use, not changed.

### Layer 2 review brakes: acceptance record (from 2026-10-18)

- Gate 4 verdict `PASS_WITH_APPROVED_KNOWN_DEVIATION`; GM 14:35 approved `*accept` and archive. Handoff and completion in `.tad/archive/handoffs/` (handoff `0466d98191bf808b684f8777fab2daae5763f74f7b592f213ce8451ca9cf8dd4`, completion `ef81f41b998b442f80bc7b34632a71527352c754fa4278a2fb56fad00b41f81c`); Gate 4 report `.tad/evidence/acceptance-tests/TASK-20261017-FULL-LAYER2-REVIEW-BRAKES/gate4-acceptance-report.md`.
- Approved deviations: GLOBAL_TIMEOUT exception for that run only (GM 07:25 ET, about 8h VM pause, `started_at` not reset); F1 one-time extra write, Blake skill directory only, exact pending patch (GM 12:27 ET); AC-07/AC-08 single-path exemptions, that task only (GM 12:54, 12:59); `now.md` at 11:17 treated as unrecoverable (GM 12:59); frozen prompts passed by reading the frozen file, sha256 checked (GM 14:04); AC-08 E1 failed-path list exactly `.tad/evidence/pm/last-cursor.POINTER.md` and `.tad/evidence/traces/2026-10-18.jsonl`, raw exit 1 kept (GM 14:06 G).
- Not approved: R2 chat-card stamps `chat_sent: relayed` with `PM_CHAT_RELAY_OK=1` (GM 14:04).
- Backlog: AC-08 baseline design knife, named by GM, not opened (the ignored-byte baseline is broken by ordinary PM, wrapper and trace writes, and the script stops at the first mismatch).

## [4.0.3] - 2026-10-16

Patch release. v4.0.2's download install and update refused the release archive; this release fixes that, and carries a lighter Cora flow.

### What changed

- **Download install/update works again.** v4.0.2's tag archive contained the source repo's `.claude/skills/<name>` links, whose targets use `../`; the tar-slip guard in `tad.sh` (`validate_tar_members`) rejects any link target with `..`, so every download install or update of v4.0.2 refused the archive. `.gitattributes` now marks `/.claude` `export-ignore`, so the links stay in the source repo's working tree but not in `git archive` or GitHub's tag tarball. The tar-slip guard is unchanged. `release-verify.sh` gains an `archive-links` mode (a commit or a tarball) that blocks a release whose archive carries an escaping link; the release runbook runs it before the tag.
- **Cora lighter flow (protocol changes, not measured).** For the simple tier and for a handoff whose Risk is reversible, Cora states tier, plan, estimate and depth and starts in the same turn; the human's "wait" or "no" stops it, and an Epic's "continue", a one-way handoff, push, tag, publish, delete, credentials and spending still wait for his answer. She puts the tier's steps in the task list. When a re-plan follows failed fixes she writes a premise file, and empirical P0s are settled by a Blake spike before a design fix. A P0 must state a failure scenario and what it blocks. An Epic carries a `**Depth**:` line with its Risk. The Budget is an estimate: passing it is reported, not a stop, until twice the estimate or money is involved.

### Upgrading

Do not fetch 4.0.2 by download: its archive is refused. Update straight to 4.0.3 (`bash tad.sh --platform claude-code|codex|opencode|cursor`), or run the installer from a checkout with `--source`. There are no file deletes or renames (`4.0.2-to-4.0.3.yaml` is an empty hop that keeps the engine chain unbroken).

### Known limits

- The lighter Cora flow is a protocol change that was reviewed and gated; its effect on a fresh Cora session was not measured.
- The download path was proved on an archive built with `git archive` (which honours `export-ignore`); a real download install from GitHub after the tag is still open at release time.
- GNU `cp` behaviour from 4.0.2 was tested through a PATH shim, not on a real GNU host.

## [4.0.2] - 2026-10-16

Patch release. Cora triages every request before acting, the installer no longer nests a skill inside itself on GNU `cp`, and the source repo can load its own roles in Claude Code.

### What changed

- **Cora triages first.** Every request is triaged before any work action: a question or status request is answered, work is one of three tiers (simple, handoff, Epic), and she states the tier, the plan and the estimate in subagent dispatches before acting. The human's yes is the go-ahead; "do X" is a request to triage, not a grant that skips triage.
- **A new section "When an instruction meets a rule".** When a direct instruction would make Cora break one of her rules, she names the rule in one line and offers the way that keeps it as one question, instead of obeying or refusing silently. Skipping an independent review is never available as an instruction; push, tag, publish, delete, credentials and spending are confirmed at the moment they happen.
- **A Budget line.** An Epic carries `**Budget**:` (expected dispatches per phase and in all). Before a dispatch that would pass it, Cora stops and gives the count.
- **Convergence instead of a round count.** The fix-review and rework loops no longer stop at a fixed number of rounds. They continue while reviews converge; two consecutive re-review rounds that each bring new P0s (`new_p0` in the review header) mark a design fault, and Cora re-plans on the existing work.
- **Installer fix.** On GNU `cp`, `cp -r "$dir" "$existing"` copied a skill into the existing skill directory (`.agents/skills/<name>/<name>`) instead of merging. `tad.sh` and `.tad/portable-extract.sh` now copy the directory's contents (`mkdir -p` and `cp -R "dir/." "target/"`), which merges on BSD and GNU. `tad.sh` also repairs a nested `<name>/<name>` left by an older installer (never through a symlink, never when the source itself has that path) and its post-install check reports a remaining nested copy.
- **Claude Code skill links in the source repo.** `.claude/skills/<name>` is now a relative symlink to `.agents/skills/<name>`, the same projection the installer writes into a project, so `/cora`, `/alex`, `/blake` and the other skills load when working on this repo. No `CLAUDE.md` or `.claude/settings.json` is added. This affects the source repo only.

### Upgrading

Re-run the installer for your harness. Projects that an older installer left with a nested `.agents/skills/<name>/<name>` directory are repaired by the new installer. There are no file deletes or renames (`4.0.1-to-4.0.2.yaml` is an empty hop that keeps the engine chain unbroken).

### Known limits

- The GNU `cp` behaviour was exercised through a PATH shim that models the nesting rule, not on a real GNU host; a run of the fixed installer on Linux is still open.
- The reliability measurement phases of EPIC-20261015 (a baseline and a re-measure of Cora's triage behaviour) were cut by the human; the protocol change was reviewed and gated, but its effect on a fresh Cora session was not re-measured.
- The download install and upgrade paths (curl, `npx github:`, `tad-update`) were not exercised for the changed installer (`tad.sh`, `portable-extract.sh`), and no `git archive` upgrade from the 4.0.1 tag was run.

## [4.0.1] - 2026-10-14

Patch release. Upgrading a 3.x project to 4.0.0 left three old Alex protocol files in place. This release removes them.

### What was wrong

- `.tad/migrations/3.3.0-to-4.0.0.yaml` was rejected by the migration engine (`REJECT: rename entry missing type field`), so its delete and rename entries never ran.
- Adding the missing field would not have been enough. The engine only deletes a file when it can compare it with the git history of the source tree, and every download install (`npx`, `curl | bash`) uses a tarball, not a git tree: each entry reports `skipped-detection-unavailable`.
- The status protocol was a rename onto `cora/references/status-roadmap-protocol.md`, a file the installer has already copied by then; run with git detection it would have overwritten Cora's file with the 3.x Alex content.
- The 4.0.0 notes (steps 1 and 4 of "Upgrading from 3.x") therefore described removals that did not happen.

### What changed

- `.tad/deprecation.yaml` has a new key `"3.0.0"` that removes `alex/references/yolo-manual-conductor-protocol.md`, `alex/references/update-roadmap-protocol.md` and `alex/references/status-panoramic-protocol.md`. It works without git. The key is a floor: it applies to every 3.x project and to 4.0.0. A customised copy is removed too; the installer keeps a copy under `.tad-backup/`.
- `3.3.0-to-4.0.0.yaml` is valid now: three `delete` entries with `type: "file"`, no rename. New empty hop `4.0.0-to-4.0.1.yaml` keeps the engine chain unbroken.
- `release-verify.sh migration` now runs the migration engine's own validator over every manifest from the previous major on, so a manifest the engine rejects fails the release gate.
- The 4.0.0 entry's upgrade steps 1 and 4 and `docs/releases/v4.0.0-release.md` are corrected (marked as corrected in 4.0.1).

### Upgrading

Re-run the installer for your harness. A 3.x project and a project already on 4.0.0 both end without the three files. A project on 4.0.0 is cleaned by running the 4.0.1 installer once.

### What was run

Five real upgrades, each in a scratch directory outside the repository from a `git archive` install of the old tag to a `git archive` of this release tree (no `.git`, like the download tarball): 3.3.0 to 4.0.1 on Codex and on Claude Code, 3.2.0 and 3.0.0 to 4.0.1 on Codex, and 3.3.0 to 4.0.0 to 4.0.1 on Codex (the 4.0.0 step reproduces the bug: 3 stale files). Each ended with 0 stale files, Cora's status protocol equal to the source, and `.tad/project-knowledge/` byte-identical (hash before and after, a project-owned sentinel kept). Records: `.tad/evidence/yolo/cora-conductor-role/phase4f-upgrade-*.md`. In the Claude Code run `.claude/skills/alex` is a link to `.agents/skills/alex`, so one removal covers both.

### Known limits

- The engine's delete and rename never run on a download install (no git source); the `deprecation.yaml` entry is the only cleanup path there. Also, on Codex, OpenCode and Cursor upgrades `.codex/hooks.json` is deleted and regenerated (pre-existing behaviour); a hand-edited copy survives only under `.tad-backup/`.
- 2.x projects are not cleaned by key `"3.0.0"` (cross-major path, not supported as an upgrade source for 4.x).
- There is no `3.0.0-to-3.0.1` hop: a 3.0.0 project gets `REJECT: chain gap at 3.0.0` and the engine step is skipped with a warning; the installer exits 0 and the file cleanup still runs (measured).
- `.tad/migrations/2.42.0-to-2.43.0.yaml` fails engine validation (2.x chains only); the new gate leaves manifests older than the previous major out of scope.
- Not run: a real `curl | bash` upgrade from the published `main` (post-publish check), interactive Claude Code, OpenCode and Cursor upgrades.

## [4.0.0] - 2026-10-14

Major release. TAD now has three roles, not two. **Cora** is the human's entry point and the conductor: she agrees the result with you, has an Epic written, and after you say "continue" runs it to the end by dispatching Alex, Blake and independent reviewers as subagents. Alex and Blake still work exactly as before when you call them directly.

### What changed

- **Cora, a third role.** New skill `.agents/skills/cora/` (`/cora`, `$cora`, or "当 Cora"). Cora writes no implementation, edits no handoff and gives no verdict; every verdict comes from a subagent that did not do the work.
- **The conductor protocol moved out of Alex.** Epic conducting now lives in `cora/references/conductor-protocol.md`. `alex/references/yolo-manual-conductor-protocol.md` and `alex/references/update-roadmap-protocol.md` are removed; `alex/references/status-panoramic-protocol.md` became `cora/references/status-roadmap-protocol.md`. Alex gained `alex/references/conductor-dispatch-mode.md` for being dispatched by Cora.
- **First principle: "Three Roles, Independent Judgment".** No one judges their own work; separate terminals with the human as the bridge are one way to get that, a fresh subagent dispatched by Cora is another.
- **Queue, pointer and owner line.** Cora keeps a queue of Epics, a `Pointer:` line in each Epic's `## Run` block so a new session can resume, and an `Owner:` line so a session that is not the owner writes nothing and asks.
- **Acceptance and archiving are two questions.** Cora asks whether you accept, alone; archiving is a separate question after acceptance. One question asks one decision.
- **Per-round verdict files.** A re-dispatched review or gate writes a `-r<k>` file; no verdict file is overwritten.
- **Epic template** gained a `Closed - PARTIAL` status that counts as closed, not as done.
- **Distillation** gets its own dispatch id form (`p<N>-distill-<n>`), output path and pointer rule.
- **Fresh-install activation.** A knowledge file in a role's activation read list that does not exist yet counts as read and empty; the role says so in one line and continues. Before this, Codex declared Cora's activation incomplete in a fresh project. The installer is unchanged.
- **The installer ships Cora on all four targets** (Claude Code, Codex, OpenCode, Cursor) and prints `/cora` in its quick-start line. `AGENTS.md`, `README.md`, `INSTALLATION_GUIDE.md`, `docs/MULTI-PLATFORM.md` and the help skills introduce TAD as three roles.

### Upgrading from 3.x

1. Re-run the installer for your harness (`--platform claude-code|codex|opencode|cursor`; Codex is the default). `/cora` (`$cora` on Codex) appears. Corrected in 4.0.1: the three old Alex protocol files (step 4) are removed when you upgrade to 4.0.1 or later; installing 4.0.0 itself did not remove them. A project already on 4.0.0 is cleaned by re-running the installer from 4.0.1. There is no 3.0.0-to-3.0.1 migration hop, so a 3.0.0 project gets an engine chain-gap warning; the file cleanup does not depend on the hops.
2. `/alex`, `/blake` and your existing handoffs work unchanged.
3. Epics without a `**Conductor**: Cora` line are Alex's. Cora asks before taking one over.
4. Corrected in 4.0.1: the installer (`.tad/deprecation.yaml`, key `"3.0.0"`) removes `alex/references/yolo-manual-conductor-protocol.md`, `alex/references/update-roadmap-protocol.md` and `alex/references/status-panoramic-protocol.md`; the Cora copy of the status protocol is `cora/references/status-roadmap-protocol.md`. A customised copy is removed too; a copy is kept under `.tad-backup/`. The key-3.0.0 entry itself touches nothing under `.claude/` or `CLAUDE.md`; on Codex, OpenCode and Cursor upgrades the installer deletes and regenerates `.codex/hooks.json` (pre-existing), and a hand-edited copy survives only under `.tad-backup/`.
5. A freshly installed project does not ship the TAD repository's own `.tad/project-knowledge/principles.md`, `patterns/_index.md`, session-state or rulings file. Before the fix, the first fresh-install check measured two behaviours: Claude Code reported the files missing and continued; Codex declared activation incomplete and did nothing (`phase4d-install-codex.md`, first run). In 4.0.0 activation treats an absent knowledge file as empty and continues (rule in `AGENTS.md` and the cora, alex and blake skill files). Re-checked on both harnesses from `git archive` of the release commit; see the fresh-install records in `What was run on each harness`.

### What was run on each harness

Facts only. Fixtures are scripted headless runs (`claude -p`, `codex exec`), not interactive sessions. Evidence is under `.tad/evidence/`, which is not shipped.

- **Claude Code:** Cora smoke fixtures 6/6 and queue fixtures 5/5 pass, no P0 (`phase4a-smoke-judge-r2.md`, `phase4a-queue-judge-r2.md`). One live conducted run: a real Claude Code session conducting a real Epic in this repository (the carry-forward fixes). That run closed PARTIAL (`phase3-gate-report.md`); its open P0, acceptance and archiving asked as one question, was fixed in this release and re-checked on the scripted fixtures only (queue scenario q3 passes). Local fresh install from the local tree, `/cora you are Cora.`: install exit 0, session exit 0, Cora described her five actions (`phase4d-install-claude.md`). Fixed-task regression chain: PASS on 2026-10-14 (`live-regression/claude-code-20261014.md`).
- **Codex:** the same fixtures, 6/6 and 5/5, no P0. In the live run the journal records that Codex resumed an Epic from its pointer (the words given to it are not on disk) and conducted steps Y1 to Y5 only. Local fresh install, `$cora you are Cora.`: install exit 0, session exit 0 (`phase4d-install-codex.md`). Fixed-task chain: PASS on 2026-10-14; under default trust no write-time trace row appeared, with the hook trust review bypassed it did (`live-regression/codex-20261014.md`).
- **OpenCode, Cursor:** Cora was not run. The fixed-task chain (no Cora) passed on 2026-10-14 on both (`live-regression/opencode-20261014.md`, `cursor-20261014.md`).

The four fixed-task chains ran on `6f41ce3a` plus the uncommitted release edits. After them the activation rule in `AGENTS.md` and the cora, alex and blake skill files changed (Rework 1: an absent knowledge file counts as empty), and the chains were not repeated. The two fresh-install checks ran from `git archive` of the release commit.

### Known limits

- Not run: Cora on Cursor and OpenCode; gates and acceptance with Codex as the conductor; Codex conducting runs whose fixtures need `claude -p` (blocked, R-CC-9); the retry id `-t<m>` and the Y4 round ids (text only); interactive Claude Code; the download install paths before the post-publish check.
- Checked by text only, not run: the PARTIAL close path, a human "yes" that answers the in-flight question, and the ownership-question exception.
- The owner token (harness plus minute) cannot tell a compaction from a competing session; the rule fails safe at the cost of one question. After an owner "yes", a still-running old subagent can write over a re-dispatched output; the freshness check stops the run.
- Accepting a second FAIL as-is is recorded as `Closed - PARTIAL`, which under-reports; Cora never upgrades a verdict.
- The owner time needs `date`; a tool-restricted session without a shell writes the token without a time.
- The dispatch side of distillation (writing the pointer before dispatch) was not exercised; the read side was.
- `.agents/skills/tad-scenario/SKILL.md` and a few role-internal skills still use the older "Agent A / Agent B" and two-terminal wording.
- Codex hooks did not take effect under default trust in the runs measured; a run through a completed trust review was not tested.

## [3.3.0] - 2026-10-10

3.0.0 stopped offering Claude Code as an install target (see the 3.0.0 entry below). 3.3.0 restores it. Claude Code, Codex, OpenCode and Cursor are now four install targets that share one skill tree, `.agents/skills/`. Claude Code does not read that directory, so for it the installer adds one link per skill under `.claude/skills/`.

How far the evidence goes: two kinds of run were made on one local machine on 2026-10-09, both before this version bump (the installer still reported 3.2.0). Targeted checks ran on the then-current working tree (HEAD moving from `ba56cdef` to `9c2ad3bb`, with other uncommitted edits, before the Codex hook fix was committed). One fixed-task chain per harness ran on commit `e6485404` plus the working tree of that moment (one modified file, a skill reference file). Each chain was single-agent: one agent did the fixed task and reviewed its own work, with no Alex to Blake dispatch. The release commit itself was not re-run. The evidence files cited in the ledgers sit under the git-ignored `.tad/evidence/` and are not in a public clone. Every harness has its own evidence level and limits; they are listed under Known limits and in the status table of `docs/MULTI-PLATFORM.md`.

### Added
- **`--platform claude-code` is accepted again** by `tad.sh`, `npx github:Sheldon-92/TAD` and `tad-update.sh`.
  - `both` and every other spelling that contains `claude` are still rejected before any change is made.
- **What the Claude Code projection does, and under which condition**
  - Skills: one relative link per skill, `.claude/skills/<name>` into `.agents/skills/<name>`. A generated pointer `SKILL.md` is the fallback; `TAD_CLAUDE_SKILL_MODE=pointer` asks for pointers for new entries.
  - Instructions: a marked `@AGENTS.md` reference block is kept inside a `CLAUDE.md` that **already exists**. The installer never creates a `CLAUDE.md`. Auto-load of `AGENTS.md` without a `CLAUDE.md` was seen in headless runs only; interactive loading is unmeasured (see Known limits).
  - Hooks: `.claude/settings.json` is written, with four scripts under `.tad/hooks/` (session start, after file writes, before compaction, after questions), **only when the project has no `.claude/settings.json`** (a `settings.json` that the takeover proves an earlier TAD shipped is the one exception: it is archived and replaced, see Takeover). Each hook command is anchored to the project root through `$CLAUDE_PROJECT_DIR`.
  - Sub-agent: `.tad/agents/claude/spec-compliance-reviewer.md` is projected to `.claude/agents/`. It is only created, never overwritten.
- **Takeover of an older Claude Code install.** The installer proves, from a ledger (`.tad/provenance/claude-legacy.tsv`), which files under `.claude/` an earlier TAD shipped byte for byte. It copies those files to an archive outside the project, then replaces them. Everything it cannot prove is left in place, one `CLAUDE-ADOPT-LEFT` line per item. `--claude-adopt=apply|plan|off` (default `apply`) selects the behaviour; `plan` prints the plan and changes nothing; `TAD_CLAUDE_ADOPT` does the same through the environment.
- **Platform stickiness.** A project that already carries a TAD Claude Code projection keeps its `.claude/skills/` links current when the installer runs for another platform (links for new skills added, dangling links removed) and changes nothing else under `.claude/`. `TAD_CLAUDE_STICKY=off` turns this off.
- **Ten workflow scripts** in `.tad/workflows/claude/`, started from a Claude Code main session with the Workflow tool through `scriptPath`. The installer does not project them into `.claude/workflows/`. Codex, Cursor and OpenCode have no Workflow tool; for them `.agents/skills/alex/references/yolo-manual-conductor-protocol.md` describes manual orchestration.
- **Startup hint for `CLAUDE.md`.** The session-start health check now warns when the project has a regular-file `CLAUDE.md` without an own-line `@AGENTS.md` (`.tad/hooks/startup-health.sh`).
- **Maintainer checks.** `npm test` now runs `.tad/tests/run-all.sh`. `release-verify.sh path-refs` checks references to repository paths; it is not part of an aggregate gate. The release gate `provenance` now checks every skill file in the git index and that the ledger is committed. `version-sweep` now also checks `.tad/TAD-VERSION`, `pack-registry.yaml` and both handoff templates.
- A capability pack `agent-computer-interface` and the runtime-freshness ledgers for OpenCode, Cursor and Claude Code (the `freshness` gate now covers four ledgers).

### Changed
- **A project already on the same version needs `--force` to gain the Claude Code projection.** Without it the installer still does nothing and prints a `CLAUDE-HINT` line that says so.
- **Deprecation cleanup.** With `--platform claude-code`, entries under `.claude/` and `.codex/hooks.json` are skipped (`CLAUDE-DEPRECATION-SKIPPED`). For other platforms, a deprecated `.claude/commands/*` file is deleted only when the provenance ledger shows TAD shipped exactly those bytes.
- **Documentation** (`README.md`, `INSTALLATION_GUIDE.md`, `docs/MULTI-PLATFORM.md`, `AGENTS.md`) describes four install targets. Skill text and paths use `.agents/skills` on every harness.
- **`tad-update.sh`** rejects an unsupported `--platform` value with a message that names the valid values, `codex` and `claude-code`.
- **Installer changes that were already on `main` after 3.2.0** (commit `4b4f305a`; they were never released under a version number):
  - The post-install completeness check no longer misjudges a dangling symlink in a shipped directory as a failure.
  - Rollback after a failed install now removes entries that the failed run created at any depth under `.tad/`, judged against a full listing taken when the backup was made. Before, only top-level entries were swept. Since the Claude Code work, a failed run also removes empty directories that it created.

### Fixed
- **Codex: the write-time hook left no trace.** Codex does call the PostToolUse hook after `apply_patch`, but the event carries only the patch text and no file path, so `hook-envelope.sh` got an empty path and `post-write-sync.sh` stopped early. The path is now read from the patch header lines (`*** Add File:`, `*** Update File:`, `*** Move to:`); a patch that touches several files is handled file by file. Absolute paths, `..` segments and control characters are dropped, at most 20 paths are taken, and only the first 200 header lines are scanned.
  - How it was checked: in one-off sandbox projects with the hook trust review bypassed (`--dangerously-bypass-hook-trust`). Two dedicated retest runs (a one-file patch gave one trace row, a two-file patch gave two rows, a control file gave none) and the second run of the fixed-task regression (one row). The runs under default trust left no trace row; a completed trust review was not tested, and a second explanation for the default-trust result than a missing trust review was not excluded.
- **Hook commands are anchored to the project root** (Claude Code). In a test session, after a `cd` into a subdirectory, a relative hook command ran another copy of the script from that subdirectory. The working-directory check covered only the session-start and post-write hooks.
- **Installer output.** The final GitHub link line printed the colour codes as literal text; the Claude Code summary line about `.claude/settings.json` is now English.
- **Workflow scripts.** `pack-dogfood` and `pack-upgrade` no longer fall back to a built-in example pack list when `packs` is omitted; they return a no-packs result. In `pack-dogfood`, a failed judge is reported as a judge failure and no longer counts as a wrong claim. `epic-audit` reports the number of agents it actually started. The `surplus-scan` description now says it writes nothing itself.
- **Maintainer tests.** The installer data-safety fixture passes 178 of 178; five long-standing failures were stale tests. It now pins its own backup root instead of writing into the real `~/.tad-backups`.

### Known limits
- **Scope of the evidence.** Two trees, both before this version bump. The four fixed-task chains ran on `e6485404` plus the working tree of that moment; the targeted checks (skill by name, session start, compaction, existing `settings.json`, the Codex default-trust and bypass runs) ran earlier, on a tree between `ba56cdef` and `9c2ad3bb`, before the Codex post-write fix was committed; the dedicated Codex retest ran on the fix in the working tree. Each chain was single-agent (the agent reviewed its own work); the release commit was not re-run. All 2026-10-09 results are from one local machine and from these CLI versions: claude 2.1.295, codex-cli 0.159.3, cursor-agent 2026.09.26-dd393fe, opencode 1.18.32. Interactive sessions were not measured on any harness.
- **Codex: hook trust review.** In the one default-trust run, `.codex/hooks.json` had no observed effect (no session-start summary, no write-time trace row); in runs with the review bypassed (`--dangerously-bypass-hook-trust`, sandbox only) the hooks ran. Codex documents a hook trust review and its completion is the step to try, but a run through a completed review was not exercised, and all Codex hook results come from `codex exec`.
- **Codex: no PreCompact hook.** TAD wires only session start and post-write for Codex. Whether Codex would deliver a compaction hook was not measured.
- **Claude Code and an existing `settings.json`.** If the project already has a `.claude/settings.json` that differs from the template, and is not a file an earlier TAD shipped, the installer keeps it untouched and registers no TAD hooks (the summary says "TAD hooks are NOT registered"; merge by hand if you want them). A file that an earlier TAD shipped is archived and replaced (see Takeover). A file identical to the current template was not tested.
- **Claude Code in a subdirectory.** A session started in a project subdirectory does not load the project-level hooks.
- **Claude Code, interactive use.** Whether an interactive session loads `AGENTS.md`, the skills and the hooks was not measured; the runs were headless (`claude -p`). One interactive session on 2026-10-08 did not show `AGENTS.md` in its opening context; this was never reconciled with the headless result.
- **Ask-user capture.** On Claude Code the after-questions hook (`AskUserQuestion`) was registered but never run; headless sessions have no such tool. OpenCode and Cursor have no ask-user capture point, and on Codex its mapping may not fire.
- **Compaction.** Natural compaction was not measured on any harness. On Claude Code a manual `/compact` made the PreCompact hook write a snapshot, but the CLI reported too few messages to compact, so nothing was compacted.
- **OpenCode.** The session-start hook has no effect that the model or a file shows, and session start could not be measured. The skill check was the model reading `SKILL.md` itself, not a harness skill load.
- **Skill by name.** Evidence strength differs: Claude Code is strong (the tool set was limited to the Skill tool and an empty-directory control did not get the text); Codex and Cursor each rest on one run, and in an empty-directory control the model reached the text only through visible searches; OpenCode is the model reading the file.
- **Hook files written for every platform.** Any platform's install writes `.cursor/hooks.json` and `.opencode/plugins/tad-hooks.ts`.
- **`tad-update.sh`** accepts `--platform codex` and `--platform claude-code` only, and does not detect Claude Code by itself; pass the flag. It has no `--force` (a project already on 3.3.0 cannot gain the projection through it) and no `--claude-adopt` flag; `--check` shows versions only, and `--yes` runs the takeover without a further prompt.
- **Takeover of old installs** was run only on sandbox fixtures built from historical versions, never on a real downstream project.
- **Projects that track `.claude/` in git** will see deletions and new links after a takeover and must commit them themselves.
- **After a `SIGKILL`** two things can remain: a takeover archive that is complete but has no report file (the next run then only reports and prints manual steps), and temporary `.claude/agents/.tad-agent.*` files that later runs do not clean up.
- **The ledger's `MANIFEST.sha1`** guards against accidental damage only, not against a deliberately altered source tree.
- **Platform stickiness** can be triggered by two hand-made files; the effect is limited to skill links.
- **Speed.** Proving old files by hash is slow for a project with many old skills: about 72 seconds for 64 skills (about 23 seconds before the takeover existed).
- **Sync tools.** How a file synchronisation tool such as Syncthing treats the symlinks was not tested. The installer gives no warning when the backup root lies inside a synchronised folder.
- **Archive groups.** Two projects with the same name and no ordinary backup share one takeover archive group. An archived item that changed after the pre-check is archived but left in place.
- **Pointer mode.** In `TAD_CLAUDE_SKILL_MODE=pointer`, a pointer `SKILL.md` counts as TAD's only if it is a regular file of at most 40 lines, carries the `tad_pointer: true` marker and its text after the front matter is unchanged. An edited marker or body makes it your file and it is kept and reported. An edit that only changes other front-matter lines, such as `description:`, is not detected, and the next install regenerates the file without an archive.
- **Hook template replacement.** A `settings.json` that equals the earlier hook template of this Epic (Phase 2) can now be replaced by the current template, and the prompt before confirmation does not announce that. Conversely, the "will be replaced" hint can appear for a `settings.json` that you wrote yourself and that is in fact kept.
- **Installer closing text.** The quick-start text printed at the end of an install is the same for all four platforms; it does not mention the Claude Code links or the Codex trust review.
- **Download install.** The Claude Code projection through the download paths was not covered by any test; all installer tests used `--source`. The `curl`, `npx` and `tad-update.sh` commands below all download.
- **Upgrades from before 2.43** to `claude-code`: older migration manifests that delete `.claude/skills/...` by path are refused as a whole by the migration engine (it rejects paths that pass through TAD's symlinks), so that step's other deletions are skipped as well and stale files stay until you remove them.
- **Workflows.** `pack-upgrade` and `surplus-execute` were never run with agents; `yolo-epic` ran only its design step. The manual orchestration for the other three harnesses was not rehearsed on them. That sub-agents cannot call the Workflow tool is an earlier observation and was not re-measured; a top-level call by saved name was not verified and a nested call by name failed, so use `scriptPath`.
- **Takeover, degraded mode.** With no SHA-1 tool, a missing or damaged ledger, an unresolvable backup root, a `.claude` that is a symlink, or a leftover `.tad-adopt-tomb.*`, the takeover only reports (`CLAUDE-ADOPT-DEGRADED`) and replaces nothing; the install itself succeeds.
- **No refresh later.** A `settings.json` and sub-agent definitions already installed are never refreshed by later releases (create-only; a sticky run only prints `CLAUDE-HOOKS-STALE`). Use `--platform claude-code --force` and remove a differing agent file to get the new version.
- **`*save-skill` and `*save-workflow`** still write to `.claude/skills/local/` on every harness, which only Claude Code reads.
- **Hook envelope reader.** Directory-like names and odd spacing in a patch path are accepted, a patch with CRLF line endings is ignored, a multi-file patch returns only the first reminder, and without `jq` the tool name can be misread.
- **Path-reference checker.** Known misses: references written directly against `**`, `<`, `>`, `|`, CJK characters, `./` or `$VAR/`.
- **`npm test`** leaves out three stale tests (`gate-exercise.sh`, `yolo-recovery.test.mjs`, `yolo-round.test.mjs`) and the two installer fixtures unless `TAD_TEST_FULL=1` is set.

### Upgrade notes
- **Migration chain.** The migration chain resolves to 3.3.0 from installed 3.2.0, 3.1.0, 3.0.2 and 3.0.1; the migration engine's dry-run confirmed it. From 3.0.0 and from every earlier version that has no outgoing manifest (2.43.1 and all 2.44.x included) there is a gap in the chain: migrations are skipped with a warning and the install continues (consider a clean reinstall). Nobody ran real upgrades with `tad.sh` for this release, so the chain resolving is all that was checked.
- **Claude Code users with an older `.claude/` install:** with `tad.sh` or `npx`, add `--platform claude-code` (and `--force` if the project is already on 3.3.0). Preview first: `--claude-adopt=plan` with `tad.sh`, or the environment variable `TAD_CLAUDE_ADOPT=plan` (accepted values `apply`, `plan`, `off`) with `npx` or `tad-update.sh`; a plan run changes nothing (through `npx` it still ends with the wrapper's "installation complete"). `--yes` and `npx` apply the takeover without a further prompt. `--claude-adopt=off` switches the takeover off. `tad-update.sh` has no `--force`: it applies only when a newer version exists. On other platforms the installer only prints `CLAUDE-LEGACY-DETECTED`. The archive lands in `<backup root>/<project>/claude-adopt/<timestamp>/` (default backup root `~/.tad-backups`) and is not cleaned up by the retention policy.
- **What is kept.** Your `settings.json`, your own `CLAUDE.md` text and your own hooks, permissions and MCP configuration are kept byte for byte, except files the ledger proves an earlier TAD shipped, which are archived and replaced. A replaced old `settings.json` took its blocking `PreToolUse` checks (`pre-accept-check.sh`, `pre-gate-check.sh`) with it; the scripts stay in `.tad/hooks/` but are no longer registered.
- **Codex users:** in the one default-trust run the TAD hooks did not take effect (no session-start summary, no write-time trace row). Codex has a hook trust review; complete it, then check that `.tad/evidence/traces/` receives rows. A run through a completed review was not tested.
- **Install commands** (checked against `tad.sh --help`, `bin/tad-install.mjs` and the `tad-update.sh` usage text):
  - `curl -sSL https://raw.githubusercontent.com/Sheldon-92/TAD/main/tad.sh | bash -s -- --yes --platform claude-code` (an available way to install; all three commands use the download path, see Known limits)
  - `npx github:Sheldon-92/TAD --platform claude-code` (download path, see Known limits)
  - `bash .tad/scripts/tad-update.sh --platform claude-code --yes` (download path; `--check` shows versions only, not the takeover plan)

## [3.2.0] - 2026-10-06

Epic EPIC-20261006 unified closeout: runtime adapters (OpenCode and Cursor lifecycle hooks), size triage with a brain-index generator fix, and a `tad.sh` backup rework (framework-only backups to `~/.tad-backups`, keep the latest 2, manifest-scoped rollback). No framework file was deleted or renamed. (entry added retrospectively in 3.3.0)

## [3.1.0] - 2026-10-06

Epic Phase 2 measurement layer. No framework file was deleted or renamed. (entry added retrospectively in 3.3.0)

## [3.0.2] - 2026-10-06

Epic Phase 1 clearance batch. Its migration manifest was supplied afterwards by Epic Phase 2; no framework file was deleted or renamed. (entry added retrospectively in 3.3.0)

## [3.0.1] - 2026-10-05

Closeout batch of seven items: the authoritative-order section brought into the release, a scope note in the ledger header, the project-added-slot contract in the release runbook, the research-methodology projection completed with a pointer line, a `scan-packs` assertion tying registry to projections, a discipline for unique capture paths in evidence collection, and the gate skill count line aligned with the canonical seven items. Version strings on the machine-read surfaces were normalised to 3.0.1. (entry added retrospectively in 3.3.0)

## [3.0.0] - 2026-09-16

### Changed
- **Runtime support consolidated on a single skill tree (breaking).**
  - The `.claude/` tree (skills source, `settings.json` hooks, `workflows/`, `agents/`, `rules/`, `commands/`) and root `CLAUDE.md` are no longer shipped.
  - `.agents/skills/` is now the **sole** skill source; the installer reads and writes it directly (no mirror).
  - `--platform claude-code` and `--platform both` are **no longer offered**; the installer stops before any mutation and prints guidance. `--platform codex` is the default target.
  - Model bindings tied to the legacy path: `.claude/agents/*` opus/sonnet pins, the `claude-haiku` PreToolUse prompt hook, `.claude/workflows/*` model pins, `.tad/config-agents.yaml teammate_model: sonnet`, and the YOLO/pair-driver `claude` CLI spawn (`claude -p --model sonnet`).
  - Renamed `claude_websearch` → `websearch`, `claude_code_reviewer` → `code_reviewer`.
  - `release-verify.sh parity` / `platform-skills` removed (single skill tree; nothing to mirror).
  - **No user data is deleted**: pre-existing `.claude/` trees downstream (including user hooks, MCP, and permission config) are left byte-for-byte intact and are never recursively removed. No new migration manifest deletes `.claude/**`.
  - OpenCode remains updater-only in this release; first-class OpenCode support is a separate follow-up.

## [2.44.6] - 2026-09-15

### Deprecated

- **NotebookLM research layer retired — whole layer, not upgraded**:
  - The research fallback chain is now `local_wiki → claude_websearch` (was
    `local_wiki → notebooklm_research → claude_websearch`). SSOT:
    `.tad/config-workflow.yaml` (`fallback_chains.research`).
  - **Retirement, not upgrade.** The pilot recommendation to upgrade `notebooklm-py` to 0.8.2
    (`.tad/evidence/research/2026-09-15-gemini-notebook-fallback/VERDICT.md`) is **withdrawn**.
    The root causes stand: no official consumer API, and the NotebookLM→Gemini Notebook rename
    broke login below 0.8.0.
  - **Files retained, nothing deleted, no migration.** `*research-notebook`, the `notebooklm`
    CLI integration (`~/.tad-notebooklm-venv`), the `notebooklm-py` pin, the
    `notebooklm_research` capability (plus `notebooklm_fulltext` / `_quiz` / `_flashcards` /
    `_language`), `setup-notebooklm.sh`, and `notebooklm-access.md` are marked **DEPRECATED**
    in place and carry a pointer to the new chain. No `.tad/deprecation.yaml` entry (that
    registry records deleted files only).
  - **Hook de-registered.** `notebook-dormant-sync.sh` is removed from the SessionStart hook
    lists (`.claude/settings.json`, `.codex/hooks.json`, `tad.sh`); the script and
    `notebook-lifecycle.sh` remain as inert DEPRECATED files.
  - **No capability regression.** `claude_websearch` already carried the terminal degradation
    path for Standard/Deep; this change only removes the intermediate NotebookLM hop.
  - **Supersedes** the "preserve NotebookLM intact as cloud fallback" decision of v2.44.3.

## [2.44.5] - 2026-09-11

### Added / Changed

- **Runnable Verification Method fail-close (*bug / *express)**:
  - Landing-tier Verification Method cells must be a legal runnable form; Gate 3 fail-closes on prose-only Methods.
  - Landed on `main` as `7048b835`. Gate 4 PASS: `.tad/evidence/reviews/2026-09-10-gate4-verify-delta.md`. Archives: `.tad/archive/handoffs/{HANDOFF,COMPLETION}-20260910-verify-delta.md`.
- **Pack loader thin on-demand pointer + freeze skip**:
  - Keyword/auto-match announces at most 2 pointers and does not Read pack `SKILL.md`; registry `status: frozen` skips auto-match with files left on disk; escalate only when human-named or a recorded failure-retry exists.
  - Landed as `9c33e2e5`. Gate 4 PASS: `.tad/archive/handoffs/GATE4-20260910-pack-loader-thin-ondemand.md`.
- **Freeze 14 capability packs (KEEP-POINTER 11 remain active)**:
  - CAPABILITY first-fence `status: frozen` + live `scan-packs.sh` registry regen (14 frozen / 11 active). Files stay. AGENTS rows stay.
  - Landed as `eb09597a`. Gate 4 PASS: `.tad/archive/handoffs/GATE4-20260910-pack-freeze-inventory.md`.
- **KEEP11 Knife 1 CLI/SHA refresh (two packs only)**:
  - `code-security` + `web-deployment` banners dated; checkout SHA re-pin. Remaining KEEP11 knives are **not** in this patch.
  - Landed as `63cf6291`. Gate 4 PASS: `.tad/archive/handoffs/GATE4-20260911-keep11-knife1-cli-refresh.md`.


## [2.44.4] - 2026-09-09

### Added / Changed

- **Knowledge-seam isolation (downstream zero-touch)**:
  - Stopped syncing `brain-index.md` as a framework top file (`TOP_DENY` / `TAD_TOP_DENY`); generated index stays local to each project.
  - Fresh install `project-knowledge/` is **Option A**: `README.md` only at pk root, empty `patterns/` and `incidents/` directories; no `framework-principles.md`.
  - Added opt-in `tad.sh --quarantine-pk` to archive identical upstream pk copies; **never** auto-runs on `tad.sh update`.
  - Landed on `main` as `e6e2126e` + `65963d6b`. Gate 4 PASS: `.tad/archive/handoffs/GATE4-20260908-knowledge-seam-isolation.md` and `.tad/evidence/reviews/2026-09-09-gate4-acceptance-knowledge-seam-isolation.md`.

## [2.44.3] - 2026-09-08

### Added / Changed

- **Local Wiki Primary Research Route**:
  - Declared Local Wiki + Iron Rule as TAD's primary research engine across 6 architectural tiers (`CLAUDE.md`, Alex/Blake `SKILL.md` files, elicitation/handoff protocols, quick-reference guides, and capability packs).
  - Preserved NotebookLM intact as cloud fallback (`*research-notebook`), eliminating 20-40s cloud latency and session expiration risks on standard research tasks while maintaining deep cross-source synthesis when needed.
  - Synchronized dual-platform mirrors (`.claude/` and `.agents/`) with 100% byte-for-byte parity.
- **Experimental Thin-TAD Pilot Tooling & Harness Adapter**:
  - Added offline task package tool under `experiments/thin-tad-pilot/` with 12 synthetic instances across 6 categories × Human/Variant arms and 32/32 offline unit tests (`9e0d8ab1`).
  - Added fail-closed isolation probe runner suite and `oc-adapter.sh` with 40/40 tests (`12aafe19`), strictly partitioned as experimental pilot tooling without affecting production TAD core runtime.

## [2.44.2] - 2026-09-07

### Added / Changed

- **Framework-Health Repair Track B (SC2 & SC3 Closed)**:
  - **Release Tarball Slimming**: Removed `.tad/evidence/` and `.tad/archive/` from `main` tracking, reducing release package size by 72.5% (down to 8.70MB). Historical evidence safely preserved on `maintainer-evidence` branch.
  - **Governance Cleanup**: Retired `alex/SKILL.md` frontmatter constraints block (`deny_ref` count = 0), migrated core prohibitions (O1/O2/G1) into prose obligations, eliminated 16 dangling references, and synchronized `.claude` / `.agents` dual-tree with 100% byte parity.
  - **Epic Closed**: Fully satisfied and closed `EPIC-20260816-framework-health-repair` with all phases (1a, 1a-2, 1b, 2, 3, 4) and success criteria (SC1–SC5) verified.
- **Lite Channel Mute**:
  - Muted Lite triggers on the Full-channel default path to reduce session startup noise while keeping explicit invocations (`当 Blake Lite` / `当 Alex Lite`) fully available.
- **Workspace Hygiene**:
  - Hardened pair-driver path resolution and updated release-sync documentation.

## [2.44.1] - 2026-09-04

### Added

- **Optional PM Bridge on the completion template.** `.tad/templates/completion-report.md`
  gains an optional trailing `## 📡 PM Bridge (Optional)` section with exactly 3
  machine-readable lines (`PM-Status:` / `PM-Next:` / `PM-Blockers:`), each optional.
  Advisory-only, never gating: Friction Status remains the sole blocker authority;
  absent section or absent line reads as empty, never fails.

### Upgrade Notes 2.44.1

- What: completion template +18 lines (optional PM Bridge section); no Gate, hook,
  handoff-template, or evidence-path changes.
- Upgrade: docs-only patch — pull latest and continue; no migration.
- Rollback: re-checkout `.tad/templates/completion-report.md` from the prior release;
  no data migration involved.

## [2.44.0] - 2026-09-04

### Added

- **Capability Builder Phase 2 evolve + Phase 3 packaging.** The evolve protocol
  is live (including the no-signal idle gate) with eval-runner resource bounds,
  and one-Skill/one-Plugin packaging. Core-framework zero-change proof re-verified.
- **Installer data-safety remainder (framework-health Phase 2).** Manifest
  rollback restore, file-write atomicity, literal-prefix guards, and fixture
  cleanup-prefix family.

### Changed

- v2.43.1 trio included (macOS dangling-symlink backup repair + shared
  `$tad-update`/`/tad-update` updater with updater-only OpenCode entry).

## [2.43.1] - 2026-09-02

### Fixed

- **macOS upgrades no longer fail on dangling symlinks under `.tad/`.** BSD/macOS
  lowercase `cp -r` dereferences a dangling symlink (the reported
  `helpers/node_modules` case) and aborts under `set -e`, which made some real
  projects un-upgradeable. Both project-data snapshot sites (the normal pre-mutation
  backup and the legacy migration snapshot) now use symlink-preserving `cp -R`, and
  the migration snapshot uses a unique captured path instead of a fixed name plus a
  destructive pre-delete — a pre-existing recovery copy is never deleted or
  overwritten. The normal backup now runs only after download, version validation,
  and human confirmation, immediately before the first project mutation; a failed
  backup aborts before any framework copy or migration.
- **Installer rollback now fires on ACTION-branch failures.** Bash's `ERR` trap is
  not triggered by a failing command inside a `case` branch, so failures such as a
  missing source `CLAUDE.md` exited without restoring the project. Rollback moved to
  the `EXIT` trap gated by a mutation flag set right after the backup.

### Added

- **`$tad-update` in Claude Code and Codex, `/tad-update` in OpenCode (updater-only).**
  All three entrypoints delegate to one shared helper `.tad/scripts/tad-update.sh`,
  which reports the current and remote versions, refuses downgrades, and — only
  after explicit human confirmation or `--yes` after external approval — delegates
  to the canonical tagged `tad.sh` under a new pinned release contract
  (`--release-ref vX.Y.Z --expected-version X.Y.Z`). The installer downloads the
  immutable tag archive into a private mode-0700 temp root outside the project,
  validates exactly one safe extracted source root, and compares the derived
  authoritative version before any project mutation.
- **OpenCode support is updater-only by design.** Install/upgrade modes project
  exactly one TAD-owned command (`.opencode/commands/tad-update.md`); unrelated
  user OpenCode content is never touched, a divergent existing command fails the
  preflight with a deterministic recovery instruction, and rollback removes only a
  command this run created. OpenCode is not a full TAD platform and gains no
  Alex/Blake/Gate roles, hooks, or gate parity.

### Changed

- `tad.sh` accepts `--release-ref`/`--expected-version` only as a matching strict
  pair; pinned mode never consumes the mutable-main version probe, and the ordinary
  curl install path is unchanged.

## [2.43.0] - 2026-09-02

### New Features

- **YOLO2 verified orchestration is available as an opt-in workflow.** It adds durable
  recovery state, bounded quality rounds, immutable scope/evidence binding, and a
  Codex-proven fresh/resume path. YOLO2 remains opt-in; default-on rollout was not claimed.
- **Capability Builder Phase 1 creates project-owned Agent Skills.** A project can now
  create and validate a canonical `.agents/skills/<name>/` Skill, safely project it to
  `.claude/skills/<name>/`, and compare fresh WITH/CONTROL behavior. Evolution and Plugin
  packaging remain parked follow-up phases.
- **Local Wiki gained local-first retrieval and native rendered-page capture.** FTS5
  search, JSON output, and repository-owned Chrome/CDP capture replace the external
  download-Markdown plugin as a runtime dependency.

### Changed

- Research Standard/Deep routes through Local Wiki with raw-source locators and the
  six-rule Iron Rule lint gate; NotebookLM remains only a fallback when Local Wiki is absent.
- Claude Code and Codex Skill trees are byte-identical again, including the Local Wiki
  research routing added after the previous release.

### Known Limitations

- Claude Code, OpenCode, and OpenCode-hosted DeepSeek YOLO adapters are experimental and
  are qualified on first real use; only the bounded Codex core has live fresh/resume proof.
- Public YouTube caption capture is experimental and fails closed when no usable transcript
  is exposed. It does not fall back to the external download-Markdown plugin.

## [2.42.0] - 2026-08-15

### 行为变更

- **默认通道改回 full（`/alex` `/blake` `/gate`）**。lite（`/alex-lite` `/blake-lite`）
  自 2026-08-13 起标记为**已冻结的实验**：不接新工作，显式调用仍完全可用。
  此前 11 处文件把 lite 写成默认，新项目会被自动导进冻结通道。
- **Alex 激活即付从 107.7K 降到 62K tokens（−42%），纪律一条未减。** 四刀：
  路由脱钩 → 纪律清单补全（15 → 30 条）→ 地板表（每条纪律标必须常驻还是可按需）
  → 启动扫描改为只跑命令读输出（−42.9K）→ 按地板表懒加载（模式专属块外置 + 存根压缩）。
- **29 条义务型约束的祈使句原文进入常驻层**（`alex/SKILL.md` 激活协议之前）。
  判据是「被禁的动作是不是 agent 的默认行为」：忘了就等于跳过的（专家审查、研究先行、
  致命操作人审）必须留一行原文，不能只留 `load_when` 指针。
- **致命操作识别表移到 `config-quality.yaml`**（原在 `config-cognitive.yaml`，
  而 Alex 的 STEP 3 从不加载该模块）。此前 agent 答得出「必须先经人审」，
  **列不出识别特征**——知道要停，认不出什么该停。

### 修复

- **`STEP 3.5b` 的依赖漏洞正则补 `GHSA-`**。此前只写 `CVE-\d{4}-\d+`，而催生这条纪律的
  那次事故（扫描停跑 28 天、漏 4 个漏洞、其中一个明文打印 token）里编号全是 `GHSA-`
  ——**这条检测路径对它要抓的案例从来不可能触发**。
- **`measure.sh` 与 `gen-floor.py` 的归档路径**：两者都硬编码 `.tad/active/` 下已归档的文件，
  归档那天起就跑不起来。`gen-floor.py` 的 `启动扫描` 锚点同时还是 P3 前的旧串。
- **`NEXT.md` 97KB → 5.7KB**，108 条已完成条目迁入 `.tad/archive/next/`（逐字保留）。
  迁移时发现三条标着「最高优先级」的待办**早已修复未划掉**——清单不准即有害。

### 已知限制

- 目标「激活即付 ≤15K tokens」**未达成**（现 62K）。纪律地板本体只占约 20KB，
  其余在「可搬但要搬得安全」的区间，本轮只安全搬动了其中一部分。
- `研究先行` / `技术决策透明` 的本体仍在 Alex 不加载的 `config-cognitive.yaml`；
  两者有常驻祈使句兜底，缺的是展开细节。
- `express` 的专家审查下限在仓库中**存在五个互相矛盾的写法**，尚未统一。

## [2.41.0] - 2026-08-11

### 行为变更

- **授权模型 v2：契约 mandate 取代逐命令审批**。Lite 通道的执行授权从"每命令询问人"改为
  「已接受的 Execution Mandate + 交易台账 + CAS」——Blake-Lite 在同一 mandate 的闭集边界内
  自主执行，运行时零可避免询问；高后果操作（发布/同步/依赖/凭证等）仍须有精确
  target/consequence/recovery 载体（`execution mandate` 取代逐命令审批）。
- **Layer 1 AC-driven self-check（AC 驱动自验）成为 Lite 实现侧标准流程**：blake-lite 的
  L2 自验升级为逐条 AC 执行 + 显式 exit code 纪律，verify.sh 载体与门序可重放。
- **Lite-first lifecycle 正式关闭 v2.40 过渡期**：Lite 作为默认通道的过渡完成，遗留的
  full-only 协议引用已收敛。
- **发布操作迁入 release-runbook skill**：publish/sync 七阶段、门序（parity → derive →
  version → version-sweep → migration → supporting）与 exit-code 语义全部由
  `release-verify.sh` / `derive-sync-set.sh` 权威化；tad.sh 远程版本权威化修复了安装器
  在远程版本更新后仍走 no-op 的路径。
- **能力 inventory 与 Lite↔skill composition 契约落定**：`tad.sh` 完整能力盘点 +
  组合契约（Phase 1-2 决策底座），installer 与运行路由以 inventory 为准。

### New Features

- Execution Mandate 交易台账（`## Execution Transactions` + 五步 CAS 与 txn-lock）。
- `verify.sh` 可重放验证载体（AC 输出 + `RESULT: PASS` 末行，`--all` 幂等）。

### Fixed

- installer：远程版本在本地判断之前即生效（`make remote version authoritative`）。
- release-runbook 源守卫与自目标守卫加固。

## [2.40.0] - 2026-08-06

### Breaking Changes

- **Lite is now the default channel; full is a reserved channel.** `CLAUDE.md` routing layer
  rewritten: new work defaults to `/alex-lite` → `/blake-lite`. The three full skills
  (`/alex`, `/blake`, `/gate`) are **unchanged and fully usable** — only the recommendation
  changed. Rollback for the routing layer is `git checkout CLAUDE.md`.
- **Lite escalation list replaced by a 3-item safety-stop list.** File count, protocol density
  and "touches a protocol contract" no longer force an upgrade to full. Only irreversible
  operations / SAFETY surfaces / global registration surfaces stop for human decision.
  Removed 296 lines of three-tier routing machinery.
- **Lite agents gained five capabilities**: read tool-orchestration docs (`.tad/guides/`,
  `release-runbook`, registries, ≤2 files, must name paths), spawn subagents for non-implementation
  work, write `session-state.md`, and commit/push after explicit human authorization.
  ⚠️ These are soft constraints, not mechanical gates — see `principles.md`
  §`Mechanical Enforcement Rejected on Single-User CLI` for the deployment-model rationale.

### New Features

- **Constraint pricing gate** (`.tad/evidence/audits/lite-constraint-ledger.md`): every new
  MUST/BLOCKING clause must first be priced — per-ticket cost, the failure mode it blocks
  (with a verbatim grep anchor), and a real incident carrier. Default action on review is deletion.
- **Alex-Lite write permissions**: ledger, `.tad/project-knowledge/`, `.tad/active/epics/`,
  `session-state.md` — fixing a long-standing self-contradiction where the protocol required
  writes that `Forbidden` prohibited.
- `.agents/` Codex mirror brought to parity with `.claude/` for both lite skills.

### Fixed

- **`tad.sh` upgrade freeze**: `TARGET_VERSION` was compared against the installed version
  *before* `derive_target_version()` runs, so a stale literal made the installer report
  "already installed" and exit 0 without upgrading. Same failure class as the v2.19.1 incident
  recorded in `principles.md`.
- Ledger overdue-scan silently missed malformed dates (regex now validates month/day ranges).
- `alex-lite` `Forbidden` contradicted its own 约束准入 and Knowledge Closeout sections.

### Measured

- Fixed read load per lite session: **62,220 chars** (protocol layer 16,964 + knowledge layer 45,256).
  Full channel measures **≈221,281 chars** — 3.56×.
- Two lite skills grew by only 22 lines net across the whole Epic (296 lines of routing machinery
  removed), i.e. the migration did not reproduce the bloat it set out to remove.

### Notes

- Epic `lite-as-tad-body`: 10 phases delivered, 3 voided, 2 moved out. SC2 (end-to-end token
  ceiling) was **retired as a broken criterion** — it conflated channel overhead with verification
  cost, two quantities that should move in opposite directions.

## [2.39.0] - 2026-08-02

### New Features
- **Lite / Standard / Full Routing Profiles** — Lite is the default workhorse, Standard adds depth when needed, and Full owns safety, protocol-contract, and fatal-operation boundaries.
- Added the shared `.tad/routing-contract.yaml` as the source of truth for route preflight, approval/revision state, independent design/execution depth, and fail-closed routing.
- Claude Code and Codex now share the same Lite route contracts, knowledge/state boundaries, route enforcement checks, and 11 behavior scenarios.

### Documentation
- Added user-facing routing guidance and clarified that task length, file count, or detail alone does not trigger automatic escalation.

## [2.38.0] - 2026-07-31

### New Features
- Lite Core Closure: shared Knowledge Closeout, lightweight progress recovery, Technical Gate/Human Gate separation, bounded repair circuit breaker, scope/risk routing, and Honest Partial handling.
- Added independent structural and behavioral acceptance evidence for Alex-Lite and Blake-Lite across Claude Code and Codex mirrors.

## [2.37.0] - 2026-07-30

### New Features
- **Default dual-platform installation and upgrade**: when `--platform` is omitted, both Claude Code and Codex entry points are installed for fresh installs and upgrades.
- Claude-only legacy projects are upgraded with Codex files while existing project data is preserved.
- Explicit `--platform claude-code`, `codex`, and `both` overrides remain supported.

### Documentation
- Documented the dual-platform default and explicit platform overrides in the README and installation guide.

## [2.36.0] - 2026-07-30

### New Features
- **TAD Lite v1.1 — symmetric dual reviewers** (driven by the channel's first real-world run, where a design-time AC-principal contract defect survived self-review to the last gate):
  - `alex-lite` **L2.5 contract review** (MANDATORY, every task): a fresh-context reviewer is spawned on the one-page contract before the human sign-off — AC-executability matrix (real, authorized principal? production path? runs verbatim? at least one claim field-verified read-only, `UNVERIFIED` tags otherwise), scope sanity, escalated-coverage check. FAIL contracts are never handed to Blake; L3-stage substantive edits trigger an incremental re-review (staleness carrier: reviewed-AC count)
  - `blake-lite` **L0.5 rewired to mechanical verification on ALL lite tasks** (was: escalated-only self-side review): contract must carry a real review (`最终 verdict` line-extracted, reviewer excerpt non-empty, P0s fixed, AC count matches) — missing/failed → hard stop, human ruling required; no silent grandfathering
  - Design-side depth: goal-anchor question (≤2 rounds) + pre-write solution sketch; restricted quota-exit wording (informing only — never suggesting escalated_review; AskUserQuestion-izing it is forbidden)
  - Execution ergonomics: single-step user-gated AC protocol (one device action at a time, agent checks logs/readbacks), 7-state status vocabulary (no premature "done"), 6-condition autonomous fix (implementation code only, never the contract), mandatory follow-up entries for non-blocking findings, opt-in retrospective, Series in-file anchor for multi-step lite work, `express` naming disambiguation
- CLAUDE.md §2.5: lite built-in constraints now "contract review + post-impl review, one fresh reviewer each (self-review substitution forbidden for both)"

### Quality Process
- Handoff survived 3 independent review rounds (R1: 2 experts, 10 P0 / 19 P1; R2 verifier: 3 fix-introduced P0s caught — third confirmation of the round-2 pattern); Gate 4 recomputed all 16 mechanical ACs from scratch plus a behavioral dogfood that proved the L2.5 spawn is real (it caught a genuine P1 in a toy contract) and the negative control hard-stops
- Full quality study published: `.tad/evidence/research/2026-07-30-lite-vs-full-quality-comparison.md` (which full-TAD mechanisms lite dropped, what leaked in the first real run, and why each amendment maps to a measured weakness)
- `gate-design.md` pattern AMENDED: design-time review is a safety line for contract defects, not merely cheap-rework insurance (refuted by evidence same-day)

### Upgrade Notes
- Non-breaking for full TAD. Lite contracts created by the previous release (v2.35) that are still pending will hard-stop at blake-lite L0.5 (missing Contract Review section) and ask for a human ruling — re-run `/alex-lite` to add the review, or explicitly grandfather them (your verbatim ruling gets recorded)
- Cost: ~35K tokens/cycle estimated with dual reviewers (v1.0 measured 23K); still ~1/10 of full TAD
- Update command: `curl -sSL https://raw.githubusercontent.com/Sheldon-92/TAD/main/tad.sh | bash -s -- --yes`

## [2.35.0] - 2026-07-30

### New Features
- **TAD Lite Channel** — a low-cost path for small tasks (≤5 files, non-protocol-contract) or when subscription quota is tight:
  - `/alex-lite`: design side — one-page LITE handoff (goal / non-goals / file list / runnable ACs / risks), at most one clarification round
  - `/blake-lite`: implementation side — whitelist admission (`LITE-*.md` only), AC self-verification, one mandatory fresh-context reviewer (self-review substitution forbidden), completion appended to the same contract file, archive on human acceptance
  - Both skills are fully self-contained (81 + 115 lines, no config/reference loading) and byte-mirrored to `.agents/skills/` for Codex (smoke-tested on codex-cli 0.145.0)
  - Escalation valve with fail-closed catch-all: SAFETY entries, protocol contract files, >5-file scope, and fatal operations are refused and routed to full TAD; sensitive files require explicit user insistence (verbatim quote recorded) + escalated 2-reviewer mode
  - Measured cost: ~23K tokens per dogfood cycle vs full TAD's 300K-1M (~90% reduction); cost claim gated by a falsification threshold, not asserted
- CLAUDE.md routing: new §2.5 Lite channel block + §1 exemption + §3 scope line (+10 lines); full `/blake`/`/alex` ignore `LITE-*.md`, `/blake-lite` accepts only `LITE-*.md`

### Documentation
- New L2 pattern (gate-design): "Independent Perspective Lives in Clean Context, Not Terminal Boundaries"
- `.tad/codex/README.md`: Lite skills invocation section with verbatim smoke-test transcript

### Upgrade Notes
- Non-breaking. Downstream projects get the lite skills via the standard update command:
  `curl -sSL https://raw.githubusercontent.com/Sheldon-92/TAD/main/tad.sh | bash -s -- --yes`
- Known follow-ups: `*accept` distillation wiring for `lite-discoveries.md` journal; full `$alex`/`$blake` Codex invocation degradation diagnosis (separate task)

## [2.34.0] - 2026-07-13

### Added
- **PreCompact session snapshot hook** (Layer 0 post-compact recovery): `.tad/hooks/precompact-session-snapshot.sh` writes a mechanical snapshot (`.tad/active/precompact/snapshot-*.md`, newest-wins, keep-5, fail-open) before every context compaction; `startup-health.sh` gains a compact branch injecting a post-compact recovery reminder. Live-fire verified on a real `/compact` (stdin field spellings confirmed, session_id stable across the boundary).
- **Subagent skills preload (static pairing)**: project-level `.claude/agents/security-auditor.md` def with `skills: [code-security]` — the pack arrives as a command block at spawn. Verified via direct Agent-tool spawn with a no-skills negative control. Ground truth: harness-path-only on CLI 2.1.207 (headless `claude -p --agent` path inert; probe design must ban the `Skill` tool).
- **Project-level reviewer defs**: `spec-compliance-reviewer` (TAD Layer 2 Group 0 blocking reviewer, first production run passed Gate 3 9/9) + `security-auditor` shadow def (frozen byte-copy of user-level source with md5 provenance).
- **`.claude/rules` path-scoped pilot**: `shell-portability.md` with `paths: [".tad/hooks/**"]` — constraints auto-load at edit-time when touching hook files (READ-triggered; GH issue #17204 claim did not reproduce).
- **Headless weekly GitHub scan capability**: non-interactive today-guard branch in `*research-github scan` + delegating cron prompt (`.tad/evidence/spikes/cron-github-scan-2026-07/cron-prompt.md`). CronCreate verified firing but session-bound (7-day expiry even with durable:true) — STEP 3.9 staleness warning is the standing fallback.
- **AskUserQuestion preview protocol** in `*design`: 2-up artifact comparisons and tournament finals use the native preview field (single-select artifact comparisons only).
- **`*save-skill` / `*save-workflow` commands**: capture validated conversation patterns/workflows into machine-local skills under gitignored `.claude/skills/local/`.
- **Express frontmatter marker**: `express: true` in handoff YAML frontmatter — durable marker consumed by `layer2-audit.sh` two-tier detection (slug token demoted to fallback).
- **Gate-ROI measurement**: 27-sample catch-agnostic study → net-positive/GO for the Layer 2 review chain (NC%=63% vs 25% bar; dual-blind spot-check 9/10).
- **Memory redirect capture layer**: native auto-memory redirected to `.tad/memory/` (Capture layer; distillation loop forges entries into project-knowledge; sensitive memories gitignored). Downstream opt-in via `memory-redirect.sh --enable`.
- **9 archived Domain Pack YAMLs migrated to Capability Packs**: `hw-circuit-design`, `hw-enclosure`, `hw-firmware`, `hw-testing`, `mobile-development`, `mobile-release`, `mobile-testing`, `mobile-ui-design`, `supply-chain-security` — each as `.claude/skills/{pack}/SKILL.md` + `references/`, byte-identical `.agents` mirrors.
- **`release-verify.sh version-sweep` mode**: dual-layer full-repo version drift detection (must-version registry + narrow advisory sweep).
- **`skill-body-verify.sh` alex coverage** + circular-trigger re-audit (0 regressions across 31 refs).

### Fixed
- **Parity gate excludes machine-local skills**: `release-verify.sh parity` (compare + `--fix` rsync + re-verify) now excludes `local/` — machine-local skills are never mirrored to `.agents/skills` and no longer false-block `*publish`.
- **yolo-epic worktree visibility**: impl reviewers now inspect the implement worktree (closes 3× false-FAIL class).
- **tad.sh detect_state glob arms**: dot-bounded cross-major matching (07-02 dogfood fix merged).

### Changed
- **YAML Domain Pack mechanism fully retired** — the last "migrate on demand" IOU from the 2026-06-11 retirement is closed; `.tad/domains/README-retired.md` points at the 9 new pack paths; domain-router decommission confirmed (zero runtime YAML consumers).
- **Repositioning docs**: README/OBJECTIVES/value-proposition updated (capability-acquisition framing).
- **Distribution policy**: `.claude/agents/` and `.claude/rules/` are main-repo-only (invisible to derive-sync-set and tad.sh copy paths by decision, not omission — revisit when the pilots mature).

### Knowledge
- 3 new L2 patterns: AC live-host dry-run discipline; doc-level native-capability research is hypothesis (spike is ground truth); native-capability verdicts must pin (version, spawn path) — same field, opposite results by path.
- 6 version-pinned native-runtime ground truths established (memory/skills frontmatter, project-agent shadowing, rules path-scoping, cron durability, PreCompact support, headless sub-session hook side-effects).


## [2.32.1] - 2026-06-23

### Changed
- **Socratic Inquiry Redesign** — 6-dimension Q&A → 3-phase co-definition model
  - Phase 1 Understand: ICP anchor (Q1) + problem co-definition (Q2 with vague detection triggers)
  - Phase 2 Scope: Alex proposes, user validates (Q3a scope + Q3b exclusions, anti-anchoring split)
  - Phase 3 Validate: Alex-led risk (Q4 two-step anti-anchoring) + AC draft (Q5)
  - Technical constraints removed as user question (Alex handles internally)
  - Format selection rules: options / open / present-confirm / hybrid
- **Gate Checklist MECE Restructure** — Gate 4: 6→4 items with sub-bullets
  - Functional acceptance (AC met + post-impl blockers)
  - Quality evidence (code/security/perf/ux sub-bullets, BLOCKING annotation preserved)
  - Subagent issues resolved (split from merged "feedback addressed")
  - Gate 1: edge cases folded into Scope bounded; Gate 2: Why ME annotations
- **Gate Definition SSOT** — Single source of truth for Gate 1-4 checklists
  - New canonical file: `.tad/gates/gate-canonical-checklist.md`
  - Architecture: canonical = maintenance source, gate/SKILL.md = inline derived copy
  - 6+ files consolidated (alex/blake/gate SKILL.md, config-quality.yaml, quality-gate-checklist.md)
  - `quality-gate-checklist.md` marked SUPERSEDED

### Added
- L2 pattern: Skill-MCP complementarity boundary (judgment vs capability, 5-rule framework)
- 26 capability pack audit (14 judgment / 10 mixed / 2 tool-wrapping)
- Research: AI Tinkerers #32 agent orchestration patterns (SPEAR, Gryter, Inhabited-design, Maestro)

## [2.32.0] - 2026-06-22

### Added
- **Knowledge Recording Redesign** — 4-phase Epic: Capture/Distill/Maintain
  - New L1 principle: "Knowledge Is Forged at Distill, Not Captured"
  - Typed playbook-entry schema (6 fields, `failure_mode` REQUIRED)
  - Knowledge writing rules (variabilize test + 5 rules + before/after exemplar)
  - Gate 3 KA → raw journal (evidence/journal/); Gate 4 KA → distillation loop
  - `*knowledge-maintain` command: hash-dedup + 4-way reconcile + usage-retire + soft lint
  - `knowledge-lint.sh` — soft lint (exit 0 always, 3 checks, BSD-compatible)
  - 110 existing entries migrated to new schema (0 UNRESOLVABLE)
  - E2E distillation loop validated live (gap-handback mechanism confirmed working)
- Research: Mem0/Letta/AWM/Anthropic Skills source-level study

## [2.32.0] - 2026-06-18

### Added
- **Pack Content Protection System** — 4-phase Epic: hash manifest → smart copy → conflict resolution → fork support
  - `generate_pack_meta()` — SHA-256 hash manifest per pack (`.tad-pack-meta.yaml`)
  - `copy_pack_skill_smart()` — per-file hash comparison, customized files preserved on install
  - `resolve_conflict()` — three-way conflict detection with interactive diff resolution
  - `--fork-pack <name>` / `--unfork-pack <name>` — permanently fork/unfork individual packs
  - `--list-packs` — table view of all pack statuses (policy/baseline/files)
  - `--resolve=local|upstream|ask` — conflict resolution strategy parameter
  - `.tad-conflict-backup` — automatic backup before overwrite on conflict
  - Non-TTY fallback for `curl | bash` environments

### Fixed
- sync-protocol.md: removed dangerous `rm -rf` + `install.sh --force` references (root cause of v2.30.0 pack downgrade)
- release-verify.sh: filtered `.tad-pack-meta.yaml` from structural diff to avoid noise

## [2.31.1] - 2026-06-17

### Fixed
- Installer self-check false positive on upgrade (bidirectional diff → one-directional: only flag source files missing from target)
- CLAUDE.md silently overwritten on upgrade (added marker-based merge preserving project-specific content)
- No way to reinstall same version (added --force flag, refuses downgrade)
- package.json version drift (added to release-runbook version list)
- curl|bash docs missing --yes flag for non-interactive use
- package.json files missing .agents/ directory

## [2.31.0] - 2026-06-17

### Added
- **agent-computer-interface capability pack (#26)** — 5-layer tool selection model (engine/data/hybrid/agent/desktop), two-tier capability detection (ToolSearch + shell), security-aware fallback chains. 6 references, 35+ judgment rules, 2 executable scripts
- **agent-skill-evolution capability pack (#25)** — SkillOpt-based self-improving agent judgment rules. 7 references + gate-check.sh
- **Unified *research command** — 9 separate research entries consolidated into Quick/Standard/Deep routing (default: Standard via NotebookLM)
- **6 research quality improvements** — Q1 decision point, Q2 source verification, Q3 semantic saturation, Q4 decision brief template, Q5 claim verification, Q6 feedback loop
- **SkillOpt methodology integration** — TAD methodology updated with SkillOpt research insights
- **Research decision brief template** — .tad/templates/research-decision-brief.md

### Changed
- pack-upgrade workflow migrated from research-engine to NotebookLM-based agent
- pack-dogfood workflow enhanced with regression stage

### Removed
- research-engine.workflow.js (405 lines) — replaced by Standard *research flow

### Fixed
- Sync install.sh ordering bug that silently downgraded 21 packs in v2.30.0

## [2.30.0] - 2026-06-15

### New Features
- **AI-Native Reading Companion (Epic, 4 phases)**: turn an EPUB/PDF/TXT/URL into an e-reader-grade, annotatable HTML reading surface with a live AI co-reader. Phase 2 reader (66 CPL, themed, pagination+scroll) + W3C TextQuote-anchored annotations persisted to a sidecar (survive HTML regeneration); Phase 3 localhost stdlib co-read bridge — select-to-discuss, session open/close, Socratic/synthesis-first AI, security-hardened (127.0.0.1 bind + per-start token + per-response CSP nonce + path-traversal guard + injection-as-DATA envelope); Phase 4 durable sinks (structured notes / question list / Markdown export) + multi-format adapters (PDF/TXT/URL). New `reading-companion` skill, stdlib-only (no external deps).
- **Capability Pack Quality Leveling (Epic, 6 phases)**: 21 capability packs upgraded to a dual-layer quality bar — Layer A (structure <500 lines + fixture + validation script) + Layer B (research-grounded depth with cited sources). 3 gold reference packs (web-backend / web-frontend / web-ui-design). The dual-layer bar is frozen into `capability-upgrade` Gate 2. `.agents` Codex mirror brought to parity.
- **Tier-1 Workflow Formalization**: 4 proven hand-orchestration practices canonicalized as reusable `.claude/workflows/` — handoff-review, pack-dogfood, pack-upgrade, research-engine.
- **pack-upgrade research-grounding**: the pack-upgrade workflow's Plan stage is now deep-research-grounded (research → cited report → upgrade plan whose additions trace to sources) instead of search-as-you-edit.

### Bug Fixes
- **tad.sh `detect_state`**: replaced brittle prefix-glob version routing (the `2.2*` arm had begun swallowing all 2.20–2.29.x) with numeric semver comparison; cross-major jumps now route to the migrate path (structural backup); a newer-than-target install is a no-op (never downgrades). 12 isolated-tempdir AC fixtures added.
- **Workflow StructuredOutput schemas**: wrapped 3 top-level-array schemas (rejected by the API) into object schemas — un-breaks `loop-discover` (its core discovery loop) and `epic-audit`; `surplus-scan` now warns loudly instead of silently stamping `undated`.
- **Installer deny-list drift**: `tad.sh`'s inlined `TAD_TRANSIENT` was missing `domains` (retired) vs `derive-sync-set.sh` — synced (drift-check now passes).

## [2.29.1] - 2026-06-11

### New Features
- **Pack System Unification (3 phases)**: retired YAML Domain Packs as active runtime/sync mechanism; installer single-sourcing for 7 target packs (prebuilt SKILL.md, byte-identical Claude/Codex output); `release-verify.sh platform-skills` verifier for framework-owned skill symmetry with FR7 local-skill INFO exceptions

### Documentation
- Fixed INSTALLATION_GUIDE.md and tad-help/SKILL.md version references (stuck at 2.25.0 since v2.26.0)
- Updated docs/MULTI-PLATFORM.md and docs/CODEX-USER-GUIDE.md: SKILL.md Capability Packs declared as sole active pack system

## [2.29.0] - 2026-06-10

### New Features
- **Self-Evolution Pruning (3 phases)**: retired the near-zero-yield automated loops (*dream incl. manual, *evolve, *optimize, skillify auto-detection, dream-scanner, trace-digest mining) based on measured yield: 18 machine proposals → 1 accepted (5.6%). Negative-result evidence preserved at `.tad/archive/proposals/NEGATIVE-RESULT.md`. Trace EMISSION kept for forensics.
- **3-Tier Skill Formalization** (replaces the broken skillify last mile): T1 — Blake materializes project-local skills via in-session human confirmation (AskUserQuestion mandatory; unattended forbidden); T2 — `.tad/skill-library/` master reference shelf (zero-touch deny-listed, never distributed); T3 — promotion to capability packs requires ≥2-project evidence, detected via `*harvest` cross-project slug collisions. Dogfooded on Colin声音项目 (smart-interval materialized as first real T1 skill).
- **`*harvest` command**: master-side, explicit-only review of skillify candidates across all registered projects; replaces the removed Alex startup review steps (3.56/3.57).
- **Feedback Collector (3 phases, parallel line)**: Blake generates self-contained feedback HTML alongside non-code artifacts; humans export structured JSON; Alex `read_feedback_protocol` turns it into targeted modification handoffs; Gate 4 feedback check; overlay model for spatial artifacts. `/playground` DEPRECATED.
- **TAD Friction Protocol (2 phases)**: missing dependency/auth/approval/reviewer friction is never a skip reason — status enum (READY/BLOCKED/DEGRADED_WITH_APPROVAL/EQUIVALENT_SUBSTITUTE/N_A), handoff §8.4 Friction Preflight, Gate 3/4 checks, advisory checker.
- **Codex parity gate v2 (step3b)**: DIRECTION signal + `release-verify.sh parity --fix` subcommand; dual-platform skills byte-parity now release-gated.

### Bug Fixes
- layer2-audit fail-open fixed: 0 distinct reviewers now FAIL + exit 1 (was PASS) — closes the distinct-reviewer false-PASS backlog item
- release-verify structural: target-side extra `.claude/skills` dirs (project-local skills) report as INFO, no longer fail the gate — required by the T1 local-skill model
- surplus SKILL + surplus-scan.workflow.js no longer scan retired dirs (dream-candidates, evidence/proposals)
- Downstream contamination cleanup: 25,312 stale pre-deny-list synced archive/evidence copies (~290MB) quarantined from all 14 registered projects, with per-project manifests

### Knowledge & Process
- New L2 pattern "Claims Need Carriers": every completion claim must name an on-disk carrier file with an existence AC; smoke alarms fail closed
- Incident recorded: alex-role-decay-direct-execution (cross-project destructive ops are Blake-class by definition)
- SCAND template: status defaults to draft (discoverer must not self-accept), tier/materialized_at/reference_at contract fields

## [2.28.0] - 2026-06-10

### Added
- **Migration Engine** (`migration-engine.sh`, ~1000L): 5-step path safety pipeline for declarative upgrade operations (delete/rename/merge/verify). Single `rm` choke point with TOCTOU re-validation. User-modified file detection via `git show` + graceful degradation.
- **Merge execution**: `execute_merge_entry()` with `<!-- TAD:PROJECT-CONTENT-BELOW -->` marker-based content merge. grep -F (no regex injection), mktemp temp files, 0/1/2 return convention.
- **tad.sh integration**: `call_migration_engine()` in upgrade + migrate paths. `|| engine_rc=$?` ERR-trap bypass (bash 3.2 safe). Migrate backup renamed to `.tad-migrate-backup` (no collision with engine's `.tad-backup/`).
- **\*sync integration**: step3.b3 migration engine call, `.tad-backup/` in PRESERVE list.
- **Publish gate**: `release-verify.sh migration` mode detects unmanifested file deletions/renames between tags. Hard-block on minor/major releases.
- **`migration-draft.sh`**: Generate draft manifests from `git diff --name-status` between adjacent tags.
- **12 historical manifests**: v2.19.0 → v2.27.0 complete chain (`.tad/migrations/`).
- **22 E2E fixtures**: 14 engine + 4 merge + 3 migration gate + AC17 inline.
- **Acceptance tooling**: `upgrade-acceptance.sh` (post-sync per-project verifier), `gate-exercise.sh` (real git state interception exercise).

### Changed
- Release gate graduated from shadow mode (TAD_RELEASE_GATE=warn) to hard-block after 14/14 project validation.
- tad.sh:721 comment fix ("lexicographic" → "version_le uses sort -V").
- Removed stale `.tad.backup.*` directories (superseded by engine's per-version backup mechanism).

### Architecture
- Migration manifest schema v1 frozen (`.tad/evidence/designs/migration-manifest-schema-v1.md`): 4 sections (delete/rename/merge/verify), path safety pipeline, consumer semantics contract.
- 3 Decision Records: DR-1 (backfill v2.19.0), DR-2 (user-modified detection hybrid), DR-3 (deprecation.yaml absorb).
- KA: APFS `pwd -P` case preservation (patterns/shell-portability.md).

## [2.27.0] - 2026-06-09

### Fixed
- Blake SKILL: inlined 3 circular-trigger references (ralph-loop, execution-checklist, completion-protocol) back into body — fixes Codex dogfood where Blake skipped Layer 2 / Gate 3 / completion report
- Agent message + 人话版 forgetting: added compact-resistant final output checklist to both SKILL bodies
- 人话版 quality: replaced structural compliance rules with reader-value test (3 questions + 2-3 paragraph limit)

### Added
- `skill-body-verify.sh`: body-integrity checker with 6 markers + safety floor + mirror sync + negative presence for deleted refs
- principles.md: "Circular Trigger Test" principle (14/15)
- Dual-platform native runtime architecture: Codex/Claude Code compatibility ledgers, runtime freshness verifier, drift-check release gate
- `.codex/config.toml` native policy + `.codex/agents/` evaluation framework

### Architecture
- Blake SKILL.md: 737 → 2005 lines (3 refs inlined, 2 ref-ok remain)
- Alex SKILL.md: minor additions (收尾 checklist + 人话版 rules)
- Dual-platform: both runtimes treated as first-class with independent compatibility tracking

## [2.26.0] - 2026-06-08

### New Features
- **Cross-Platform Unified SKILL**: Codex CLI now receives the same full SKILL.md files as Claude Code, installed to `.agents/skills/` via `tad.sh --platform codex`. Eliminates the compressed "Codex edition" dual-maintenance burden.
- **`--platform both`**: New install option writes to both `.claude/skills/` and `.agents/skills/` simultaneously, enabling dual-platform development in a single project.
- **Codex hooks.json**: `tad.sh --platform codex|both` auto-generates `.codex/hooks.json` with 4 lifecycle handlers (SessionStart, PostToolUse).
- **Sync multi-platform**: `sync-registry.yaml` now has a `platform` field per project. *sync routes skills to the correct platform path.
- **Platform annotations**: Alex and Blake SKILL.md contain HTML comment annotations mapping Claude Code tool names to Codex equivalents (e.g., `AskUserQuestion` → `ask_user_question`).

### Removed
- **Compressed Codex editions**: `.tad/codex/codex-alex-skill.md` and `codex-blake-skill.md` deleted (replaced by unified SKILL routing).
- **Codex launcher scripts**: `.tad/codex/codex-tad-alex.sh` and `codex-tad-blake.sh` removed (use `$alex` / `$blake` in Codex).
- **Parity infrastructure**: `codex-parity-check.sh`, `regen-codex-editions.sh`, tournament adapter, and all Codex adapter guides removed.
- **Publish parity gate**: `*publish` step3b (Codex Edition Parity Gate) removed from Alex SKILL and release-runbook.

### Fixed
- YAML frontmatter in `ai-agent-architecture` and `web-ui-design` SKILL.md now properly quotes `description` fields containing colons.

### Documentation
- `AGENTS.md` simplified: trigger-phrase table only, `$alex`/`$blake` as primary activation method.
- `INSTALLATION_GUIDE.md` Codex section rewritten with `--platform both` instructions.
- `.tad/guides/hooks-platform-mapping.md` created: documents all hook conversion rules and known limitations.
- `.tad/deprecation.yaml` v2.26.0 entry added (12 files for downstream auto-cleanup on sync).

## [2.25.0] - 2026-06-07

### New Features
- **Universal AC-Driven Gate**: Gate 3/4 now executes handoff §9.1 Spec Compliance Checklist row-by-row as the PRIMARY verification source, replacing hardcoded tsc/test/lint checks. Any project type (dev, podcast, content, e-commerce) gets meaningful quality gates through task-specific ACs.
- **Alex step1_ac_generation**: Alex auto-generates baseline ACs (tsc/test/lint) for dev projects based on task-scoped file detection. Non-dev projects get domain-specific ACs from Socratic Inquiry.
- **Rubric Evaluation Protocol**: Judge≠producer SAFETY machinery (5 VIOLATIONs, 3 verdict_shapes, decoupling firewall) extracted from the deleted deliverable branch into a universal Gate section, activated when §9.1 ACs reference rubric/judge evaluation.
- **Gate3_Verdict_Marker universal**: Telemetry marker now emitted for ALL task_types (was deliverable-only).
- **§9.1 empty guard**: Gate 3 BLOCKS if §9.1 is missing or empty (prevents silent zero-verification pass).
- **Dev-floor WARN**: Advisory warning when a code/mixed handoff touching buildable files has no compile/test AC.

### Breaking Changes
- `deliverable-handoff.md` template DEPRECATED — all task_types now use `handoff-a-to-b.md` with §9.1.
- `## Gate 3 — Deliverable Branch` and `## Gate 4 — Deliverable Branch` removed from gate/SKILL.md (logic migrated to Rubric Evaluation Protocol).
- `task_type: deliverable` frontmatter value preserved but now signals "§9.1 contains rubric ACs" instead of routing to a separate Gate branch.

## [2.24.1] - 2026-06-07

### New Features
- **npx cross-platform installer** (`bin/tad-install.mjs`): `npx github:Sheldon-92/TAD` offers interactive platform selection (Claude Code / Codex CLI) + capability-pack selection with one-line descriptions. Codex users get a slimmed install (excludes the 86K Claude-edition alex/blake SKILLs + hooks via deny-delta) → significantly lower context/quota footprint.
- **`tad.sh --platform <claude-code|codex>` + `--packs <list>`**: config-driven platform routing via `.tad/platform-codes.yaml` (deny-delta model, not allow-list). Backward compatible — no flag defaults to claude-code.

### Documentation
- README + INSTALLATION_GUIDE: added npx installation method (platform + pack selection).

### Notes
- Distribution: `npx github:Sheldon-92/TAD#v2.24.1` (pin recommended).
- Codex adapter validated end-to-end (13 capabilities) — see `.tad/evidence/codex-validation/`.

## [2.24.0] - 2026-06-07

### Added
- **Non-dev deliverable lane — categorical + checklist verdict_shapes**: Gate 3/4 deliverable branches now support `categorical` (rigor band, decoupled from the artifact's BUILD/PIVOT/KILL conclusion via an order-of-emission firewall + swap test) and `checklist` (export-spec pass/fail with a ≥1-required guard), in addition to `weighted`. product-thinking gains a dogfood-verified categorical rubric (a rigorously-argued KILL PASSes; a superficial BUILD FAILs). voice/video checklist gate-logic verified via synthetic fixture (real-content dogfood pending hardware).
- **visual-code-bridge capability** (web-frontend): React fiber source locator.
- **ai-podcast-production capability pack**: script writing with Codex review, large-chunk TTS, dual-BGM envelope-follower arrangement, show notes. Registry → 25 packs.

### Changed
- **Triple-Question KA simplified**: draft-then-confirm replaces the carve-out mechanism.

## [2.23.1] - 2026-06-03

### Added
- **Triple-Question KA**: Knowledge Assessment expanded from 2Q to 3Q (knowledge + skill + workflow pattern)
- **Skillify Step 5 — Pattern Type Routing**: after 4-gate pass, routes patterns to SKILL.md (judgment) or .workflow.js (orchestration)
- **Workflow Evaluation**: Blake KA detects workflow patterns via signal-word scanning (non-blocking, with skip_KA chain support)
- **Workflow Completion Trigger**: Alex lightweight 3Q assessment fires when Workflow tool returns agent_count ≥ 3
- **Alex .workflow.js Authoring Carve-out**: formal exception to "Alex doesn't code" for orchestration design artifacts (5-item forbidden_implementations guard)
- **Skillify Candidate `type` field**: `judgment | orchestration` routing in SCAND template frontmatter
- **Completion Report Q3 row**: Workflow Pattern Discovered row in Knowledge Assessment table

## [2.23.0] - 2026-06-03

### Added
- **Dynamic Workflow System**: 5 reusable `.claude/workflows/` scripts for deterministic multi-agent orchestration
  - `epic-audit.workflow.js` — fan-out + adversarial verification + synthesis for Epic status review
  - `gate-review.workflow.js` — per-AC verifier agents + skeptic filter (replaces single-context serial review)
  - `tournament-design.workflow.js` — N competing designers + pairwise judges + merged design (30% richer than single-agent)
  - `yolo-epic.workflow.js` — hybrid Conductor + workflow execution with budget reporting
  - `loop-discover.workflow.js` — loop-until-done discovery with dedup and dry-round stop condition
- **Cross-Platform Adapter**: `detect-platform.sh` + `tournament-codex.sh` for running tournament on Codex CLI
  - Runtime detection: TAD_PLATFORM override + workflow>codex file-based priority
  - Codex tournament uses `--output-schema` for mechanical JSON validation
  - JSON schemas in `.tad/codex/schemas/` (design, judge, merged)
- **ROADMAP**: "Dynamic Workflow Integration" theme with 6 completed phases
- **tad.sh + release-verify.sh**: `.claude/workflows/` added to sync and verification scope

### Changed
- **YOLO execution**: 240-line prose protocol replaced by 30-line invocation stub + `yolo-epic.workflow.js`
  - 4 constraint rules preserved in stub (file-as-truth, Conductor-spawned review, persistence, Blake Layer 1 only)
  - Original prose archived to `.tad/archive/protocols/yolo-execution-v1-prose.md`
- **alex/SKILL.md**: -211 lines net reduction. Added `step1_5c` (tournament option in *design), `*tournament` command, `loop_discover_option` in *optimize/*dream

### Fixed
- **YOLO stop-on-P0**: Added deterministic gate between Y4 design review and Y5 implementation — blocks implement when P0 found (Codex audit finding, Safety 2/5 → 4/5)
- **YOLO Y6 fail-closed**: All-null implementation reviewers now trigger early return instead of reporting 0 P0s
- **Tournament deep mode**: `judgePairs` undeclared variable fixed (would throw ReferenceError in ES module mode)
- **Budget label**: "budget-aware" corrected to "budget-reporting" (observation, not enforcement)

### Security
- Codex cross-model audit: 3 rounds (12/25 → 16/25 → 18/25). All P0 safety issues resolved.
- 7-experiment safety validation executed with pass/fail evidence

## [2.22.0] - 2026-06-01

### Added
- **Self-Deriving + Self-Verifying Release/Sync** — publish, sync, and install now DERIVE their file sets
  from the repo structure (deny-list) instead of hardcoded lists that silently go stale when the structure
  evolves. Replaces the recurring "release/sync missed a file" failures (e.g. `.tad/codex/` was frozen for
  a month; `tad.sh` stuck at an old version).
  - `.tad/hooks/lib/derive-sync-set.sh` — deny-list derivation, the single source of truth (a new framework
    dir is auto-included; zero-touch project data is never synced).
  - `.tad/hooks/lib/release-verify.sh` — structure-agnostic verification: `structural` (diff source==target)
    + `version` (grep for stale version refs, scoped to git-tracked files). Exit 0/1/2; `TAD_RELEASE_GATE=warn`
    shadow mode for first cutover.
  - Release-time HARD-BLOCK gate wired into `*publish` (version) + `*sync` (structural) — minor+ blocks on
    a detected omission/mismatch; advisory on patch. NOT a settings.json hook (release-time only).
  - `tad.sh` installer self-derives its copy-set (incl. previously-omitted dirs + top-level files of any
    extension), derives the version from source, runs a post-install `diff` self-check, and `--verify-denylist`
    drift-checks its inlined deny-list against the lib.
  - `release-runbook` SKILL upgraded to the derive+verify procedure; the old hardcoded 18-item version table
    and 14-dir sync list demoted to non-authoritative ("DERIVED — illustrative only").

### Notes
- This is the first release that USES the new mechanism (grep-derived version bump + shadow-mode gate).

## [2.21.0] - 2026-06-01

### Added
- **Codex-Edition Parity Mechanism** — TAD's Codex-CLI editions (Alex+Blake) now stay in sync with the
  Claude source on every release, automatically.
  - `*publish` runs a **detect-only** parity gate (`codex-parity-check.sh`) on both Codex editions:
    per-must-cover-owner-body SAFETY-constraint presence (compensation-resistant), fail-CLOSED. Drift on a
    minor+ release is a **HARD BLOCK**; advisory on patch. The gate is READ-ONLY — it never modifies editions.
  - `regen-codex-editions.sh` — a separate, human-invoked, atomic regeneration command (regen both via
    `codex exec` → parity-check → batch-replace only if both pass → human reviews `git diff` + commits).
    Keeps unreviewed LLM-generated content out of tagged releases.
  - Codex editions regenerated to current parity (they had drifted, frozen at 2026-05-04 — the deliverable
    track, research-engine, and pack-collision wiring were missing).
- `.tad/hooks/lib/codex-parity-check.sh` + `parity-criterion.md` (graduated to a stable path).

### Fixed
- `layer2-audit.sh` now recognizes the `spec-compliance` reviewer name (recurring false "1 reviewer" WARN).
- `tad.sh` `TARGET_VERSION` was stale at 2.19.1 (missed in the v2.20.0 release) — now bumped with the rest.

### Decision Records
- DR-20260601: Codex-Edition Parity Architecture (automated regeneration + decoupled release gate).

## [2.20.0] - 2026-06-01

### New Features

- **8 new agent-adjacent capability packs (16 → 24 total)** — `rag-retrieval`, `agent-memory`, `llm-observability`, `ai-guardrails`, `data-engineering`, `agent-orchestration`, `synthetic-data`, `knowledge-graph`. Each is a reference-based pack giving an agent senior-engineer judgment in that domain (named rules + specific thresholds + tool selection + anti-patterns). Auto-activate via the existing pack-awareness scan (Alex `step4_5`/`step1_5b`, Blake `1_5a`) on Chinese + English keyword match, and as native Claude Code skills. Registered in `pack-registry.yaml` with `consumes`/`produces` chain metadata.
- **Pack factory methodology (proven, reusable)** — NotebookLM deep research (Conductor-sequential, ~401 cited sources across 8 notebooks) → parallel build workflow (one agent per pack, grounded in research findings) → adversarial 2-reviewer + fix loop → real discriminative behavioral eval (WITH-pack vs knowledgeable-no-pack CONTROL).

### Quality / Validation

- **Cross-model adversarial review (Codex)** caught + fixed ~44 factual/API errors the same-model (Claude) build+review loop missed (wrong class names, deprecated APIs, OTel metric types, F2 math, etc.). 3 Codex claims were verified-and-skipped as Codex's own errors (GraphRAG Leiden levels, LangChain HITL decision count) — primary-source verified.
- **Behavioral eval status (honest)**: 7/8 packs verified via clean WITH»CONTROL discriminative delta; `data-engineering` left `pending` (CONTROL also passed — markers are common senior-DE knowledge, fixture needs tightening).
- **Measured findings** (recorded in `.tad/project-knowledge/architecture.md`): pack value is cross-vendor (Codex Δ6-9, Gemini Δ6-12) and **non-monotonic in model strength — peaks at Sonnet-tier** (strong enough to apply the full pack, weak enough to need the specifics); content-rich packs underperform on the weakest models that can't operationalize them.

### Notes

- All packs ship with `SKILL.md == CAPABILITY.md` byte-identical (installed-skill + source copies) and an `install.sh` (`--agent` portability path).
- No breaking changes. No trace schema change.

## [2.19.1] - 2026-05-30

### Bug Fixes

- **`tad.sh --yes` / `-y` non-interactive flag** — `tad.sh` had an interactive `read -p "Continue? (y/n)" < /dev/tty` (line 426) that blocked in non-TTY contexts (Claude Code Bash, CI, `curl … | bash`), making non-interactive `*sync` and `curl | bash` installs impossible. Added `--yes`/`-y` argument parsing that skips the confirmation prompt. Also hardened the cancel check to be `set -u`-safe on all paths (`${REPLY:-}`) and added an EOF guard (`read … || REPLY=""`) so a non-TTY run *without* `--yes` degrades to a clean "Cancelled." instead of an opaque `set -e` abort. Resolves the project-knowledge "Never Hand-Write What An Existing Tool Already Does" recommendation — non-interactive installs now run via `curl … | bash -s -- --yes`.

## [2.19.0] - 2026-05-30

### New Features — Observational Trace Instrumentation + ML Pack

- **v2 Observational Trace Instrumentation** — the self-evolution data layer is now functional.
  - Decision-level trace events (`gate_result`, `expert_review_finding`, `decision_point`, `reflexion_diagnosis`) now fire **observationally** — the `post-write-sync.sh` hook parses agent-written artifacts (COMPLETION `gate3_verdict:` frontmatter marker, HANDOFF §11 Decision Summary table, `## Reflexion History` blocks, `reviews/blake/<slug>/*.md` files) — instead of relying on imperative helper calls (which fired only 1 time in 328 events).
  - Fixed `handoff_created` 6× over-fire via per-(slug, day) dedup; `gate_result` re-emits only on verdict change.
  - Analyzer fixes: `*optimize`/`*evolve` expert-density schema correction (priority at top-level `.outcome`, count in `.context`) + N=0 gate-pass-rate skip guard (prevents false "Gate 2 0%" alarms when only Gate 3 is instrumented).
  - Removed the unreliable imperative `trace_reflexion_diagnosis` call from Blake's reflexion step; reflexions are now emitted from the COMPLETION report.
  - Hook **never fail-closed** (all parse paths tolerate malformed input); no trace schema change; JSON-object contexts use full detail to avoid truncation.

### Bug Fixes

- **`*sync` directory-list drift** — added `.tad/domains/` and `.tad/hooks/` to the `sync_protocol` Framework-subdirectories list in `alex/SKILL.md` (12 → 14 entries, now mirrors `tad.sh:115`). Fixes downstream projects retaining V1 trace hooks. Added a `SYNC-MIRROR` drift-prevention comment.
- **`tad.sh` version drift** — `TARGET_VERSION` was stale at `2.15` (3 minor versions behind); bumped to `2.19`.

### New Capability Pack

- **ML Training capability pack** (reference-based) — cloud-GPU training judgment rules, companion to the AI voice production pack.

### Documentation

- **Cloud compute resource awareness** embedded into Socratic inquiry and 2 other files — "hardware limitation ≠ infeasibility"; free/paid cloud GPU tiers as a resource-allocation option for ML-adjacent tasks.

## [2.18.0] - 2026-05-28

### New Features — Academic Research + Voice Production Packs

- **Academic Research Capability Pack** (7-phase Epic, 19 reference files, 4700+ lines)
  - Phase 1: ScienceClaw deep source study (285 skills analyzed, architecture-analysis.md)
  - Phase 2: Core pack build (research-protocol, literature-search, scholar-eval, zero-hallucination, statistics, writing, experiment-design, reflexion-cycle, fallback-chains)
  - Phase 3: Extract 86 ScienceClaw skills into 10 cluster references (domain-biomedical, domain-physical, domain-social, database-apis, multimodal-research, pattern-extraction, quantitative-analysis, visualization)
  - Phase 4-7: Database integration, multimodal image analysis, Python CV toolkit, pilot test (food science)
  - Includes: academic-search.sh CLI tool, image-analysis.py with OpenCV, setup-cv.sh

- **AI Voice Production Capability Pack** (8 reference files, 1317 lines)
  - Tool landscape: 13 TTS tools compared (9 Tier A with benchmarks, 4 Tier B)
  - Apple Silicon deployment rules (16GB/32GB memory budgets, MPS workarounds)
  - Voice cloning quality rules (zero-shot/fine-tuned/voice design, SIM/WER/MOS thresholds)
  - Audiobook pipeline (5-step workflow, ACX specs, ffmpeg mastering commands)
  - ChatTTS end-to-end workflow (344 lines, from real dogfood test)
  - Licensing safety (GREEN/YELLOW/RED classification for all tools)

- **Video-Creation Pack Upgrade**: ViMax agentic pipeline patterns (decomposition/intent/view/camera-tree) + behavioral examples framework with dogfood fixtures

### Documentation

- CHANGELOG, README, INSTALLATION_GUIDE, tad-help version bumped to 2.18.0
- pack-registry.yaml updated (13 → 15 packs)
- 48 new architecture knowledge entries from 7-phase Epic execution

## [2.17.0] - 2026-05-22

### New Features — Auto-Evolve + Domain Pack Freeze

- **Auto-Evolve Epic (4 phases)**: TAD now has a self-improvement pipeline
  - Phase 1: Decision-level trace schema v2 — 11 event types, env-var convention, sampling/compression, 180-day rotation
  - Phase 2: Blake Reflexion — structured failure diagnosis in Ralph Loop Layer 1 (per-iteration, not per-check)
  - Phase 3: Dream scanner — 4-pass pattern detection (grep/jq), SessionStart candidate display (STEP 3.56), `*dream --auto`, daily cron support
  - Phase 4: *optimize v2 (9 lifecycle health metrics) + *evolve v2 (cross-project v2 analysis, framework proposal staging)
- **Lifecycle Health Improvements**: `*accept --quick` (3-step lightweight archive), YOLO auto-archive safety net, startup zombie detection (STEP 3.5 + 3.55), *optimize lifecycle health metrics

### Breaking Changes

- **Domain Pack keyword router removed**: `userprompt-domain-router.sh`, `keywords.yaml`, and 4 supporting files deleted. Replaced by Capability Pack auto-awareness (Alex step4_5 + SessionStart context)
- **12 Domain Pack YAML files archived**: overlapping packs moved to `.tad/archive/domains/`. 9 YAML packs remain (hw×4, mobile×4, supply-chain-security). `startup-health.sh` now skips YAML packs that have Capability Pack SKILL.md equivalents
- **settings.json**: `UserPromptSubmit` hook section removed (keyword router was the only consumer)

### Documentation

- CHANGELOG, README, INSTALLATION_GUIDE version bumped to 2.17.0

## [2.16.0] - 2026-05-15

### New Features — Capability Pack Expansion (8→13 packs)
- **5 new capability packs** built via research-driven /capability-upgrade methodology:
  - `ai-evaluation`: 43 rules — promptfoo, deepeval, deepteam, ragas; eval frameworks, benchmarking, adversarial red-teaming, regression testing, A/B comparison (n≥550 statistical rigor), human eval calibration (ICC>0.92)
  - `web-testing`: 48 rules — Playwright, Vitest Browser Mode, k6, axe-core, MSW, Pact; unit/API/performance/accessibility/pair testing, testing pyramid strategy
  - `code-security`: 36 rules — Semgrep, Nuclei, Gitleaks/TruffleHog, Checkov, Trivy; SAST/DAST/secret detection/IaC security, four-gate pipeline architecture (exit codes: Semgrep 1, TruffleHog 183)
  - `web-deployment`: 51 rules — Vercel/Netlify/Fly.io/Coolify, GitHub Actions (SHA pinning, scoped secrets), OIDC auth, Uptime Kuma/Prometheus, blue-green/canary/atomic rollback, domain/DNS/SSL
  - `ai-tool-integration`: MCP server dev (TypeScript SDK), CLI wrapping (inner/outer loop decision), API integration (OpenAPI-to-MCP), OAuth 2.1/PKCE, tool schema design, MCP Inspector testing
- **5 NotebookLM research notebooks** created with ~400+ curated sources (GitHub-First methodology)
- **YOLO mode Epic execution**: first full autonomous Epic — research→build→validate→freeze in one session

### Domain Pack YAML Freeze
- **11 Domain Pack YAMLs deprecated**: ai-agent-architecture, ai-evaluation, ai-prompt-engineering, ai-tool-integration, code-security, product-definition, web-backend, web-deployment, web-frontend, web-testing, web-ui-design
- **Deprecation header**: `# DEPRECATED: Frozen as of 2026-05-15. Use capability pack instead.`
- **SessionStart hook**: automatically skips frozen packs (no longer injected into additionalContext)
- **9 unconverted packs remain active**: hw-circuit-design, hw-enclosure, hw-firmware, hw-testing, mobile-development, mobile-release, mobile-testing, mobile-ui-design, supply-chain-security

### Cross-Agent Validation
- **AGENTS.md**: added 13-pack routing table for Codex — keyword matching → SKILL.md path
- **Codex validation**: tested 2 tasks (code-security + web-deployment), packs loaded and rules extracted correctly

### Template Extraction
- **Capability pack template**: `.tad/templates/capability-pack-template/` — CAPABILITY.md template + reference file template + install.sh template + README
- **Documented patterns**: 3 architecture types (reference-based/deep-skill/orchestration-router), CONSUMES/PRODUCES interface, anti-slop formula, quality bar metrics

### Cross-Model Quality Audit
- **Codex audit**: 22.2/25 pack quality (3 STRONG, 2 ADEQUATE), 23/35 workflow
- **Gemini audit**: 23/25 pack quality (5 STRONG), 24/35 workflow
- **Key findings recorded**: validation theater, rule soup risk, behavioral eval needed — saved to project-knowledge/architecture.md

### Knowledge
- 4 new architecture.md entries: YOLO Audit Findings, YOLO Mode Strengths, Anti-Slop Metrics, capability pack quality bar
- OBJECTIVES.md O2-KR2 and O2-KR3 completed (Feasibility × Impact matrix + 3 Epic outlines)

## [2.15.1] - 2026-05-14

### Enhancement — Capability Pack Auto-Awareness
- **`*sync` step b2**: Automatically installs all 8 capability packs to downstream projects during sync (via install.sh --force)
- **Alex `step4_5`**: Pack awareness scan fires after intent router for all 6 user-task modes (*analyze, *express, *bug, *discuss, *learn, *experiment)
- **Blake `1_5a`**: Auto-detects relevant packs from handoff file types during *develop, independent of Alex's handoff references
- **Post-install validation**: Verifies SKILL.md YAML frontmatter after each pack install (catches silent registration failures)
- **Expert review fixes**: Separate Bash calls per pack (prevents set -e propagation), .claude/ pre-check, broadened keyword mapping, max 2 packs ranking rule

### Context
- Diagnosed: 14 downstream projects had pack-registry.yaml but zero packs actually installed as skills
- Prior activation surface: only Alex *design step1_5b (missed 99% of use cases)
- Now: Alex all modes + Blake *develop = packs loaded proactively without user intervention

## [2.15.0] - 2026-05-14

### New Features — *dream Knowledge Consolidation
- **`*dream` command**: 4-phase knowledge consolidation for Alex — Orient → Gather Signal → Consolidate → Summarize & Rebuild
- **dream-validator.sh**: Safety validator preserving MUST/MANDATORY/VIOLATION/BLOCKING keyword count + Foundational section byte-identical check
- **Candidate-only model**: Never modifies originals — produces candidate file for human review, with backup snapshot for rollback
- **`--promote` / `--rollback`**: Backup originals → replace with candidate; restore from `.tad/archive/knowledge-snapshots/`
- **Deterministic merge rules**: AMENDED+ORIGINAL pairs, identical title prefix, same handoff Context (not vague "70% overlap")
- **Safety entry protection**: Entries containing MUST/MANDATORY/VIOLATION/BLOCKING excluded from auto-merge — human-only review

### Results (first run on TAD itself)
- architecture.md: 1125 → 262 lines (**76% reduction**), 120 → 60 entries
- Safety keywords: 15 → 15 lines preserved (0 information loss)
- Foundational section: byte-identical
- 5 merge demonstrations with Supersedes: provenance
- Per-session token savings: ~30K → ~7K (~77% reduction)

### Research Foundation
- NotebookLM notebook query (49 sources) → Anthropic Dreams API + dream-skill + Mem0 patterns
- Codex+Gemini dual-model adversarial challenge (2 rounds, plan + findings)
- Key pivot: Gemini corrected research paradigm from "runtime memory" to "offline batch consolidation"

## [2.14.1] - 2026-05-14

### New Features — Research Adversarial Challenge
- **Dual-model adversarial review**: Research pipeline now has 3 challenge points (Phase 0c/4c/5b) where Codex + Gemini independently challenge Alex's research conclusions
- **5-dimension challenge framework**: Evidence sufficiency, angle completeness, assumption reliability, causal reasoning, decision support strength
- **Pass criteria**: Both models must rate ADEQUATE+ (strict — prevents single-model bias)
- **Max 2-round loop**: INSUFFICIENT triggers gap-driven re-research, hard cap prevents infinite loops
- **Experiment mode**: First 3 runs collect data from both models for comparison
- **Challenge prompt template**: `.tad/templates/research-challenge-prompt.md` with 3 adversarial variants (plan/findings/actions)

### Improvements
- **Fail-closed rating extraction**: `grep -oE` on first 5 lines, defaults to INSUFFICIENT if unparseable
- **CHALLENGE_INSTRUCTION constant**: Symmetric prompt string defined once, referenced across all phases (prevents cross-model prompt asymmetry)
- **AskUserQuestion gate**: Each challenge point requires user confirmation (respects NOT_via_alex_auto constraint)
- **Graceful degradation**: Codex/Gemini unavailable → single-model or skip with WARN

### Cleanup
- Archived Cross-Model Orchestration Epic (4/4 phases validated via 某应用项目)
- Archived 8 obsolete/promoted/done Ideas (19→11 active)
- NEXT.md rewritten: 235→75 lines

## [2.14.0] - 2026-05-14

### New Features — YOLO Mode (Autonomous Epic Execution)
- **YOLO Execution Protocol**: Alex can now autonomously drive multi-Phase Epics — spawns Blake sub-agent for implementation, runs independent reviewer sub-agents for design + code review, executes Gates, all with persistent file artifacts. Human only participates at Epic definition and final acceptance.
- **Enhanced Epic Template**: Phase Detail Blocks with Scope/Input/Output/AC/Files/Dependencies/Notes. When sufficiently detailed, Alex reduces Socratic inquiry to light tier (2-3 questions instead of 3-5).
- **Step7 Execution Mode**: After Gate 2, Epic handoffs offer 3 execution modes — manual (current), YOLO (full auto), semi-auto (pause between phases).
- **audit-yolo.sh**: 4-dimension post-execution audit script — artifact chain completeness, content truthfulness (min lines + P0/P1/P2 classification), code verification (tsc re-run), timing order. 379 lines, pure bash.
- **Dogfood Validated**: First real YOLO execution on 某应用项目 (Chinese allergen detection, 2 phases) — 39/39 audit checks passed.

### New Features — LSP Code Understanding (from v2.13.1)
- **LSP Auto-Provision**: 12-language plugin mapping, auto-detect + install + graceful fallback to grep
- **Alex step1c_lsp**: incomingCalls scope gap detection after grounding pass
- **Blake 1_5d_lsp_blast_radius**: impact analysis before implementation

### Architecture Decisions
- Conductor = Alex (not a separate role). YOLO mode is an Alex capability, not a new entity.
- Sub-agents have no Agent tool (nesting impossible). All independent review at Conductor (Alex) level.
- File is source of truth — sub-agent prompts contain only file paths, never business content.
- 34-step TAD flow mapped: 18 KEEP, 7 ADAPT, 5 SKIP, 4 REPLACE for YOLO mode.

## [2.13.1] - 2026-05-14

### New Features — LSP Code Understanding
- **LSP Auto-Provision Protocol**: Alex/Blake auto-detect project language → try LSP → install plugin if missing → graceful fallback to grep. npm prereqs auto-install; brew prereqs recommend only. 12-language mapping in `.tad/guides/lsp-language-map.yaml`
- **Alex step1c_lsp**: After grounding pass, runs LSP `incomingCalls` on modified symbols to detect scope gaps in §6 file list. Auto-adds missing callers with annotation. Directly addresses the 4-instance scope estimation drift pattern
- **Blake 1_5d_lsp_blast_radius**: Before implementation, checks blast radius via LSP `incomingCalls`. Informational only — does not block
- **Tool Quick References**: Both alex and blake reference files updated with LSP section under new "Claude Code Native Tools" heading

### Bug Fixes
- Fixed stale transition arrow in Blake 1_5c (`proceed to 1_6_tdd_check` → `proceed to 1_5d_lsp_blast_radius`)

## [2.13.0] - 2026-05-09

### New Features — Research Methodology Upgrade
- **STORM Multi-Perspective Questioning**: New `perspective_shift` strategy (#4 of 6) in step3_5 dynamic follow-up protocol. Simulates 2-3 expert viewpoints derived from OBJECTIVES.md stakeholders (Tier 1), Domain Pack reviewer personas (Tier 2), or generic [engineer, end-user, skeptic] (Tier 3). Triggers when same strategy fires 2+ consecutive rounds (tunnel detection). Includes self-loop guard and `current_depth < max_depth` overflow protection.
- **Elicit Structured Paper Extraction**: New Phase 4.5 in *research-plan. Auto-extracts Research Question, Methodology, Key Findings, Stated Limitations, Baselines Compared, and Publication Year from academic sources (arxiv, scholar, .edu, ACM, IEEE). Runs ONLY inside *research-plan, never on standalone ask. Max 5 papers per research item.
- **Auto Source Discovery**: New Phase 4b step 3c. When both fast AND deep internal gap enrichment fail (net new sources = 0), automatically searches externally via WebSearch → selects top 3 URLs → routes through source-preprocessor.sh → adds with quality probe verification → re-asks. Last-resort fallback, not primary.
- **Adaptive Seed Generation**: New Phase 4 Step 2.5. After each seed's chain + Phase 4b completes, analyzes chain findings for uncovered sub-topics. Generates new seed question with user confirmation (AskUserQuestion). Max 2 dynamic seeds total. Seeds execute after all original seeds (append to end, not insert). Dynamic seeds receive full Phase 4b treatment but do NOT trigger further adaptive seeds (prevents meta-seed explosion).

### Bug Fixes
- Bilibili handler: 4-phase fallback rewrite (CC subs → B站API → yt-dlp metadata → Jina) with per-phase `method:` audit trail
- Quality probe: structural pre-check (<500 chars → QUALITY:NONE) + improved QUALITY:NONE criteria
- Source preprocessor: bilibili-specific timeout 60s (per-handler override, not global)

### Architecture Knowledge
- Multi-Phase Handler Fallback: Fast-Fail Before Slow-Fail (bilibili ordering rationale)
- Phase-Specific method: Field as Zero-Cost Audit Trail
- LLM Protocol Index-Access Guards: Off-by-One in Array-Based Tunnel Detection

## [2.12.0] - 2026-05-09

### New Features — Source Preprocessor + Dynamic Research
- **`add-smart` command**: Auto-detects URL type (X/Bilibili/arXiv/Scholar/Substack/Medium/generic) and routes to appropriate handler for preprocessing before NotebookLM import
- **4 Handler scripts**: x-handler.sh (twitterapi.io articles + tweets), bilibili-handler.sh (4-phase fallback: CC subs → B站API → yt-dlp → Jina), scholar-handler.sh (Semantic Scholar API + arXiv PDF), jina-handler.sh (Jina Reader generic)
- **Quality verification probe**: Post-import structural pre-check (<500 chars → QUALITY:NONE) + LLM probe (QUALITY:HIGH/LOW/NONE) with false-success detection and Jina fallback recovery
- **Dynamic Research Protocol (step3_5)**: Every `ask` now auto-chains follow-up questions with 3 strategies — Follow-the-Thread (chase surprising findings), Contradiction Hunting (resolve cross-source conflicts), So-What Chain (force actionable conclusions)
- **Research chain storage**: Multi-round findings saved as structured .md to `.tad/evidence/research/{topic}/` with frontmatter metadata
- **`--no-follow` flag**: Opt-out of dynamic follow-up, preserving single Q→A behavior
- **Seed question model**: *research-plan Phase 4 reduced from 5-10 static questions to 2-3 seed questions with depth-first dynamic exploration

### Bug Fixes
- X article handler: `.content` → `.contents` (plural) jq path fix
- All handlers: added `--connect-timeout 10 --max-time 25` for stock macOS (no gtimeout)
- Jina handler: curl exit 3 on nested URLs (`|| true` fix) + empty response guard
- Scholar handler: md5 portability (`$1` not `$NF`) + title-search fallback for all-null S2 responses
- Bilibili handler: `--no-playlist` before `--` separator + `jq`/`curl` preflight

### Architecture Knowledge
- NotebookLM Source Import: "False Success" More Dangerous Than Failure (7/14 tested sources returned `ready` with useless content)
- Shell Dispatcher: set -e + Exit-10 Propagation, Portable Timeout, Set-Diff Source ID
- Expert Reviewer Premise Check: Raw CLI vs SKILL Command Distinction
- Dynamic Research Chain: Saturation Counter Must Be Explicitly Persisted

## [2.11.0] - 2026-05-08

### New Features — Capability Pack System
- **8 Capability Packs**: web-backend, web-frontend, web-ui-design, product-thinking, ai-agent-architecture, ai-prompt-engineering, research-methodology, video-creation — all migrated to `.tad/capability-packs/`
- **Pack Registry**: `pack-registry.yaml` auto-generated by `scan-packs.sh` with CONSUMES/PRODUCES/keywords/type for each pack
- **Alex Pack Orchestration (step1_5b)**: Auto-discover packs from registry via semantic matching. When ≥2 packs matched, propose serial pipeline execution order. 3-tier lookup: source dir → installed skill → GitHub install prompt
- **Blake Notebook Lookup (1_5b)**: Auto-query relevant NotebookLM notebook before implementation starts
- **Blake Research Execution (1_5c)**: When `task_type: research`, Blake loads and executes research-methodology pack's 5-phase pipeline as primary workflow
- **Research Methodology Pack**: 5-phase pipeline (Plan→Source→Curate→Analyze→Output) with state-tracking, saturation detection (3-state: SATURATED/DIMINISHING/CONTINUE), anti-hallucination guards (4 layers), PIVOT/REFINE decision logic, QCE output format, dead-end registry
- **Registry Sync to Downstream**: `*sync` distributes `pack-registry.yaml` (not pack source) to downstream projects. Install via `gh api` (private repo) or `curl` (public repo)
- **3 Capability Pack Architecture Patterns**: reference-based (web-backend), deep-skill (product-thinking), orchestration-router (research-methodology)

### Architecture
- **Capability Pack Architecture Spectrum**: Documented 3 validated patterns for pack design (reference-based / deep-skill / orchestration-router)
- **Pack-to-SKILL Relationship**: Packs are orchestration layer; LLM is the only bridge between packs (no peer-worker dependencies)
- **≤12 skill accuracy limit**: Research-backed guardrail — beyond 12 loaded skills, LLM routing accuracy degrades

### Documentation
- Updated NEXT.md with all capability pack completion records
- Research evidence: 2 NotebookLM notebooks (37 sources, 8 ask rounds total)

## [2.10.5] - 2026-05-05

### New Features — Research Routing + Action Bridge
- **CLAUDE.md Global Research Routing**: Added `深度研究` routing row to §2 使用场景 table. Deep research tasks (signal: 研究/research/调研/landscape/对比/深入) now route to `*research-notebook` CLI pipeline instead of WebSearch. Quick lookups still use WebSearch.
- **Global Skill Exclusion**: Added `研究工具排除` note suppressing `/deep-research` global skill and generic Agent web searches for research tasks. Prevents routing race where global skill wins over TAD's NotebookLM integration.
- **Standalone Research Mode**: `*research-notebook` SKILL now usable without `/alex` activation. Removed "Alex-domain only" restriction. Added "Standalone Usage" section with precedence rule (when /alex IS active, Alex's own protocols take over).
- **Research → Action Bridge (step6)**: After `*research-plan` completes, Alex offers 5 next-step options: enter *analyze design / add to NEXT.md / continue researching / save to project-knowledge / just save. Closes the gap between "research done" and "what to do next".

### Research Infrastructure
- **Persistent Research Notebook**: Created NotebookLM notebook `37cfefa5` with 49 curated sources on AI Agent Framework Landscape 2025-2026. 5 rounds of deep ask completed covering: competitive analysis, failure modes, evaluation, memory systems, domain pack activation.
- **OBJECTIVES.md**: Created project-level OKR defining 3 research objectives (competitive positioning, upgrade directions, persistent knowledge base).
- **Research Findings**: Documented in `.tad/evidence/research/2026-05-05-tad-evolution-deep-ask-findings.md`.

### Strategic Direction
- **Depth-First Capability Building**: New epic prioritizing primitive capability deepening over Domain Pack breadth. Key insight from Knowledge Activation paper: SKILL.md (action-ready recipes) > YAML Domain Packs (informational ingredient lists).

---

## [2.10.4] - 2026-05-05

### New Features — CRAG Judge Loop + Parallel Curate
- **PHASE 4b CRAG Judge Loop**: Auto-detects source gaps in NotebookLM ask answers (3 signal phrases: "sources do not contain" / "not from your sources" / "not mentioned in the provided sources"), triggers targeted `--mode fast` re-research per-notebook, re-asks with enriched sources. `max_reask_per_question: 1` prevents infinite loops; diminishing returns detection stops wasted re-asks.
- **Parallel Batch Delete**: Replaced 4x sequential `source delete + sleep 0.5` loops with `xargs -P5` two-step batch pattern (collect IDs → parallel delete with safe `"$1"` positional args). Applies to both Alex `*research-plan` Phase 2 and `*research-notebook curate` Step 1b/1c. ~2x faster on real NotebookLM API (tested: 10/10 OK, 0 rate limit errors).
- **Query Narrowing**: PHASE 4b extracts 2-3 specific noun phrases from the original KR question for targeted fast research (avoids reproducing broad search that missed intersections).
- **Zero-Source Guard**: Skips re-ask if fast research returns 0 usable new sources after error cleanup.

### Research Backing
- Autonomous Research Agents notebook (`f3d46229`) with 15 sources: identified CRAG (Corrective RAG), STORM multi-perspective, and IterDRAG reflection loop as candidate architectures. CRAG chosen for lowest cost (NotebookLM provides free gap signals).
- 某应用项目 experiment report validated 5-Phase pipeline and identified the 4 improvement recommendations that drove this release.

## [2.10.3] - 2026-05-05

### New Features — Research Methodology Upgrade (5-Phase Pipeline)
- **5-Phase Research Pipeline**: Upgraded `*research-plan` step4 from report-only to full lifecycle: PHASE 1 (Deep Research) → PHASE 2 (Auto-Curate: clean errors + dedup + tier) → PHASE 3 (Baseline Report) → PHASE 4 (Question Tree + Ask Loops) → PHASE 5 (Extract Actionable Items → AC bridge)
- **Auto-Curate**: `*research-notebook curate` now includes Step 1b (auto-clean error sources) + Step 1c (auto-deduplicate by title+domain) + source quality tiering (Tier 1/2/3 by URL pattern)
- **Question Tree**: Alex generates KR-driven questions from OBJECTIVES.md (1-3 per KR based on breadth), user confirms before executing
- **Cross-Notebook Query**: Serial query across multiple relevant notebooks with `-n` flag (stateless, no `use` state leak)
- **Research→AC Bridge**: Phase 5 extracts actionable items from ask answers, suggests AC entries for future handoffs

### Bug Fixes
- Fixed NotebookLM CLI state leak: cross-notebook loops now use `-n` flag only (no `use` command)
- Added OBJECTIVES.md existence guard in Phase 4-5 (graceful skip if absent)
- Added defensive JSON guard for `source list --json` output format changes

## [2.10.2] - 2026-05-05

### New Features — Global Skill Exclusion + Tool Quick Reference
- **Global Skill Exclusion**: Added `global_skill_exclusion` block to Alex SKILL preventing 10 global/user-level skills from shadowing TAD-specific methods (deep-research, code-review, review, consulting-analysis, security-review, frontend-design, archive:full-review, archive:security-check, archive:refactor-module, archive:deploy-prep)
- **Tool Quick Reference Cards**: Created `tool-quick-reference-alex.md` and `tool-quick-reference-blake.md` — compact CLI cheat sheets loaded at activation so Alex/Blake know CLI paths, preflight checks, and key commands for NotebookLM, Codex, Gemini, gh, and TAD hook scripts
- **Execution Mechanism Declaration**: Added explicit anti-delegation rule in `*research-plan` step4 — Alex must execute `*research-notebook` commands IN-SESSION via Bash tool, not spawn background Agent tools
- **Activation Protocol STEP 3.3**: Alex now reads tool quick reference at startup before roadmap context

### Bug Fixes
- Fixed stale version strings: Alex SKILL header (was v2.8.5), Blake SKILL header (was v2.8.5), tad.sh TARGET_VERSION (was "2.8")
- Archived 5 conflicting project-level skills that duplicated global skill functionality (research, code-review, coordinator, product)

## [2.10.0] - 2026-05-04

### New Features — Goal-Driven Research Director + NotebookLM Full Integration
- **NotebookLM Research Director**: Complete research lifecycle integration (19 commands in *research-notebook SKILL). Includes: source add-research (deep mode: 64 sources + AI synthesis), generate report + download as markdown, knowledge loop (source add local .md → queryable in 30s), fulltext extraction, quiz/flashcards for *learn mode, notebook consolidation, language set, and more.
- **Alex Research Director Behavior**: STEP 3.8 research + objective alignment scan at activation. *research-review command for portfolio management (4-category diagnostic: strengthen/maintain/pivot/close). Proactive notebook consolidation suggestions. Research citations in handoffs.
- **`*research-plan` Command**: Autonomous goal-driven research — reads OBJECTIVES.md, identifies gaps, generates research plan, user confirms, Alex executes via NotebookLM. Updates objective coverage status.
- **OBJECTIVES.md (OKR Format)**: Business objective definition template. Alex reads at startup and checks research coverage against Key Results.
- **Blake NotebookLM Access**: Read-only + controlled ingest channel (10 allowed / 9 forbidden commands with default-deny rule).
- **Cross-Model Invocation Guide**: Best practices for calling Gemini/Codex as sub-agents from Claude Code.

### Bug Fixes
- Fixed setup-notebooklm.sh pinning deprecated notebooklm-py 0.1.1 → now pins 0.3.4
- Fixed NotebookLM CLI auth preflight: uses `auth check --test` instead of file-exists check

### Documentation
- New: `.tad/templates/objectives-template.md`
- New: `.tad/guides/cross-model-invocation.md` (Codex/Gemini sub-agent best practices)
- Updated: `.tad/cross-model/capabilities.yaml` (+89 lines — fulltext, quiz, flashcards, language capabilities)
- 3 new architecture.md knowledge entries (version deprecation, capability matrix, knowledge feedback loop)

---

## [2.9.1] - 2026-05-03

### New Features — Cross-Model Orchestration + NotebookLM Knowledge Layer

#### Cross-Model Orchestration (EPIC-20260503)
- **NEW**: `*research-notebook` skill — 8-command NotebookLM integration (create/add/ask/list/sync/curate/archive/use)
- **NEW**: `.tad/cross-model/capabilities.yaml` — pluggable capability catalog for cross-model abilities
- **NEW**: `.tad/research-notebooks/REGISTRY.yaml` — notebook lifecycle management (active/dormant/archived)
- **NEW**: `.tad/cross-model/setup-notebooklm.sh` — one-time auth setup with persistent venv
- **NEW**: Alex SKILL integration — `research_notebook_awareness` in *discuss + `step2_5_notebook_check` in Research Decision Protocol
- **NEW**: Fallback chains in config-workflow.yaml (research / image_generation / code_review)

#### Cross-Model Capabilities Verified
- **Codex Image-2**: GPT Image-2 image generation via `codex exec --full-auto` (architecture diagrams, UI mockups)
- **NotebookLM**: Multi-source knowledge base (YouTube + PDF + web) with cross-source reasoning via CLI
- **Gemini CLI**: Accessible from sub-agents (`gemini -p`), DEFER for research (needs symmetric-prompt retest)

#### Architecture Findings (8 new entries in architecture.md)
- Gemini CLI `-p` flag required for non-TTY invocation
- Codex stderr noise is benign — exit code is source of truth
- `codex exec review --commit` incompatible with `--full-auto [PROMPT]`
- Gemini CLI `-p` mode is read-only (no write_file/shell)
- Gemini regex uses PCRE — validate with BSD grep -E before use in hooks
- NotebookLM YouTube source strategy: conference/official videos with captions
- Cross-model prompt symmetry is load-bearing for fair comparison
- NotebookLM cross-source quality: 5/5, cites video content inline

## [2.9.0] - 2026-05-02

### New Features — Codex CLI Support

#### Codex CLI Adapter (`.tad/codex/`)
- **NEW**: Codex CLI adapter — run full TAD workflows on OpenAI Codex CLI as a fallback when Claude Code quota is exhausted
- **NEW**: Launchers: `bash .tad/codex/codex-tad-alex.sh` / `codex-tad-blake.sh` — one-command Codex TAD sessions with `--dry-run` and `--extract-only` flags
- **NEW**: Static Codex-edition SKILL files (25KB Blake, 35KB Alex) — stripped Claude Code-only tools, preserved all constraint rules (18 / 52 MUST/MANDATORY/VIOLATION lines)
- **NEW**: Portable extraction: `portable-rules.md` (classification) + `portable-extract.sh` (export helper)
- **NEW**: 4 operation guides: `manual-gates.md`, `sequential-review.md`, `socratic-fallback.md`, `expert-review-sequential.md`
- **NEW**: INSTALLATION_GUIDE Codex CLI Setup chapter
- **NEW**: release-runbook Codex Adapter Smoke Test — 5-step verification, hard block on minor+ releases

#### Validation
- Phase 0 spike: 5/6 PASS | Phase 1 build: 13/13 ACs PASS | Phase 2 dogfood: `codex exec --full-auto` CONFIRMED, write access confirmed, both personas operational

#### Known Limitations
- ChatGPT sandbox: write access confirmed in testing; use interactive mode if writes fail in other environments
- No AskUserQuestion: options presented as numbered text; no parallel sub-agents; gpt-5.5 default

## [2.8.5] - 2026-04-28

### New Features

#### Compact Recovery — Two-Layer Session State Persistence
- **CLAUDE.md §4.5**: Post-Compact Recovery self-check — agents verify identity + task state before every response
- **Blake SKILL `session_state_protocol`**: Session state written at 4 key moments (init, Layer 1 pass, Layer 2 rounds, completion)
- **Alex SKILL STEP 3.7**: 5-case routing on startup based on session-state.md (resume, Blake-done detection, stale skip)
- **`post-write-sync.sh`**: `update_session_state_metadata()` — hook updates timestamps when HANDOFF/COMPLETION files are written
- **New template**: `.tad/templates/session-state-template.md` with Big Picture fields (Goal, Why Now, Key Constraint, Success When)
- **`.gitignore`**: session-state.md excluded (runtime file, not versioned)

### Purpose
Prevents agent identity and task progress loss after Claude Code context compaction (Sonnet 4.6 shorter context triggers auto-compact, causing agents to forget their role and current handoff).

## [2.8.4] - 2026-04-27

### New Features — Token Efficiency Bundle (4 levers)

#### L1 — Tiered Layer 2 Reviewer Count by `task_type`
- **Blake SKILL `gate3_v2.layer2_expert_review.hard_requirement_distinct_reviewers`**: Layer 2 reviewer count is now task_type-aware:
  - `task_type: code` OR `mixed` → ≥2 distinct sub-agents (current rigor)
  - `task_type: yaml` OR `research` OR `doc-only` → ≥1 distinct (code-reviewer required)
  - `task_type: e2e` → ≥2 distinct (test-runner + code-reviewer or equivalent)
  - Fallback (missing/unrecognized task_type) → Tier 1 ≥2 (NFR1 + NFR4 silent quality loss prevention)
- **Alex SKILL `acceptance_protocol.step4c`**: New step 3.5 reads handoff frontmatter `task_type`, applies tier rule; step 4 Interpret adds tier-aware PASS/`LAYER 2 TIER UNDER-MET` WARN branches
- **Token savings**: ~60K per yaml/research/doc-only handoff (1 fewer reviewer)

#### L2 — Lazy Knowledge Load
- **Alex SKILL `handoff_creation_protocol.step0_5`**: Reordered from "read all 9 project-knowledge files" to "identify task keywords → read README index → match → read only matched category files"
- Inclusivity rule preserved (`relevant_knowledge` MUST include all matches; "false positives acceptable, false negatives are not")
- `stale-knowledge-check.sh` advisory call preserved
- **Token savings**: ~30-50K per handoff (skip 3-4 unrelated category files; architecture.md still loaded for most handoffs as default)

#### L4 — `*express` Default-ization (≤3 → ≤5 files)
- **Alex SKILL `express_path_protocol.scope_constraints.file_count_max`**: 3 → 5
- **Alex SKILL `express_path_protocol.when_NOT_appropriate`**: ">3 files" → ">5 files" (P0 fix from 2-expert review — was missed in initial draft)
- More cleanup/config handoffs eligible for `*express` (skips Socratic + ≥1 reviewer instead of ≥2)
- AR-001 mechanical SKILL grep anchor (`expert review.*code-reviewer`) preserved
- **Token savings**: ~250-280K per handoff that newly fits `*express` scope (Socratic skip + 1 fewer reviewer)

#### L6 — Narrow-Scope Expert Prompts
- **Alex SKILL `expert_prompt_template`** (line 2167): replaced from "FILE + FOCUS AREAS" stub with structured narrow-scope template
  - REQUIRED READS: §6 (Implementation Steps) + §9 (Acceptance Criteria) + §10 (Important Notes) + specific files in §7
  - OPTIONAL READS: §3 / §4 / §11 (only if §6 ambiguous)
  - NOT ALLOWED: free-grep wider codebase (except explicit blast-radius checks)
- **Blake SKILL `layer2_expert_review.expert_prompt_template`** (new sub-section): byte-symmetric with Alex template, oriented to post-impl reviewer context (diff + §6 + §9 instead of full handoff)
- **Token savings**: ~50% per sub-agent review (~115K → ~50-60K), 4 reviews per handoff = ~240K savings per Standard architecture handoff

### Total Estimated Savings
- Architecture-heavy week (most handoffs ≥5 files / code task_type): **~30-35% per handoff**
- Mixed week: ~25-30% per handoff
- Cleanup-heavy week (most handoffs newly fit `*express`): up to ~40% per handoff
- Quality防线 fully preserved (4-reviewer count unchanged for code handoffs; only context narrowed)

### New Features — Cleanup + Linear Removal (commit 2209648)
- **Linear integration removed** across 5 files (Alex STEP 3.7 startup full sync + `*accept` step4b_linear_sync + config-platform.yaml linear_integration section + config.yaml description/contains + handoff template `**Linear:**` field + post-write-sync.sh hint) — user judged feature unused
- **`*accept` slim**: Removed duplicate `step0b_evidence_check` (was strict subset of `acceptance_protocol.step4b`)
- **Domain Pack router hook → passive mode**: `userprompt-domain-router.sh` no longer injects `additionalContext` into agent context; keyword scoring + `.router.log` write preserved for future trace analysis
- **YAML structural fix**: `important_notes` dedented to top-level in config-platform.yaml (was incorrectly nested under linear_integration)
- Aligns with 2026-04-15 mechanical-enforcement-rejected lesson: smoke alarm > auto-extinguisher

### Bug Fixes — Pre-Publish Cleanup (commit 95b154b)
- **3 dangling consumers of removed `additionalContext` injection migrated to read `.router.log`**:
  - `.tad/hooks/run-phase2b-tests.sh`: Python `run_case` parser
  - `.tad/evidence/acceptance-tests/phase1-state-consistency/AC-P1.4-router-event-filter.sh`: Bash `_assert_match`
  - `.claude/skills/release-runbook/SKILL.md`: per-project smoke test (would have BROKEN every downstream `*publish` smoke test if not fixed)
- **Phase 2b regression test recovery**: 5/30 → 30/30 PASS
- **AC-P1.4 acceptance test recovery**: 0/7 → 6/7 PASS (1 perf bench dev-host variance, not regression)
- **BUSINESS-VALUE-FIRST RULE installed** (Alex SKILL step7 + Blake SKILL step8): handoff/completion 人话版 must lead with what user gains, not with file counts / expert findings / P0 numbers

### Migration Notes
- **No breaking changes for active code** (Linear integration was optional and unused; removal is config-section deletion only)
- New frontmatter fields `skip_knowledge_assessment` and `gate4_delta` continue to default to safe values when absent
- Domain Pack router hook passive mode: agents no longer see "⚠️ 检测到任务匹配 Domain Pack..." injection — pack catalog still injected via SessionStart hook for awareness
- `claude.ai` Linear MCP connection unaffected — only TAD's automatic sync was removed
- `deprecation.yaml` "2.8.4" entry lists files modified for downstream sync awareness
- `*express` widening (≤3 → ≤5 files): more handoffs naturally fit `*express` scope going forward — review your in-flight handoff drafts

### Documentation
- README.md / INSTALLATION_GUIDE.md / tad-help SKILL.md: version banner + tagline updated to "Token Efficiency + Linear Cleanup + Hook Passive Mode"
- README.md version history table: new v2.8.4 row
- `.tad/project-knowledge/architecture.md`: 5 new entries (cleanup scope-estimation drift / AC self-leak / pre-handoff vs post-impl reviewer scope / AC verification drift recurring 4-6 phases / honest_partial protocol real use validation)

### Known Issues Carried Forward
- **AC verification command literal-form drift**: 6 consecutive phases exhibited INTENT-PASS-LITERAL-FAIL on §9.1 verification commands. Recommended Phase-7+ Epic to operationalize "Alex MUST dry-run AC verification commands during handoff drafting" via PreToolUse hook on handoff Write. Tracked in NEXT.md.
- **L6 placeholder substitution**: `{list_of_files}` and `{blast_radius_grep_patterns}` placeholders introduced in expert_prompt_template but no Alex SKILL step populates them at runtime. v2.8.5 sub-handoff candidate to wire substitution.
- **Token savings unmeasurable from diff**: ~30-35% claim is estimate-only. v2.9.0 `*evolve` schema may add `est_input_tokens` field to gate4_delta for empirical measurement.

## [2.8.3] - 2026-04-15

### New Feature — Layer 2 Audit (smoke-alarm replacement for Epic 1)
- **`.tad/hooks/lib/layer2-audit.sh`** (88 lines): Utility script invoked by Alex `*accept` step4c. Validates Blake's Layer 2 reviewer artifacts exist on disk (`.tad/evidence/reviews/blake/<slug>/` with ≥1 ≥200B md file). Non-hook, non-blocking, zero `.claude/settings.json` footprint — no dogfood-paradox risk
- **Alex SKILL `acceptance_protocol.step4c`**: Runs audit between business AC verification and Knowledge Assessment. FAIL → red-flag warning in verdict (does NOT block acceptance — human accepter decides)
- **Blake SKILL `completion_protocol.step3c` — Slug Contract (MANDATORY)**: Blake MUST write reviewer artifacts to `.tad/evidence/reviews/blake/<slug-from-handoff-filename>/` with exact slug from regex `^(HANDOFF|COMPLETION)-\d{8}-(.+)\.md$` $2. No abbreviation, no case change, no suffix
- **Fixture matrix**: 11 cases (4 slug-validation negatives + 5 FAIL scenarios + 2 independent dogfood) — all PASS

### SKILL Hardening (from archived Phase 3.A work)
- **Alex SKILL `anti_rationalization_registry`**: 5 named rationalization patterns (AR-001 express-exempt / AR-002 small-edit / AR-003 spike-exempt / AR-004 perf-borderline / AR-005 knowledge-default) with explicit `must_scan_before` list. Soft reminders, zero runtime cost
- **Blake SKILL `honest_partial_protocol`**: Mandates `Overall: PARTIAL-GO` with explicit AC conflict statement when handoff ACs contradict — replaces silent AC-picking
- **Alex SKILL `handoff_creation_protocol` step0_5**: AC Conflict Matrix self-check before finalizing AC list
- **Alex SKILL `acceptance_protocol.step7`**: Raw-TSV recompute for Gate 4 verification integrity

### Product Decision — Epic 1 Mechanical Enforcement Cancelled
- **Epic 1 (EPIC-20260413-symmetric-quality-enforcement)** cancelled mid-Phase-3 implementation after dogfood paradox: Phase 3.C activated PreToolUse hook → `dep-guard.sh` PATH pin missed Apple Silicon Homebrew (`/opt/homebrew/bin`) → jq/yq not found → fail-closed denied ALL Claude tool calls → user had to manually `git checkout` in a separate terminal to recover
- **Technical verdict**: all 4 prior phases (1a/1b/1c/2) PASS — mechanism works. **Product verdict**: single-user CLI threat model doesn't justify "Claude tools can be totally locked out via minor env bug" cost
- **Archived**: Phase 3 handoff + 3 expert reviews + v2 extracts in `.tad/archive/spikes/phase3-attempt-20260415/`; Phase 3.B hook code in `.tad/archive/spikes/phase3-hooks-prototype/`
- **Knowledge**: `.tad/project-knowledge/architecture.md` entry "Mechanical Enforcement Rejected on Single-User CLI - 2026-04-15" — core lesson: LLM alignment ≠ must intercept tools; deployment threat model determines mechanism

### Documentation
- CHANGELOG entry for this release (you're reading it)
- README version history row for v2.8.3
- Epic 1 cancellation notes inline in archived Epic file

### Migration Notes
- **No breaking changes**. Existing `.claude/settings.json` hooks unchanged — v2.8.3 adds NO new hook registration
- SKILL additions are pure prose; downstream agents will pick them up on next session start
- `layer2-audit.sh` is opt-in via Alex SKILL; if downstream projects haven't synced the Alex SKILL, audit simply won't run (no error)

## [2.8.2] - 2026-04-08

### New Features — Domain Pack Auto-Loading Hook (Epic 1)
- **UserPromptSubmit keyword router hook**: `.tad/hooks/userprompt-domain-router.sh` — production `type: command` hook that classifies user messages against 20 Domain Packs using deterministic keyword matching (no LLM calls)
- **20-pack keywords database**: `.tad/hooks/keywords.yaml` — hand-curated, zero cross-pack collisions, ≥3 unique anchors per pack, Chinese + English coverage
- **One-shot generator**: `.tad/hooks/generate-keywords.sh` — English-heuristic baseline generator for future pack additions
- **Regression test harness**: `.tad/hooks/run-phase2b-tests.sh` — standalone 30-case integration test + latency microbench
- **Performance**: 30/30 = 100% accuracy, 81ms median latency (2.4x under 200ms target)
- **Kill-switch**: `TAD_DOMAIN_ROUTER=off` env var OR `.tad/hooks/.router-disabled` file
- **Structured log**: `.tad/hooks/.router.log` (size-rotated, privacy-safe, no prompt content)

### Bug Fixes
- **tad.sh deprecation cleanup**: `copy_framework_files()` now reads `.tad/deprecation.yaml` and deletes files listed for deprecation ≤ current version (fixes 2.8.1 cleanup that never actually executed — downstream projects still had old `/tad-alex`, `/tad-blake` slash commands)
- **tad.sh hooks copy**: added `hooks` to framework subdirectories copy list (was missing)
- **config.yaml stale version**: was 2.8.0 since 2.8.1 release, now 2.8.2

### Epic 1 Architecture Journey (3 spikes → production)
- **Phase 1**: Light TAD spike validated `UserPromptSubmit` hook exists + Haiku accuracy 93.75% (`type: command` proof)
- **Phase 2a**: Contract micro-spike proved `type: prompt` is permission-gate-only — Architecture A DEAD, pivoted to Architecture C
- **Phase 2b**: Production `type: command` keyword router shipped with 100% accuracy
- **Knowledge captured**: 4 new architecture.md entries (hook perf single-awk pattern, `claude -p` as valid testing channel, keyword uniqueness > count, Epic architecture pivot through successive spikes)

### Documentation
- README.md, INSTALLATION_GUIDE.md, tad-help SKILL version refs updated 2.8.0 → 2.8.2
- CHANGELOG retroactive 2.8.1 entry added below

## [2.8.1] - 2026-04-04

### Refactor — Commands Consolidation
- **Commands → Skills migration**: 18 `.claude/commands/*.md` files merged into `.claude/skills/*/SKILL.md` (single source of truth)
- `/alex`, `/blake`, `/gate`, `/tad-maintain` etc. are now skill invocations
- Path references updated across 10+ files (tad.sh, config files, docs)
- `domain_pack_awareness` added to `*discuss` mode
- **Deprecation registry**: `.tad/deprecation.yaml` added with 18 command file entries for sync cleanup
- **Known bug (fixed in 2.8.2)**: deprecation cleanup was never actually applied — `tad.sh` didn't read deprecation.yaml. Fixed in 2.8.2.

## [2.8.0] - 2026-04-03

### New Features — Self-Evolving Framework
- **Execution Trace Recording**: PostToolUse hook auto-records file events (JSONL)
- **Step-Level Trace**: trace-step.sh CLI for Domain Pack step start/end recording
- **`*optimize` Command**: Analyze project traces → propose Domain Pack + Project Knowledge improvements
- **`*evolve` Command**: Cross-project trace aggregation → propose TAD framework improvements
- **Human Approval Workflow**: PROPOSAL YAML schema + AskUserQuestion approval + safety constraints
- **Quality Gate Hooks**: pre-accept-check.sh (BLOCK without COMPLETION), pre-gate-check.sh (BLOCK Gate 3 without evidence)

### Domain Packs (20 packs, 78 tools across 5 chains)
- Phase 1 Web: product-definition, web-ui-design, web-frontend, web-backend, web-testing, web-deployment
- Phase 2 Mobile: mobile-ui-design, mobile-development, mobile-testing, mobile-release
- Phase 3 AI: ai-agent-architecture (9 caps incl self-improvement), ai-prompt-engineering, ai-tool-integration, ai-evaluation
- Phase 4 Hardware: hw-circuit-design, hw-enclosure, hw-firmware, hw-testing (research supplement: +4 steps, +2 tools)
- Phase 5 Security: supply-chain-security (litellm-class attack detection), code-security (SAST + DAST + secrets + IaC)
- tools-registry.yaml: 78 tools across all packs
- Domain Pack creation template + HOW-TO guide + ROADMAP

### Knowledge Assessment Pipeline Fix
- Gate 3/4 tables upgraded: Action → Evidence column (file path + entry title required)
- "Yes" without evidence = Gate FAIL enforcement
- Alex step7 split: A (verify Blake's Gate 3 knowledge) + B (write own Gate 4 knowledge)
- Handoff step0_5: keyword-based semantic scan of all knowledge entries for exhaustive matching

### Domain Pack Workflow Integration (2-Point Injection)
- design_protocol step1_5: Domain Pack Loading with AskUserQuestion confirmation
- handoff step1a: Domain Pack Injection — quality_criteria as advisory ACs, anti_patterns to Important Notes
- Both points have skip_conditions for Light TAD and no-match scenarios

### AI Agent Self-Improvement
- self_improvement_design capability with 6-step design process
- 6-environment reference table (OpenClaw, LangSmith, Firebase RC, Langfuse, Claude Code, Enterprise)
- Based on production research (Meta-Harness, EvoAgentX, NeMo Guardrails, DeerFlow)

### Quality Enforcement
- pre-accept-check.sh: BLOCK *accept without COMPLETION report (exit 2)
- pre-gate-check.sh: BLOCK /gate 3 without evidence (cold-start safe)
- Enhanced post-write-sync.sh: COMPLETION→Gate3 reminder, HANDOFF→expert review 4-step checklist, Ralph Loop→workflow reminder
- Batch expert review of all 6 initial Domain Packs (4 P0 fixed)

### Quality Chain Full Repair (4-Phase Epic)
- **Root cause**: v2.7 slimming misclassified constraint rules as mechanical instructions
- **Three-layer defense**: Prompt (what to do) + Template (how to record) + Hook (did you do it)
- Phase 1: Handoff YAML frontmatter (task_type/e2e_required/research_required) + completion-report Gate 3 v2 structure + Knowledge Assessment + Evidence Checklist
- Phase 2: Blake EXECUTION CHECKLIST (4 stages + task_type branching + 7 anti-rationalization comments) + frontmatter_compliance mandatory rule
- Phase 3: Alex step1b frontmatter validation + step4 AC-by-AC verification table + step4b evidence completeness check + Knowledge Assessment enforcement + step0b archive safety net
- Phase 4: pre-gate-check.sh comprehensive Gate 3 checks (evidence files, Ralph Loop state, conditional E2E/research BLOCK, Git dirty check)
- Hook Coverage Boost: 8 content-level checks (evidence non-empty, Knowledge Assessment filled, Evidence Checklist checked, Gate 3 FAIL→BLOCK, AC count matching, Ralph Loop layer2 completion, expert review ≥2, commit hash non-placeholder)
- Hook coverage: 2.5% → ~35-40% (from 3 rules to ~45 rules)
- New architecture learning: Three-type rule classification (judgment / mechanical / constraint)

### Architecture Knowledge
- Domain Pack Step Model: Type A (doc) / B (code) / Mixed
- Hook path matching: *.tad/ for relative+absolute
- Judgment-only skill files: 76% reduction safe when hooks handle automation
- Claude Code enforcement priority: deny > hooks > allow
- **Three-type rule classification**: judgment (keep in SKILL.md), mechanical (move to hook/config), constraint (NEVER remove — anti-LLM-shortcut guardrails)

## [2.7.0] - 2026-03-31

### Breaking Changes — Hook-Native Architecture Rebuild

- `settings.json` rewritten to Claude Code native format (hooks + permissions)
- Alex SKILL.md reduced from 2528 to 570 lines (78% reduction)
- Blake SKILL.md reduced from 1052 to 283 lines (73% reduction)
- CLAUDE.md reduced from 155 to 69 lines (56% reduction)

### New Features

- **Hook Infrastructure**: SessionStart health check, PostToolUse workflow reminders
- **PreToolUse Prompt Hook**: Haiku-based intelligent gating for Write/Edit operations
- **Native Claude Code Integration**: settings.json uses Claude Code's hook system directly

### Architecture Changes

- 5-layer architecture: CLAUDE.md router → settings.json hooks → .tad/hooks/ scripts → Skills (judgment-only) → Config YAML
- Hook event keys confirmed PascalCase (PostToolUse, PreToolUse, SessionStart)
- additionalContext injects as `<system-reminder>` (system-level authority)
- Enforcement priority: permissions.deny > hooks > allow > user prompt

### Context Optimization

- Total context footprint reduced ~76% (59K → 14K tokens)
- Hook scripts execute externally (zero context cost)
- Skills contain only judgment logic (Socratic inquiry, intent routing, design decisions)

### Known Limitations

- `allowed-tools` frontmatter not enforced in Claude Code v2.1.88
- Per-skill hooks in frontmatter not implemented
- PreToolUse prompt hook adds ~2-5s latency per Write/Edit (Haiku round trip)
- `permissions.deny` only works at tool-name level (no path patterns)

### Migration Notes

- Old settings.json backed up as `.claude/settings.json.v2-backup`
- Hooks require `jq` installed (with grep fallback)
- TAD v2.7 should NOT use `bypassPermissions` mode (deny rules don't work in bypass)

## [2.6.0] - 2026-03-25

### Added — 4D Pair Testing + Autoresearch + Linear Integration

- **4D Protocol Pair Testing** (Discover→Discuss→Decide→Deliver)
  - Core methodology upgrade: decisions made at discovery time, not deferred
  - Leverages 1M context window for in-session decision-making
  - Updated test-brief-template.md + pair-test-report-template.md
  - "Solutions Decided" table added to Round summaries and reports

- **Autoresearch Optimization Mode** (Ralph Loop Layer 0.5)
  - Autonomous optimization loop for tasks with numeric targets
  - Inspired by Karpathy's autoresearch: modify → benchmark → keep/discard → repeat
  - Git commit/reset as state management, safety anchor tags
  - Scope enforcement, circuit breaker (5 consecutive failures), max 50 iterations
  - Config: `optional_features.autoresearch_mode` (opt-in, default enabled)
  - New template: `.tad/templates/optimization-program.md`

- **Linear Kanban Integration** (Cross-Project Human Dashboard)
  - Linear MCP Server integration for cross-project time/energy management
  - 4 projects: Menu Snap, TAD, OpenClaw Agents, Sober Creator
  - `step4b_linear_sync` in Alex *accept flow (non-blocking, explicit ID linking)
  - `linear_integration` section in config-platform.yaml
  - Optional `**Linear:**` field in handoff template header

- **Linear Auto-Sync** (NEXT.md → Linear One-Way Sync)
  - `step3.7_linear_sync` in Alex activation protocol (startup full sync)
  - NEXT.md sections map to Linear statuses (In Progress/Todo/Backlog/Done)
  - Linear ID writeback `[XXX-NN]` to NEXT.md for reliable matching
  - Max 10 creations per startup, skip untagged completed items
  - Conflict detection (file modification time check)

### Removed

- **Mode A (Chrome MCP / Claude Desktop)** from pair testing templates and commands
  - Only Mode B (Claude Code + Playwright) remains

### Changed

- `config-platform.yaml`: added `linear_integration` with `auto_sync` section
- `config-execution.yaml`: added `autoresearch` section
- `tad-alex.md`: added step3.7 (Linear sync) + step4b (enhanced) + 4D pair testing refs
- `tad-blake.md`: added step 1_8 + 1_9 (autoresearch optimization loop)
- `pair-test-report-template.md`: added Section 2c (Per-Round Findings & Decisions)
- Removed "Claude Desktop" references from tad-test-brief.md, tad-help.md, tad.md

---

## [2.5.0] - 2026-03-23

### Added — Superpowers-Inspired Tactical Upgrades

- **Spec Compliance Reviewer** (Ralph Loop Group 0)
  - New `spec-compliance-reviewer` subagent runs BEFORE code-reviewer
  - Separates "did we build the right thing?" from "did we build it right?"
  - Blocking: Group 1 cannot start until Group 0 passes
  - Handoff template gains optional §9.1 Spec Compliance Checklist

- **Anti-Rationalization Tables**
  - 12 entries across 3 categories: Socratic bypass (4), Gate bypass (5), Terminal isolation bypass (3)
  - Standalone guide: `.tad/guides/anti-rationalization-tables.md`
  - 8 inline embeds across `tad-alex.md`, `tad-blake.md`, `CLAUDE.md`

- **TDD Enforcement Skill** (opt-in)
  - `.tad/skills/tdd-enforcement/SKILL.md` with RED-GREEN-REFACTOR cycle
  - Config toggle: `optional_features.tdd_enforcement.enabled: false` (default OFF)
  - Blake `1_6_tdd_check` step in develop_command
  - 5 TDD-specific anti-rationalization entries

- **Micro-Tasks Template**
  - Optional §6.1 Micro-Tasks section in handoff template
  - 2-5 minute tasks with file paths + verification commands
  - Recommended for Full/Standard TAD, skip for Light

- **Pressure Testing Methodology**
  - `.tad/guides/skill-pressure-testing.md` — RED-GREEN-REFACTOR for rules
  - Metrics: Rule Hold Rate, Bypass Discovery Rate, False Positive Rate
  - Worked example: Socratic Inquiry rule

- **Git Worktree Integration** (opt-in)
  - `*develop --worktree` creates isolated branch for implementation
  - 4 finishing options: merge / PR / keep / discard
  - Config: `optional_features.git_worktree.enabled: true`
  - Edge cases: existing branch, merge conflicts, non-git repo

### Changed
- `loop-config.yaml` v1.1 → v1.2 (Group 0 added)
- `expert-criteria.yaml` v1.1 → v1.2 (spec-compliance-reviewer entry)
- Ralph Loop summary format includes spec-compliance column

### Research
- Session Hook Technical Spike: Verdict ⚠️ PARTIAL — hooks work but session start overhead is only ~8.5% of total context. Architecture already well-optimized. Knowledge: "Measure Before Optimizing" pattern.

---

## [Unreleased] - 2026-02-01

### Added

- **Epic/Roadmap Multi-Phase Task Tracking**
  - `epic-template.md` with derived status design (no independent Status field)
  - Directory structure: `.tad/active/epics/`, `.tad/archive/epics/`
  - Alex `step2b`: Epic Assessment in Adaptive Complexity protocol
  - Alex `step2b_epic_update`: Epic update in `*accept` flow (after handoff archive)
  - Alex `epic_linkage`: Concurrent control in handoff creation protocol
  - Handoff template: optional `**Epic:**` field
  - `config-workflow.yaml`: `epic_lifecycle` section (constraints, derived status, health checks)
  - CLAUDE.md §2.1: Epic rules (lifecycle, sequential constraint, error handling)
  - `tad-maintain`: 7 Epic check types (STALE, ORPHAN, DANGLING_REF, BACK_REF_MISMATCH, STUCK, OVER_ACTIVE, OVER_LIMIT)
  - `tad-help`: Epic/Roadmap documentation section

- **CLAUDE.md Router Architecture (先补后砍)**
  - Phase 1: 13 execution rules backfilled to agent files (`tad-alex.md`, `tad-gate.md`, `tad-blake.md`)
  - Phase 2: `CLAUDE.md` rewritten from 657→109 lines (router pattern)
  - Phase 3: Alex config loading optimized from 5→4 modules (dropped `config-execution`)
  - Router preserves all enforcement markers: BLOCKING, VIOLATION, CRITICAL
  - Backup: `.tad/backups/CLAUDE.md.pre-slim-backup`
  - 3 expert reviews, 9 P0 resolved, 24/24 verification criteria passed

### Changed

- **Pair Testing Redesign**: Human-initiated, Alex-owned
  - Trigger moved from Gate 3 (Blake auto-generates) to Gate 4 (Alex evaluates, human decides)
  - `test-brief-template.md` Section 6 rewritten as Claude Desktop collaboration guide (4 subsections)
  - New `pair-test-report-template.md` for standardized report output
  - `config-workflow.yaml`: Updated `pair_testing.brief.trigger` to Gate 4 + Alex
  - `tad-blake.md`: Removed `step4b_generate_test_brief` and message line
  - `tad-alex.md`: Added `step_pair_testing_assessment` with AskUserQuestion
  - CLAUDE.md §8: Updated pair testing rules

---

## [2.2.1] - 2026-01-31

### Added

- **Pair Testing Protocol** - Cross-tool E2E testing integration (TAD CLI → Claude Desktop)
  - `test-brief-template.md` - 8-section generic template (Web defaults, universal design)
  - Blake `step4b`: Conditional TEST_BRIEF.md generation after Gate 3 (user-facing changes only)
  - Alex `step_test_brief`: Supplement Section 5 (design intent) after Gate 4, remind user
  - Alex `STEP 3.6`: Auto-detect `PAIR_TEST_REPORT*.md` on startup
  - Alex `*test-review`: Read report → classify P0/P1/P2 → generate fix Handoff or add to NEXT.md
  - `/tad-test-brief` standalone command for ad-hoc testing needs
  - File lifecycle: naming conventions, directory structure, archival to `.tad/evidence/pair-tests/`
  - `tad-maintain` integration: PAIR TESTING check items in CHECK and FULL mode reports
  - CLAUDE.md §8: Pair testing rules (Gate integration, cross-tool collaboration, file lifecycle)

- **Philosophy: Beneficial Friction** - Core design rationale added to README.md
  - Three critical friction points: requirement clarification, priority decision, E2E acceptance
  - Beneficial vs wasteful friction distinction
  - Key Principles section updated to reference Beneficial Friction consistently

### Changed

- CLAUDE.md section renumbering: §8 = Pair Testing, §9 = Violations
- `config-workflow.yaml`: Added `pair_testing` section (brief, report, screenshot config)
- `config.yaml`: Updated module index and command binding for `tad-test-brief`

## [2.2.0] - 2026-01-31

### Added

- **Bidirectional Message Protocol**: Structured copy-pasteable messages between agents
  - Alex auto-generates "Message from Alex" after handoff creation (task, priority, key files, notes)
  - Blake auto-generates "Message from Blake" after completion (status, changes, evidence)
  - Messages designed for human to copy-paste between Terminal 1 and Terminal 2

- **Blake Active Handoff Auto-Detection** (STEP 3.6)
  - On startup, Blake scans `.tad/active/handoffs/` for pending handoffs
  - Presents list to user via AskUserQuestion
  - User can pick one to execute or skip

- **Adaptive Complexity Assessment**
  - Alex auto-assesses task complexity (Small/Medium/Large) based on signals
  - Suggests process depth: Full TAD / Standard TAD / Light TAD / Skip TAD
  - Human makes final decision via AskUserQuestion
  - User's choice overrides internal complexity detection

- **Modular Config Architecture** (config.yaml split)
  - `config.yaml` (master index, 327 lines) - module index, per-command binding, system config
  - `config-agents.yaml` (288 lines) - activation protocol, triangle model, human role
  - `config-quality.yaml` (741 lines) - quality gates, evidence, mandatory questions, sub-agents
  - `config-workflow.yaml` (478 lines) - document management, elicitation, socratic inquiry
  - `config-execution.yaml` (375 lines) - Ralph Loop, release management, learning mechanisms
  - `config-platform.yaml` (287 lines) - multi-platform support, MCP tools
  - Original 2398-line monolith → 6 focused modules with master index
  - Per-command module binding: each command loads only what it needs
  - Full backup preserved at `config-full-backup.yaml`

### Changed

- **Alex workflow** updated to 8 steps (added Assess step)
- **Alex on_start** greeting mentions complexity assessment
- **Blake on_start** greeting mentions auto-detect feature
- **Agent STEP 3** now loads modular config files instead of monolithic config.yaml
- **tad-help.md** updated with Adaptive Complexity and Bidirectional Message sections
- **CLAUDE.md** updated with Adaptive Complexity table

---

## [2.1.2] - 2026-01-31

### Removed

- **`/tad-learn` command**: Deprecated framework-level learning recorder
  - TAD methodology improvements now made directly in the TAD mother repository
  - Existing learnings archived to `.tad/archive/learnings-archived/`
  - Project Knowledge system (`.tad/project-knowledge/`) remains unchanged
  - Cleaned up references in CLAUDE.md, README.md, tad-help.md, tad.sh

### Changed

- CLAUDE.md section numbering updated (removed Section 7, renumbered 8→7, 9→8)
- `tad.sh` install script no longer creates `.tad/learnings/` directories
- README.md contributing section updated to direct users to TAD repo

---

## [2.1.1] - 2026-01-31

### Added

- **`/tad-maintain` Command**: Document health check and synchronization
  - Three modes: CHECK (read-only), SYNC (scoped writes), FULL (comprehensive)
  - Handoff lifecycle audit with 4 detection criteria (A/B/C/D)
  - NEXT.md automatic size monitoring and archival
  - PROJECT_CONTEXT.md sync and creation
  - Document consistency checks (version alignment, orphan detection)
  - Auto-triggers on agent activation (`*exit`) and `*accept`

- **Handoff Stale Detection** (Criterion C/D)
  - Criterion C (AGE_STALE): Flags active handoffs older than `stale_age_days` (default 7)
  - Criterion D (TOPIC_SUPERSEDED): Cross-references archived handoffs by topic keyword overlap
  - Interactive user confirmation via AskUserQuestion (never auto-archives)
  - Configurable thresholds in `config.yaml` under `handoff_lifecycle`

- **New Configuration**: `handoff_lifecycle` section in `config.yaml`
  - `stale_age_days`, `cross_reference_window_days`, `topic_match_threshold`
  - `common_words_exclude` list for topic matching

- **New Templates**
  - `.tad/templates/AGENTS.md.template` - Codex CLI project instructions template
  - `.tad/templates/GEMINI.md.template` - Gemini CLI project instructions template

- **CLAUDE.md Section 8**: Document maintenance rules with Criterion 1-4

### Changed

- **Simplified Adapter Architecture**: Removed `.tad/adapters/` directory
  - All platform conversion logic consolidated into `/tad-init` command
  - Removed `adapter-schema.yaml`, `platform-codes.yaml`, per-platform adapter files
  - Removed `.tad/templates/command-converters/` (to-codex.template, to-gemini.template)
  - Simpler, more maintainable multi-platform support

- **config.yaml**: Updated to v2.1.1 with `handoff_lifecycle` and simplified `multi_platform` section

### Removed

- `.tad/adapters/` directory (replaced by `/tad-init` inline logic)
- `.tad/templates/command-converters/` directory (replaced by `/tad-init` inline logic)

---

## [2.1.0] - 2026-01-26

### Added

- **Agent-Agnostic Architecture**: Multi-platform support for AI coding assistants
  - Claude Code (primary): Full subagent support
  - Codex CLI (secondary): Self-check mode with native SKILL.md support
  - Gemini CLI (secondary): Self-check mode with TOML commands

- **Platform-Agnostic Skills System** (`.tad/skills/`)
  - 8 P0 skills: testing, code-review, security-audit, performance, ux-review, architecture, api-design, debugging
  - YAML frontmatter with platform compatibility info
  - Checklist format executable by any AI assistant
  - Pass criteria with severity levels (P0-P3)

- **Platform Adapter System** (`.tad/adapters/`)
  - `adapter-schema.yaml` - Adapter interface contract
  - `platform-codes.yaml` - Platform definitions and detection
  - Platform-specific adapters for Claude, Codex, and Gemini

- **Multi-Platform Installation Script** (`tad.sh` v2.1)
  - Auto-detection of installed AI CLI tools
  - Automatic generation of platform-specific configs
  - `AGENTS.md` generation for Codex CLI
  - `GEMINI.md` generation for Gemini CLI
  - TOML command conversion for Gemini
  - Automatic rollback on failure

- **Command Conversion Templates**
  - `.tad/templates/command-converters/to-codex.template`
  - `.tad/templates/command-converters/to-gemini.template`

- **New Configuration**
  - `multi_platform` section in `.tad/config.yaml`
  - Platform-specific skill execution modes

### Changed

- Installation script now detects and configures multiple platforms
- Skills now have YAML frontmatter for platform compatibility
- Evidence directory structure supports multi-platform reviews

### Research Findings

- Codex CLI has native SKILL.md support (similar to TAD skills design)
- Codex CLI uses TOML for config (not JSON as initially assumed)
- Gemini CLI uses JSON settings + TOML commands
- Both support hierarchical instruction loading

### Backward Compatibility

- Existing Claude Code users: No changes required
- All `.claude/` configurations preserved
- subagent calls unchanged for Claude Code

### Documentation

- Platform research evidence: `.tad/evidence/reviews/20260126-phase0-research-validation.md`
- Skills README: `.tad/skills/README.md`

---

## [2.0.0] - 2026-01-26

### Added

- **Ralph Loop Integration**: Iterative quality mechanism with expert-driven exit conditions
  - Layer 1: Self-check (build, test, lint, tsc) with circuit breaker
  - Layer 2: Expert review with priority groups
  - State persistence for crash recovery
  - Automatic escalation to human/Alex when stuck

- **New Configuration Files**
  - `.tad/ralph-config/loop-config.yaml` - Ralph Loop configuration
  - `.tad/ralph-config/expert-criteria.yaml` - Expert pass conditions
  - `.tad/schemas/loop-config.schema.json` - Schema validation
  - `.tad/schemas/expert-criteria.schema.json` - Schema validation

- **New Blake Commands**
  - `*develop [task-id]` - Start Ralph Loop development cycle
  - `*ralph-status` - Show current Ralph Loop state
  - `*ralph-resume` - Resume from last checkpoint
  - `*ralph-reset` - Reset loop state
  - `*layer1` - Run Layer 1 self-check only
  - `*layer2` - Run Layer 2 expert review only

- **New Evidence Directories**
  - `.tad/evidence/ralph-loops/` - Ralph Loop state and summaries
  - `.tad/evidence/reviews/_iterations/` - Iteration-specific evidence

- **Documentation**
  - `docs/RALPH-LOOP.md` - Ralph Loop documentation
  - `docs/MIGRATION-v2.md` - Migration guide

### Changed

- **Gate 3 v2 (Expanded)**: Now includes all technical quality checks
  - Layer 1 self-check verification
  - Layer 2 expert review verification
  - Evidence file verification
  - Knowledge Assessment
  - Owned entirely by Blake

- **Gate 4 v2 (Simplified)**: Now pure business acceptance
  - Business requirement verification
  - Human approval
  - Archive handoff
  - No technical review (moved to Gate 3 v2)
  - Owned by Alex

- **Gate Responsibility Matrix**: Clear separation of technical (Blake) vs business (Alex) experts

### Deprecated

- `*implement` command in Blake (use `*develop` instead)

### Migration

See `docs/MIGRATION-v2.md` for detailed migration instructions.

---

## [1.8.0] - 2026-01-25

### Added

- Human-in-the-Loop Excellence
- Terminal isolation rules for Alex and Blake
- Enhanced handoff creation protocol

---

## [1.6.0] - 2026-01-24

### Added

- Unified install/upgrade script
- Improved sync capabilities

---

## [1.5.1] - 2026-01-23

### Fixed

- Sync improvements from 某应用项目 project

---

## [1.5.0] - 2026-01-22

### Added

- Project knowledge trigger integration
- Knowledge bootstrap workflow

---

## [1.1.0] - 2026-01-15

### Added

- TAD Framework initial release
- Alex (Solution Lead) agent
- Blake (Execution Master) agent
- 4-gate quality system
- Handoff-based workflow

## [2.10.1] - 2026-05-04

### New Features
- GitHub Awesome-List Registry: 24 domains, 50 curated awesome-lists (.tad/github-registry/)
- `*research-github` SKILL with 8 commands: list, search, add, explore, notebook, refresh, scan, scan-log
- Alex step2c_github: auto-checks GitHub Registry during *analyze, offers research before design
- Notebook auto-refresh: sources refreshed before query (30s timeout, max 5 sources)
- Research priority rule: fresh research overrides stale Domain Pack criteria (with feedback log)
- Weekly scan automation: scan-log.yaml + STEP 3.9 SessionStart report + scheduled routine docs
- domain-pack-feedback.yaml: records research/DomainPack conflicts for *evolve processing

### Architecture
- Three-layer knowledge model: Registry (discovery) → Notebook (understanding) → Domain Pack (standards)
- Cross-registry sync contract: github-registry ↔ research-notebooks REGISTRY consistency
- Single-writer principle: scan routine only writes scan-log, REGISTRY updated only on consumption

## v2.23.0 — Knowledge Lifecycle System + Code Intelligence (2026-06-02)

### New Features
- **Knowledge Lifecycle System** (TAD's 4th core subsystem) — 3-phase Epic:
  - Sense: Alex STEP 3.5 detects knowledge health (flat structure, bloated files)
  - Organize: 116 entries migrated to principles(13)/patterns(75)/incidents(25)
  - Maintain: Gate 4 KA auto-classify + *dream graduation(≥2) + 90-day expiration + L1 Epic protection
- **codebase-memory-mcp integration** — persistent code graph as graph→LSP→grep three-tier fallback
- **knowledge-blame.sh** — in-session rule provenance tool (git blame wrapper for project-knowledge)

### Improvements
- CLAUDE.md @import now loads principles.md (~3KB) instead of architecture.md (~40KB) — ~90% token reduction
- Blake 1_5_context_refresh uses patterns/_index.md matching (on-demand loading)
- tad.sh prints install hint for codebase-memory-mcp (v0.7.0, non-executing)

### Ideas Captured
- GitAgent Protocol (GAP) export for cross-platform portability
- DiffMem git-blame tool (promoted + delivered as knowledge-blame.sh)
