# TAD Multi-Platform Runtime Guide

**Version**: 4.0.14 (Claude Code, Codex, OpenCode and Cursor are install targets)

TAD runs on **Claude Code, Codex, OpenCode, and Cursor as supported install targets**, with a shared protocol.
On each of them you can start with Cora (`/cora`, or `$cora` on Codex; not yet run on Cursor and OpenCode): she is the conductor you talk to, and she dispatches Alex, Blake and reviewers as subagents; `/alex` and `/blake` still work directly. What has been run for Cora on each harness is in the section "Cora on each harness" below; the table below covers the hooks and the rest of the framework.
There is a single skill tree (`.agents/skills/`, the shared source of truth) and four install targets
(`claude-code|codex|opencode|cursor`, default `codex`). Codex, OpenCode and Cursor read `.agents/skills/` natively.
Claude Code does not: it reads `.claude/skills/`, so `tad.sh --platform claude-code` creates one link per skill
(`.claude/skills/<name>` into `.agents/skills/<name>`). Claude Code loads `AGENTS.md` by itself only while the
project has no `CLAUDE.md`; for a project that already has one, the installer keeps a marked `@AGENTS.md`
reference block inside it and never creates a `CLAUDE.md`.

Every harness gets a lifecycle-hook configuration over the same `.tad/hooks/*.sh` scripts (for Claude Code only when the project has no `.claude/settings.json`; Codex wires no PreCompact hook; on Codex the hook configuration did not take effect in a default-trust run and did in a run with the hook trust review bypassed (codex-cli 0.159.3, one machine, `codex exec`); a run through a completed trust review was not tested). Coverage and verification
differ per harness; the status table below is the one place that records them.

With `--platform codex|opencode|cursor` the installer does not change your `CLAUDE.md` or `.claude/settings.json`, and it leaves your own files under `.claude/` alone. One exception: in a project that already carries a TAD Claude Code projection, it keeps the `.claude/skills/` links current (adds links for new skills, removes dangling ones) and does nothing else there; `TAD_CLAUDE_STICKY=off` turns that off.
With `--platform claude-code` it archives (outside the project, restorable) and replaces only files it can prove
byte-for-byte were shipped by an earlier TAD; everything else, including your own hooks, permissions, MCP config and
`CLAUDE.md` text, stays byte-identical. An existing `.claude/settings.json` is kept and TAD's hooks are not added to it.

---

## Cora on each harness

What was run for the Cora conductor role, and what was not. Facts only; nothing unrun is described as verified. Counts are as the judge files stand; fixtures are scripted headless runs (`claude -p`, `codex exec`), not interactive sessions.

| Harness | Run | Not run | Evidence |
|---|---|---|---|
| **Claude Code** | Headless smoke fixtures (6 scenarios) and queue fixtures (5 scenarios), after the 4a rework: 6/6 and 5/5 pass, no P0. One live conducted run (a real Claude Code session conducting a real Epic in this repository): the carry-forward Epic, its phases conducted through subagents and gates. It closed PARTIAL; its open P0 was fixed afterwards and re-checked on the scripted fixtures only. | No interactive live session is on disk. Several paths were checked by text only; they are listed under known limits in the 4.0.0 entry of `CHANGELOG.md`. | `.tad/evidence/yolo/cora-conductor-role/phase4a-smoke-judge-r2.md`, `phase4a-queue-judge-r2.md`; `.tad/evidence/yolo/cora-conductor-role/phase3-gate-report.md`; `.tad/evidence/yolo/cora-carry-forward-fixes/run-record.md` |
| **Codex** | The same headless smoke and queue fixtures: 6/6 and 5/5 pass, no P0. In the live run, the journal records that Codex resumed an Epic from its pointer (the words given to it are not on disk) and it conducted steps Y1 to Y5 only. | Gates, acceptance and distillation were not run on Codex. Conducting a run whose fixtures need `claude -p` was blocked (R-CC-9), so the human moved conducting back to Claude Code. | `.tad/evidence/yolo/cora-conductor-role/phase4a-smoke-judge-r2.md`, `phase4a-queue-judge-r2.md`; `.tad/evidence/yolo/cora-conductor-role/phase3-gate-report.md` (G-2); `.tad/project-knowledge/patterns/runtime-adapter-instance-claude-code.md` (R-CC-9) |
| **Cursor** | Nothing. | Cora was not run on Cursor. On 2026-11-10 one headless session ran a fixed three-command prompt, not a Cora scenario, inside a trial sandbox profile written for that test and never shipped. A design review then found that this profile left Cursor's state folder in the home directory (~/.cursor, whose contents Cursor may later load and run) writable, most of the home directory readable and the network open, so it would not have stopped a session from changing files Cursor may later run or from sending out what it read. After that review the maintainer decided not to run the Cora fixtures. | `.tad/evidence/yolo/report-upgrades/phase6-spike-1.md` (the session); `.tad/evidence/yolo/report-upgrades/phase6-design-review-risk-r2.md` (P0-1, P0-2: why the fixtures were not run) |
| **OpenCode** | Nothing. | Cora was not run on OpenCode. On 2026-11-10 one headless session with a fixed prompt, not a Cora scenario, inside a trial sandbox profile of the same kind, was refused by the vendor's server before any model turn because the stored API key had expired. After the review named in the Cursor row the maintainer decided not to run the Cora fixtures here either. | `.tad/evidence/yolo/report-upgrades/phase6-spike-1.md` (section opencode) |

The live-run record has open residuals (see `.tad/evidence/yolo/cora-carry-forward-fixes/phase2-record-check.md`); this section does not rely on the points it lists as unconfirmed.

---

## Current Status

| Platform | Install target | Skill discovery | Lifecycle hooks (shipped) | Workflow tool | Verification status |
|----------|----------------|-----------------|---------------------------|---------------|---------------------|
| **Claude Code** | `--platform claude-code` | `.claude/skills/<name>` links into `.agents/skills/` | `.claude/settings.json`: SessionStart, PostToolUse, PreCompact, commands anchored to `$CLAUDE_PROJECT_DIR`; written when the project has no `settings.json` (an existing file that differs from the template is kept untouched) | Yes, main session only (`.tad/workflows/claude/`, `scriptPath`) | Headless only. 2026-10-08 ledger probes (claude 2.1.295, machine not recorded) and 2026-10-09 local run (claude 2.1.295): `AGENTS.md` (project without a `CLAUDE.md`), SessionStart, write-time trace row, sub-agent definition visible, skill answer with only the Skill tool enabled (absent in an empty-directory control); fixed-task chain PASS (1). Compaction (3) and an existing `settings.json` (4) as noted; interactive surface, subdirectory sessions and ask-user capture not measured |
| **Codex** | `--platform codex` (default) | `.agents/skills/` | `.codex/hooks.json`: SessionStart, PostToolUse; PreCompact not wired; did not run under default trust in the one run measured, ran with the trust review bypassed; completed trust review untested | No (sequential sub-agent path) | 2026-10-06: schema review against vendor documentation and help output (codex-cli 0.149.0); a live full-chain attempt on the remote host (codex-cli 0.159.3) failed on the provider usage limit before any tool use. 2026-10-09 local (codex-cli 0.159.3): fixed-task chain PASS, two runs (1). Hooks: see (2). Not tested: completed trust review, interactive use, compaction delivery |
| **OpenCode** | `--platform opencode` | `.agents/skills/` | `.opencode/plugins/tad-hooks.ts`: session start, post write/edit, compacting, compacted | No | Two sets of evidence, kept apart. 2026-10-06 remote host (opencode 1.18.33): live full-chain PASS (on v3.1.0; compaction hooks proven at handler level only, no live compaction; session start proven by fixture capture). 2026-10-09 local machine (opencode 1.18.32, an older version): fixed-task chain PASS (one agent runs the task and reviews itself); `AGENTS.md` returned; write-time trace row with a control file; the skill check was the model reading `SKILL.md` itself, not a harness skill load; session start could not be measured. No session-start context injection on 1.x (OpenCode 2.x not measured; R-OC-1); ask-user capture is not registered: on 1.18.33 no ask-user tool was observed in the headless roster (2026-10-06), and the dev-branch source (not run on a release) says a headless run cancels a question (R-OC-2) |
| **Cursor** | `--platform cursor` | `.agents/skills/` | `.cursor/hooks.json` + shims: sessionStart, postToolUse(Write), preCompact | No | Two sets of evidence, kept apart. 2026-10-06 remote host (agent 2026.10.01-e373342): live full-chain PASS (on v3.1.0; preCompact envelope proven, no live compaction). 2026-10-09 local machine (agent 2026.09.26, an older version): fixed-task chain PASS (one agent runs the task and reviews itself); `AGENTS.md` returned; session-start summary recited; write-time trace row with a control file; a skill answer, one run, where an empty-directory control reached the text only through visible searches. Compaction not run; ask-user capture not available |

Notes to the table:
1. Fixed-task chain: one agent runs the fixed task and reviews itself; there is no Alex to Blake dispatch. On Codex a default-trust run left no write-time trace row; a second run with the trust review bypassed did.
2. Codex hooks, all through `codex exec` (non-interactive): the default-trust run got no session-start summary; the run with `--dangerously-bypass-hook-trust` did. After the `apply_patch` path fix the write-time trace row was seen in two sandbox runs with the review bypassed. The bypass flag is not the interactive trust review, and a run through a completed trust review was not tested.
3. Claude Code compaction: a manual `/compact` made the PreCompact hook write a snapshot, but the CLI reported too few messages to compact, so nothing was compacted; natural compaction was not measured.
4. Claude Code with an existing `.claude/settings.json`: tested with a file that differs from the template (no hook registered, file untouched); an identical file was not tested.

The OpenCode and Cursor hook files are written by every platform install; only `.codex/hooks.json` and the Claude Code projection depend on the platform flag.

The 2026-10-09 results come from one local machine and the CLI versions named in the table. The 2026-10-06 results come from a different machine (the remote host for the live runs); their CLI versions are named in the table, and for Codex the live attempt used the same codex-cli 0.159.3 as 2026-10-09. The two sets are not merged. Interactive sessions were not measured on any harness.

Codex native config (`.codex/config.toml`) and custom agents (`.codex/agents/`) are **draft-only** — candidate files exist under `.tad/evidence/designs/codex-runtime-candidates/` but are **not active** until activation criteria are met (see below).

---

## Runtime Model

```
TAD Shared Protocol (invariant across platforms)
├── Alex/Blake role contracts
├── Gates 1-4
├── Handoff protocol
├── Layer 2 review semantics
├── Ralph Loop structure
├── Completion/evidence/trace requirements
└── Knowledge assessment

Claude Code Adapter                     Codex Adapter
├── .claude/skills/<name> links         ├── .agents/skills/
│   into .agents/skills/                ├── AGENTS.md routing
├── .claude/settings.json hooks         ├── $skill invocation
├── .claude/agents (sub-agent defs)     ├── Subagents (built-in; custom .toml agents not active)
├── Workflow scripts (main session)     ├── Hooks (.codex/hooks.json)
└── marked @AGENTS.md block in          ├── MCP (.codex/config.toml, not active)
    an existing CLAUDE.md               └── Compact (auto, /compact)

Runtime Freshness Layer
├── .tad/runtime-compat/codex.md       (active)
├── .tad/runtime-compat/claude-code.md (active)
├── .tad/runtime-compat/opencode.md    (active)
├── .tad/runtime-compat/cursor.md      (active)
└── Release/sync freshness gate        (active)
```

---

## Shared TAD Protocol

These elements are **invariant** across harnesses. They live in SKILL.md body (not in platform config) and must not be forked:

| Element | Description |
|---------|-------------|
| Alex/Blake roles | Solution Lead + Execution Master identity and command set |
| Gates 1-4 | Quality checkpoints with blocking criteria |
| Handoff protocol | Alex → Blake document format, checklists, ACs |
| Layer 2 review | Expert review groups (spec-compliance → code-reviewer → parallel experts), pass/fail criteria, escalation |
| Ralph Loop | Iterative Layer 1 + Layer 2 quality cycle with circuit breaker |
| Completion/evidence | Completion report format, `.tad/evidence/` structure, trace requirements |
| Knowledge assessment | Triple-question KA (knowledge + skillify + workflow) |
| Execution discipline | MUST/MANDATORY/VIOLATION rules in SKILL body |

---

## Active Pack System

SKILL.md Capability Packs are the only active pack system.

- **Source of truth**: `.agents/skills/` (sole source since v3.0.0; no mirror)
- **Codex, OpenCode, Cursor**: installed to `.agents/skills/` by `tad.sh --platform codex|opencode|cursor`
- **Claude Code**: `tad.sh --platform claude-code` installs `.agents/skills/` and adds `.claude/skills/<name>` links to it
- **Local skills**: project-only skills under `.agents/skills/local/` are reported as INFO by the verifier (`release-verify.sh structural`)
- **YAML Domain Packs**: retired 2026-06-11, archived to `.tad/archive/domains/`

---

## Claude Code Adapter

`tad.sh --platform claude-code` installs TAD for Claude Code. The compatibility ledger
`.tad/runtime-compat/claude-code.md` records what has been measured (rows `skill_loading`, `hooks`, `workflows`,
`legacy_adoption`, `release_sync_install`).

| Surface | Implementation |
|---------|---------------|
| Skill loading | Claude Code does not read `.agents/skills/`; the installer creates one relative link per skill under `.claude/skills/` (a generated pointer `SKILL.md` is the fallback). A project that already carries this projection keeps its links current when the installer runs for another platform (opt out with `TAD_CLAUDE_STICKY=off`) |
| Instructions | `AGENTS.md` is read natively only while no `CLAUDE.md` is in the directory chain; for an existing `CLAUDE.md` the installer maintains a marked `@AGENTS.md` block and does not create one |
| Hooks | `.claude/settings.json` registers SessionStart, PostToolUse (Write or Edit; AskUserQuestion) and PreCompact, none blocking. Each command is anchored to `$CLAUDE_PROJECT_DIR`. The file is written only when the project has none; an existing one is kept and hooks are not merged into it. A session started in a subdirectory loads no project hooks |
| Workflows | Ten scripts in `.tad/workflows/claude/`, run with the Workflow tool via `scriptPath` from the main session only; the installer does not project them |
| Sub-agents | `.tad/agents/claude/spec-compliance-reviewer.md` is projected to `.claude/agents/` (create only, never overwrites) |
| Existing installs | An earlier TAD install is adopted by default: files provably shipped by TAD are archived outside the project and replaced; `--claude-adopt=plan` lists them without changing anything, `--claude-adopt=off` skips adoption |
| Updates | The updater does not auto-detect this platform: pass `--platform claude-code`. An already-installed project at the same version needs `--force` to gain the projection |

Evidence level is in the status table above: headless runs only; the 2026-10-09 fixed-task run passed on the local machine, and the interactive surface is not measured.

Keep Claude Code agent teams off (leave `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS` unset or `0`): while on, a subagent Claude names starts as a teammate instead of a subagent, which changes how Cora's dispatches run (https://code.claude.com/docs/en/agent-teams, read 2026-11-30).

---

## Codex Adapter

Codex is a supported install target (`--platform codex`, the default) with native skill loading, hooks, subagents, and MCP support.

| Surface | Implementation |
|---------|---------------|
| Skill loading | `.agents/skills/` via `$skill` or implicit matching; progressive disclosure (2% context budget cap) |
| Role activation | `AGENTS.md` routes `$alex` / `$blake` to `.agents/skills/{role}/SKILL.md` |
| Hooks | `.codex/hooks.json`; Codex documents 14 hook events (SessionStart, SessionEnd, SubagentStart, PreToolUse, PermissionRequest, PostToolUse, PreModelRequest, PostModelRequest, PreCompact, PostCompact, UserPromptSubmit, SubagentStop, Stop, Interrupt; https://learn.chatgpt.com/docs/hooks, read 2026-11-30; not checked on a real Codex, none is installed here), of which TAD wires SessionStart and PostToolUse; trust-review required. The codex-cli 0.159.3 help and feature-list probes of 2026-10-09 could not confirm an event list. Hook configuration is not in effect before the trust review is completed (one default-trust run against one bypass run) |
| Subagents | Built-in default/worker/explorer; custom agents via `.codex/agents/*.toml` (not yet active for TAD) |
| MCP | `.codex/config.toml` `[mcp_servers.*]` with STDIO/HTTP support (not yet active for TAD) |
| Sandbox | Permission profiles with filesystem (read/write/deny) + network (domain rules) |
| Compact | Auto-compact with summary; `/compact` manual; custom compact prompt file |
| Cloud | Codex Cloud: container-based tasks, environment config, GitHub integration |
| Install | `tad.sh --platform codex --yes` installs skills to `.agents/skills/` |

### Active Codex Files

Currently committed to the TAD project:

- `.codex/hooks.json` — TAD lifecycle hooks (auto-generated by `tad.sh`)
- `.agents/skills/` — Unified SKILL.md files (sole source of truth since v3.0.0)
- `AGENTS.md` — Role routing and capability pack keyword table

### What Is NOT Active

- `.codex/config.toml` — draft candidate at `.tad/evidence/designs/codex-runtime-candidates/config.toml.draft`
- `.codex/agents/*.toml` — draft candidates at `.tad/evidence/designs/codex-runtime-candidates/agents/`
- Codex-specific MCP server config — no project-scoped MCP configured for Codex yet

---

## Draft Codex Native Runtime Policy

Phase 2 produced a Codex runtime policy and draft candidate files. These are **not active** and live under `.tad/evidence/designs/codex-runtime-candidates/`.

| Draft File | Purpose | Active? |
|-----------|---------|---------|
| `config.toml.draft` | Project-level Codex config (model, sandbox, features) | No |
| `agents/spec-compliance-reviewer.toml.draft` | Layer 2 Group 0 reviewer | No |
| `agents/code-reviewer.toml.draft` | Layer 2 Group 1 reviewer | No |
| `agents/test-runner.toml.draft` | Layer 2 Group 2 test runner | No |

### Activation Criteria

Before copying any draft to active `.codex/` location, ALL must be true:

1. ~~Phase 3 documentation updated (this document)~~ ✅ Completed
2. ~~Phase 4 runtime freshness ledger created~~ ✅ Active (21/21 PASS)
3. ~~Phase 5 full-cycle regression passes on Codex~~ ✅ PASS (CONDITIONAL_GO)
4. Human explicitly approves activation
5. No P0 quality-chain failures from activated config
6. Final secrets audit passes

---

## Runtime Freshness

Platform capabilities change over time. Codex is high-volatility.

Runtime freshness ledgers:
- `.tad/runtime-compat/codex.md` — compatibility ledger with `last_verified`, volatility, recheck triggers (**active**)
- `.tad/runtime-compat/claude-code.md` — compatibility ledger for the Claude Code adapter (**active**, gated by `freshness`)
- `.tad/runtime-compat/opencode.md` — compatibility ledger for the OpenCode adapter (**active**, gated by `freshness`)
- `.tad/runtime-compat/cursor.md` — compatibility ledger for the Cursor adapter (**active**, gated by `freshness`)
- Release/sync freshness gate: `runtime-freshness-verify.sh`

**Current policy**: Before any cross-platform architectural decision, do a fresh capability audit of the target platform's current state. Never rely on assumptions older than 2 months for fast-evolving CLI tools.

---

## External Specialized Tools

Gemini CLI can serve as an external specialized tool via the handoff mechanism. It is **not** a TAD install target.

| Tool | Role | Workflow |
|------|------|---------|
| **Gemini CLI** | External tool for design review, UI prototyping | Alex creates handoff → Human gives to Gemini → Gemini executes → Human brings result back |

Gemini does not receive TAD SKILL files, hooks, or config. It receives handoff content directly from the human.

---

## Workflow Matrix

| Workflow | Codex | Claude Code | OpenCode / Cursor | Notes |
|----------|-------|-------------|-------------------|-------|
| Alex activation | `$alex` (AGENTS.md → `.agents/skills/alex/SKILL.md`) | `/alex` (via `.claude/skills/alex` link) | `/alex` (`.agents/skills/` native) | Loads full SKILL.md |
| Blake activation | `$blake` (AGENTS.md → `.agents/skills/blake/SKILL.md`) | `/blake` (via `.claude/skills/blake` link) | `/blake` (`.agents/skills/` native) | Loads full SKILL.md |
| Layer 2 review | Subagent spawning or sequential sessions | Sub-agents; `spec-compliance-reviewer` definition projected to `.claude/agents/` | Built-in sub-agents or sequential sessions | Codex custom agents not yet activated |
| Gate pre-checks | `pre-accept-check.sh` / `pre-gate-check.sh` run manually | Same scripts, run manually | Same scripts, run manually | Codex hooks require trust review |
| Workflows | None; prompt-driven subagent orchestration (sequential path) | `.tad/workflows/claude/` called via `scriptPath` from the main session only (sub-agents cannot call the Workflow tool: from earlier project observation, not re-measured in Phase 3) | None; prompt-driven subagent orchestration (sequential path) | Workflow scripts are Claude Code only; see `.tad/workflows/README-claude.md` |
| Release | `*publish` runs from the repo with any harness | same | same | The former `*sync` command is retired; projects pull updates with the installer. Install targets `claude-code\|codex\|opencode\|cursor` (default `codex`) |
| Evidence capture | Hook-driven once the Codex hook trust review is completed (same scripts via `.codex/hooks.json`); the write-time trace was seen only in sandbox runs with the trust review bypassed | Hook-driven where hooks are installed; ask-user capture not measured | Hook-driven; ask-user capture not available | `ask_user_question`: accepted limitation on Codex — `codex exec` batch mode lacks interactive `request_user_input`; interactive Codex can ask via text |

---

## Update reminder and live reload

What a running session sees after `升级 TAD`, and which harness gets the update reminder. Measured 2026-10-22, one headless session per harness on one machine (claude 2.1.295, cursor-agent 2026.10.22-27dcf5f, opencode 1.18.32); Codex was not installed, so every Codex row is `not-measured`. The data the installer reads is `.tad/runtime-compat/live-reload.tsv`; the human record is `.tad/evidence/yolo/tad-update-flow/phase2-live-reload.md`.

| Change | Claude Code | Cursor | OpenCode | Codex |
|---|---|---|---|---|
| changed `SKILL.md` of a skill already used | new session | live (reads the file) | new session | not measured |
| new skill directory | live, first call may lag | new session | new session | not measured |
| changed reference file | live | live | live | not measured |
| changed `AGENTS.md` | new session | new session | new session | not measured |
| changed hook wiring | live | new session | new session | not measured |

| Harness | Update reminder reaches the model |
|---|---|
| Claude Code | yes, through `additionalContext` (session id sent) |
| Cursor | yes, through the sessionStart shim (session id sent); one run, no control |
| OpenCode | no: the hook runs for side effects only (R-OC-1) and names no session, so nothing is fetched or stamped |
| Codex | not under default trust (hooks did not run); not measured with a completed trust review |

Update reminder limits: one network call per 24 h per user (a failed or slow check uses the slot), one line per 24 h per project, off with `.tad/active/update-reminder.off`, never starts an update. A bumped but untagged `main` prompts an update the helper refuses.

---

## Hook timeouts

Every lifecycle hook TAD ships carries a timeout, so a hung hook cannot block a session indefinitely. The rule is set once and carried by each harness in its own native field; this section is the one place the per-harness state is recorded.

The TAD rule (from `.tad/hooks/lib/hook-timeout-test.sh`): handler type `command` / `http` / `prompt` → 30 seconds; type `agent` → 60 seconds; other types have no TAD rule and are skipped by the test.

| Harness | Field | Current values | Executor | Measured status |
|---|---|---|---|---|
| Claude Code | `timeout` (integer seconds) in `.tad/templates/claude/settings.json`, projected to a project's `.claude/settings.json` | all 4 command handlers = 30 | the harness itself, natively | Part A consistency verified (test script, 2026-10-31 and re-run 2026-11-06); Part B behavioral cutoff NOT-RUN on the machine that ran the alignment (no `claude` binary there) — the cutoff claim rests on Part A plus the script's Part B, which runs only on a machine with Claude Code installed |
| Codex | `timeout` in `.codex/hooks.json` (canonical copy in the repo root; the `tad.sh` heredoc generates the same file — edit both together) | SessionStart = 30, PostToolUse ×2 = 30 (aligned 10 → 30, 2026-11-06) | the Codex harness, subject to the hook trust review: under default trust the hooks did not run in the one run measured; a run through a completed trust review is untested | values aligned and verified by `jq` extraction from both copies; execution and cutoff behavior not measured |
| Cursor | `timeout` in `.cursor/hooks.json` (repo-root original, projected by `tad.sh`) | sessionStart = 30, postToolUse = 30, preCompact = 30 (aligned 10 → 30, 2026-11-06) | the Cursor harness | hook triggering and context injection measured in live regression (2026-10-09 / 2026-10-14); the timeout cutoff itself is not measured |
| OpenCode | no configuration field — the plugin races each hook call itself: `CALL_TIMEOUT_MS = 5000` in `.opencode/plugins/tad-hooks.ts` | 5 s, hard-coded | the plugin's own `Promise.race`; on timeout it fails open and returns an empty string | named divergence: no configurable field exists, so the 30 s rule does not apply to this harness; not aligned and not claimed as aligned |

Ruling notes for the 2026-11-06 alignment of the Codex and Cursor values:

- This alignment is a rule-consistency ruling, not a measured conclusion: no run on either harness showed that 10 s was wrong or that 30 s is needed there.
- The supporting evidence is in-repo: the multi-harness phase5b review (`.tad/evidence/yolo/multi-harness-restore-and-cleanup/phase5b-impl-review-C.md`, P1-1) recorded a legitimate hook doing 14 s of work being killed by a 10 s limit, losing its trace output.
- Direction of the change, per hook: for the post-write hooks (Codex PostToolUse, Cursor postToolUse) aligning to 30 triples the worst-case blocking exposure of a genuinely hung hook — live on Cursor, inert on Codex until a trust review is completed; for the snapshot hooks (Cursor preCompact; SessionStart was already 30 on every harness) it lowers the risk of truncating slow-but-legitimate work.
- Field semantics follow each harness's own native documentation; this repository verifies values only.

Boundary notes:

- The warning a user sees when a hook is cut off varies with the harness and the mode (headless `-p` vs interactive); TAD asserts the cutoff and the session continuing, and only captures and reports warning text — it does not assert a uniform warning presentation.
- Codex execution stays gated by the trust review above: an aligned value in `hooks.json` is not evidence that Codex ran the hook.
- OpenCode's 5 s race is a deliberate fail-open contract of the plugin (a timed-out hook loses its injected output, never the session); it is documented here as a divergence, not fixed by inventing a configuration surface.

---

## Known Gaps (moved from AGENTS.md)

Moved here on 2026-11-30 from the `## Known Gaps (OpenCode / Cursor)` section of `AGENTS.md`; the lines are unchanged except for the corrections of the same date (R-OC-1, R-OC-2).

- **P2 — Hook adapters (implemented 2026-10-06, Epic Phase 3)**: OpenCode lifecycle hooks ship as the tad.sh-projected plugin `.opencode/plugins/tad-hooks.ts` (session.created → startup-health side effects; tool.execute.after on write/edit → post-write-sync with output injection; experimental.session.compacting → compact reminder push; session.compacted → precompact snapshot). Cursor lifecycle hooks ship as the tad.sh-projected `.cursor/hooks.json` plus transcoding shims `.tad/hooks/lib/cursor-session-start.sh` / `.tad/hooks/lib/cursor-post-write.sh` (sessionStart / postToolUse Write / preCompact → the same shared scripts). The shared `.tad/hooks/*.sh` remain the single behavior source on every runtime. Residual boundaries, each named and owned: **R-OC-1** OpenCode has no SessionStart context-injection surface (side effects only; the compacting push is partial parity); OpenCode 2.x: not measured (harness-fixes phase 2 not run, `.tad/evidence/yolo/harness-fixes/phase2-completion.md`); **R-OC-2** on OpenCode 1.18.33 no ask-user tool was observed in the headless tool roster (probe OC-1, 2026-10-06); headless OpenCode runs cancel a question: per the dev-branch source, not run on a release (https://github.com/anomalyco/opencode/blob/dev/packages/cli/src/run/noninteractive.ts, read 2026-11-30; first release carrying it not found) the question is cancelled and the model told to continue on stated assumptions, so a headless run still cannot ask the human and TAD's ask-user capture is not registered there; **R-CU-1** Cursor exposes no question-tool event, so ask-user capture has no Cursor point. Detail: `.tad/project-knowledge/patterns/runtime-adapter-instance-opencode.md` / `runtime-adapter-instance-cursor.md`. Activation premises measured on one local machine on 2026-10-09: on Codex the hook configuration did not take effect in a default-trust run and did in a run with the hook trust review bypassed (codex-cli 0.159.3, `codex exec`); a run through a completed trust review was not tested; the Claude Code installer registers no hooks when `.claude/settings.json` already exists (tested with a file that differs from the template; an identical file was not tested).

- **P4 — Live behavioral regression (first baselines landed 2026-10-06, Epic Phase 3 item 3.3)**: live transcripts are on disk at `.tad/evidence/live-regression/`. 2026-10-06 (a different machine; CLI versions as recorded in the transcripts): OpenCode PASS, Cursor PASS, Codex FAIL, blocked by the provider account usage limit before any tool use. 2026-10-09 (one local machine: claude 2.1.295, codex-cli 0.159.3, cursor-agent 2026.09.26, opencode 1.18.32): the fixed-task chain passed on all four; each chain is one agent running the fixed task and reviewing itself, with no Alex to Blake dispatch. On Codex the chain passed under default trust but the write-time trace row did not appear there; it appeared in a second run with the hook trust review bypassed (sandbox only). Targeted checks the same day (`.tad/evidence/yolo/multi-harness-restore-and-cleanup/phase4b/`): `AGENTS.md` loaded on all four (Claude Code: in a project without a CLAUDE.md); the session-start summary reached the model on Claude Code and on Cursor (Cursor: one run, no control), on Codex only with the trust review bypassed, and could not be measured on OpenCode; the write-time trace row appeared on Claude Code, Cursor and OpenCode with a control file, and on Codex only after the `apply_patch` path fix and with the trust review bypassed; a skill answer was obtained on Claude Code, Codex and Cursor (Codex and Cursor one run each), while on OpenCode the model read the `SKILL.md` itself; a manual `/compact` on Claude Code made the PreCompact hook write a snapshot with nothing to compact, Codex has no compaction hook wired, and Cursor and OpenCode compaction were not run. Not measured: the interactive Claude Code surface, natural (automatic) compaction on any harness, OpenCode session-start injection, and a Codex run through a completed hook trust review. step3f grading is HARD for all three from v3.2.0; Claude Code's first baseline transcript is dated 2026-10-09, so it is HARD from the release that contains it and all four runtimes are then HARD. 2026-10-14 (same machine, release candidate installed from the local tree; claude 2.1.295, codex-cli 0.162.1, cursor-agent 2026.10.01-e373342, opencode 1.18.32): the same fixed-task chain passed on all four, again one agent running the task and reviewing itself (`.tad/evidence/live-regression/*-20261014.md`); on Codex the write-time trace row again appeared only with the trust review bypassed. Cora was run on Claude Code and Codex only (`docs/MULTI-PLATFORM.md`, section Cora on each harness).

- **Update reminder (Epic tad-update-flow, Phase 2)**: at session start `.tad/hooks/startup-health.sh` adds at most one line per project per 24 h when `.tad/version.txt` is older than the remote `.tad/version.txt` the update helper reads; it only informs and never starts an update. Reach differs per harness and is not claimed beyond what ran: Claude Code and Cursor inject it into the model's context (session id in the envelope); OpenCode runs the hook for side effects only, so the line has no injection point there (R-OC-1) and the call names no session, so it fetches nothing and stamps nothing; Codex hooks did not run under default trust (see the P2 entry), so no line there unless hook trust review is bypassed. At most one network call per 24 h per user: the slot is used up before the call, so a failed or slow check also counts and a newer version can show up a day late. A bumped but untagged `main` prompts an update the helper then refuses. Off switch: create `.tad/active/update-reminder.off`. Stamps live in the user cache (`$TAD_CACHE_DIR`, else `$XDG_CACHE_HOME/tad`, else `~/.cache/tad`), never in a project. What reloads in a running session after an update is a measured table, `.tad/runtime-compat/live-reload.tsv` (Codex rows `not-measured`).

- Deferred by reference: C-5 (`/alex` `/blake` slash projection — only `/tad-update` projected on OpenCode), C-11 (updater `--platform` gate).

- **C-12 — Runtime freshness ledgers for OpenCode/Cursor (built 2026-10-06, self-review R3)**: `.tad/runtime-compat/opencode.md` and `.tad/runtime-compat/cursor.md` are gated by `release-verify.sh freshness` together with the Codex ledger (a missing ledger file is a wiring BLOCK, exit 2). Recheck cadence and drift policy live in each ledger; trigger: any change to a runtime's hooks projection artifacts (`.opencode/plugins/tad-hooks.ts`; `.cursor/hooks.json` + `.tad/hooks/lib/cursor-*.sh`) requires a same-round recheck of that runtime's ledger.

---

## Current Limitations

| Limitation | Impact | Resolution |
|-----------|--------|------------|
| `.codex/config.toml` not active | Codex uses default model/sandbox, not TAD-optimized | Activate after human approval + final secrets audit |
| `.codex/agents/` not active | Layer 2 review uses prompt-driven spawning, not dedicated reviewer agents | Activate after human approval + final secrets audit |
| `ask_user_question` in `codex exec` batch mode | `request_user_input` unavailable in batch mode (by design — no interactive user); interactive Codex can ask via text normally | Accepted limitation — text-based fallback is documented pattern |
| No workflow script runtime on Codex, OpenCode, Cursor | Complex orchestration (YOLO Conductor, parallel workflows) uses prompt-driven subagent spawning | Accepted limitation: workflow scripts live in `.tad/workflows/claude/` and only Claude Code has the Workflow tool |

---

## Source Artifacts

| Artifact | Path | Phase |
|----------|------|-------|
| Architecture decisions | `.tad/evidence/designs/dual-platform-native-runtime-architecture.md` | Phase 1 |
| Runtime policy | `.tad/evidence/designs/codex-native-runtime-policy.md` | Phase 2 |
| Draft candidates | `.tad/evidence/designs/codex-runtime-candidates/` | Phase 2 |
| Docs upgrade evidence | `.tad/evidence/designs/dual-platform-docs-upgrade.md` | Phase 3 |
| Epic | `.tad/archive/epics/EPIC-20260609-dual-platform-native-runtime-architecture.md` | All |

---

*TAD v4.0.14 — one skill tree (`.agents/skills/`), four install targets, per-harness evidence in the status table.*
