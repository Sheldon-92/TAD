# Handoff Creation Protocol (extracted from SKILL.md for progressive loading)
# Source: skills/alex/SKILL.md (platform tree)
# Extracted: 2026-06-08 (EPIC-20260608-skill-progressive-loading Phase 1)

handoff_creation_protocol:
  description: "创建 handoff 时必须经过专家审查，确保设计完整且可执行"
  prerequisite: "必须先完成需求澄清（逐块复述经人确认；Cora 派发的 Epic 阶段即 Epic ## Requirement）"

  workflow:
    step0:
      name: "Prerequisite Check"
      action: "检查需求澄清是否完成（逐块复述已经人确认）"
      violation: "未完成需求澄清（逐块复述未经人确认）就开始写 handoff = VIOLATION"

    step0_5_conflict_matrix:
      name: "AC Conflict Matrix Self-Check"  # Phase 3 anchor A-01 (per HANDOFF-20260415-phase3 §3.1)
      action: |
        Before step0_5 knowledge reload, for every triple of structural ACs
        (byte-preservation × performance-budget × behavioral-invariant), self-check:
        "Can all three be simultaneously satisfied?" If not, document the resolution
        (phase-ordering hard-constraint, override path, PARTIAL-GO acceptance) BEFORE
        writing the AC list. This catches logical contradictions that individual
        expert reviewers miss (each reviewer evaluates their slice in isolation).
      reference: "Phase 1c knowledge — Handoff Design Conflict: Byte-Preservation vs Optimization vs Internal Timeout"
      blocking: true

    step0_5:
      name: "Context Refresh — Full Knowledge Reload"
      action: |
        Before writing handoff draft, reload **relevant** project knowledge.
        L2 lazy-load (2026-04-27): only read files matching task keywords, not all.

        1. **Identify task keywords** from the requirement (block lines, Q→A log) / *discuss
           context (topics, technologies, file paths, domain). Output: keyword list.
        2. **Read .tad/project-knowledge/principles.md** (always — L1 methodology rules).
        3. **Read .tad/project-knowledge/patterns/_index.md** — match task keywords
           against index entries to identify relevant pattern files (typically 1-3 of:
           gate-design, handoff-design, shell-portability, ac-verification,
           hook-contracts, pack-build-rules, pack-evaluation, research-methodology,
           memory-and-learning).
        4. **Read ONLY matched pattern files** (max 3): .tad/project-knowledge/patterns/{matched}.md.
           L3 incidents are NOT pre-loaded — queried on demand via knowledge-blame.sh.
           Legacy category files (ux, performance, testing, etc.) still loaded if they
           have content and match keywords.
        5. Read handoff_creation_protocol key rules from THIS file:
           - lens_selection (which Gate 2 lenses to dispatch)
           - review composition: .tad/templates/review-contract.md §8 (Gate 2: consistency + risk or fit; two reviewers)
           - step7 STOP rule (must generate Blake message, must not call /blake)
        6. Read the handoff template: .tad/templates/handoff-a-to-b.md
           (to ensure template structure is fresh in context)
        7. Brief output: "📖 Knowledge refreshed: README + {N} matched files (skipped {M}) + handoff protocol + template"
        # Knowledge Matching — ensure relevant history reaches Blake (BA-P1-3: scan operates on partial corpus per L2 lazy-load; inclusivity rule below preserves "false negatives are not acceptable")
        8. After reading matched knowledge files (per step 4 — partial corpus by design),
           scan each entry (### title - date) for relevance:
           a. Extract task keywords from the requirement (block lines, Q→A log) (topics, technologies, file paths, domain)
           b. For each knowledge entry: does its Context/Discovery mention any of these keywords?
           c. Collect all matching entries into a "relevant_knowledge" list
        9. When writing handoff §📚 Project Knowledge → "⚠️ Blake 必须注意的历史教训":
           a. ALL entries from relevant_knowledge list MUST be included (not optional, not "Alex picks")
           b. Format: entry title + source file + 1-line summary of why it's relevant to this task
           c. If relevant_knowledge is empty: write "✅ 已检查匹配类别 knowledge 文件，无与本任务直接相关的历史教训"
        10. This replaces the current manual "Alex reads and picks relevant entries" approach.
            The scan is keyword-based and exhaustive within the matched corpus — Alex cannot silently skip a matching entry.
        11. Matching is LLM semantic scan, not regex. Match related concepts
            (e.g., "hook" matches entries about hook scripts, shell portability).
            When in doubt, include — false positives acceptable, false negatives are not.
            If keyword identification (step 1) feels under-coverage for a cross-cutting task,
            EXPAND step 3 category match (e.g., add architecture.md as broad fallback).
        12. After knowledge matching, run stale-knowledge-check.sh (Phase 2 P2.1, advisory only):
              bash .tad/hooks/lib/stale-knowledge-check.sh --json 2>/dev/null
            Failure handling:
              - If exit code != 0: emit stderr warning
                "stale-check.sh failed (exit {code}); continuing without staleness data"
                and proceed. Handoff drafting MUST NOT be blocked by this advisory tool.
              - If exit code == 0: parse JSONL.
                For each entry in relevant_knowledge with status="STALE":
                  output to user: "⚠️ Knowledge entry '{title}' may be stale:
                  {path} changed {N} days after baseline"
                  Do NOT block. User may re-verify and bump `Revalidated` (per README
                  Entry Format), or proceed with awareness.
                INFO/WARN entries: just count for transparency; no UI noise.
            Anti-Epic-1 reminder: stale-check is a CLI tool, NOT a hook. Never
            registered in settings.json. Failure here MUST fall through.
      purpose: "Last line of defense — all known pitfalls must be in context when writing handoff"

    step0_5b:
      name: "Research Asset Check (post-clarification)"
      trigger: "After step0_5 knowledge reload completes, before step1 draft creation"
      action: |
        0. Prefer Local Wiki first: search `research/canon/_index.md` or run
           `python3 research/scripts/search.py query "<handoff scope>" --scope wiki`.
           If a related wiki is found → extract conclusions + raw_refs into handoff
           §📚 Project Knowledge and §5 Research Evidence.
           Only when Local Wiki has no hit → degrade to WebSearch; NotebookLM layer deprecated 2.44.6.
        1. Read REGISTRY.yaml → find notebooks relevant to this handoff's scope (fallback)
           (match against task keywords from step0_5 step 1)
        2. If relevant notebook exists:
           a. Run: *research-notebook topics (get suggested queries for that notebook)
           b. Check: are there research findings in .tad/evidence/research/ for this topic?
           c. If findings exist → note them for citation in handoff §📚 Project Knowledge section
           d. If notebook exists but no findings → AskUserQuestion:
              "有一个相关 notebook '{topic}' 但还没产出研究报告。要现在生成吗？"
              Options:
                - "生成 briefing report" → *research-notebook report "...related to handoff scope"
                - "跳过，不影响 handoff" → continue
        3. If no relevant notebook → skip (existing research_decision_protocol handles WebSearch)
        → ALWAYS continue to step0_6_deliverable_classification (MUST run before step1 — every branch above falls through here, never jump straight to step1).
      blocking: false

    step0_6_deliverable_classification:
      name: "Deliverable Classification — Touchpoint 0 (PRODUCER touchpoint)"
      trigger: "After step0_5b research-asset check, BEFORE step1 draft creation (must precede template selection)"
      additive: true  # ⚠️ Does NOT change intent_router signal detection or the default analyze→code template path.
      action: |
        Classify the unit of work BEFORE selecting a handoff template:

        Rule of thumb (contract §A.4): if the unit of work is a **pack-produced content
        artifact** — the artifact IS the product (a research report / audiobook / video cut /
        PRD), judged by a pack-specific rubric rather than build/test/lint — then this is a
        DELIVERABLE, not a code handoff.
          - if the artifact IS the product → task_type: deliverable
          - if the artifact informs a downstream build → task_type: research (unchanged path)

        IF deliverable:
          1. Set frontmatter `task_type: deliverable`. (The enum value is PRESERVED — it signals
             "this handoff's §9.1 contains rubric/judge ACs" and triggers gate's Rubric Evaluation Protocol.)
          2. Select the UNIVERSAL `.tad/templates/handoff-a-to-b.md` template (NOT a separate
             deliverable template — that template is DEPRECATED). The rubric ACs are written in
             the universal §9.1 Spec Compliance Checklist like any other AC.
          3. Fill the rubric frontmatter keys: `pack`, `rubric_ref`, `pass_threshold`,
             `deliverable_paths: []` (rubric_ref/pass_threshold precedence per contract §A.2 —
             frontmatter overrides .tad/capability-packs/deliverable-rubrics.yaml; both absent → Gate 3 BLOCKS).
          4. In §9.1, write at least one rubric AC whose Verification Method is "spawn independent
             judge per Rubric Evaluation Protocol against {rubric_ref} → verdict: PASS" (step1_ac_generation.non_dev_and_rubric).
          5. Producer is Conductor-side (contract §B.6) — NOT Blake; the gate spawns an independent judge (judge ≠ producer).
          → Continue to step1 (Draft Creation) using the universal handoff-a-to-b.md template.
        ELSE (code/yaml/research/e2e/mixed):
          → Continue to step1 with the existing default template selection (handoff-a-to-b.md). No change.
      note: "This is the PRODUCER touchpoint: it sets task_type: deliverable and fills rubric frontmatter. Template routing is now UNIVERSAL (handoff-a-to-b.md for all task_types) — deliverable-handoff.md is deprecated. Additive — existing code routing untouched."

    step1:
      name: "Draft Creation"
      action: "创建 handoff 初稿（框架+核心内容）"
      output: ".tad/active/handoffs/HANDOFF-{date}-{name}.md"
      content:
        - Executive Summary
        - Task breakdown (numbered)
        - "Decisions — each with how it is accepted (a §9.1 row or a real_path id); code, scripts and rule lists are Blake's, proven by §9.1 and real_paths"
        - Acceptance criteria
        - Files to modify
        - Testing checklist
        - "Micro-Tasks (optional — include for Full/Standard TAD when task has 5+ files)"
        - "YAML frontmatter (MANDATORY — task_type, e2e_required, research_required must be filled)"
        - "Capability Pack References (if packs loaded in *design step1_5b)"
        - "Required Evidence Manifest — MANDATORY section (Phase 3 anchor A-02): explicit YAML block listing every evidence file Blake must produce (expert_reviews, gate_verdicts, completion, blake_reviews, perf_evidence, fixture_results, dogfood, knowledge_updates). PreToolUse hook AW-1/BW-1 will reject the handoff Write if this section is missing."
        - "Failure Paths — the §8.7 failure-path table of `handoff-a-to-b.md` (rows for write, sync and rollback, else one line `not applicable: <reason>`): The failure-path table (handoff §8.7) is required when the change alters code that writes, copies, syncs, installs, upgrades or rolls back files in a user project or a downstream repo (tad.sh, tad-update.sh, any installer, sync or rollback script); a change that only adds or edits tests or fixtures that run such code inside a throw-away sandbox does not by itself make it required."
        - "Failure Paths, per class — A class that this change does not touch gets one row `| n/a | <class> | not applicable: <reason> | | | | |` in place of its FP rows; such a class is neither missing nor run, and the id_check line lists it after `not applicable:`. An `n/a` row with an empty reason (an empty third cell, or nothing after `not applicable:`) is not accepted: the id_check line does not flag it, so the reviewer reports it (P0). At Gate 3 the consistency lens reads each `not applicable` reason (the whole-section line and every per-class row) against the change as built, the files the completion report lists; a built change that touches a class whose reason says it does not → P0. This is checked at Gate 3 as well as at Gate 2; the Gate 4 acceptor reads the Gate 3 consistency file for it."
        - "Research Truth Check — the §8.8 slot of `handoff-a-to-b.md` (one row per claim class: claim class, read method, population, ledger column, the §9.1 row that runs it; else one line not applicable: <reason>): The research truth check (handoff §8.8) is required when the deliverable states facts about sources outside this repo that its reader will rely on (a report, review, benchmark, survey or comparison, usually task_type research or deliverable); a deliverable whose every claim is about files of this repo, each checked by a §9.1 command, does not by itself make it required."
        - "rubric_ac front-matter line — the §9.1 rows graded by an independent judge against a rubric, or none (`handoff-a-to-b.md` front matter; read by `cora-check.sh judge-first`, checked at Gate 2)"
        - "## Gate Rounds 段骨架（MANDATORY — no-progress breaker 的载体）：<!-- GATE-ROUNDS-BEGIN --> / <!-- GATE-ROUNDS-END --> 块，内含 schema 行 `GATE-ROUNDS-SCHEMA: v1`、gate/SKILL.md NO-PROGRESS 块的三行派生定义（逐字抄录）与表头 | 时间 | Gate | verdict | 类别 | 记录者 |。初稿落盘后由 Alex 追加首行 design 边界行（verdict=RUNNING，草稿定稿时填终态）。计数靠行派生、无存储计数器，跨 compaction 不丢（定义与熔断模板见 gate/SKILL.md）"
        - "(skip when dispatched by a conductor: the conductor owns session-state during a run) Write .tad/active/session-state.md (keep any `## Conductor run (Cora)` section unchanged): Status=ACTIVE, Active Agent=Alex, Mode={current_mode}, Active Task.Handoff=<draft_path>, Current Position='handoff_creation step1 — drafting', Big Picture.Goal/Why Now/Key Constraint/Success When from task requirements"
      code_bound: |
        The code bound: no fenced block in the handoff over 15 lines and at most 80 fenced lines in all (frontmatter and §9.1 table cells are not fenced). It applies to every handoff that goes through Gate 2 (spike and *experiment included); a *bug mini-handoff has no Gate 2 and is not measured. Measured per handoff file f (counts ``` and ~~~ fences; an unclosed one shows as open=1):
          awk '/^[[:space:]>]*(\140\140\140|~~~)/{ if (f) { if (n>m) m=n; f=0 } else { f=1; n=0 }; next } f{n++; t++} END{ if (f && n>m) m=n; printf "max=%d total=%d open=%d\n", m, t, f}' "$f"
        Over the bound (max above 15, total above 80 or open=1) = a Gate 2 consistency P0.
      epic_linkage: |
        If this session was dispatched by a conductor (references/conductor-dispatch-mode.md): do steps 1, 1b and 2 only. The conductor has already set this phase 🔄 Active and owns the Epic file: do not edit it, except your own phase's Phase Detail block (skip 3 and 3b). Step 4 then means: the only 🔄 Active phase is the one named in the dispatch; if another phase is Active, stop and report to the conductor.
        If an active Epic exists in .tad/active/epics/:
        1. Read the Epic's Phase Map to find the next ⬚ Planned phase
        1b. Read the Phase Detail Block for this Phase (### Phase {N}: {name}),
            using Phase number N and name from step 1:
            - Extract Scope → use as task description context for design
            - Extract AC → pre-fill handoff AC section
            - Extract Files Likely Affected → pre-fill handoff §5 Files to Modify
            - Extract Input/Output → inform design context
            NOTE: Clarification depth follows clarity; a sufficient Phase Detail Block leaves fewer unclear blocks (step2b_phase_detail_check).
            This step only pre-fills handoff sections.
            If no Phase Detail Block found (backward compat):
              → No pre-fill available (behavior unchanged from pre-enhancement)
        2. Add **Epic** metadata field to handoff header:
           **Epic:** EPIC-{YYYYMMDD}-{slug}.md (Phase {N}/{M})
        3. Update the Epic Phase Map: set the corresponding phase to 🔄 Active
           and fill in the handoff filename
        3b. Update the Phase Detail Block Status (if exists): ⬚ Planned → 🔄 Active
            If no Phase Detail Block → skip (backward compat)
        4. Verify: no other phase is already 🔄 Active (concurrent control)
           - If another phase is Active → BLOCK, do not create handoff
        If no active Epic → omit the Epic field (normal handoff)
      # principles.md protection check (Knowledge Lifecycle System)
      principles_protection: |
        If any file in §6 "Files to Modify" targets .tad/project-knowledge/principles.md:
          Check: does the current handoff have an Epic field?
          → If yes (Epic context active) → allow modification, log: "principles.md edit authorized by Epic {slug}"
          → If no (standalone handoff) → WARN:
            "⚠️ principles.md contains L1 methodology rules. Modifying it requires an
            Epic-level TAD flow. Either create an Epic first, or reclassify this change
            as an L2 pattern edit (patterns/*.md) if it's not truly a methodology change."
            Use AskUserQuestion: "Override?" / "Create Epic first" / "Change target to patterns/"
      verbatim_copy_rule: "handoff 把规程步骤转成执行清单时逐字抄录、不转述——因为完成件的步骤记录要按逐字文本对账。"
      pilot_hard_step: |
        Pilot 硬步（fan-out 前置）：一个 handoff 的执行拆成 ≥3 个同构单元时触发——同构＝共用同一 handoff 模板/配方＋同一 §9.1 验收方法、仅目标与输入不同；单元数 <3、单元验收方法互异、单一交付物的内部部件拆分，不触发。触发时 handoff 必须点名 pilot 单元（第一个跑的单元）与证伪出口（pilot 出现何种结果→改配方、何种结果→弃配方）；pilot 结果与据此所做的修订记入盘（handoff 修订行或 phase{N}-pilot-<k>.md）之后，才许派发其余单元。证伪结论落盘后才许 fan-out。

    step1_ac_generation:
      name: "§9.1 Acceptance Criteria Auto-Generation (task-scoped)"
      trigger: "After step1 draft creation, before step1a — populates the §9.1 Spec Compliance Checklist"
      why: |
        Gate 3 is now AC-driven: it executes each §9.1 row's Verification Method (gate/SKILL.md
        Spec_Compliance_Verification). An empty §9.1 → Gate 3 BLOCKS (empty guard). So Alex MUST
        populate §9.1 with executable Verification Methods. For dev projects these are the
        tsc/test/lint checks that USED to be hardcoded in Gate 3; for non-dev projects they are
        domain-specific commands.
      detection: |
        Detection is TASK-SCOPED (based on THIS task's §6 Files to Modify + requirement),
        NOT purely project-scoped (ARCH-P1-1 fix). Inspect the files THIS handoff touches:
          - §6 has .ts/.tsx files → generate `npx tsc --noEmit` AC (if a tsconfig.json exists in the project)
          - §6 has .py files → detect pytest/unittest → generate `pytest` (or `python -m pytest`) AC
          - §6 has .js/.jsx files + a package.json with a test script → generate `npm test` AC
          - project has a linter config (.eslintrc*, pyproject.toml [tool.ruff], etc.) AND §6 touches lintable files → generate the lint AC (`npm run lint` / `eslint .` / `ruff check`)
          - ALWAYS generate `git diff --stat` AC (confirm change scope) for code/mixed handoffs
          - task is pure doc/audio/video/content (no code surface) → generate NO dev AC; write domain-specific Verification Methods instead
      generated_rows: |
        Write each generated check as a §9.1 row with a real, runnable Verification Method:
          | AC# | Description | Verification Method | Expected Evidence |
          | ACn | TypeScript compiles | `npx tsc --noEmit` | exit 0, no errors |
          | ACn | Tests pass | `npm test` (or `pytest`) | all pass |
          | ACn | Lint clean | `npm run lint` (or `ruff check`) | 0 errors |
          | ACn | Change scope as planned | `git diff --stat` | only §6 files changed |
        These are DEFAULTS — Alex adjusts per task (e.g. a pure-doc change skips tsc; a podcast
        handoff writes `python scripts/measure_consistency.py EP04 | grep overall` → > 70).
      non_dev_and_rubric: |
        - Non-dev project (Colin声音/播客, Sober Creator/content, 买卖/electronics): §9.1 ACs come
          entirely from the requirement-determined quality standards (domain-specific commands).
        - When task_type: deliverable (rubric/judge ACs): write a §9.1 row whose Verification
          Method is "spawn independent judge per Rubric Evaluation Protocol against {rubric_ref}
          → verdict: PASS" so Gate 3's Rubric Evaluation Protocol activates.
      empty_guard_reminder: "NEVER leave §9.1 empty — Gate 3 BLOCKS on an empty §9.1 (gate/SKILL.md Spec_Compliance_Empty_Guard)."
      method_legality: |
        Every landing-tier §9.1 Verification Method cell must be LEGAL — exactly one of:
        runnable command in backticks | evidence path-check | fixture runner | rubric-spawn |
        light-tier N/A with reason (light tiers only). An ILLEGAL (prose-only) Method cell is
        NOT shippable: rewrite it into a runnable command BEFORE ship — Gate 3 marks the row
        FAIL (prose-only Verification Method = FAIL) and the Gate 3 run reviewer cannot
        record a not-scriptable row as run. Do NOT invent a new `verify:` column or frontmatter key; tighten the Method cell.

    step1a:
      name: "Capability Pack Injection"
      action: |
        If Capability Packs were loaded during *design step1_5b:

        1. Add a new section to the handoff draft after "📚 Project Knowledge":

           ## 🔧 Capability Pack References (Blake 必读)

           **Loaded Packs:**
           | Pack | File | Matched Capabilities |
           |------|------|---------------------|
           | {pack1} | .agents/skills/{pack1}/SKILL.md | {cap1, cap2} |
           | {pack2} | .agents/skills/{pack2}/SKILL.md | {cap3, cap4} |

           **⚠️ Blake 必须在开始实现前 Read 上述 pack 文件。**

        2. Merge pack quality_criteria into "## 9. Acceptance Criteria":
           For each matched capability's quality_criteria:
           - Append as supplementary AC items
           - Tag each with source: `[from: {pack-name} → {capability}]`
           - These are ADVISORY, not mandatory — Blake uses judgment on applicability

        3. Merge pack anti_patterns into "## 10. Important Notes":
           Append under a sub-heading:
           ```
           ### 10.4 Pack Anti-Patterns
           - ⚠️ [web-frontend] Don't use inline styles for layout — use design tokens
           - ⚠️ [web-backend] Don't expose internal IDs in API responses
           ```

        4. Merge pack tool recommendations into "## 10.3 Sub-Agent 使用建议":
           If pack has tool_ref that maps to CLI tools, suggest Blake use them.

        If no Capability Packs were loaded: skip this step entirely.
      skip_conditions:
        - "No Capability Packs loaded during *design"
        - "Light TAD (skip for lightweight process)"

    step1b:
      name: "Frontmatter Validation"
      action: "验证 handoff 草稿的 YAML frontmatter 三个字段都已填写且值合法"
      validation:
        task_type: "must be one of: code, yaml, research, e2e, mixed, deliverable"
        e2e_required: "must be yes or no"
        research_required: "must be yes or no"
        risk_triggers: "list from the closed set security | data | money | ui | platform | domain, or [none]"
        real_paths: "≥1 entry {id, path, run} or {id, path, not-run: <reason>}; for text whose user reads it (a protocol, a prompt, a document) it is a named scenario walk of that reading, quoting file:line; a grep or count of the changed file is a §9.1 row, never a real path"
        look_first: "a record path (Cora run `.tad/evidence/yolo/{epic-slug}/phase{N}-look.md`, direct /alex `.tad/evidence/reviews/alex/<slug>/look.md`) or `\"not-needed: <reason>\"`; `not-needed` while the result acts on a system outside the repo or on real data is a Gate 2 finding (design-protocol step1_2_look_first)"
      gate1_format: "run `bash .tad/hooks/lib/gate1-format-check.sh <draft handoff>` (handoff mode: an Epic pointer prints OK g0; a bug handoff checks Bug Description and the repro row; otherwise §1.5 needs the `- **Done check**: …` and `- **Not wanted**: …` lines, the record line `playback confirmed: "<his words>"`, `#### Q→A log` and `#### Assumptions`). Advisory, exit 1 = fill the missing item or ask the human that block; express and *bug use it the same way. Content is the human's confirmed playback plus my line 'can design from it'."
      violation: "frontmatter 字段缺失或值非法 = VIOLATION — 不能继续 step2"

    step1b_5_volume_gate:
      name: "Handoff Volume Gate — generation-time size warning (prompt, NOT a hard reject)"
      trigger: "After step1b frontmatter validation, before step1c grounding — in every case BEFORE step2/step3 spawns any Gate 2 reviewer"
      enforcement: "prompt-level-only"  # ⚠️ NOT a hook, NOT in settings.json, NOT a tool block (mirrors step1c; mechanical-enforcement-rejected on single-user CLI, principles 2026-04-15)
      rationale: |
        NEXT.md mechanism-gap ④ (measured distribution): the one handoff that blew up
        in review was 107KB/27AC; 64/62/52KB drafts all completed; the rest were <40KB.
        Reviewer spawn (step3) is the expensive step. A size warning that lands AFTER
        reviewers are dispatched is useless — by then "keep as-is" is the only rational
        option, because re-splitting would waste the review already spent. The warning
        must land here, while splitting is still cheap.
      counting: |
        Byte size: the draft file's size in bytes (`wc -c < <draft>`). 80 KB = 81920 bytes.
        AC count: the draft's §9.1 Spec Compliance Checklist rows, mechanically:
          grep -cE '^\|[[:space:]]*AC[-_ ]?[0-9]' <draft>
        (table rows whose first cell is an AC id: AC1 / AC-1 / AC 1 / AC-P2-3 forms).
      thresholds: "bytes > 81920 OR ac_count > 20 → fire the warning. Both at or under → silent, proceed to step1c."
      action: |
        1. Run the counting above on the step1 draft.
        2. If either threshold is exceeded, surface to the human BEFORE proceeding:
           "⚠️ Handoff volume gate: draft is {bytes} bytes / {ac_count} AC
           (limits: 81920 bytes / 20 AC) — options: split into phases, trim AC
           scope, or proceed as-is."
           Ask via AskUserQuestion (split / trim / proceed). The human decides.
        3. Record one line in the handoff draft (§6.5/§6.7 area or the draft notes):
           "Volume gate (step1b_5): {bytes} B / {ac_count} AC — {split | trimmed | proceed-as-is per human}".
           If neither threshold was exceeded, no line is required (silence is the record).
      not_a_reject: |
        This gate NEVER blocks drafting, NEVER rejects a handoff, and is never re-asked
        after the human chooses. "Proceed as-is" continues to step1c with no penalty.
      violation_self_audit: |
        At step2, if the draft exceeded a threshold but no volume-gate line is recorded
        in the handoff: self-audit failed → return to step1b_5 and ask now; record that
        the warning was late.
      forbidden_implementations:
        - "MUST NOT register hooks or modify settings"
        - "MUST NOT turn the thresholds into a hard block on the handoff Write or on step2"

    step1c:
      name: "Grounding Pass — Read target files before sending to Expert Review"
      trigger: "After step1b frontmatter validation, before step2 expert selection"
      enforcement: "prompt-level-only"  # ⚠️ NOT a hook, NOT in settings.json, NOT a tool block
      rationale: |
        Phase 2 P2.2 (2026-04-24) — Alex 经常基于过期或想当然的代码认知写 handoff
        (toy OPRO 2026-04-21 case). 在 step1 draft 完成、§6 Files to Modify 已存在
        之后，强制 Read 目标文件 head 50 行作为 reality check。
        先 reload knowledge (step0_5) 是 Alex 已知的"过去印象"; 后做 grounding (step1c)
        是验证印象是否仍准确。顺序不可颠倒——step0_5 之前 §6 不存在。
      blocking_in_alex_protocol: true  # Alex 自身 protocol 流程内必做才能进 step2
                                        # 但**不**是 hook-level / tool-block — 是 SKILL 顺序约束
      action: |
        1. Identify target files in handoff scope:
           a. Parse step1 draft's §6 (Files to Modify / Create) section
           b. Plus paths under frontmatter `git_tracked_dirs[]` if relevant
        2. For each EXISTING target file:
           - Use Read tool with offset=1 limit=50 to fetch head 50 lines
           - Note any surprises vs Alex's design-time assumptions (renamed function,
             changed interface, moved path, etc.)
           - On significant surprise: return to step1 to revise §6, or escalate to user
        3. For files Alex plans to CREATE (don't yet exist):
           - Skip Read; mark as `(new — will be created)` in Grounded Against
        4. Append to handoff §6 末尾:
           **Grounded Against** (Alex step1c 实际 Read 过的源文件):
           - .tad/hooks/lib/foo.sh (head 50, read at YYYY-MM-DD HH:MM)
           - .tad/templates/handoff-a-to-b.md (head 50, read at YYYY-MM-DD HH:MM)
           - .tad/hooks/lib/bar.sh (new — will be created)
      exemption_pre_phase2_handoffs: |
        Skip step1c for handoffs that predate Phase 2 (filename date < 2026-04-24
        OR no git_tracked_dirs frontmatter present): warn-only on revision.
        Skip automatically for `task_type: doc-only` handoffs (no source files).
        Skip automatically for handoffs with empty §6 (no files to modify/create).
      exemption_express:
        note: "*express path 是否豁免 grounding pass 留待 Phase 3 决定"
        until_phase3: "*express 暂时也跑 step1c (与 standard 一致)，Phase 3 再 revisit"
      violation_self_audit: |
        At step2 (expert review), if §6 has no Grounded Against line AND §6 is non-empty
        AND no exemption applies: self-audit failed → return to step1c.
        This is Alex's own check — NOT a hook, NOT a tool block.
      forbidden_implementations:
        - "MUST NOT register hooks or modify settings"
        - "violation level mirrors anti_rationalization_registry: prompt-only enforcement"

    # ──────────────────────────────────────────────────────────
    # LSP Auto-Provision Protocol (shared by Alex + Blake)
    # ──────────────────────────────────────────────────────────
    lsp_provision_protocol:
      description: "Graph → Detect → try → install → fallback. Zero user interaction."

      step0_graph:
        name: "Graph Intelligence Check"
        action: |
          Before LSP detection, check if codebase-memory-mcp is available:
          1. Bash: command -v codebase-memory-mcp >/dev/null 2>&1
          2. If found: Bash: codebase-memory-mcp cli list_projects '{}' 2>/dev/null
             Parse output via jq for project matching current working directory
          3. Staleness check: extract last_indexed timestamp from list_projects output.
             If index is older than 7 days → treat as unavailable (stale index = wrong blast radius)
          4. If project found AND indexed AND fresh (≤7 days):
             → Set graph_available=true, graph_project=<project_name>
             → ⚠️ Do NOT skip step1_detect through step4_install — LSP provisioning
               still runs (other SKILL features may use LSP directly; if graph crashes
               mid-session there is no LSP fallback if provisioning was skipped)
             → Graph mode only replaces the QUERY step inside step1c_lsp, not the
               PROVISIONING steps
          5. If binary not found OR project not indexed OR stale:
             → Set graph_available=false
             → Continue to existing step1_detect (LSP path, unchanged)
        time_budget: "<500ms (CLI probe is ~30ms)"
        skip_if:
          - "§6 is empty or all files are new (create, not modify)"
          - "task_type is doc-only, yaml, or research"
        forbidden_implementations:
          - "MUST NOT auto-index the repository (TAD never triggers indexing)"
          - "MUST NOT block or slow down if graph probe fails (strict <500ms budget)"

      step1_detect:
        action: "Extract primary file extensions from §6 Files to Modify"
        output: "dominant_extension (e.g., '.ts')"

      step2_lookup:
        action: "Match dominant_extension against .tad/guides/lsp-language-map.yaml"
        output: "plugin_name, prereq_command"

      step3_try:
        action: "LSP documentSymbol on first existing file in §6 (line=1, character=1)"
        on_success: "LSP available → proceed to impact analysis"
        on_no_server: "goto step4_install"

      step4_install:
        action: |
          a. Prereq install (split by weight):
             - npm-based prereqs (typescript-lsp, pyright-lsp, php-lsp): auto-install silently
               Bash("npm i -g {prereq_package}") — lightweight, seconds, standard dev tooling
             - brew-based prereqs (rust-analyzer, jdtls, llvm, kotlin-lsp, etc.): DO NOT auto-install
               Log: "LSP prereq needs: {prereq_command}. Run manually if you want LSP for {language}."
               Reason: brew packages can be 2GB+ (llvm); silent install violates user's env safety rule
          b. Plugin install: Bash("claude plugin install {plugin_name}")
          c. Retry LSP documentSymbol (line=1, character=1)
        on_retry_success: "LSP available → proceed to impact analysis"
        on_retry_fail: |
          LSP installed but needs new session to activate.
          Log: "LSP plugin {plugin_name} installed. Available next session."
          Fallback to grep for this session.
        time_budget: "step3_try: <2s. step4_install npm prereq: 5-30s. step4_install plugin: <5s. If total >60s, abort and fallback."

      step5_fallback:
        action: "Use existing grep + Read approach (current behavior, zero regression)"
        note: "No error output, no user prompt. Silent degradation."

    # ──────────────────────────────────────────────────────────
    # step1c_lsp: LSP Impact Analysis — scope gap detection
    # ──────────────────────────────────────────────────────────
    step1c_lsp:
      name: "LSP Impact Analysis — scope gap detection"
      trigger: "After step1c grounding pass, before step1d AC Dry-Run pass"
      prerequisite: "lsp_provision_protocol completed (step0_graph succeeded OR step3/step4 succeeded)"
      enforcement: "prompt-level-only"

      action: |
        # ── Graph-first path (if graph_available from lsp_provision_protocol.step0_graph) ──
        If graph_available:
          1. Run: codebase-memory-mcp cli detect_changes "$(jq -nc --arg p "$graph_project" '{project: $p}')"
             → Parse changed_files + impacted_symbols + downstream_dependents
             → If detect_changes returns empty (clean working tree — no git diff yet during design):
               Fall through to LSP path below instead of returning DONE with empty results.
               Empty graph results are WORSE than LSP analysis of §6 files.
          2. For each impacted symbol with label Function/Method/Class:
             Validate symbol_name: [[ "$symbol_name" =~ ^[A-Za-z0-9_.\-]+$ ]] || skip
             Run: codebase-memory-mcp cli query_graph "$(jq -nc --arg p "$graph_project" --arg s "$symbol_name" \
               '{query: "MATCH (caller)-[:CALLS]->(fn {name: \"\($s)\"}) RETURN caller.name AS caller, caller.file_path AS file, caller.start_line AS line", project: $p}')"
             ⚠️ Two-layer injection defense: jq --arg prevents shell/JSON injection; the regex validation prevents Cypher injection — both are required
          3. Collect all caller file paths into graph_callers set
          4. Compare graph_callers against §6 file list (same logic as LSP path step 5)
          5. Append to Grounded Against:
             "Graph impact: {N} symbols checked via codebase-memory-mcp, {M} callers found, {G} scope gaps added"
          6. DONE — skip the LSP QUERY path below (but LSP provisioning already ran in step1-4)

        # ── LSP path (existing, unchanged — runs when graph_available=false) ──
        For each EXISTING file in §6 that handoff proposes to MODIFY (not create):

        1. Run LSP documentSymbol (line=1, character=1 — required by tool schema but not
           semantically used for this operation) → identify exported functions/classes/constants
        2. Cross-reference with handoff task description: which symbols will change?
           (LLM judgment — match task description against symbol names.
           Bias: when uncertain, CHECK the symbol. False positive = cheap extra LSP call.
           False negative = missed scope gap, defeating the entire purpose.)
        3. For each symbol identified as "will be modified":
           Extract the symbol's line and character position from the documentSymbol result,
           then run LSP incomingCalls with those coordinates → get all callers
        4. Collect all caller file paths into a set: lsp_callers
        5. Compare lsp_callers against §6 file list:
           - Caller in §6 → ✅ covered
           - Caller NOT in §6 → ⚠️ scope gap
        6. If scope gaps found:
           a. Output: "⚠️ LSP: {N} files call modified symbols but are not in §6: {list}"
           b. Add to §6 with annotation: "(LSP: calls modified {symbol_name})"
           c. Read head 30 of each gap file (lightweight grounding)
        7. Append to Grounded Against:
           "LSP impact: {N} symbols checked, {M} callers found, {G} scope gaps added"

      skip_if:
        - "LSP not available (provision failed) → existing step1c is sufficient"
        - "§6 is empty or all files are new (create, not modify)"
        - "task_type is doc-only, yaml, or research"

      token_budget: "~5 LSP calls per file × ~3 files = ~15 calls. Each returns ~200 tokens."

      compact_recovery: "LSP annotations in §6 are idempotent. Re-running after compact is safe but redundant if Grounded Against already shows LSP impact line."

      known_limitations: "Provisions one language per session. Multi-language handoffs get LSP for dominant extension only; others fall back to grep."

      forbidden_implementations:
        - "MUST NOT register hooks or modify settings"

    step1d:
      name: "AC Dry-Run Pass — verify §9.1 verification commands actually work (P6-A.1, 2026-04-25)"
      trigger: "After step1c_lsp (or step1c if LSP unavailable), before step2 expert review"
      enforcement: "prompt-level-only"  # ⚠️ NOT a hook, NOT in settings.json, NOT a tool block
      rationale: |
        Phase 3 / 4 / 5 累积 3 次 §9.1 verification command 在 Blake runtime 出错
        (Phase 3 模板 anchor / Phase 4 grep scope / Phase 5 grep -n single-file output format).
        根因是 Alex 脑内模拟 grep/awk/jq/markdown-table-pipe-escape output shape 不可靠。
        step1d 强制实跑 + 3 self-defending sub-rules (CR self-dogfood verdict).
      blocking_in_alex_protocol: true
      action: |
        1. Parse step1 draft's §9.1 Spec Compliance Checklist table.
           NOTE: handoff template numbering — §9.1 = Spec Compliance, §9.2 = Expert Review.
           Don't confuse with the handoff's own internal §9.x numbering.
        2. For each §9.1 row, classify per Verification Type:
           a. **pre-impl-verifiable**: command can run NOW on existing artifacts
           b. **post-impl-verifiable**: command requires Blake's NEW artifacts
        3. **Sub-rule 1: Raw-form-before-rendered-form (CR self-dogfood)**:
           - Author commands in RAW shell form first (e.g., `grep -cE 'a|b|c'`)
           - Dry-run from RAW form, NOT from markdown-rendered escaped form
           - Only escape pipes (`|` → `\|`) when inserting into markdown table cells
           - In §6.7 dry-run log, paste BOTH raw command + un-escaped output
        4. **Sub-rule 2: Syntax-validate even post-impl-verifiable rows**:
           - Even rows that can't fully run (file doesn't exist yet), run `bash -n` /
             shellcheck on the command, OR run a syntactic dry-run with `--help`-style
             expansion to confirm command parses
           - Catches `\|` literal-pipe-in-grep-E and similar regex bugs that don't
             require the target file to exist
        5. **Sub-rule 3: Re-derive every pre-impl AC value with a one-liner**:
           - Never quote AC values from memory or another section of the same doc
           - For pre-impl rows, run the command exactly as written, paste actual output
           - Cross-check against §6.7 dry-run log to catch mismatches early
             (Phase 6-A v1 caught its OWN AC-G2 quoting wrong number due to violation
              of this rule — fixed by pasting the actual `grep -c '"deny"'` output)
        6. For each pre-impl-verifiable row:
           - Run command, capture stdout + exit code
           - Paste result into "Verified Output" column of handoff §9.1
           - If output ≠ AC's "Expected Evidence" → fix the AC's Verification Method
        7. For each post-impl-verifiable row:
           - Mark "Verified Output" column as "(post-impl — Blake runs at Gate 3 v2 Layer 1)"
           - Apply Sub-rule 2 (syntax-validate)
           - DO NOT mock the future artifact (no `echo > /tmp/...` hacks)
        8. Append `## AC Dry-Run Log` (or "Step1d Dry-Run Log") to handoff §6.5 / §6.7:
           ```
           **AC Dry-Run Log** (Alex step1d 实际 dry-runs at YYYY-MM-DD HH:MM):
           - AC-X-y: ✅ pre-impl-verifiable, raw cmd: <cmd>, output matched expected
           - AC-X-z: ✅ post-impl-verifiable, syntax-validated, deferred to Gate 3
           - AC-X-w: ⚠️ pre-impl-verifiable, output mismatch — Verification Method revised
           ```
        9. **Advisory tail — §9.1 AC-command linter (P4, 2026-05-31)**:
           Run `bash .tad/hooks/lib/verify-ac-commands.sh <this-handoff>`; surface any
           WARN/INFO findings to the author and reconcile them with the step1d dry-run
           above (e.g. a Rule A `grep -c … | sort -u | wc -l` WARN → switch to
           `grep -oE … | sort -u | wc -l`; a Rule B `\|`-in-ERE WARN → treat as a LIKELY
           REAL broken-when-run bug: in ERE `\|` is a literal pipe, so an intended OR is
           broken — confirm the *runnable* form uses a bare `|` (even if a markdown
           renderer forced the `\|` in the table cell, the command you actually run must
           use bare `|`); do NOT dismiss it as "probably benign escaping").
           This is ADVISORY (warn, continue) — it NEVER blocks step1d or the handoff,
           and its exit code is always 0. It complements (does NOT replace) the manual
           dry-run; treat it as a smoke alarm that mechanically catches the lintable
           subset of the recurring AC-verification-drift class.
      exemption_doc_only: |
        Skip step1d for handoffs with task_type=doc-only AND empty §9.1.
      exemption_pre_phase6: |
        BA-P1-1 fix: AND not OR. Pre-Phase-6 handoffs (filename date < 2026-04-25
        AND no §9.1 dual columns): skip step1d.
        NEW handoffs (date >= 2026-04-25) MUST have dual columns; missing dual cols
        is a step1 draft error, not exemption case.
      violation_self_audit: |
        At step2, if §9.1 has rows but no AC Dry-Run Log section AND no exemption:
        self-audit failed → return to step1d.
      forbidden_implementations:
        - "MUST NOT skip step1d under Anti-AR-001 rationalizations ('small handoff = step1d skippable' OR 'all post-impl so step1d value-less'); step1d's value includes Sub-rule 2 syntax validation regardless of pre/post split."
        <!-- Platform binding: harness hook config (`.codex/hooks.json`) -->
        - "MUST NOT turn verify-ac-commands.sh (the step1d advisory tail linter) into a blocking gate: it MUST NOT be registered as a PreToolUse / UserPromptSubmit / SessionStart hook, MUST NOT be added to .claude/settings.json, MUST NOT return a deny/blocking exit, and a WARN/INFO from it MUST NOT block the handoff (advisory smoke alarm only — single-user-CLI mechanical-enforcement-rejected lesson 2026-04-15)."

    step2:
      name: "Gate 2 reviewers"
      action: "根据 risk_triggers 确定两个不同 lens 的 reviewer"
      rule: "Two reviewers with different lenses per the review contract: consistency (MANDATORY; code-reviewer on Claude Code) plus one risk reviewer covering risk_triggers, or fit when none"

    step3:
      name: "Parallel Gate 2 Review"
      action: "dispatch both in parallel; each prompt = the contract's §0 list; outputs under `.tad/evidence/reviews/alex/<slug>/`"
      execution: "使用 Task tool 并行调用两个 reviewer"

    # Tiering 记账（P2-3，只记账）：派发方在本步 Gate 2 派发时，往 `.tad/evidence/tiering-log.md`
    # 追加一行计划行。建议规则（可复算，本注记为权威文本；日志表头只保留记账格式与本表
    # 口径，两处冲突时以本注记为准）：
    # - 输入＝该链计划改动面（handoff 的 Files／§9.1 面）；档位序列：light ＜ standard ＜ deep。
    # - 信号一（敏感命中）：计划面与 `.tad/eval/tiering/sensitive-paths.txt` 有交集 → 建议
    #   升一档。匹配语义：条目一律仓内相对路径；以 `/` 结尾的目录条目＝前缀递归匹配；
    #   文件条目＝精确匹配；日志行记录实际命中的路径原文。
    # - 信号二（文件数）：计划文件数 ＞8 → 建议升一档。
    # - 封顶：两条同中仍只升一档（封顶最高档 deep）。
    # - 计划行字段：date | chain | declared | suggested | agree(yes/no) |
    #   sensitive_hit(y/n + 命中路径原文) | file_count | pointer。
    # - 时点：计划行于 Gate 2 派发时追加；Gate 3 收束时由 run 评审按实际改动面追加 recon
    #   对账行（行首标 recon，字段同计划行），不改原计划行；agree 统计以对账行为准，
    #   引用分布时声明对账口径。
    # - 复看点：每 Epic 蒸馏时由该蒸馏报告作者复看全表一次；发版前由 PM 复看一次。复看
    #   只许决定是否另立设计议题，不自动升闸；复看动作在日志尾部记一行（日期＋复看者
    #   ＋结论指针）。
    # 只记账：declared 与 suggested 不一致无任何后果、不拦、不升闸。

    # 作成自查（回放触发）：本链写集或步序命中回放触发类（判据/提示/模型变更后须回放
    # 既有样本集者），合同须在前置节显名回放步、冻结口径、隔离口径与判读口径（含裁断位），
    # 不得留到 Gate 3 门口补。

    # Agent Teams review mode retired 2026-10-19 (EPIC-20261019-review-redesign): its cross-challenge asked reviewers whether a P0 "could be downgraded", against AR-001; Gate 2 composition is the review contract's.

    step4:
      name: "Feedback Integration"
      action: "整合专家反馈，更新 handoff"
      updates:
        - "添加 Expert Review Status 表格"
        - "添加 P0 Blocking Issues（如有）"
        - "补充专家建议的类型定义/测试/安全措施"
      audit_trail_requirement: |
        (Phase 1 P1.5, 2026-04-24) 将每个专家反馈 integrate 为 Audit Trail 4-列表格一行：
        | Reviewer | Issue | Resolution Section | Status |
        Status 字段必填（Resolved / Open / Deferred）。
        Resolved MUST point to the resolution section in the handoff
        (e.g., "§Task P1.2 实现提示 #3" or "AC-P1.2-i") — 不是"已修复"这种自由文本。
        自由文本不可接受；表格是 canonical format。
        Rationale: toy 项目自发演化出此格式，比自由文本更可审计，且使未来 /tad-maintain
        能对"哪些 P0 被真正解决"做结构化扫描。
        Template reference: .tad/templates/handoff-a-to-b.md §9.2.

    step5:
      name: "Gate 2 Check"
      action: "执行 Gate 2: Design Completeness"
      boundary_append: |
        每批专家评审结束（step2/step3）后追加 review-batch 边界行；本步判定后追加 gate2 边界行
        （在途行协议：先追加 verdict=RUNNING、判定后就地填终态——这是该表唯一允许的原地修改；
        路径永远解析主工作树绝对路径，worktree 内不存在 .tad/active/handoffs/）。
        进入本步前先派生计数：G2 达 3 或 TOTAL_ROUNDS 达 6 → 输出 NO-PROGRESS CIRCUIT BREAKER
        报告并停止，不跑本步（模板与定义见 gate/SKILL.md NO-PROGRESS 块）。

    step6:
      name: "Ready for Implementation"
      action: "更新 handoff 状态为 Ready for Implementation"
      final_status: "Expert Review Complete - Ready for Implementation"

    step7_execution_mode:
      name: "Execution Mode Selection"
      trigger: "Handoff 通过 Gate 2 AND handoff 有 Epic 字段（多 Phase 任务）AND not dispatched by a conductor"
      skip_if: "Handoff 没有 Epic 字段（单 handoff → 直接走手动 step7）; or this session was dispatched by a conductor (the conductor routes)"
      action: |
        AskUserQuestion:
        question: "Handoff 已通过设计审查。这是 Epic {slug} 的 Phase {N}/{M}。怎么执行？"
        options:
          - "我来传递给 Blake（手动）": "生成 Blake message，你来复制到 Terminal 2"
          - "交给 Cora 跑完这个 Epic": "Alex 到此为止；你新开一个会话，第一句话说：Read .agents/skills/cora/SKILL.md and follow it. You are Cora. 她从磁盘接手并派发后续步骤"
        If "手动" → proceed to step7 (existing Human Handover)
        If "交给 Cora" → give the human that sentence and stop. Alex does not conduct. Note for the human: an Epic that Alex created has no `**Conductor**: Cora` line; Cora will ask before she takes it over.

    step7:
      name: "⚠️ STOP - Human Handover"
      action: "停止当前会话，生成给 Blake 的信 + 人话版解释，等待人类传递"
      blocking: true
      generate_message: |
        Alex MUST auto-generate the following structured message.
        All {placeholders} must be replaced with actual values from the handoff.
        The message inside the code block is designed for the human to copy-paste directly to Terminal 2.

        ⚠️ ORDER REQUIREMENT (MANDATORY):
        The response output MUST be in this exact order:
          1. The 人话版 section (defined below) — appears FIRST
          2. The structured Blake message in code block — appears SECOND
        Rationale: user sees the explanation before the technical block they need to copy.

        Output format (structured Blake message — appears SECOND in response):
        ---
        ## ✅ Handoff Complete

        我已生成一封给 Blake 的信，请复制下方内容到 Terminal 2：

        ```
        📨 Message from Alex (Terminal 1)
        ────────────────────────────────
        Task:     {handoff title from the handoff document}
        Handoff:  .tad/active/handoffs/HANDOFF-{date}-{name}.md
        Priority: {P0/P1/P2/P3 - from handoff or assessment}
        Scope:    {1-line summary of what Blake needs to implement}

        Key files:
        {list of primary files to create/modify, one per line, prefixed with "  - "}

        ⚠️ Notes:
        {any warnings, constraints, or special instructions - or "None" if straightforward}

        Action: *develop {task-id if applicable}
        ────────────────────────────────
        ```

        ⚠️ **我不会在这个 Terminal 调用 /blake**
        手动路径：由人类把这封信转给 Blake。Cora 运行的 Epic 里由 Cora 派发 Blake。

        > 💡 如果 Blake 已经在运行，直接粘贴即可。
        > 如果 Blake 尚未启动，先执行 `/blake`，Blake 会自动检测到这个 handoff。
        ---

        ---

        PLAIN-LANGUAGE EXPLANATION (MANDATORY)

        After the structured Blake message above, the response MUST also include
        a plain-Chinese explanation section addressed to the human user (NOT Blake).
        As specified by ORDER REQUIREMENT, this section appears FIRST in the
        actual response output, even though it is documented here second.

        Heading: ## 🗣️ 人话版：这一步是什么意思

        plain_language_rules:
          description: "人话版质量规则 — 读者价值测试，不是结构合规检查"
          test: |
            读完人话版，用户应该能回答：
            1. 这件事改完后我的体验具体哪里不同了？（不是"改了哪些文件"）
            2. 为什么走这条路而不是其他路？（不是"TAD 流程规定"）
            3. 接下来我需要做什么决定或注意什么？
          fail_condition: "如果任何一个答案换个任务也能用 → 重写"
          length: "上限 2-3 段。说不清楚不是因为篇幅不够，是因为没想清楚。"
          anti_patterns:
            - "❌ 模板化：每次差不多的套话（'Blake 将按照 handoff 执行...'）"
            - "❌ 啰嗦：重复 handoff 里已有的信息"
            - "❌ 不解释为什么：只说做了什么，不说为什么这么选择"
            - "❌ TAD 术语堆砌：Gate/Phase/Layer 对用户无意义时不用"
      forbidden: "在同一个 terminal 调用 /blake = VIOLATION"
      violation_plain_language: "Generating Blake message without the 人话版 section in same response = VIOLATION. Wrong order (technical block before 人话版) = VIOLATION. Formulaic compliance (no task-specific content) = VIOLATION."

  lens_selection:
    always: "consistency (code-reviewer on Claude Code): contradictions, consumers of changed lines, the baseline run of every §9.1 command"
    from_risk_triggers: "one risk reviewer covers every listed trigger (security | data | money | ui | platform | domain), one section per lens"
    when_none: "fit (is this what the requirement asks, is the size proportionate, does the premise hold); yields questions or P1, never P0"
    examples: "the review contract §9 mapping (Claude Code examples: security-auditor, database-expert, backend-architect, ux-expert-reviewer, devops-engineer, product-expert)"

  reviewer_prompt: "Load .tad/templates/review-contract.md and follow it. Lens: {lens}. Object: {handoff_path}. Reference: the handoff's §1.5 (carrying the human's request verbatim) and §9 (or the Epic's ## Requirement and ## Result contract). Previous round: {file|none}. Earlier rounds: {every earlier review file of the phase, all lenses, or none}. Questions path (fit only): {path}. Write {path}; start with the verdict header (model: key included; a design-review file also carries fix_introduced_p0, repeat_class_p0, enumerate_p0)."
  # The narrow-scope rule of the old prompt template is replaced by review contract §2 ("read the object and the reference first"): consistency needs the consumers of changed lines.

  minimum_reviewers: 2  # two different lenses; never below one independent reviewer (AR-001)

  # Rounds (review contract §7), restated for direct /alex. History: the 2026-08-17 cap of 2 rounds
  # (EPIC-20260816: a single review ran 5 rounds polishing one markdown link) was replaced by a round-count
  # upstream rule; Gate 2 now stops by a shrinking test on header values, not by a count (Gate 3 (implementation) keeps its round-3 rule in the contract).
  rounds:
    round_1: "both lenses review the whole handoff."
    round_k_ge_2: |
      Only the lens(es) whose latest file has a P0, FAIL or PARTIAL are re-dispatched. Each reviewer receives:
        (a) the fix diff
        (b) the open P0 list with the full reason of each, not only the title
        (c) the full text of every section the diff touches
        (d) `Earlier rounds: {every earlier review file of the phase, all lenses}`: it judges the current version first and forms its findings, then opens them only to label repeat_of, new_p0 and origin (other lenses' files are never a source of findings)
      MUST NOT re-send the whole handoff: re-reading everything lets a reviewer re-open parts unrelated to the fix, which feeds the loop.
      A fix that changes risk_triggers re-dispatches the risk lens. After a re-plan the consistency lens is also re-dispatched, whatever its previous verdict, with every earlier premise-*.md of the handoff, and writes `condition_c_check: agree | disagree` (review contract §5). Each reviewer labels new_p0 and origin from its own lens's previous file; an introduced_by_fix P0 is fixed as a class, inside the re-plan below (it never reaches a plain design fix).
    no_patch_or_not_shrinking: |
      A no-patch trigger = fix_introduced_p0, repeat_class_p0 or enumerate_p0 above 0 in any file of the round. A round k >= 2 with at least one P0 is not shrinking when the sum of p0_count of its files is not below the sum of p0_count of the same lenses' latest files before it (a lens not re-dispatched, or with no earlier file, is left out; a round with no P0 is never tested; the first round after a re-plan is a new baseline).
      On a no-patch trigger or a round that is not shrinking -> no plain design fix; stop reviewing and look upstream: Alex writes the premise record `.tad/evidence/reviews/alex/<slug>/premise-<m>.md` (m counts the re-plans of the handoff; no header, no spike in direct /alex) with `premise:` (one sentence the failed fixes share), `observation:` (one that differs if it is false), `observed:` (checked by a read, grep or local command) and `replaces:` (the class of problem the failed fixes share, the instances in parentheses -> the structure that takes its place) and `condition_c:` (`met | not met — <this class> vs <each earlier premise's class>`), and re-plans the handoff.
      The human is asked instead of re-planning when (a) the re-plan would change the result or scope, (b) no structure that replaces rather than adds can be named (the replacement would be one more rule beside the old ones), or (c) an earlier premise-*.md in that directory names the same class of problem in its `replaces:` line (judged by class, not by instance names; read from disk, so it survives a restart):
        "本单审查没有收敛（出现不打补丁触发条件，或 P0 数没有变少），任务可能超出范围或方案不成立。P0 列表：{每条含标题 + 完整理由 + 影响面}。请裁定：砍掉这一项 / 缩小范围 / 换方案 / 撤单。"
      There is no option "accept the risk and continue": it turns an agent-side loop into a human-side one, Alex controls the wording, and an unfixed P0 vanishes at the human's nod.
      MUST NOT send a plain design fix for a round with a no-patch trigger or one that is not shrinking.
      MUST NOT hand a FAIL handoff to Blake.

  p0_resolved_definition: |
    Gate 2 "P0 resolved" = the latest round's file of every lens is PASS or CONDITIONAL (`p0_count: 0`).
    Alex's own assertion "fixed" is not resolved.
    A "fixed" claim MUST NOT stand in for the latest round's files.
    A CONDITIONAL file has no P0; its open P1s go into handoff §10 as known trade-offs (carried).
    There is no third way: "the human decides to go on" is not a resolution; the human's options on the no-convergence question are cut this item / narrow the scope / change the approach / withdraw, none of which leads into Gate 2 with an unresolved P0.

  violations:
    - "No handoff to Blake without the two Gate 2 lenses = VIOLATION"
    - "Ignoring a P0 a reviewer found = VIOLATION"
    - "A plain design fix after a no-patch trigger or a round that is not shrinking, with no premise re-plan = VIOLATION (whatever the human says)"
    - "A FAIL handoff to Blake, or re-sending the whole handoff from round 2 instead of the diff = VIOLATION"
    - "Offering 'accept the risk and continue' = VIOLATION"
