---
# gate3_verdict: filled by the Gate 3 run reviewer as a Gate 3 POST-STEP, never by Blake (value ∈ pass|fail|partial).
# ⚠️ Do NOT fill at creation — the verdict does not exist until /gate 3 runs.
# Empty / placeholder / any other value → post-write-sync.sh skips emission (FR2b timing).
# See blake SKILL completion_protocol.step4b_gate3_verdict_marker.
gate3_verdict:
---

# Implementation Completion Report

**From:** Blake (Agent B - Execution Master)
**To:** Alex & Human
**Date:** [YYYY-MM-DD]
**Project:** [Project Name]
**Task ID:** TASK-[YYYYMMDD]-[###]
**Handoff ID:** [对应的 handoff 文件名]

---

## 🔴 Gate 3 v2: Implementation & Integration Quality (Blake必填)

**执行时间**: [YYYY-MM-DD HH:MM]

### Layer 1 (Self-Check)

| 检查项 | 状态 | 说明 |
|--------|------|------|
| Build Passes | ✅/⚠️/❌ | [构建是否通过] |
| Tests Pass (100%) | ✅/⚠️/❌ | [测试通过情况] |
| Lint Passes | ✅/⚠️/❌ | [代码规范检查] |
| TypeScript Compiles | ✅/⚠️/❌ | [类型检查（如适用）] |

### Layer 2 (Gate 3 reviewers, review contract)

| 检查项 | 状态 | 说明 |
|--------|------|------|
| run (Gate 3 verdict with `## AC runs`) | ✅/⚠️/❌ | [every §9.1 row and real_path, re-run by the run reviewer in a throwaway project copy] |
| consistency | ✅/⚠️/❌ | [P0=0; open P1 carried, listed] |
| domain (if security/data/money) | ✅/⚠️/❌/N/A | [N/A or result] |

### Real paths

List each `real_paths` id from the handoff and any path you expect to end `not-run: <reason>`. The run reviewer records the runs in its own file (`## Real paths`, `## Not run`).

| id | expected | note |
|----|----------|------|
| RP1 | run / not-run: <reason> | |

### Evidence

> 引用纪律：COMPLETION 引用只限本链真读过的原件，带节号（正本：`.tad/templates/review-contract.md` Part A §4）。
> 可选引用形态：项目有 verify 技能时，Acceptance Verification 行引其运行产出指针（路径＋运行日期）替代步骤复述（形态正本：`.tad/templates/acceptance-verification-guide.md` §10）。

| 检查项 | 状态 | 说明 |
|--------|------|------|
| Expert Evidence | ✅/⚠️/❌ | [the lens files (gate3-verdict, consistency, domain)] |
| Ralph Loop Summary | ✅/⚠️/❌ | [Ralph Loop 执行摘要] |
| Acceptance Verification | ✅/⚠️/❌ | [AC 验证脚本执行通过] |

#### Claims vs Records

事实性自报逐条入表：每条 claim 附产生该数字的只读命令与输出指针；无指针的 claim 不成立，转述不算指针。证据强度取 `.tad/tasks/evidence-collection.md` 的强度词表（`recomputed`／`disk-read`／`reported`），不在此重定义。

| claim | 只读命令 | 输出指针 | 证据强度 | 签认档位 |
|---|---|---|---|---|---|
| [一条事实性自报] | [产生该数字的只读命令] | [输出文件或日志指针] | [recomputed / disk-read / reported] | T3 |

签认档位按 `.tad/templates/review-contract.md` §1 档位定义由本表行导出：证据强度为 `recomputed` 且命令由非本件作者复跑并落盘者标 T1；由独立评审人亲跑/亲读留痕者标 T2；其余标 T3。本件作者不得把自跑结果标为 T1/T2。Gate 3 run 评审人的既有抽核职责含档位抽核：所标档位与载体不符＝该行 claim 不成立（同证据否决口径）。
分界（与 VA1 价值自述）：本表的档位只标**证据主张的核验强度**。COMPLETION 的「价值自述」节（声称的收益／实际结果／不做会怎样）是席位自述面——不标档位、不得引本表档位为其背书；档位也不对价值作任何判断。两节同居一文，对象不同、互不替代。
存量豁免：本节落地前所产的 COMPLETION 无『签认档位』列者不判、不回改；读取时其主张按未标注处理（T3 上限，口径见 review-contract §1）。

### Knowledge Assessment

| 检查项 | 状态 | 说明 |
|--------|------|------|
| ⚠️ New Discoveries Documented | ✅/❌ | [Yes/No + 类别 — 留空 = Gate 无效] |
| ⚠️ Skillify Candidate | ✅/❌ | [Yes: SCAND-{slug} / No: {failed gate}] |
| ⚠️ Workflow Pattern Discovered | ✅/❌ | [Yes: new pattern / defect in {name} / No: none observed] |

### Git

| 检查项 | 状态 | 说明 |
|--------|------|------|
| Changes Committed | ✅/❌ | [Commit hash] |

**Gate 3 v2 结果**: ✅ PASS / ⚠️ PARTIAL PASS / ❌ FAIL

**如果 PARTIAL PASS 或 FAIL，说明**:
- [未完成项1]
- [未完成项2]

---

## Reflexion History

<!-- FR5: post-write-sync.sh parses each block below into a reflexion_diagnosis trace event
     (deduped per slug + what_failed). Keep the four field names EXACT. If Layer 1 passed on
     the first iteration with no failures, state that explicitly and leave no field lines. -->

无 reflexion（Layer 1 一次通过）。

<!-- If reflexions occurred, replace the line above with one block per reflexion. Each block
     is four lines using these exact colon-terminated labels (in this order): the failed check,
     the root cause hypothesis, the revised approach, and the confidence (low / medium / high).
     The parser skips this comment, so the literal field names are documented in blake SKILL
     completion_protocol.step5b_reflexion_history rather than shown here (to avoid the parser
     ever reading an example as a real block). -->
<!-- EXAMPLE (not parsed — inside this comment):
       Failed-check line, then root-cause line, then revised-approach line, then confidence line. -->


---

## 📋 实施总结

### 完成的工作
- [完成项1]
- [完成项2]
- [完成项3]

### 步骤执行记录

步骤自所据规程/handoff 清单**逐字**抄录；每步标 done，或 `skip: <理由>`；既非 done 又无 skip 理由的步＝完成件缺陷。

| 步骤（逐字抄录） | 状态 |
|---|---|
| [规程/handoff 清单的步骤原文] | done / skip: [理由] |

### 修改的文件
```
path/to/file1.ts  # [修改说明]
path/to/file2.ts  # [修改说明]
```

### 新增的文件
```
path/to/new-file1.ts  # [用途说明]
path/to/new-file2.ts  # [用途说明]
```

---

## Test first

<!-- conductor-protocol step_Y5 item 1c; blake 1_6_test_first. Paste here the failing output of the check that proves the change, run on the unchanged tree before the change. Write the line below in one of its two shapes; the not-applicable shape is `not-applicable — <condition>` and holds only for a wording-only change (the condition in step_Y5 item 1c). A rework puts its own test_first line in its `## Rework <n>` section. -->

test_first: <check> — failed before: <## Test first, or the before file path>

## Built vs designed

<!-- conductor-protocol step_Y5 item 4; blake completion_protocol step5. Compare what you built with what was designed: each handoff decision (§4.0 D<n>), the handoff's file list (§7) and each §9.1 row; on the simple tier each item of the journal line's plan. One line per difference in the shape below, or the single line `none — built as designed`. A choice the design left open is not a difference. A rework brings this section up to date in place. -->

- <D<n> | AC<n> | file list | plan item>: designed <x> — built <y> — why <z>

---

## 🔗 Provenance (Artifact Generation Record)

> How key artifacts were produced. Fill for every created/modified file
> that is NOT a simple copy or trivial edit.

| Artifact | Generation Method | Sub-agent | Notes |
|----------|------------------|-----------|-------|
| {file path} | {command, script, or "hand-written"} | {sub-agent name or "direct"} | {env notes, version, config} |

**Examples:**
| Artifact | Generation Method | Sub-agent | Notes |
|----------|------------------|-----------|-------|
| .tad/evidence/acceptance-tests/p1/audit-report.md | `grep '^description:' .agents/skills/*/SKILL.md` + manual comparison | direct | bash one-liner + manual formatting |
| .tad/eval/pack-discovery-eval.md | Manual structured test per handoff §3.2 | direct | 12-case fixture, self-graded |
| .agents/skills/alex/references/intent-router-protocol.md | Edit tool — 3 text replacements per handoff §2.1-2.2 | direct | protocol text only |

**Rules:**
- Fill for every CREATE/MODIFY file in the File Manifest
- "Generation Method" = the actual command or tool used, not just "implemented"
- "Sub-agent" = which sub-agent produced it, or "direct" if Blake did it directly
- "Notes" = anything needed to reproduce: version flags, config params, env constraints
- Trivial copies (parity files, git ops) can be grouped: "Same as primary via `cp`"
- If a file was generated by a script, cite the script path

---

## 🧪 测试证据

### 测试覆盖率
- **单元测试**: X% (目标: >80%)
- **集成测试**: Y 个场景通过

### 测试输出
```bash
# 测试命令
[实际执行的测试命令]

# 测试结果
[测试输出或截图链接]
```

---

## 🤝 Sub-Agent 使用记录

| Sub-Agent | 是否使用 | 使用场景 | 输出摘要 |
|-----------|---------|---------|---------|
| parallel-coordinator | ✅/❌ | [场景] | [摘要] |
| bug-hunter | ✅/❌ | [场景] | [摘要] |
| test-runner | ✅/❌ | [场景] | [摘要] |
| refactor-specialist | ✅/❌ | [场景] | [摘要] |
| 其他 | ✅/❌ | [场景] | [摘要] |

---

## 📊 效率数据

### 并行执行证据（如有）
- **使用场景**: [描述]
- **并行任务**: [任务1], [任务2], [任务3]
- **预估节省时间**: [X小时]
- **实际耗时**: [Y小时]

### 问题解决记录
| 问题 | 发现时间 | 解决方式 | 耗时 |
|------|---------|---------|------|
| [问题1] | [时间] | [方式] | [耗时] |

---

## ⚠️ 遗留问题（如有）

### 已知问题
- ❌ [问题描述] - [影响范围] - [建议解决方案]

### 技术债务
- 📝 [债务描述] - [优先级] - [预估工作量]

### 后续改进建议
- 💡 [建议1]
- 💡 [建议2]

---

## 📖 Knowledge Assessment (MANDATORY — Gate 3 BLOCKING)

**是否有新发现？** ✅ Yes / ❌ No

**如果 Yes：**
- **类别**: [architecture / code-quality / security / testing / performance / ux / api-integration / mobile-platform / frontend-design / other]
- **标题**: [简短描述]
- **内容摘要**: [1-2 句话]
- **已写入**: .tad/project-knowledge/{category}.md ✅/❌

**如果 No：**
- **原因**: [常规实现无特殊发现 / 已有类似记录 / etc.]

⚠️ 此节留空 = Gate 3 无效 = VIOLATION

---

## 📚 Knowledge Usage (MANDATORY — D35 记账装载点)

列本链实际读了/用了的知识件（仓根相对路径）。收口时由 evidence-collection 收口步把本节内容转写为一行 JSON append 进 `.tad/evidence/knowledge-usage-log.jsonl`（只许 append），字段口径照 revival HANDOFF §4.5：

```json
{"ts": "<ISO8601>", "chain": "TASK-[YYYYMMDD]-[slug]", "handoff": ".tad/active/handoffs/HANDOFF-....md", "step": "<本步>", "knowledge": ["<仓根相对路径>", "..."], "purpose": "<一句话：用这些知识件做了什么>"}
```

- 本链未读/未用任何知识件时：`knowledge` 写空数组 `[]`，purpose 写明原因——不许整节缺失。
- 若本链发生知识层变更（principles／patterns／incidents 索引增删），收口时须实跑 brain-index 再生成并以 state-surface check7 回读判读（周期步见 publish-protocol 收口节）。

---

## ⚠️ Friction Status (MANDATORY — Gate 3 BLOCKING)

> Blake must fill this table for every friction point identified in handoff §8.4
> Friction Preflight, plus any friction encountered during implementation.
> Any unresolved BLOCKED row means Gate 3 cannot PASS.

| Friction Point | Status | Action Taken | Approval / Substitute Evidence | Gate Impact |
|----------------|--------|--------------|-------------------------------|-------------|
| [friction point from §8.4 or discovered during impl] | READY / BLOCKED / DEGRADED_WITH_APPROVAL / EQUIVALENT_SUBSTITUTE / NOT_APPLICABLE_WITH_REASON | [what Blake did to address it] | [for DEGRADED: approval source, date/context, accepted risk, rationale] [for EQUIVALENT: replacement, why equivalent, evidence path] | [blocking / non-blocking / resolved] |

**Rules:**
- Any unresolved BLOCKED row means Gate 3 cannot PASS.
- DEGRADED_WITH_APPROVAL requires: approval source, date/context, accepted risk, rationale.
- EQUIVALENT_SUBSTITUTE requires: replacement description, why equivalent, evidence path.
- Self-review is NEVER an equivalent substitute for required expert review.
- If no friction was encountered, write one row: "No friction encountered | READY | N/A | N/A | N/A"

---

Every claim in this report must have an on-disk carrier file (claims-need-carriers — patterns/gate-design.md).

## 📂 Evidence Checklist (MANDATORY)

### Ralph Loop Evidence
- [ ] State file: .tad/evidence/ralph-loops/{task_id}_state.yaml
- [ ] Summary: .tad/evidence/ralph-loops/{task_id}_summary.md

### Expert Review Evidence
- [ ] Gate 3 run verdict: .tad/evidence/reviews/blake/{slug}/gate3-verdict.md (Cora's runs: phase{N}-gate3-verdict.md)
- [ ] AC runs: the `## AC runs` table in .tad/evidence/reviews/blake/{slug}/gate3-verdict.md (Cora's runs: phase{N}-gate3-verdict.md); gate3-check.sh exit 0
- [ ] Consistency review: .tad/evidence/reviews/blake/{slug}/consistency-review.md
- [ ] Domain review (if security, data or money is listed): .tad/evidence/reviews/blake/{slug}/domain-review.md

### Acceptance Verification Evidence
- [ ] Report: .tad/evidence/acceptance-tests/{task_id}/acceptance-verification-report.md
- [ ] Scripts: .tad/evidence/acceptance-tests/{task_id}/AC-*.* ({count} scripts)

### Git Commit
- **Commit Hash**: [hash or NONE for doc-only]
- **Verified**: `git log --oneline -1` output matches ✅/❌

### Conditional Evidence (from Handoff metadata)
- **E2E Required (from Handoff)**: yes/no
  - If yes → E2E evidence file: [path] ✅/❌
- **Research Required (from Handoff)**: yes/no
  - If yes → Research file: [path] ✅/❌

⚠️ Required evidence 未勾选 = Gate 3 不可通过

---

## 🎯 验收检查清单

Blake确认以下所有项：
- [ ] 所有 handoff 要求的功能已实现
- [ ] Gate 3 v2 通过（实现 + 集成质量合格）
- [ ] 所有测试通过（有证据）
- [ ] Knowledge Assessment 已完成（非空）
- [ ] Evidence Checklist 已勾选（required 项）
- [ ] 无已知阻塞问题
- [ ] 文档已更新（如需要）

**Blake声明**: 此实现已完成并可交付用户验收。

---

## 📡 PM Bridge (Optional)

<!-- ANCHOR: pm-bridge — OPTIONAL section. Absent = no PM info (consumers treat as empty, never fail).
     Each of the 3 lines is OPTIONAL (missing line = empty). Writer: Blake at *complete.
     ADVISORY-ONLY, NEVER GATING: Friction Status (§Friction) is the SOLE blocker authority;
     PM-Blockers is a non-authoritative mirror; divergence → WARN. PM lines are advisory hints,
     not claims — they never substitute evidence (exempt from claims-need-carriers, scoped to
     exactly these 3 lines).
     GRAMMAR: single physical line each, ≤200 chars, MUST NOT contain: `[` `]` leading-`#`
     `**` backtick `gate3_verdict:` `Gate 3` `Handoff ID` `what_failed:` `root_cause_hypothesis:`
     `revised_approach:` `confidence:` `P0-` `P1-`. -->

PM-Status: <one line>
PM-Next: <one line>
PM-Blockers: <one line>

---

## 📝 Gate 4 (acceptor) and the human's answer

**Gate 4 report**: [pointer to the acceptor's gate report and its `## For the human` block]

**验收时间**: [YYYY-MM-DD HH:MM]

**验收结果**: ✅ 通过 / ⚠️ 需调整 / ❌ 不通过

**验收意见**:
- [意见1]
- [意见2]

**后续行动**:
- [ ] [行动1]
- [ ] [行动2]

---

**Report Created By**: Blake (Agent B)
**Date**: [Date]
**Version**: 2.0

## Citation findings

Reviewer-appended only (Gate 3 run reviewer, per `.tad/templates/review-contract.md` §4/§5); the author writes nothing here. One line per finding: `<date> | <reviewer dispatch_id> | <citation as written> | <read-list fact>`. No lines = no citation outside the read list was found.
