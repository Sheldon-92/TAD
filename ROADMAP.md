# Roadmap
trust: disk-verified 2026-10-27T22:06 UTC by Blake

> Strategic direction for TAD. Updated 2026-12-08 for v4.0.14.
> See [PROJECT_CONTEXT.md](./PROJECT_CONTEXT.md) for current state and
> [NEXT.md](./NEXT.md) for the tactical queue.

---

## Current direction

### Stable foundation

- **Full TAD is the default path, in three roles.** Cora is who you talk to: you agree a result, she has an Epic written and stops, and after you say "continue" she runs it to the end through subagents and gates. Alex owns requirements and acceptance; Blake owns implementation and technical verification; `/alex` and `/blake` still work directly.
- **Four harnesses are supported install targets.** Claude Code, Codex, OpenCode, and Cursor share the same durable `.tad/` project state and the single `.agents/skills/` tree, and each ships a lifecycle-hook projection over the shared hook scripts. Verification depth differs per harness (see [Multi-Platform](./docs/MULTI-PLATFORM.md#current-status)); one harness's adapter failure must not block the others.
- **TAD Lite is frozen, not removed.** Existing Lite workflows remain available when explicitly invoked, but new framework work targets Full TAD.
- **Quality remains evidence-based.** Four gates, the Ralph Loop, independent review, and honest partial outcomes remain the default safeguards.

Primary references: [README](./README.md), [project context](./PROJECT_CONTEXT.md), [Gate protocol](./.agents/skills/gate/SKILL.md), and [Blake protocol](./.agents/skills/blake/SKILL.md).

### Recently delivered

| Capability | Status | Product boundary |
|---|---|---|
| YOLO 2.0 verified orchestration | Complete, opt-in | Codex fresh/resume is proven. Claude Code, OpenCode, and DeepSeek YOLO2 adapters are experimental and qualify on first real use. Default-on remains deferred. |
| Local Wiki research | Complete | File-is-truth research, stdlib FTS5 retrieval, and native rendered-page capture are accepted. Public YouTube captions remain experimental; Whisper/vector retrieval wait for measured need. |
| Capability Builder `create` / `evolve` / `package` | Phases 1–3 complete | Projects can create, validate, project, and behaviorally prove locally owned Agent Skills, evolve them fixture-first on a concrete signal, and explicitly package one Skill as one Plugin. |
| v3.0.0 release | Published | Runtime consolidated on a single `.agents/skills/` tree. See [CHANGELOG](./CHANGELOG.md). |
| Platform Adapters P1+P3 | Complete | Installer accepts `claude-code\|codex\|opencode\|cursor`; P2 (lifecycle hooks) has an adapter on all four (Claude Code: only when the project has no `.claude/settings.json`; Codex: no PreCompact). P4 (live regression) is partial: see AGENTS.md Known Gaps and docs/MULTI-PLATFORM.md (Known Gaps, moved from AGENTS.md). |

## Active and parked work

### Capability Builder v1

**Status:** Phases 1–3 of 4 complete; Phase 4 parked.

[The Epic](./.tad/active/epics/capability-builder-v1/EPIC.md) delivered `create` (Phase 1), then `evolve` and `package` (Phases 2 and 3, accepted together). Each use of `evolve` still requires a real failure, correction, regression, external change, or explicit new requirement. Phase 4, the Voice Studio dogfood, is parked until the human starts it from that project.

### Framework health repair

**Status:** Completed Epic, archived; remaining follow-ups are tracked in [NEXT.md](./NEXT.md).

Before starting any remaining item, revalidate it against current code because several historical “urgent” entries were already fixed when re-audited. The authoritative tactical queue is [NEXT.md](./NEXT.md).

## Revisit when evidence appears

- **YOLO2 default-on:** reconsider only after a new human-authorized real-work evaluation demonstrates enough reliability and acceptable cost.
- **Per-harness verification:** extend live regression to every harness whose baseline is missing or failed (see AGENTS.md Known Gaps and docs/MULTI-PLATFORM.md); one adapter failure must not block the verified core.
- **Capability evolution:** run `evolve` on a Skill only when a concrete regression fixture or explicit new requirement exists.
- **Local Wiki media retrieval:** add audio download/Whisper or persisted/vector retrieval only when current text and FTS5 paths show a measured gap.
- **Remaining capability-pack evals:** expand behavioral evaluation as real projects exercise the packs, rather than creating a speculative all-pack campaign.

## Maintenance rule

This file is a strategic view, not a historical ledger. Completed implementation detail belongs in [CHANGELOG.md](./CHANGELOG.md) and `PROJECT_CONTEXT.md`; actionable work belongs in `NEXT.md`. Keep links limited to files shipped in the public repository so the GitHub roadmap remains navigable.
