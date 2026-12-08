# TAD Installation Guide

**Version 4.0.14 — Cora, Alex and Blake are the Default, Codex / OpenCode / Cursor / Claude Code are supported runtimes**

## 安装方式

### 方式 1: curl（推荐，一行全量安装）

```bash
curl -sSL https://raw.githubusercontent.com/Sheldon-92/TAD/main/tad.sh | bash -s -- --yes
```

默认安装（Codex）+ 全部 25 个 capability packs（12 个 active、13 个 frozen）。无需 Node.js，只需 bash + curl。首次安装与后续升级用同一命令；升级不会删除你的既有文件，项目数据（handoffs、evidence、project-knowledge）保持不变。

平台参数（显式覆盖默认值）：

```bash
# codex（默认；或 opencode / cursor / claude-code）
curl -sSL https://raw.githubusercontent.com/Sheldon-92/TAD/main/tad.sh | bash -s -- --yes --platform codex --packs web-frontend,web-backend
```

> `--platform both` 自 v3.0.0 起不再提供：安装器会在改动任何文件前停下并打印说明。
> `--platform claude-code` 自 v3.3.0 起再次可用：除 `.agents/skills/` 外，安装器还会为 Claude Code 投放
> `.claude/skills/<名>` 符号链接（指向 `.agents/skills/<名>`，不是副本）、在**已存在**的 `CLAUDE.md` 末尾追加一个
> 只含 `@AGENTS.md` 的受管块，并在目标没有 `.claude/settings.json` 时放入 TAD 的 hook 注册（已有且不同的原样保留，
> 结尾汇总会写明「TAD hooks are NOT registered」）。其他平台不会向 `.claude/`、`CLAUDE.md` 投放或追加内容（既有的弃用清理行为不变）。
> **hook 命令锚定到项目根**：模板里每条命令形如 `test -n "$CLAUDE_PROJECT_DIR" && { cd -- "$CLAUDE_PROJECT_DIR" || exit 1; } && bash .tad/hooks/<脚本>`（实测会话里 `cd` 之后，相对路径的 hook 会跑到子目录里的另一份脚本）。`CLAUDE_PROJECT_DIR` 未设置或为空时，命令以退出码 1 结束且不运行任何脚本；指向不存在的目录时，`cd` 会打印一条 `cd:` 错误，同样以退出码 1 结束、不运行脚本（都不是阻断码 2）。该命令串已在 sh、bash、zsh、dash 下实测；在 Claude Code 里的工作目录探针只覆盖 SessionStart 与 PostToolUse。
> **子代理**：`.tad/agents/claude/*.md`（目前是 `spec-compliance-reviewer`）会被投影到 `.claude/agents/`，**只新建**：同名文件已存在（内容不同、符号链接、目录）一律原样保留并打印 `CLAUDE-AGENT-KEPT`；想换成 TAD 版本，删掉它再重跑。`.claude` 或 `.claude/agents` 是符号链接时整体跳过。
> **平台粘性（只维护链接）**：已装有 TAD Claude 投影的项目（`.tad/version.txt`、`.agents/skills/alex/SKILL.md` 存在，`.claude/skills/alex` 是指向 `.agents/skills/alex` 的标准链接或 TAD 指路目录，另有 `CLAUDE.md` 里的受管块或至少 3 个同样的条目），即使用别的平台参数升级（`tad-update.sh` 会原样转发显式传入的 `--platform`（逗号列表，可含 `codex`、`claude-code`、`opencode`、`cursor`），不传时转发它探测到的值，而探测结果始终是 `codex`），安装器也会打印 `CLAUDE-STICKY` 并为新 skill 建 `.claude/skills/<名>` 链接、清掉悬空的标准链接。此时**不**建或改 `.claude/settings.json`、不写 `CLAUDE.md`、不投影子代理、不接管旧安装；`.claude/settings.json` 若是旧版 TAD 模板，只打印 `CLAUDE-HOOKS-STALE`。要换新 hook 模板或补 `CLAUDE.md` 引用块，请显式 `--platform claude-code --force`。设 `TAD_CLAUDE_STICKY=off` 可整体关闭粘性。这是对「非 claude-code 平台不碰 `.claude/`」的有条件放宽；判据只看目标目录的现状，克隆来的仓库可以带着这些现状，所以粘性成立时安装器只做上述两件事。
> **会话数据落点**：注册的 hook 会在项目内写 `.tad/active/precompact/`、`.tad/evidence/hooks/precompact-snapshot/last-stdin.json`、`.tad/evidence/decisions/<日期>.jsonl`（会话 ID、转录路径、提问与所选项）。安装摘要会列出这三处；若项目是 git 仓库，建议把它们加入 `.gitignore`（安装器不改你的 `.gitignore`）。
> **skill 名允许清单**：只有以字母或数字开头、仅含 ASCII 字母数字与 `.` `_` `-`、不超过 64 字符的 skill 目录名才会得到 `.claude/skills/` 入口；其余打印 `CLAUDE-SKILL-SKIPPED`。
> 给**已装同版本 TAD** 的项目加装 Claude Code，请用 `--platform claude-code --force`（不带 `--force` 时安装器照旧什么都不做，但会打印这条提示）。
> v2.x 时代留下的 `.claude/skills/<名>` **镜像目录**：只要逐字节证明是 TAD 发过的文件，`--platform claude-code` 会先存档再替换成新链接；证明不了的原样保留（详见下方「从旧版 Claude Code 安装升级」）。
> 从 2.43 之前的版本升级到 `claude-code` 时，旧迁移清单里按路径删除 `.claude/skills/...` 的条目会因路径经过 TAD 刚建的符号链接而被迁移引擎整体拒绝（退出码 2，仅告警）：该版本步骤里的其余删除一并跳过，旧版本遗留的陈旧文件会留在原处，需要时请手工清理。
> 详见下方「升级到 v3.0.0」。

CI / 脚本化（跳过确认提示）：

```bash
curl -sSL https://raw.githubusercontent.com/Sheldon-92/TAD/main/tad.sh | bash -s -- --yes
```

### 方式 2: npx（备选，交互式，需要 Node.js）

```bash
npx github:Sheldon-92/TAD
```

交互式选择 capability packs，每个 pack 附一句话说明（安装目标：codex / opencode / cursor / claude-code）。

> 需要 Node.js 14+。不想装 Node.js 就用上面的 curl。

### 方式 3: Git clone

```bash
git clone https://github.com/Sheldon-92/TAD.git .tad-source
cd .tad-source && bash tad.sh
cd .. && rm -rf .tad-source
```

## 安装后

```bash
# 验证安装
cat .tad/version.txt          # 应显示 4.0.14
ls .agents/skills/ | wc -l    # 应 >= 20（框架 skills + packs）

# 默认：从 Cora 开始（Codex 用 $cora）。说清想要的结果，她安排 Epic，你说「继续」后她通过 subagent 和 gate 跑完
/cora           # 对话入口与调度
/alex           # 仍可直接用：单个 handoff、bug、技术讨论的设计
/blake          # 仍可直接用：单个 handoff 的实现与执行

# 🧊 已冻结的实验（lite —— 显式调用仍完全可用）
/alex-lite      # 设计与规划（已冻结）
/blake-lite     # 实现与执行（已冻结）
```

## 升级现有项目

```bash
# 任选其一：
curl -sSL https://raw.githubusercontent.com/Sheldon-92/TAD/main/tad.sh | bash -s -- --yes  # curl（方式 1）
npx github:Sheldon-92/TAD                            # npx（备选）
```

脚本自动检测现有安装，保留你的 handoffs、evidence、project-knowledge，只更新框架文件。

### 项目内更新（`$tad-update` / `/tad-update`）

安装后，当前项目内置一个更新入口，两个 harness 共用同一个 helper：

- **Codex**：`$tad-update`（skill）
- **OpenCode**：`/tad-update`（**updater-only**：仅提供更新入口，不包含 Alex/Blake/Gate 角色、hooks 或 gate 能力）

`tad-update.sh` 的 `--platform` 接受逗号列表（`codex`、`claude-code`、`opencode`、`cursor`，不带空格）；`--check` 打印的 `To apply:` 那一行就是要执行的命令（如 `/bin/bash .tad/scripts/tad-update.sh --yes --platform codex,claude-code`），一次运行更新列表里的每个平台。探测只负责显示：只有显式写在 `--platform` 里的平台才会被应用。一律用 `/bin/bash` 调用（Homebrew bash 5.3 可能崩溃退出 139）。

流程：先运行 `/bin/bash .tad/scripts/tad-update.sh --check` 查看当前/远程版本、平台与备份位置（只读、不改任何文件）；确认要更新后再显式确认并执行 `To apply:` 那一行。备份只保留这次更新改动或删除的文件的原貌（旧版是整个框架目录的完整拷贝）；运行结束会打印并保存更新报告 `update-report.tsv`（版本、平台、项目文件有没有变、你在 TAD 文件里的改动、备份位置、暂存区）。更新前后会检查除 `.git/` 与 `node_modules/` 之外的每个现有文件：TAD 自己的区域会列出并备份改动过的文件，其他被改动的文件会点名。更新报告同时给出 `covered` 一项写明这个范围。旧备份移到暂存区（`~/.tad-backups/<项目>/holding/`），只有你说「是」才会删除：下次更新的检查界面会列出「Will clear」，一句「是」即在更新成功后清掉；也可以说「清掉」随时清；说「看备份」可以看到项目改过的 TAD 文件（差异写到本地文件，不在对话里显示；一句「是」把其中一个收进项目知识目录下的 salvage 文件夹，绝不会写进 `AGENTS.md`）。每次删除前都会按文件内容重新测量那个暂存项，列出之后只要有变化就保留不删。`AGENTS.md` 的「File Ownership」一节说明哪些文件归 TAD、哪些归项目。helper 仅在你确认后调用官方安装器。在 Claude Code / Codex 里对 Cora 说「升级 TAD」走的是同一套两步流程（先 `--check`，确认后再执行）。不支持静默自动更新——`--yes` 只能在你明确批准后使用。

### 临时文件与自动清理

- **快照放在哪**：每次安装或升级在第一次写项目之前，把根文件和投影面复制一份到临时目录里的 `tad-rollback.*`（`$TMPDIR`，未设置或不可用时 `/tmp`）。
- **什么时候自动删掉**：安装成功会删掉它；回滚完成而且输出里没有一行指向它时也会删掉。
- **什么时候留下**：输出里有一行把你指向它时才留下，那一行就是它的名字：`RECOVER-FROM:`、`KEPT-STAGE:`、或某条 `exception:` 行；删不掉时打印 `ROLLBACK-SNAPSHOT-LEFT: <路径>`。留下的快照里是本项目配置文件的副本（`.claude/settings.json` 可能带 `env` 块），系统或你都可能删掉它；里面的东西不再需要时可以放心删。
- **安装被杀掉时**（断电、`kill -9`，没有收尾的几行）：临时目录里最新的 `tad-rollback.*` 就是运行前的副本，没有任何一行提到它，系统清理之前先复制出来。找它：`echo "${TMPDIR:-/tmp}"` 给出目录，`ls -dt "${TMPDIR:-/tmp}"/tad-rollback.* | head -1` 给出最新的一个。
- **系统会不会清理（依据与没查的部分）**：
  - macOS：`/System/Library/LaunchDaemons/com.apple.bsd.dirhelper.plist` 设 `CLEAN_FILES_OLDER_THAN_DAYS` 为 3，每天 03:35 运行（`plutil -p` 读取，macOS 26.5.2）。plist 本身没写它清理哪些目录，这里没有查实范围。写这一节的那台 Mac 上 `$TMPDIR` 里仍有 3 天以前的条目，没有找到清理 `/tmp` 的任务（`/etc/periodic/daily` 不存在）。所以不要指望 macOS 一定会删掉它。
  - Linux：systemd 上游的 `tmpfiles.d/tmp.conf` 给 `/tmp` 10 天、`/var/tmp` 30 天（https://raw.githubusercontent.com/systemd/systemd/main/tmpfiles.d/tmp.conf ，2026-11-10 读取）。发行版可能改掉它，或把 `/tmp` 挂成 tmpfs（重启即清空）；没有在 Linux 机器上核对过。

### 从旧版 Claude Code 安装升级

旧安装器（≤2.44.6）把 skill 整目录复制到 `.claude/skills/<名>`、整文件覆盖 `.claude/settings.json`、把 TAD 正文并进 `CLAUDE.md` 顶部、把 workflow 复制到 `.claude/workflows/`，没有留下任何标记。
`--platform claude-code` 现在会按**内容**识别其中确为 TAD 发过的文件，其余一律不动。

1. **先看计划**：`--claude-adopt=plan`（或环境变量 `TAD_CLAUDE_ADOPT=plan`）只打印 `CLAUDE-ADOPT-PLAN adopt=… retire=… left=… user=…` 和逐条目行，项目与备份目录都不改。已是同版本时需配 `--force` 才会走到这一步。经 `npx` 或 `tad-update.sh` 安装时用环境变量传这个选项。
2. **被替换的**：与某个已发版本逐字节相同的 skill 目录（含旧 `cp -r` 留下的 `<名>/<名>/` 自嵌套副本）、整文件等于某个已发版本（或只差空白）的 `settings.json`、`CLAUDE.md` 里等于某个已发版本的 TAD 头部（标记线 `<!-- TAD:PROJECT-CONTENT-BELOW -->` 以下你写的内容逐字节保留）、与已发版本相同的 `.claude/workflows/*` 文件。替换后由原有投影建符号链接、放入 hook 模板、追加 `@AGENTS.md` 引用块。
3. **原样保留的**：改过一个字节的 skill、多出文件的目录、含 `local/` 的目录、目录里有符号链接的、你自己建的 skill、带你自己键的 `settings.json`、头部被改过的 `CLAUDE.md`、改过的 workflow。每个都有一行 `CLAUDE-ADOPT-LEFT <路径> (<原因>)`。
4. **存档位置**：`<备份根>/<项目名>/claude-adopt/<时间戳>/`（备份根默认 `~/.tad-backups`，可用 `TAD_BACKUP_ROOT` 指定），在项目之外；含 `tree/`（被替换条目的原样副本，含接管前完整的 `CLAUDE.md`）、`done.tsv`、`plan.tsv`、`report.md`。保留策略不会清理它，确认无误后自行删除。只存档被替换的条目，没被动的不会被复制出去。
5. **阻断型 hook 不再注册**：旧 `settings.json` 注册的 `PreToolUse` 检查（`pre-accept-check.sh`、`pre-gate-check.sh`）随旧文件一起不再生效，脚本仍在 `.tad/hooks/`。
6. **手工还原一个条目**：从存档的 `tree/<路径>` 拷回 `<路径>`；原位置若已是链接，先删链接，不要直接 `mv` 覆盖。若项目把 `.claude/` 纳入 git，替换会显示为删除加新增链接，需自行提交。
7. **降级为只报告**：没有 SHA-1 工具、台账缺失或损坏、备份根无法解析、`.claude` 是符号链接、或存在上次中断留下的 `.tad-adopt-tomb.*` 时，安装照常成功，但只打印 `CLAUDE-ADOPT-DEGRADED <原因>` 与分类，不替换任何东西。`--claude-adopt=off` 完全回到不接管的行为。
8. 同步工具（如 Syncthing）对符号链接的处理未测。

### 从 3.x 升级到 v4.0.0（新增 Cora）

- 重新运行安装命令（按你的平台加 `--platform`）。安装后出现 `/cora`（Codex 用 `$cora`）。4.0.1 更正：下面说的三个旧 Alex 协议文件在升级到 4.0.1 或更高版本时才会被删除，安装 4.0.0 本身没有删；已在 4.0.0 的项目，用 4.0.1 的安装器再装一次即可清理。3.0.0 没有 3.0.0 到 3.0.1 的迁移跳，3.0.0 的项目会看到引擎的链缺口警告，文件清理不依赖迁移跳。
- `/alex`、`/blake` 和已有的 handoff 照常可用。
- 没有 `**Conductor**: Cora` 行的 Epic 归 Alex；Cora 接手前会先问你。
- 4.0.1 更正：安装器按 `.tad/deprecation.yaml`（键 `"3.0.0"`）删除 `alex/references/yolo-manual-conductor-protocol.md`、`alex/references/update-roadmap-protocol.md`、`alex/references/status-panoramic-protocol.md`（Cora 用的是 `cora/references/status-roadmap-protocol.md`）；改过的副本也会删，副本留在 `.tad-backup/`；不动 `.claude/`、`CLAUDE.md`、`.codex/hooks.json`。
- 新项目不带本仓库自己的 `.tad/project-knowledge/principles.md` 和 `patterns/_index.md`；Cora 激活时把缺失的知识文件视为空，一句话说明后继续（4.0.0 之前，Codex 上会判为激活未完成）。

### 升级到 v3.0.0（平台支持整合）

> 本节记录该次升级当时的行为，属历史说明；Claude Code 现已重新是安装目标，见上方「接管」说明。

1. **只用 Codex 的用户**：无需操作。`npx tad-framework` / `curl | bash` 现在默认装
   `.agents/skills`；`--platform codex` 为默认。
2. **Claude Code 的用户**：自 v3.0.0 起请直接以 AGENTS.md 方式使用（Claude Code
   ≥2.1.277 原生读取本仓 `AGENTS.md`，角色与门禁可直接加载）。升级**不会删除、
   不会改写**你现有的 `.claude/`（含 skills、settings.json、hooks、MCP、权限配置），
   旧文件可自行保留或清理。
  （**TAD 不会代删**）。
3. **脚本里传 `--platform both` 的用户**：该参数自 v3 起不再
   提供（`--platform claude-code` 自 v3.3.0 起已恢复，见上），安装器会**在改动任何文件前**停下并打印说明。请改传 `--platform codex`（或 `claude-code`），或直接重跑：
   - 本地 updater：`/bin/bash .tad/scripts/tad-update.sh --yes --platform codex`
   - npm：`npx tad-framework@latest --platform codex`
   - curl：`curl -fsSL https://raw.githubusercontent.com/Sheldon-92/TAD/main/tad.sh | bash -s -- --platform codex --yes`

   > 若你用**旧版（≤2.44.6）自带 updater**：它会自动探测出 `both` 并原样透传 →
   > v3 会 fail-before-mutation 停下。用上面任一条恢复命令即可，**不会丢文件**。
4. **直接调用某个 capability pack 的 `install.sh`**：目标现在是 `.agents/skills/`；
   旧的 `~/.claude/skills/` 安装不会自动迁移或删除。
5. **迁移安全保证**：v3.0.0 **不生成**删除用户 `.claude/**` 的 migration manifest；
   历史 manifest 只读保留。

## 平台说明

| 平台 | 安装目标 | skill 发现路径 | hook 配置文件 |
|------|----------|----------------|---------------|
| Claude Code | `--platform claude-code` | `.claude/skills/` 下指向 `.agents/skills/` 的链接 | `.claude/settings.json`（仅在该文件不存在时写入） |
| Codex | `--platform codex` | `.agents/skills/` | `.codex/hooks.json`（需在 Codex 里完成 hook 信任审查后才生效；未接 PreCompact） |
| Cursor | `--platform cursor` | `.agents/skills/` | `.cursor/hooks.json` |
| OpenCode | `--platform opencode` | `.agents/skills/` | `.opencode/plugins/tad-hooks.ts` |

各平台验证状态见 docs/MULTI-PLATFORM.md 的状态表。

安装会把项目根的 `AGENTS.md` 换成 TAD 的版本；如果原来的 `AGENTS.md` 内容与 TAD 的不同，会先备份为 `AGENTS.md.pre-tad.<YYYYmmdd-HHMMSS>`（同一秒重名时再加 `.<n>`）。这记录的是当前行为。

`TAD_CLAUDE_SKILL_MODE=pointer` 为新增的 skill 生成指路目录，其 `SKILL.md` 带 `tad_pointer: true`。未被改动的生成物每次安装都会重新生成（内容相同则不写）。所有权判定只看：`SKILL.md` 是不超过 40 行的普通文件、front matter 里有 `tad_pointer: true` 标记行、front matter 之后的正文与生成内容逐字节相同。改动标记行或正文，它就被视为你自己的文件，原样保留并在安装摘要中报告。只改 front matter 里其他行（例如 `description:`）不会被识别，下一次安装会就地重新生成该文件，且没有存档。

Codex 用户可以用更少的 context 跑 TAD 工作流。详见 [Codex CLI 指南](#codex-cli)。

## Capability Packs

<!-- PACK-COUNTS:BEGIN generated by .tad/scripts/pack-counts.sh from .tad/capability-packs/pack-registry.yaml; edit the registry and the categories file, then paste the output here -->
TAD 包含 25 个 capability packs（12 个 active、13 个 frozen），每个提供特定领域的判断规则。frozen 的 pack 同样会安装，只是不参与关键词自动匹配（见 `AGENTS.md` 的 Capability Packs 一节）。

| 类别 | active | frozen |
|------|--------|--------|
| Web 开发 | web-backend, web-deployment, web-frontend, web-testing, web-ui-design | — |
| AI/Agent | agent-computer-interface, agent-orchestration, ai-agent-architecture, ai-evaluation, ai-prompt-engineering, ai-tool-integration | agent-memory, ai-guardrails |
| 内容制作 | — | ai-podcast-production, ai-voice-production, video-creation |
| 数据/检索 | — | data-engineering, knowledge-graph, rag-retrieval, synthetic-data |
| 安全 | code-security | — |
| 可观测性 | — | llm-observability |
| 产品/研究 | — | academic-research, product-thinking, research-methodology |
<!-- PACK-COUNTS:END -->

上面的数量是注册表 `pack-registry.yaml` 里的条目数，可能与随框架发布的 skill 目录数、`AGENTS.md` 里 Capability Packs 表的行数不同（例如 design-foundation、ml-training 不在注册表里）。

安装时选择需要的 packs（npx 方式有交互选择）。不选 = 全部安装。

## Codex CLI

TAD 完整支持 Codex CLI（v0.130+），使用同一套 SKILL.md 文件。OpenCode / Cursor 通过同一套 `.agents/skills/` + `AGENTS.md` open-box 可用（激活语法见下）。

```bash
# 前提：已安装 codex CLI + 配置 OpenAI 认证
codex --version

# 安装（skills 安装到 .agents/skills/）
bash tad.sh --platform codex --yes
# 或：bash tad.sh --platform opencode|cursor --yes（skills + AGENTS.md，无 hooks）

# 使用：在 Codex 中输入 $alex 或 $blake 激活角色；在 OpenCode / Cursor 中输入 /alex 或 /blake（skills 也可经模型选择加载）
```

**安装内容（Codex）**：
- `.agents/skills/` — 完整 SKILL.md + 25 个 capability packs（12 个 active、13 个 frozen）
- `.codex/hooks.json` — 按 Codex CLI 0.146+ schema 自动生成的 lifecycle hooks
- `AGENTS.md` — 角色触发词和 capability pack 表

**已知限制（Codex）**：
- Codex hooks 不支持 `type: prompt`（LLM 内联安全检查），详见 `.tad/guides/hooks-platform-mapping.md`
- Codex 无等价的 Skill matcher，`pre-accept-check.sh` 和 `pre-gate-check.sh` 需手动运行
- skill 引用按各自 `.agents/skills/<skill>/` 基目录解析；激活时间约 65 秒

**Known Gaps（OpenCode / Cursor）**：P2 lifecycle hooks 已实现（OpenCode：`.opencode/plugins/tad-hooks.ts`；Cursor：`.cursor/hooks.json` 加 `.tad/hooks/lib/cursor-*.sh`）；OpenCode 2.x 上未实测（2026-11-30）；残项与真机回归记录见 `docs/MULTI-PLATFORM.md` 的 Known Gaps。

## 常见问题

**Q: Codex 没有识别 TAD？**
A: 检查 `.agents/skills/` 目录是否存在且包含 SKILL.md 文件。确认 `AGENTS.md` 在项目根目录。

**Q: /alex 命令不可用？**
A: 确认 `.agents/skills/alex/SKILL.md` 存在。如果缺失，重新运行安装命令。

**Q: 如何只安装特定 packs？**
A: `npx github:Sheldon-92/TAD --packs web-frontend,web-backend` 或 `bash tad.sh --packs web-frontend,web-backend`

**Q: npm 和 curl 有什么区别？**
A: npm 有完整的交互式 pack 选择（每个 pack 附说明）；curl 只选平台，packs 通过参数指定。功能完全相同。
