#!/usr/bin/env bash
# release-verify.sh — STABLE (written-in-stone) release verification primitives.
# Structure-AGNOSTIC: derives its path set from derive-sync-set.sh, never hardcodes a list.
#
# ============================ CONTRACT (consumed exit-code API) ============================
# The gate steps in alex/SKILL.md (publish_protocol + sync_protocol) READ these exit codes.
# A change to the exit-code meaning is a BREAKING change (per the .router.log 5-tuple lesson).
#
#   structural <src_root> <target_root>
#       For each dir from `derive-sync-set.sh --dirs <src_root>`:
#         - if the dir == the basename named by `derive-sync-set.sh --registry-only`
#           (i.e. capability-packs), diff ONLY that command's sub-path
#           (capability-packs/pack-registry.yaml) — NOT the dir tree;
#         - else diff -rq the whole dir source-vs-target.
#       Also diff -rq .agents/skills (the sole framework skills path, v3.0.0).
#       The registry-only special-case is READ from --registry-only, NEVER hardcoded here.
#       One target-only line is tolerated: `Only in <target>/.tad/migrations: genesis.yaml`
#       (the fresh-install anchor tad.sh writes), printed as an ℹ️ line; every other
#       target-only line in migrations or any other .tad/ dir still fails.
#       Exit 0 = every derived path byte-identical source-vs-target; exit 1 = ≥1 missing/
#       differing path (each NAMED); exit 2 = usage.
#       BYTE-IDENTITY: this gate runs AFTER the verbatim `cp -R` sync (sync-side post-copy),
#       so source==target byte-identity is the correct equality test. install.sh/tad.sh
#       edition transforms (AGENTS.md generation, frontmatter rewrites) are a P2 concern —
#       this gate diffs a VERBATIM-synced target, not an install-transformed one.
#
#   version <repo_root> <expected_version> [<old_version>]
#       grep the repo for any NON-historical stale <old> ref.
#
#       SCOPE (P1-1 fix — both reviewers' load-bearing condition):
#         - If <repo_root> is inside a git work tree, scope the search to GIT-TRACKED files
#           (`git -C <repo> ls-files`). This structurally excludes gitignored ephemeral trees
#           (`.tad.backup.*/`, `codex-tad-bundle/`, node_modules)
#           that the raw FS-walk picked up (~88% noise on a real prior-version dry run). The
#           zero-touch dirs (read from `derive-sync-set.sh --zero-touch`) are then filtered
#           OUT of that tracked set by path-prefix (`.tad/<zero-touch>/`), since git tracks
#           them but they must never gate a release.
#         - If NOT a git repo, fall back to the FS-walk (`grep -rnF`) with --exclude-dir for
#           .git + the zero-touch basenames AND the known ephemeral/backup globs.
#
#       Version Exclusion Contract (location-precise; a hit is EXCLUDED only if it is provably
#       historical — fail toward FALSE-POSITIVE, never false-negative, so a live ref is never
#       silently shipped). A <old> hit line is excluded ONLY IF its file basename ∈
#       {README.md, INSTALLATION_GUIDE.md, CHANGELOG.md, NEXT.md, PROJECT_CONTEXT.md, HISTORY.md}
#       AND the line matches one of these HISTORICAL forms:
#         (a) VERSION-LABEL table row — the semver is the LEADING cell:
#               ^[[:space:]]*\|[[:space:]]*\*{0,2}v?[0-9]+\.[0-9]+\.[0-9]+\*{0,2}[[:space:]]*\|
#             This is a version-history row (`| **vX.Y.Z** | desc |`). It does NOT match a
#             live install snippet in a table whose first cell is a label
#             (`| Install | pip install tad==9.9.9 |`) — the semver there is in a LATER cell,
#             so that line is still CAUGHT (P1-2 false-negative closed).
#         (b) CHANGELOG SECTION heading: ^[[:space:]]*#{1,6}[[:space:]]*\[?v?[0-9]+\.[0-9]+\.[0-9]+
#         (c) HISTORICAL-STATUS prose marker (a line recording a PAST release event):
#               case-insensitive PUBLISHED|SYNCED|RELEASED|DONE|retired|archived|deprecated
#             — these words mark a recorded historical event, not a bumpable live ref.
#       Every other <old> hit is REPORTED. Residual over-report (FALSE-POSITIVE) is ACCEPTED:
#       e.g. a historical sub-bullet ("pushed main + tags vX.Y.Z (sha)") with no status
#       marker is still reported — the operator eyeballs it; we never widen the marker set to
#       the point of risking a live-ref miss.
#       Exit 0 = zero non-historical stale; exit 1 = ≥1 stale (each NAMED file:line);
#       exit 2 = usage. If <old> is omitted, version mode is a no-op success (exit 0).
#
#       P2 FORWARD NOTE (arch P1-3 — do NOT implement here): when tad.sh inlines a 2nd copy
#       of derive-sync-set.sh's DENY_LIST, P2 MUST add a release-time assertion that tad.sh's
#       inlined deny-list == derive-sync-set.sh's DENY_LIST, so the "no stale list" thesis is
#       not reintroduced at the installer layer.
#
#   version-sweep <repo_root> <expected_version>
#       Dual-layer full-repo version drift detection.
#       Layer 1 (Must-Version Registry): positive-assert that ~12 identity-marker files
#         contain the expected version. ALWAYS blocking.
#       Layer 2 (Narrow Drift Sweep): grep for X.Y.Z patterns whose major is a
#         shipped TAD major (derived live from .tad/migrations/ manifest filenames
#         ∪ the expected major — never a hardcoded literal) ≠ expected, excluding
#         known historical paths (archive/, evidence/, migrations/, skills/*/references/,
#         _archived/, .tad/active/ideas/, CHANGELOG table rows, metadata annotations,
#         IP addresses). ADVISORY only — never affects exit code.
#       Exit 0 = Layer 1 all PASS; exit 1 = ≥1 Layer 1 pattern missing; exit 2 = usage.
#
#   migration <repo_root> [<expected_version>]
#       Detect D (deleted) and R (renamed) files between the previous git tag and HEAD,
#       scoped to framework-managed paths (.tad/, .codex/, .agents/, root files).
#       Cross-reference against manifest in .tad/migrations/{prev_ver}-to-{exp_ver}.yaml.
#       ZERO_TOUCH directories (from derive-sync-set.sh --zero-touch) are excluded.
#       Secondary rename detection: for each D without manifest coverage, flag if any A
#       entry shares the same basename (POSSIBLE RENAME — prefer false-positive).
#       Manifest cross-reference uses grep -F (smoke alarm, not YAML parser — see 4.2.1).
#       Exit 0 = all D/R covered (or no D/R entries); exit 1 = unmanifested removals;
#       exit 2 = usage/wiring error. The script always exits honestly — the caller
#       (publish-protocol step3d) handles warn/block downgrade via TAD_RELEASE_GATE.
#
#   installer-destructive-guard <repo_root>
#       Machine-checked destructive-operation guard (AC2.5): every `rm -rf` /
#       `rm -f` / `find -delete` / `rmdir` call site in <repo_root>/tad.sh and in
#       <repo_root>/.tad/scripts/tad-backups.sh (when present; ids unique per file) carries
#       a SAME-LINE `# RM-OK:<id>` marker (one per site, each id used exactly
#       once; per-site id→reason table lives in the evidence appendix).
#       `cp`/`mv`-onto-user-destination vectors are covered BEHAVIORALLY by the
#       sandbox suite (AC2.2/2.4/2.9/2.10) — stated explicitly, never via this
#       check alone. Comment/prose mentions are excluded ONLY by baked-in
#       fixed-string literals inside the check (each a reviewed literal; Gate 3
#       verifies no exclusion covers a real call via a mutation probe).
#       Exit 0 = all sites marked + ids unique; exit 1 = unmarked/duplicate
#       site (each NAMED file:line); exit 2 = usage. STABLE-contract: the
#       exit-code meanings are frozen (see gate rule above).
#
#   provenance <repo_root>
#       Legacy Claude Code ledger gate (Phase 4a): (1) .tad/provenance/MANIFEST.sha1 equals
#       the git blob id of claude-legacy.tsv; (2) the header `rows=` equals the data row
#       count; (3) the blob id of the current .tad/templates/claude/settings.json is a
#       `settings` row (this is the upgrade channel for a new hook template); (4) the blob
#       id of the current .agents/skills/alex/SKILL.md is a `skill` row keyed alex/SKILL.md
#       (sample proof that the ledger kept up with HEAD); (5) whole-tree membership: every
#       index entry the generator would record under .agents/skills (mode 100644/100755,
#       unquoted path, at least one directory below the skills root) is a `skill` row keyed
#       (blob, path relative to .agents/skills/), and the hook template blob is a `settings`
#       row. Reads the git index, not the working tree; a non-git repo_root exits 2. Fix: run
#       .tad/scripts/gen-claude-provenance.sh. Exit 0 = pass; exit 1 = ledger stale or
#       damaged (each failed check NAMED); exit 2 = usage / no SHA-1 tool / not a git repo.
#
#   framework-provenance <repo_root>
#       Release-file ledger gate (backup lifecycle): (1) .tad/provenance/framework-released.sha1
#       equals the git blob id of framework-released.tsv; (2) the header `rows=` equals the data
#       row count; (3) every git-index entry the generator would record (regular file, unquoted
#       path, under .tad/ minus the zero-touch and transient dirs and the two top-deny files, or
#       under .agents/skills/ .claude/ .codex/ .opencode/ .cursor/, or AGENTS.md / CLAUDE.md) has
#       its blob id as a row (each miss named); (4) the blob id of the HEAD tad.sh HOOKS_EOF
#       heredoc is a row; (5) .tad/provenance is committed. Reads the git index. Fix: run
#       .tad/scripts/gen-framework-provenance.sh after committing, then commit the ledger.
#       Exit 0 = pass; exit 1 = stale or damaged (each failed check NAMED); exit 2 = usage / no
#       SHA-1 tool / not a git repo.
#
#   archive-links <repo_root> [<ref>]   |   archive-links --tarball <file>
#       Release-archive link gate. Ref form (default HEAD) builds the archive with `git archive`
#       from the committed .gitattributes; --tarball takes a downloaded archive (the GitHub
#       equivalence check). Two predicates must both pass: an independent literal check (absolute
#       or dot-dot member / link target) and the ref's own validate_tar_members (evaluated from
#       tad.sh; run only on a reviewed commit). Exit 0 = both pass; exit 1 = either rejects (each
#       offender printed); exit 2 = usage / not a git repo / ref unresolved / build or extraction
#       failure. Echoes `GATE: release-verify archive-links exit=<n>` on non-zero.
#
#   release-notes <repo_root> <version>
#       Upgrade release-notes gate (4.0.13). Reads <repo_root>/tad.sh, takes the installer's
#       bullet pattern from its `_bre='...'` line (capture_release_notes) and the reader's
#       section rule (`^##[[:space:]]+\[x.y.z\]` opens a section, the next `## ` line ends it),
#       and counts the <version> section lines of <repo_root>/CHANGELOG.md the reader matches
#       (bash [[ =~ ]], as the reader does). Exit 0 = >=1 line (`RELEASE-NOTES: <v> <n> line(s)
#       the installer reads`); exit 1 = 0 lines or no section; exit 2 = usage / tad.sh,
#       CHANGELOG.md or the `_bre=` line missing. Exit 1 blocks for every release type.
#
#   agents-size <repo_root>
#       Read-only size check of <repo_root>/AGENTS.md (Codex reads project instructions up to
#       project_doc_max_bytes, default 32768 bytes; https://learn.chatgpt.com/docs/agent-configuration/agents-md).
#       The warning line is `WARN agents-size: AGENTS.md <n> bytes > 24576 (...)`; at or below
#       24576 bytes the line is `PASS agents-size: AGENTS.md <n> bytes <= 24576`.
#       Exit 0 = PASS or WARN (a warning never blocks; the release record notes it);
#       exit 2 = usage / AGENTS.md missing or unreadable (ERROR + GATE line on stderr).
#       Exit 1 is not used.
#
#   Dual-tree mirror modes — REMOVED in v3.0.0 (single skill tree;
#       nothing to mirror). Replaced by `structural` (.agents/skills byte-identity).
#       Any caller still invoking them gets usage exit 2 (fail-closed).
#
# Gate rule (in both protocols) — exit 1 (DRIFT) and exit 2 (WIRING) are handled SEPARATELY
# (cr-P1-3 / arch-P1-2 fix). `TAD_RELEASE_GATE=warn` (shadow cutover) downgrades ONLY drift:
#   exit 0                                  → proceed.
#   exit 2 (usage/wiring/parse)             → ALWAYS HARD BLOCK. warn does NOT apply — a
#                                             wiring bug is not drift, and the shadow run is
#                                             precisely when the wiring is least battle-tested,
#                                             so it must surface, not be masked.
#   exit 1 (real drift) AND minor|major:
#       TAD_RELEASE_GATE=warn               → advisory WARN + proceed (shadow cutover only).
#       else                                → HARD BLOCK.
#   exit 1 (real drift) AND patch           → advisory WARN + proceed (regardless of env).
# Fail-CLOSED on exit 2. The gate echoes `GATE: release-verify <mode> exit=<n>` on every
# non-zero so a wiring bug (exit 2) is distinguishable from a true drift (exit 1) — and the
# warn branch in the SKILL gate steps MUST key off that exit code, never the combined `1 or 2`.
# ==========================================================================================
#
# BSD/macOS safe: no grep -P. LC_ALL=C on sort/comm. Quote all path expansions
# (repo path contains a space). Same quoting conventions as before.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DERIVE="$SCRIPT_DIR/derive-sync-set.sh"

usage() {
  echo "Usage:" >&2
  echo "  release-verify.sh structural <src_root> <target_root>" >&2
  echo "  release-verify.sh version <repo_root> <expected_version> [<old_version>]" >&2
  echo "  release-verify.sh version-sweep <repo_root> <expected_version>" >&2
  echo "  release-verify.sh freshness <repo_root> [<today_yyyy_mm_dd>]" >&2
  echo "  release-verify.sh migration <repo_root> [<expected_version>]" >&2
  echo "  release-verify.sh installer-destructive-guard <repo_root>" >&2
  echo "  release-verify.sh provenance <repo_root>" >&2
  echo "  release-verify.sh framework-provenance <repo_root>" >&2
  echo "  release-verify.sh state-surface [<repo_root>]" >&2
  echo "  release-verify.sh path-refs [<repo_root>]" >&2
  echo "  release-verify.sh archive-links <repo_root> [<ref>]" >&2
  echo "  release-verify.sh archive-links --tarball <file>" >&2
  echo "  release-verify.sh release-notes <repo_root> <version>" >&2
  echo "  release-verify.sh agents-size <repo_root>" >&2
}

if [ ! -f "$DERIVE" ]; then
  echo "ERROR: derive-sync-set.sh not found at $DERIVE (cannot derive paths)" >&2
  exit 2
fi

MODE="${1:-}"

case "$MODE" in
  # ───────────────────────────── structural ─────────────────────────────
  structural)
    if [ $# -ne 3 ]; then usage; exit 2; fi
    SRC="$2"
    TGT="$3"
    if [ ! -d "$SRC/.tad" ]; then echo "ERROR: no .tad/ under src: $SRC" >&2; exit 2; fi
    if [ ! -d "$TGT/.tad" ]; then echo "ERROR: no .tad/ under target: $TGT" >&2; exit 2; fi

    echo "========================================="
    echo "STRUCTURAL VERIFY (diff -rq over derived paths)"
    echo "  SRC:    $SRC"
    echo "  TARGET: $TGT"
    echo "========================================="

    # READ the registry-only sub-rule (single source of truth — do NOT hardcode the basename).
    REG_PATH="$(bash "$DERIVE" --registry-only "$SRC")"      # e.g. capability-packs/pack-registry.yaml
    REG_DIR="${REG_PATH%%/*}"                                 # e.g. capability-packs

    fails=0
    # Derive the SYNC dir set from the SOLE source of truth.
    while IFS= read -r d; do
      [ -n "$d" ] || continue
      if [ "$d" = "$REG_DIR" ]; then
        # registry-only sub-path rule: diff ONLY the registry index file, never the dir tree.
        src_f="$SRC/.tad/$REG_PATH"
        tgt_f="$TGT/.tad/$REG_PATH"
        out="$(diff -rq "$src_f" "$tgt_f" 2>&1)" || true
        if [ -z "$out" ]; then
          echo "  ✅ .tad/$REG_PATH identical"
        else
          echo "  ❌ .tad/$REG_PATH DIFF:"
          printf '%s\n' "$out" | sed 's/^/      /' | head -4
          fails=$((fails + 1))
        fi
        continue
      fi
      out="$(diff -rq "$SRC/.tad/$d" "$TGT/.tad/$d" 2>&1)" || true
      if [ "$d" = migrations ] && [ -n "$out" ]; then
        # The fresh-install anchor tad.sh writes (write_genesis_manifest): exactly this whole
        # line is removed; every other target-only or differing line is judged as before.
        gen_line="Only in $TGT/.tad/migrations: genesis.yaml"
        if printf '%s\n' "$out" | grep -xF -- "$gen_line" >/dev/null; then
          out="$(printf '%s\n' "$out" | grep -vxF -- "$gen_line" || true)"
          echo "  ℹ️  target-only genesis anchor: .tad/migrations/genesis.yaml (written by the installer at a fresh install)"
        fi
      fi
      if [ -z "$out" ]; then
        echo "  ✅ .tad/$d identical"
      else
        echo "  ❌ .tad/$d DIFF:"
        printf '%s\n' "$out" | sed 's/^/      /' | head -4
        fails=$((fails + 1))
      fi
    done < <(bash "$DERIVE" --dirs "$SRC")

    # .agents/skills — the sole framework skills path (v3.0.0 SSOT).
    # FR7 (2026-06-10): "Only in target" extras are local-skill INFO, not fail.
    # The structural gate catches INCOMPLETE copies (omissions); target-side extras
    # are the T1 local-skill model working as designed.
    # Phase 1 (2026-06-17): filter out .tad-pack-meta.yaml from diff output —
    # these are generated at install time in the target and expected to differ.
    sout="$(diff -rq "$SRC/.agents/skills" "$TGT/.agents/skills" 2>&1 | grep -v '\.tad-pack-meta\.yaml')" || true
    if [ -z "$sout" ]; then
      echo "  ✅ .agents/skills identical"
    else
      local_skills="$(printf '%s\n' "$sout" | grep "^Only in $TGT" || true)"
      real_diffs="$(printf '%s\n' "$sout" | grep -v "^Only in $TGT" || true)"
      if [ -n "$local_skills" ]; then
        printf '%s\n' "$local_skills" | while IFS= read -r line; do
          echo "  ℹ️  local-skill: $line"
        done
      fi
      if [ -z "$real_diffs" ]; then
        echo "  ✅ .agents/skills identical (local-skill extras ignored)"
      else
        echo "  ❌ .agents/skills DIFF:"
        printf '%s\n' "$real_diffs" | sed 's/^/      /' | head -4
        fails=$((fails + 1))
      fi
    fi

    echo "-----------------------------------------"
    if [ "$fails" -eq 0 ]; then
      echo "VERDICT: structural PASS (exit 0)"
      exit 0
    else
      echo "VERDICT: structural FAIL — $fails differing/missing path(s) (exit 1)"
      exit 1
    fi
    ;;

  # ───────────────────────────── version ─────────────────────────────
  version)
    if [ $# -lt 3 ] || [ $# -gt 4 ]; then usage; exit 2; fi
    REPO="$2"
    NEW="$3"
    OLD="${4:-}"
    if [ ! -d "$REPO" ]; then echo "ERROR: repo_root not a dir: $REPO" >&2; exit 2; fi

    echo "========================================="
    echo "VERSION VERIFY (grep zero non-historical stale)"
    echo "  REPO:     $REPO"
    echo "  EXPECTED: $NEW"
    echo "  OLD:      ${OLD:-<none — no-op>}"
    echo "========================================="

    if [ -z "$OLD" ]; then
      echo "  (no <old_version> given — nothing to detect; PASS)"
      echo "VERDICT: version PASS (exit 0)"
      exit 0
    fi

    # Collect the zero-touch basenames once (READ from --zero-touch; single source of truth).
    ZT_DIRS=()
    while IFS= read -r zt; do
      [ -n "$zt" ] || continue
      ZT_DIRS+=("$zt")
    done < <(bash "$DERIVE" --zero-touch "$REPO")

    # Build a path-prefix filter regex for zero-touch dirs: (^|/)\.tad/(active|archive|...)/
    ZT_RE=""
    if [ "${#ZT_DIRS[@]}" -gt 0 ]; then
      ZT_ALT="$(IFS='|'; printf '%s' "${ZT_DIRS[*]}")"
      ZT_RE="(^|/)\.tad/($ZT_ALT)/"
    fi

    # ── SCOPE (P1-1 fix) ──────────────────────────────────────────────────────────────
    # Prefer GIT-TRACKED files when in a git work tree — structurally drops gitignored
    # ephemeral trees (.claude/worktrees/agent-*, .tad.backup.*, codex-tad-bundle, node_modules)
    # that the raw FS-walk pulled in (~88% noise). Then filter zero-touch dirs out by prefix.
    hits=""
    if git -C "$REPO" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      # NUL-delimited tracked file list → grep each. -I skips binary. -F literal version.
      tracked_hits="$(git -C "$REPO" ls-files -z 2>/dev/null \
        | (cd "$REPO" && LC_ALL=C xargs -0 grep -InF "$OLD" 2>/dev/null))" || true
      if [ -n "$ZT_RE" ]; then
        hits="$(printf '%s\n' "$tracked_hits" | LC_ALL=C grep -vE "$ZT_RE")" || true
      else
        hits="$tracked_hits"
      fi
    else
      # Non-git fallback: FS-walk minus .git, zero-touch basenames, AND ephemeral/backup trees.
      EXCLUDES=(--exclude-dir=.git --exclude-dir='.tad.backup.*' --exclude-dir=worktrees \
                --exclude-dir=codex-tad-bundle --exclude-dir=node_modules)
      for zt in "${ZT_DIRS[@]}"; do
        EXCLUDES+=(--exclude-dir="$zt")
      done
      hits="$(LC_ALL=C grep -rInF "$OLD" "$REPO" "${EXCLUDES[@]}" 2>/dev/null)" || true
    fi

    # Apply the Version Exclusion Contract line-by-line (fail-CLOSED: any non-excludable hit is
    # reported; we EXCLUDE only provably-historical lines, biased to FALSE-POSITIVE — see header).
    # A hit = file:line:content . Exclude ONLY IF basename ∈ allow-list AND line is a historical form.
    survivors=0
    survivor_list=""
    if [ -n "$hits" ]; then
      while IFS= read -r hit; do
        [ -n "$hit" ] || continue
        file="${hit%%:*}"
        rest="${hit#*:}"            # line:content
        content="${rest#*:}"        # content (everything after line number)
        base="$(basename "$file")"
        excluded=0
        # The canonical upgrade manifest must name OLD in its filename, `from`,
        # reasons, and carried-forward paths. Exempt only that exact OLD→NEW file.
        if [ "$file" = ".tad/migrations/${OLD}-to-${NEW}.yaml" ]; then
          excluded=1
        # Historical migration manifests: a PAST release's .tad/migrations/
        # {from}-to-{to}.yaml records that release's own version facts. Its
        # `to:`/`from:`/reason lines are provably-historical — after a release
        # OLD moves forward and the previous manifest stops matching the
        # OLD-to-NEW filename rule, so it must be excluded here or every
        # subsequent release fails on its own history (e.g. the manifest of the
        # immediately previous release, once a newer OLD is being verified).
        elif printf '%s' "$file" | LC_ALL=C grep -qE '^\.tad/migrations/[0-9]+\.[0-9]+\.[0-9]+-to-[0-9]+\.[0-9]+\.[0-9]+\.yaml$'; then
          excluded=1
        else
          case "$base" in
            README.md|INSTALLATION_GUIDE.md|CHANGELOG.md|NEXT.md|PROJECT_CONTEXT.md|HISTORY.md|ROADMAP.md)
              # (a) VERSION-LABEL table row — semver is the LEADING cell (a version-history row).
              #     A live install snippet (`| Install | pip install tad==X |`) has a NON-semver
              #     first cell → NOT matched here → still CAUGHT (P1-2 false-negative closed).
              if printf '%s' "$content" | LC_ALL=C grep -qE '^[[:space:]]*\|[[:space:]]*\*{0,2}v?[0-9]+\.[0-9]+\.[0-9]+\*{0,2}[[:space:]]*\|'; then
                excluded=1
              # (b) CHANGELOG SECTION heading: `## [X.Y.Z] - ...`.
              elif printf '%s' "$content" | LC_ALL=C grep -qE '^[[:space:]]*#{1,6}[[:space:]]*\[?v?[0-9]+\.[0-9]+\.[0-9]+'; then
                excluded=1
              # (c) HISTORICAL-STATUS prose marker — a line recording a PAST release event.
              elif printf '%s' "$content" | LC_ALL=C grep -qiE '(PUBLISHED|SYNCED|RELEASED|DONE|retired|archived|deprecated)'; then
                excluded=1
              fi
              ;;
          esac
        fi
        if [ "$excluded" -eq 0 ]; then
          survivors=$((survivors + 1))
          survivor_list="${survivor_list}  ❌ STALE: ${hit}"$'\n'
        fi
      done <<EOF
$hits
EOF
    fi

    if [ "$survivors" -eq 0 ]; then
      echo "  ✅ zero non-historical stale '$OLD' refs"
      echo "VERDICT: version PASS (exit 0)"
      exit 0
    else
      printf '%s' "$survivor_list"
      echo "VERDICT: version FAIL — $survivors stale ref(s) (exit 1)"
      exit 1
    fi
    ;;

  # ───────────────────────────── freshness ─────────────────────────────
  freshness)
    if [ $# -lt 2 ]; then usage; exit 2; fi
    FRESH_REPO="$2"
    FRESH_TODAY="${3:-}"
    bash "$SCRIPT_DIR/runtime-freshness-verify.sh" "$FRESH_REPO" $FRESH_TODAY
    ;;

  # ───────────────────────────── migration ─────────────────────────────
  migration)
    if [ $# -lt 2 ]; then usage; exit 2; fi
    REPO="$2"
    EXP_VER="${3:-}"
    if [ ! -d "$REPO" ]; then echo "ERROR: repo_root not a dir: $REPO" >&2; exit 2; fi
    if [ ! -d "$REPO/.tad" ]; then echo "ERROR: no .tad/ under repo: $REPO" >&2; exit 2; fi

    echo "========================================="
    echo "MIGRATION VERIFY (unmanifested D/R check)"
    echo "  REPO: $REPO"

    # Detect previous tag
    PREV_TAG=""
    PREV_TAG="$(git -C "$REPO" describe --tags --abbrev=0 HEAD^ 2>/dev/null)" || true
    if [ -z "$PREV_TAG" ]; then
      echo "  (no previous tag found — nothing to check; PASS)"
      echo "VERDICT: migration PASS (exit 0)"
      exit 0
    fi
    echo "  PREV_TAG: $PREV_TAG"

    # Extract prev version (strip leading 'v', normalize to 3-segment)
    PREV_VER="${PREV_TAG#v}"
    case "$PREV_VER" in
      *.*.*) ;; # already 3 segments
      *.*) PREV_VER="${PREV_VER}.0" ;;
    esac

    # Read expected version from arg or version.txt
    if [ -z "$EXP_VER" ]; then
      if [ -f "$REPO/.tad/version.txt" ]; then
        EXP_VER="$(head -1 "$REPO/.tad/version.txt" | tr -d '[:space:]')"
      fi
    fi
    if [ -z "$EXP_VER" ]; then
      echo "ERROR: cannot determine expected version (no arg and no .tad/version.txt)" >&2
      exit 2
    fi
    # Normalize to 3-segment
    case "$EXP_VER" in
      *.*.*) ;; # already 3 segments
      *.*) EXP_VER="${EXP_VER}.0" ;;
    esac
    echo "  EXPECTED: $EXP_VER"
    echo "========================================="

    # ── Epic P2 item 2.9: shipped-hop presence assertion ──
    # The PREV→EXP hop file must exist and be well-formed (from/to match the
    # computed pair; delete/rename anchors present). This runs BEFORE the
    # no-D/R early exit below so a missing hop can never ride a PASS.
    HOP_FILE="$REPO/.tad/migrations/${PREV_VER}-to-${EXP_VER}.yaml"
    if [ ! -f "$HOP_FILE" ]; then
      echo "MISSING HOP: $HOP_FILE"
      echo "VERDICT: migration FAIL — missing hop manifest (exit 1)"
      exit 1
    fi
    HOP_FROM="$(sed -n 's/^from:[[:space:]]*//p' "$HOP_FILE" | head -1 | tr -d "\"'[:space:]")"
    HOP_TO="$(sed -n 's/^to:[[:space:]]*//p' "$HOP_FILE" | head -1 | tr -d "\"'[:space:]")"
    if [ "$HOP_FROM" != "$PREV_VER" ] || [ "$HOP_TO" != "$EXP_VER" ] \
       || ! grep -q '^delete:' "$HOP_FILE" || ! grep -q '^rename:' "$HOP_FILE"; then
      echo "MALFORMED HOP: $HOP_FILE (from='$HOP_FROM' to='$HOP_TO', expected from='$PREV_VER' to='$EXP_VER' with delete:/rename: anchors)"
      echo "VERDICT: migration FAIL — malformed hop manifest (exit 1)"
      exit 1
    fi
    echo "  HOP: present and well-formed (${PREV_VER}-to-${EXP_VER})"

    # ── 4.0.1: engine validity of every in-scope manifest ──
    # A manifest the engine rejects (e.g. a rename/delete entry without `type:`) is
    # silently skipped at upgrade time, so the old files stay. Run the engine's own
    # validator (--dry-run, empty target) for every manifest whose `from` major is
    # >= (expected major - 1), derived from EXP_VER (not hard-coded). Older manifests
    # are out of scope (2.42.0-to-2.43.0.yaml is known to fail validation).
    ENGINE="$REPO/.tad/hooks/lib/migration-engine.sh"
    if [ ! -f "$ENGINE" ]; then
      echo "VERDICT: migration FAIL — migration-engine.sh missing (exit 1)"
      exit 1
    fi
    MIN_MAJOR=$(( ${EXP_VER%%.*} - 1 ))
    ENG_FAIL=0
    ENG_COUNT=0
    for mf in "$REPO"/.tad/migrations/*-to-*.yaml; do
      [ -f "$mf" ] || continue
      mb="$(basename "$mf" .yaml)"
      mfrom="${mb%%-to-*}"
      mto="${mb#*-to-}"
      [ "${mfrom%%.*}" -ge "$MIN_MAJOR" ] 2>/dev/null || continue
      ENG_DIR="$(mktemp -d)"
      mkdir -p "$ENG_DIR/.tad"
      ENG_RC=0
      ENG_OUT="$(bash "$ENGINE" --from "$mfrom" --to "$mto" --target "$ENG_DIR" --source "$REPO" --dry-run 2>&1)" || ENG_RC=$?
      rm -rf "$ENG_DIR"
      ENG_COUNT=$((ENG_COUNT + 1))
      if [ "$ENG_RC" -ne 0 ]; then
        echo "ENGINE REJECT: $mb (exit $ENG_RC)"
        printf '%s\n' "$ENG_OUT" | grep -i 'reject\|error' | head -3 | sed 's/^/    /'
        ENG_FAIL=$((ENG_FAIL + 1))
      fi
    done
    if [ "$ENG_FAIL" -gt 0 ]; then
      echo "VERDICT: migration FAIL — $ENG_FAIL manifest(s) rejected by the migration engine (exit 1)"
      exit 1
    fi
    echo "  ENGINE: $ENG_COUNT in-scope manifest(s) validate (major >= $MIN_MAJOR)"

    # Manifest path
    MANIFEST="$REPO/.tad/migrations/${PREV_VER}-to-${EXP_VER}.yaml"

    # Collect ZERO_TOUCH dirs (reuse pattern from version mode)
    ZT_DIRS=()
    while IFS= read -r zt; do
      [ -n "$zt" ] || continue
      ZT_DIRS+=("$zt")
    done < <(bash "$DERIVE" --zero-touch "$REPO")

    # Build ZERO_TOUCH filter regex
    ZT_RE=""
    if [ "${#ZT_DIRS[@]}" -gt 0 ]; then
      ZT_ALT="$(IFS='|'; printf '%s' "${ZT_DIRS[*]}")"
      ZT_RE="^\.tad/($ZT_ALT)/"
    fi

    # Compute framework-scoped diff (D, R, A entries)
    # Disable Git's C-style path quoting so ZERO_TOUCH matching also sees the real
    # prefix for non-ASCII paths (for example .tad/evidence/证据.md).
    DIFF_OUTPUT="$(git -C "$REPO" -c core.quotePath=false diff --name-status -M "$PREV_TAG"..HEAD -- .tad/ .codex/ .agents/ AGENTS.md tad.sh 2>/dev/null)" || true

    # Classify entries, filtering ZERO_TOUCH
    DELETES=""
    RENAMES=""
    ADDED=""
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      status="$(printf '%s' "$line" | cut -f1)"
      case "$status" in
        D)
          path="$(printf '%s' "$line" | cut -f2)"
          if [ -n "$ZT_RE" ] && printf '%s\n' "$path" | LC_ALL=C grep -qE "$ZT_RE"; then continue; fi
          DELETES="${DELETES}${path}"$'\n'
          ;;
        R*)
          from_path="$(printf '%s' "$line" | cut -f2)"
          to_path="$(printf '%s' "$line" | cut -f3)"
          if [ -n "$ZT_RE" ]; then
            if printf '%s\n' "$from_path" | LC_ALL=C grep -qE "$ZT_RE"; then continue; fi
            if printf '%s\n' "$to_path" | LC_ALL=C grep -qE "$ZT_RE"; then continue; fi
          fi
          RENAMES="${RENAMES}${from_path}	${to_path}"$'\n'
          ;;
        A)
          path="$(printf '%s' "$line" | cut -f2)"
          if [ -n "$ZT_RE" ] && printf '%s\n' "$path" | LC_ALL=C grep -qE "$ZT_RE"; then continue; fi
          ADDED="${ADDED}${path}"$'\n'
          ;;
      esac
    done <<MIG_DIFF_EOF
$DIFF_OUTPUT
MIG_DIFF_EOF

    # If no D/R entries, nothing to check
    if [ -z "$DELETES" ] && [ -z "$RENAMES" ]; then
      echo "  No D/R entries in framework-scoped diff — nothing to check."
      echo "VERDICT: migration PASS (exit 0)"
      exit 0
    fi

    # Cross-reference against manifest
    findings=0
    findings_list=""

    # Check each D entry
    while IFS= read -r d_path; do
      [ -n "$d_path" ] || continue
      covered=0
      if [ -f "$MANIFEST" ] && grep -qF "$d_path" "$MANIFEST" 2>/dev/null; then
        covered=1
      fi
      if [ "$covered" -eq 0 ]; then
        # Secondary rename detection: check if any A entry shares basename (prefer false-positive)
        is_possible_rename=0
        if [ -n "$ADDED" ]; then
          d_base="$(basename "$d_path")"
          # Build basenames of added files and grep for match (avoids pipe|while subshell bug)
          if printf '%s\n' "$ADDED" | while IFS= read -r a_path; do
            [ -n "$a_path" ] || continue; basename "$a_path"
          done | grep -qxF "$d_base"; then
            is_possible_rename=1
          fi
        fi

        if [ "$is_possible_rename" -eq 1 ]; then
          findings=$((findings + 1))
          findings_list="${findings_list}  POSSIBLE RENAME: ${d_path} (basename match in added files) [checked: ${MANIFEST}]"$'\n'
        else
          findings=$((findings + 1))
          findings_list="${findings_list}  UNMANIFESTED DELETE: ${d_path} [checked: ${MANIFEST}]"$'\n'
        fi
      fi
    done <<MIG_DEL_EOF
$DELETES
MIG_DEL_EOF

    # Check each R entry
    while IFS= read -r r_line; do
      [ -n "$r_line" ] || continue
      r_from="$(printf '%s' "$r_line" | cut -f1)"
      covered=0
      if [ -f "$MANIFEST" ] && grep -qF "$r_from" "$MANIFEST" 2>/dev/null; then
        covered=1
      fi
      if [ "$covered" -eq 0 ]; then
        findings=$((findings + 1))
        findings_list="${findings_list}  UNMANIFESTED RENAME: ${r_from} [checked: ${MANIFEST}]"$'\n'
      fi
    done <<MIG_REN_EOF
$RENAMES
MIG_REN_EOF

    if [ "$findings" -eq 0 ]; then
      echo "  All D/R entries covered by manifest."
      echo "VERDICT: migration PASS (exit 0)"
      exit 0
    else
      printf '%s' "$findings_list"
      echo "VERDICT: migration FAIL — $findings unmanifested removal(s) (exit 1)"
      exit 1
    fi
    ;;

  # ───────────────────────── version-sweep ─────────────────────────
  # Full-repo version drift detection. Dual-layer:
  #   Layer 1 (Must-Version Registry): positive-assert that specific files contain the
  #     expected version string. ALWAYS blocking. Exit 1 = stale identity marker.
  #   Layer 2 (Narrow Drift Sweep): grep for X.Y.Z patterns whose major is a
  #     shipped TAD major (derived live, see below) not equal to expected,
  #     excluding known historical paths. ADVISORY only — never affects exit code.
  # Exit 0 = Layer 1 all PASS (regardless of Layer 2 hits).
  # Exit 1 = ≥1 Layer 1 pattern missing.
  # Exit 2 = usage/wiring error.
  version-sweep)
    if [ $# -ne 3 ]; then
      echo "Usage: release-verify.sh version-sweep <repo_root> <expected_version>" >&2
      exit 2
    fi
    REPO="$2"
    VER="$3"
    if [ ! -d "$REPO" ]; then echo "ERROR: repo_root not a dir: $REPO" >&2; exit 2; fi
    if ! printf '%s' "$VER" | LC_ALL=C grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$'; then
      echo "ERROR: expected_version must be semver (got: '$VER')" >&2
      exit 2
    fi
    # Escape dots for ERE patterns.
    VER_RE="${VER//./\\.}"

    echo "========================================="
    echo "VERSION-SWEEP (dual-layer version drift detection)"
    echo "  REPO:     $REPO"
    echo "  EXPECTED: $VER"
    echo "========================================="

    # ── Layer 1: Must-Version Registry ──────────────────────────────────────────
    echo ""
    echo "  ── Layer 1: Must-Version Registry ──"

    MUST_VERSION_PATTERNS=(
      ".tad/version.txt|^${VER_RE}$"
      ".tad/config.yaml|version: ${VER_RE}"
      ".tad/config.yaml|# TAD Configuration v${VER_RE}"
      "README.md|Version ${VER_RE}"
      "INSTALLATION_GUIDE.md|Version ${VER_RE}"
      ".agents/skills/tad-help/SKILL.md|Version: v${VER_RE}"
      ".agents/skills/alex/SKILL.md|<!-- TAD v${VER_RE} Framework -->"
      ".agents/skills/blake/SKILL.md|<!-- TAD v${VER_RE} Framework -->"
      "tad.sh|TARGET_VERSION=\"${VER_RE}\""
      "package.json|\"version\": \"${VER_RE}\""
      "PROJECT_CONTEXT.md|Version.*: ${VER_RE}"
      "docs/MULTI-PLATFORM.md|Version.*: ${VER_RE}"
      ".tad/TAD-VERSION|^${VER_RE}$"
      ".tad/capability-packs/pack-registry.yaml|synced_from_version: \"${VER_RE}\""
      ".tad/templates/handoff-a-to-b.md|\*\*Handoff Version:\*\* ${VER_RE}"
      ".tad/templates/handoff-a-to-b.md|^\*\*Version\*\*: ${VER_RE}"
      ".tad/templates/deliverable-handoff.md|\*\*Handoff Version:\*\* ${VER_RE}"
      ".tad/templates/deliverable-handoff.md|^\*\*Version\*\*: ${VER_RE}"
    )

    l1_fails=0
    l1_pass=0
    l1_warn=0
    for entry in "${MUST_VERSION_PATTERNS[@]}"; do
      file="${entry%%|*}"
      pattern="${entry#*|}"
      filepath="$REPO/$file"
      if [ ! -f "$filepath" ]; then
        printf '  ⚠️  %-45s FILE MISSING\n' "$file"
        l1_warn=$((l1_warn + 1))
      elif grep -qE "$pattern" "$filepath" 2>/dev/null; then
        printf '  ✅ %-45s %s\n' "$file" "$VER"
        l1_pass=$((l1_pass + 1))
      else
        printf '  ❌ %-45s MISSING "%s"  [BLOCKING]\n' "$file" "$pattern"
        l1_fails=$((l1_fails + 1))
      fi
    done

    if [ "$l1_fails" -eq 0 ]; then
      echo "  Layer 1 verdict: PASS ($l1_pass verified, $l1_warn warnings)"
    else
      echo "  Layer 1 verdict: FAIL ($l1_fails stale, $l1_pass passed, $l1_warn warnings)"
    fi

    # ── Layer 1b: Version-Marker Sweep (blocking) ────────────────────────────
    # Class rule (not a per-file registry): every git-tracked carrier of the
    # framework marker must carry the EXPECTED marker. Domain acquisition is
    # gated: a failed rev-parse / ls-files is a skip state, never an empty
    # domain — "PASS (0 carriers)" is only reachable after a successful
    # ls-files whose screened carrier set is genuinely empty.
    echo ""
    echo "  ── Layer 1b: Version-Marker Sweep (blocking) ──"

    l1b_fails=0
    l1b_pass=0
    if ! git -C "$REPO" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      if [ -e "$REPO/.git" ]; then
        echo "  (git error — Layer 1b skipped)"
        echo "  Layer 1b verdict: SKIPPED (git error — domain not acquired)"
      else
        echo "  (not a git repo — Layer 1b skipped)"
        echo "  Layer 1b verdict: SKIPPED (not a git repo)"
      fi
    else
      l1b_rc=0
      l1b_domain="$(git -C "$REPO" ls-files 2>/dev/null)" || l1b_rc=$?
      if [ "$l1b_rc" -ne 0 ]; then
        echo "  (git error — Layer 1b skipped)"
        echo "  Layer 1b verdict: SKIPPED (git error — domain not acquired)"
      else
        # Carrier screen: ONE batch grep over the tracked domain (same shape
        # as Layer 2; no per-file process loop). No match is a legitimate
        # empty set, not an error.
        l1b_carriers=""
        if [ -n "$l1b_domain" ]; then
          l1b_carriers="$(git -C "$REPO" ls-files -z 2>/dev/null \
            | (cd "$REPO" && LC_ALL=C xargs -0 grep -lF '<!-- TAD v' 2>/dev/null))" || true
        fi
        if [ -n "$l1b_carriers" ]; then
          while IFS= read -r cfile; do
            [ -n "$cfile" ] || continue
            # Exclusions: historical / snapshot / in-flight material — the
            # marker text there is quoted history, not a live carrier.
            case "$cfile" in
              archive/*|*/archive/*) continue ;;
              evidence/*|*/evidence/*) continue ;;
              .tad/active/*) continue ;;
              */references/*) continue ;;
              *_archived/*|*/_archived/*) continue ;;
              .worktrees/*|*/.worktrees/*) continue ;;
              CHANGELOG.md|*/CHANGELOG.md) continue ;;
              .tad/hooks/lib/release-verify.sh) continue ;;
            esac
            if grep -qF "<!-- TAD v${VER} Framework -->" "$REPO/$cfile" 2>/dev/null; then
              printf '  ✅ %-45s %s\n' "$cfile" "$VER"
              l1b_pass=$((l1b_pass + 1))
            else
              found="$(LC_ALL=C grep -oE '<!-- TAD v[0-9]+\.[0-9]+\.[0-9]+' "$REPO/$cfile" 2>/dev/null | head -n 1)" || true
              found="${found##*TAD v}"
              [ -n "$found" ] || found="unparseable"
              printf '  ❌ %s  STALE marker %s, expected %s\n' "$cfile" "$found" "$VER"
              l1b_fails=$((l1b_fails + 1))
            fi
          done <<VERSION_SWEEP_L1B_EOF
$l1b_carriers
VERSION_SWEEP_L1B_EOF
        fi
        if [ "$l1b_fails" -gt 0 ]; then
          echo "  Layer 1b verdict: FAIL ($l1b_fails stale, $l1b_pass passed)"
        elif [ "$l1b_pass" -eq 0 ]; then
          echo "  Layer 1b verdict: PASS (0 carriers — none in scope)"
        else
          echo "  Layer 1b verdict: PASS ($l1b_pass carriers verified)"
        fi
      fi
    fi

    # ── What's New Freshness (advisory) ──────────────────────────────────────
    # Conditional check: only files that HAVE a What's New section are
    # verified; absence is reported, never failed. Never affects exit code.
    echo ""
    echo "  ── What's New Freshness (advisory) ──"

    for wn_file in README.md INSTALLATION_GUIDE.md; do
      wn_path="$REPO/$wn_file"
      if [ ! -f "$wn_path" ]; then
        echo "  ℹ️ $wn_file not present — not checked"
        continue
      fi
      wn_head="$(LC_ALL=C grep -nE "^#{1,6}[[:space:]]+What's New" "$wn_path" 2>/dev/null | head -n 1)" || true
      if [ -z "$wn_head" ]; then
        echo "  ℹ️ $wn_file What's New absent — not checked"
        continue
      fi
      wn_start="${wn_head%%:*}"
      wn_hashes="${wn_head#*:}"
      wn_hashes="${wn_hashes%%[!#]*}"
      wn_level="${#wn_hashes}"
      # Section body: lines after the heading until the next heading of
      # level <= this section's level (or EOF).
      wn_body="$(awk -v s="$wn_start" -v lvl="$wn_level" '
        NR <= s { next }
        {
          h = 0
          while (substr($0, h + 1, 1) == "#") h++
          if (h > 0 && h <= lvl && substr($0, h + 1, 1) ~ /[[:space:]]/) exit
          print
        }' "$wn_path")" || true
      # Version candidates: X.Y.Z triples; a candidate that heads a 4-part
      # dotted sequence (IP-like, e.g. 10.1.2.3) is discarded.
      wn_cands="$(printf '%s\n' "$wn_body" | LC_ALL=C grep -oE '[0-9]+\.[0-9]+\.[0-9]+(\.[0-9]+)?' | awk -F. 'NF == 3')" || true
      if [ -z "$wn_cands" ]; then
        echo "  ⚠️ $wn_file What's New names no version"
        continue
      fi
      # Highest version by numeric triple comparison (no sort -V).
      wn_max="$(printf '%s\n' "$wn_cands" | awk -F. '
        {
          a = $1 + 0; b = $2 + 0; c = $3 + 0
          if (!seen || a > m1 || (a == m1 && (b > m2 || (b == m2 && c > m3)))) {
            m1 = a; m2 = b; m3 = c; seen = 1
          }
        }
        END { if (seen) printf "%d.%d.%d", m1, m2, m3 }')" || true
      if [ "$wn_max" = "$VER" ]; then
        echo "  ✅ $wn_file What's New current ($wn_max)"
      else
        echo "  ⚠️ $wn_file What's New stale: highest $wn_max, expected $VER"
      fi
    done

    # ── Layer 2: Narrow Drift Sweep (advisory) ─────────────────────────────────
    echo ""
    echo "  ── Layer 2: Drift Sweep (advisory) ──"

    l2_hits=0
    l2_output=""
    l2_skipped=0
    # Print cap for hit lines; TAD_SWEEP_FULL=1 lifts it (counting unchanged).
    l2_cap=20
    if [ "${TAD_SWEEP_FULL:-}" = "1" ]; then
      l2_cap=999999999
    fi

    if git -C "$REPO" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      # Derive the shipped-major set live: every .tad/migrations/<from>-to-<to>.yaml
      # filename names two shipped versions; their majors ∪ the expected major are
      # the TAD version line. NEVER hardcode a major literal here — the previous
      # literal `2` silently went stale at the 3.x/4.x majors, blinding this sweep
      # to exactly the drift it exists to catch (a file stuck at 3.2.0 under 4.x).
      SWEEP_MAJOR_SET="${VER%%.*}"
      for mf in "$REPO"/.tad/migrations/*-to-*.yaml; do
        [ -f "$mf" ] || continue
        mb="$(basename "$mf" .yaml)"
        mfrom_major="${mb%%-to-*}"
        mfrom_major="${mfrom_major%%.*}"
        mto_major="${mb#*-to-}"
        mto_major="${mto_major%%.*}"
        case "$mfrom_major" in ''|*[!0-9]*) ;; *) SWEEP_MAJOR_SET="${SWEEP_MAJOR_SET} ${mfrom_major}" ;; esac
        case "$mto_major" in ''|*[!0-9]*) ;; *) SWEEP_MAJOR_SET="${SWEEP_MAJOR_SET} ${mto_major}" ;; esac
      done
      SWEEP_MAJORS="$(printf '%s' "$SWEEP_MAJOR_SET" | tr ' ' '\n' | LC_ALL=C sort -un | paste -sd'|' -)"
      SWEEP_RE="(^|[^0-9])(${SWEEP_MAJORS})\\.[0-9]+\\.[0-9]+"

      # Get all tracked text files, grep for shipped-major X.Y.Z patterns
      # (left-anchored: non-digit before the major)
      raw_hits="$(git -C "$REPO" ls-files -z 2>/dev/null \
        | (cd "$REPO" && LC_ALL=C xargs -0 grep -InE "$SWEEP_RE" 2>/dev/null))" || true

      if [ -n "$raw_hits" ]; then
        while IFS= read -r hit; do
          [ -n "$hit" ] || continue
          file="${hit%%:*}"
          rest="${hit#*:}"
          lineno="${rest%%:*}"
          content="${rest#*:}"

          # Exclusion (a): path-based deny list
          case "$file" in
            archive/*|*/archive/*|evidence/*|*/evidence/*|migrations/*|*/migrations/*) continue ;;
            node_modules/*|*/node_modules/*) continue ;;
            package-lock.json) continue ;;
            */skills/*/references/*) continue ;;
            *_archived/*|_archived/*) continue ;;
            .tad/active/ideas/*) continue ;;
          esac

          # Exclusion (b): CHANGELOG table rows
          case "$file" in
            CHANGELOG.md|*/CHANGELOG.md)
              if printf '%s' "$content" | LC_ALL=C grep -qE '^\s*\|'; then continue; fi
              ;;
          esac

          # Exclusion (c): metadata version annotations
          if printf '%s' "$content" | LC_ALL=C grep -qE '(added_in|deprecated_in|since_version):'; then
            continue
          fi

          # Exclusion (d): IP address filtering (any 4-octet sequence on the line)
          if printf '%s' "$content" | LC_ALL=C grep -qE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+'; then
            continue
          fi

          # Exclusion (e): lines that contain the EXPECTED version are not drift
          if printf '%s' "$content" | grep -qF "$VER"; then
            continue
          fi

          # This is a Layer 2 hit (printed output capped at $l2_cap lines
          # for bounded memory; TAD_SWEEP_FULL=1 lifts the cap)
          l2_hits=$((l2_hits + 1))
          if [ "$l2_hits" -le "$l2_cap" ]; then
            l2_output="${l2_output}  ⚠️  ${file}:${lineno}: $(printf '%s' "$content" | head -c 100)"$'\n'
          fi
        done <<VERSION_SWEEP_EOF
$raw_hits
VERSION_SWEEP_EOF
      fi
    else
      l2_skipped=1
      echo "  (not a git repo — Layer 2 skipped)"
    fi

    if [ "$l2_skipped" -eq 1 ]; then
      echo "  Layer 2 hits: n/a (skipped — drift not measured)"
    elif [ "$l2_hits" -eq 0 ]; then
      echo "  Layer 2 hits: 0 (clean)"
    else
      printf '%s' "$l2_output"
      if [ "$l2_hits" -gt "$l2_cap" ]; then
        echo "  … and $((l2_hits - l2_cap)) more hits (full list: TAD_SWEEP_FULL=1)"
      fi
      echo "  Layer 2 hits: $l2_hits (advisory only, not blocking)"
    fi

    # ── Final verdict ──────────────────────────────────────────────────────────
    echo ""
    echo "-----------------------------------------"
    if [ "$l1_fails" -eq 0 ] && [ "$l1b_fails" -eq 0 ]; then
      echo "VERDICT: version-sweep PASS (exit 0)"
      exit 0
    elif [ "$l1b_fails" -eq 0 ]; then
      echo "VERDICT: version-sweep FAIL — $l1_fails Layer 1 stale ref(s) (exit 1)"
      exit 1
    elif [ "$l1_fails" -eq 0 ]; then
      echo "VERDICT: version-sweep FAIL — $l1b_fails Layer 1b stale marker(s) (exit 1)"
      exit 1
    else
      echo "VERDICT: version-sweep FAIL — $l1_fails Layer 1 stale ref(s), $l1b_fails Layer 1b stale marker(s) (exit 1)"
      exit 1
    fi
    ;;

  # ───────────────────────── installer-destructive-guard ─────────────────────────
  installer-destructive-guard)
    if [ $# -ne 2 ]; then usage; exit 2; fi
    GREPO="$2"
    GFILE="$GREPO/tad.sh"
    GFILE2="$GREPO/.tad/scripts/tad-backups.sh"
    if [ ! -f "$GFILE" ]; then echo "ERROR: tad.sh not found under: $GREPO" >&2; exit 2; fi

    echo "========================================="
    echo "INSTALLER-DESTRUCTIVE-GUARD (per-site RM-OK markers)"
    echo "  FILE: $GFILE"
    if [ -f "$GFILE2" ]; then echo "  FILE: $GFILE2"; else echo "  (tad-backups.sh not present under $GREPO/.tad/scripts: only tad.sh scanned)"; fi
    echo "========================================="

    # Baked-in comment/prose exclusions — REVIEWED FIXED-STRING literals (each
    # names a prose fragment that cannot be a live call: live calls never start
    # with `#`). Listed in the evidence appendix; the mutation probe proves no
    # exclusion covers a real call. The probe itself lives in the fixture suite
    # (installer-data-safety-fixture.sh case_ac25), not here: the guard stays a
    # pure assertion so it can run on any checkout without side effects.
    GEXCL1="so the AC that forbids"
    GEXCL2="Empty-dir rmdirs keep"
    GEXCL3="rmdir removes ONLY empty dirs"

    gfails=0
    gmarked=0
    gexcluded=0
    gany=0
    # Each file is scanned on its own: ids are unique per file (the same id in two files is two sites).
    for gscan in "$GFILE" "$GFILE2"; do
      [ -f "$gscan" ] || continue
      gbase="$(basename "$gscan")"
      gcandidates="$(grep -nE -e 'rm -rf|rm -fr|rm -f|rmdir|-delete' "$gscan")" || true
      [ -n "$gcandidates" ] || continue
      gany=1
      gids_file="$(mktemp /tmp/tad-guard-ids.XXXXXX)" || exit 2
      while IFS= read -r gline; do
        [ -n "$gline" ] || continue
        gno="${gline%%:*}"
        gcontent="${gline#*:}"
        if printf '%s' "$gcontent" | grep -qF -e '# RM-OK:'; then
          # One marker per site: extract EVERY id on the line (multi-site lines
          # carry N markers); each id must be non-empty [A-Za-z0-9_-].
          gids_on_line="$(printf '%s' "$gcontent" | grep -o -e 'RM-OK:[A-Za-z0-9][A-Za-z0-9_-]*' | sed -e 's/^RM-OK://')" || true
          if [ -z "$gids_on_line" ]; then
            echo "  ❌ UNMARKED (malformed marker): $gbase:$gno" >&2
            gfails=$((gfails + 1))
            continue
          fi
          while IFS= read -r gid; do
            [ -n "$gid" ] || continue
            printf '%s\n' "$gid" >> "$gids_file"
            gmarked=$((gmarked + 1))
          done <<< "$gids_on_line"
        else
          # Comment-only lines (#-first) matching a baked literal are excluded.
          if printf '%s' "$gcontent" | grep -qE -e '^[[:space:]]*#' \
             && { printf '%s' "$gcontent" | grep -qF -e "$GEXCL1" \
                  || printf '%s' "$gcontent" | grep -qF -e "$GEXCL2" \
                  || printf '%s' "$gcontent" | grep -qF -e "$GEXCL3"; }; then
            gexcluded=$((gexcluded + 1))
          else
            echo "  ❌ UNMARKED: $gbase:$gno: $(printf '%s' "$gcontent" | head -c 120)" >&2
            gfails=$((gfails + 1))
          fi
        fi
      done <<< "$gcandidates"
      # Uniqueness: each id used exactly once within the file.
      gdupes="$(LC_ALL=C sort "$gids_file" | LC_ALL=C uniq -d)" || true
      rm -f "$gids_file"
      if [ -n "$gdupes" ]; then
        while IFS= read -r gd; do
          [ -n "$gd" ] || continue
          echo "  ❌ DUPLICATE id: $gd ($gbase)" >&2
        done <<< "$gdupes"
        gfails=$((gfails + 1))
      fi
    done
    if [ "$gany" -eq 0 ]; then
      echo "  (no destructive-verb lines found)"
      echo "VERDICT: installer-destructive-guard PASS (exit 0)"
      exit 0
    fi

    echo "-----------------------------------------"
    echo "Marked: $gmarked  Excluded(prose): $gexcluded"
    if [ "$gfails" -eq 0 ]; then
      echo "VERDICT: installer-destructive-guard PASS (exit 0)"
      exit 0
    else
      echo "VERDICT: installer-destructive-guard FAIL — $gfails unmarked/duplicate site(s) (exit 1)"
      exit 1
    fi
    ;;

  # ───────────────────────── provenance ─────────────────────────
  provenance)
    if [ $# -ne 2 ]; then usage; exit 2; fi
    PV_REPO="$2"
    PV_DIR="$PV_REPO/.tad/provenance"
    PV_LEDGER="$PV_DIR/claude-legacy.tsv"
    PV_MANIFEST="$PV_DIR/MANIFEST.sha1"
    PV_TPL="$PV_REPO/.tad/templates/claude/settings.json"
    PV_ALEX="$PV_REPO/.agents/skills/alex/SKILL.md"
    echo "========================================="
    echo "PROVENANCE (legacy Claude Code ledger)"
    echo "  DIR: $PV_DIR"
    echo "========================================="
    # Git blob id without git: sha1("blob <size>\0" + content). Same algorithm the installer uses.
    PV_TOOL=""
    if command -v shasum >/dev/null 2>&1 && [ "$(printf abc | shasum -a 1 2>/dev/null | cut -d' ' -f1)" = "a9993e364706816aba3e25717850c26c9cd0d89d" ]; then PV_TOOL=shasum
    elif command -v sha1sum >/dev/null 2>&1 && [ "$(printf abc | sha1sum 2>/dev/null | cut -d' ' -f1)" = "a9993e364706816aba3e25717850c26c9cd0d89d" ]; then PV_TOOL=sha1sum
    elif command -v openssl >/dev/null 2>&1 && [ "$(printf abc | openssl sha1 2>/dev/null | awk '{print $NF}')" = "a9993e364706816aba3e25717850c26c9cd0d89d" ]; then PV_TOOL=openssl
    fi
    if [ -z "$PV_TOOL" ]; then echo "ERROR: no working SHA-1 tool (shasum, sha1sum, openssl)" >&2; exit 2; fi
    pv_blob_id() {
      local f="$1" o
      case "$PV_TOOL" in
        shasum) o="$({ printf 'blob %s\0' "$(( $(LC_ALL=C wc -c < "$f") ))"; cat -- "$f"; } | shasum -a 1)"; printf '%s' "${o%% *}" ;;
        sha1sum) o="$({ printf 'blob %s\0' "$(( $(LC_ALL=C wc -c < "$f") ))"; cat -- "$f"; } | sha1sum)"; printf '%s' "${o%% *}" ;;
        openssl) o="$({ printf 'blob %s\0' "$(( $(LC_ALL=C wc -c < "$f") ))"; cat -- "$f"; } | openssl sha1)"; printf '%s' "${o##* }" ;;
      esac
    }
    pvfails=0
    pv_fail() { echo "  ❌ $*" >&2; pvfails=$((pvfails + 1)); }
    # Check (5) reads the git index (staged or committed content), never working-tree files,
    # so uncommitted edits to unstaged files do not matter; a staged-but-uncommitted skill
    # change makes this gate red until it is committed and the ledger regenerated.
    # The probe runs before the ledger-exists check: no git repo is a wiring failure (exit 2).
    if ! PV_INDEX="$(git -C "$PV_REPO" -c core.quotepath=false ls-files -s -- .agents/skills .tad/templates/claude/settings.json 2>/dev/null)"; then
      echo "ERROR: provenance needs a git repository (git ls-files failed in $PV_REPO)" >&2
      exit 2
    fi
    if [ ! -f "$PV_LEDGER" ] || [ ! -f "$PV_MANIFEST" ]; then
      pv_fail "ledger or MANIFEST.sha1 missing under $PV_DIR (run .tad/scripts/gen-claude-provenance.sh)"
    else
      # (1) manifest
      pv_have="$(pv_blob_id "$PV_LEDGER")"
      pv_want="$(tr -d ' \t\r\n' < "$PV_MANIFEST")"
      if [ "$pv_have" = "$pv_want" ] && [ -n "$pv_have" ]; then echo "  ✓ MANIFEST.sha1 matches the ledger ($pv_have)"
      else pv_fail "MANIFEST.sha1 ($pv_want) != ledger blob id ($pv_have)"; fi
      # (2) row count
      pv_hdr_rows="$(sed -n '1s/^# schema=1 rows=\([0-9][0-9]*\)$/\1/p' "$PV_LEDGER")"
      pv_rows="$(grep -vc '^#' "$PV_LEDGER" || true)"
      if [ -n "$pv_hdr_rows" ] && [ "$pv_hdr_rows" = "$(printf '%s' "$pv_rows" | tr -d ' ')" ]; then echo "  ✓ header rows= matches the data row count ($pv_hdr_rows)"
      else pv_fail "header rows= '$pv_hdr_rows' != data rows '$pv_rows' (or the header is not '# schema=1 rows=<n>')"; fi
      # (3) current hook template is an accepted settings blob
      if [ -f "$PV_TPL" ]; then
        pv_id="$(pv_blob_id "$PV_TPL")"
        if grep -qxF -e "$(printf 'settings\t%s\t-' "$pv_id")" "$PV_LEDGER"; then echo "  ✓ current hook template is a settings row ($pv_id)"
        else pv_fail "current .tad/templates/claude/settings.json ($pv_id) is not a settings row; regenerate the ledger"; fi
      else pv_fail "hook template missing: $PV_TPL"; fi
      # (4) sample: HEAD alex SKILL.md is a skill row
      if [ -f "$PV_ALEX" ]; then
        pv_id="$(pv_blob_id "$PV_ALEX")"
        if grep -qxF -e "$(printf 'skill\t%s\talex/SKILL.md' "$pv_id")" "$PV_LEDGER"; then echo "  ✓ current alex/SKILL.md is a skill row ($pv_id)"
        else pv_fail "current .agents/skills/alex/SKILL.md ($pv_id) is not a skill row; regenerate the ledger"; fi
      else pv_fail "sample file missing: $PV_ALEX"; fi
      # (5) whole-tree membership, mirroring gen-claude-provenance.sh's selection rules:
      # mode 100644/100755, unquoted path, a directory below .agents/skills/ for skill rows.
      # One awk pass builds the missing list; no per-file process is spawned.
      pv_missing="$(printf '%s\n' "$PV_INDEX" | LC_ALL=C awk -F'\t' -v ledger="$PV_LEDGER" '
        BEGIN {
          while ((getline line < ledger) > 0) { if (line !~ /^#/) have[line] = 1 }
          close(ledger)
        }
        NF >= 2 {
          split($1, m, " "); mode = m[1]; id = m[2]; p = $2
          if (mode != "100644" && mode != "100755") next
          if (substr(p, 1, 1) == "\"") next
          if (p == ".tad/templates/claude/settings.json") {
            if (!(("settings\t" id "\t-") in have)) print p "\t" id
            next
          }
          if (substr(p, 1, 15) != ".agents/skills/") next
          base = substr(p, 16)
          s = index(base, "/")
          if (s == 0 || s == 1 || s == length(base)) next
          if (!(("skill\t" id "\t" base) in have)) print p "\t" id
        }')"
      # (6) the ledger must be committed: a regenerated but uncommitted ledger would not ship.
      if [ -n "$(git -C "$PV_REPO" status --porcelain -- .tad/provenance 2>/dev/null)" ]; then
        pv_fail ".tad/provenance has uncommitted changes; commit .tad/provenance/claude-legacy.tsv and MANIFEST.sha1 so the ledger ships with the release"
      else echo "  ✓ .tad/provenance is committed"; fi
      if [ -n "$pv_missing" ]; then
        pv_n="$(printf '%s\n' "$pv_missing" | wc -l | tr -d ' ')"
        printf '%s\n' "$pv_missing" | head -n 20 | while IFS="$(printf '\t')" read -r pv_p pv_b; do
          echo "  not in ledger: $pv_p ($pv_b)" >&2
        done
        [ "$pv_n" -gt 20 ] && echo "  ... and $((pv_n - 20)) more not in ledger" >&2
        pv_fail "$pv_n index entr(ies) not in the ledger; regenerate it with .tad/scripts/gen-claude-provenance.sh after committing"
      else echo "  ✓ every index skill file and the hook template is in the ledger"; fi
    fi
    echo "-----------------------------------------"
    if [ "$pvfails" -eq 0 ]; then
      echo "VERDICT: provenance PASS (exit 0)"
      exit 0
    else
      echo "VERDICT: provenance FAIL — $pvfails check(s) failed (exit 1)"
      exit 1
    fi
    ;;

  # ───────────────────────── framework-provenance ─────────────────────────
  framework-provenance)
    if [ $# -ne 2 ]; then usage; exit 2; fi
    FP_REPO="$2"
    FP_DIR="$FP_REPO/.tad/provenance"
    FP_LEDGER="$FP_DIR/framework-released.tsv"
    FP_MANIFEST="$FP_DIR/framework-released.sha1"
    echo "========================================="
    echo "FRAMEWORK-PROVENANCE (release-file ledger)"
    echo "  DIR: $FP_DIR"
    echo "========================================="
    FP_TOOL=""
    if command -v shasum >/dev/null 2>&1 && [ "$(printf abc | shasum -a 1 2>/dev/null | cut -d' ' -f1)" = "a9993e364706816aba3e25717850c26c9cd0d89d" ]; then FP_TOOL=shasum
    elif command -v sha1sum >/dev/null 2>&1 && [ "$(printf abc | sha1sum 2>/dev/null | cut -d' ' -f1)" = "a9993e364706816aba3e25717850c26c9cd0d89d" ]; then FP_TOOL=sha1sum
    elif command -v openssl >/dev/null 2>&1 && [ "$(printf abc | openssl sha1 2>/dev/null | awk '{print $NF}')" = "a9993e364706816aba3e25717850c26c9cd0d89d" ]; then FP_TOOL=openssl
    fi
    if [ -z "$FP_TOOL" ]; then echo "ERROR: no working SHA-1 tool (shasum, sha1sum, openssl)" >&2; exit 2; fi
    fp_blob_id() {
      local f="$1" o
      case "$FP_TOOL" in
        shasum) o="$({ printf 'blob %s\0' "$(( $(LC_ALL=C wc -c < "$f") ))"; cat -- "$f"; } | shasum -a 1)"; printf '%s' "${o%% *}" ;;
        sha1sum) o="$({ printf 'blob %s\0' "$(( $(LC_ALL=C wc -c < "$f") ))"; cat -- "$f"; } | sha1sum)"; printf '%s' "${o%% *}" ;;
        openssl) o="$({ printf 'blob %s\0' "$(( $(LC_ALL=C wc -c < "$f") ))"; cat -- "$f"; } | openssl sha1)"; printf '%s' "${o##* }" ;;
      esac
    }
    fpfails=0
    fp_fail() { echo "  ❌ $*" >&2; fpfails=$((fpfails + 1)); }
    if ! FP_INDEX="$(git -C "$FP_REPO" -c core.quotepath=false ls-files -s -- .tad .agents/skills .claude .codex .opencode .cursor AGENTS.md CLAUDE.md 2>/dev/null)"; then
      echo "ERROR: framework-provenance needs a git repository (git ls-files failed in $FP_REPO)" >&2
      exit 2
    fi
    if [ ! -f "$FP_LEDGER" ] || [ ! -f "$FP_MANIFEST" ]; then
      fp_fail "ledger or framework-released.sha1 missing under $FP_DIR (run .tad/scripts/gen-framework-provenance.sh)"
    else
      fp_have="$(fp_blob_id "$FP_LEDGER")"
      fp_want="$(tr -d ' \t\r\n' < "$FP_MANIFEST")"
      if [ "$fp_have" = "$fp_want" ] && [ -n "$fp_have" ]; then echo "  ✓ framework-released.sha1 matches the ledger ($fp_have)"
      else fp_fail "framework-released.sha1 ($fp_want) != ledger blob id ($fp_have)"; fi
      fp_hdr_rows="$(sed -n '1s/^# schema=1 rows=\([0-9][0-9]*\)$/\1/p' "$FP_LEDGER")"
      fp_rows="$(grep -vc '^#' "$FP_LEDGER" || true)"
      if [ -n "$fp_hdr_rows" ] && [ "$fp_hdr_rows" = "$(printf '%s' "$fp_rows" | tr -d ' ')" ]; then echo "  ✓ header rows= matches the data row count ($fp_hdr_rows)"
      else fp_fail "header rows= '$fp_hdr_rows' != data rows '$fp_rows' (or the header is not '# schema=1 rows=<n>')"; fi
      # (3) every selected index entry is a row. Deny dirs come from the one authoritative source.
      fp_deny="$(mktemp "${TMPDIR:-/tmp}/tad-fp-deny.XXXXXX")" || exit 2
      { bash "$DERIVE" --zero-touch "$FP_REPO"; bash "$DERIVE" --transient "$FP_REPO"; } > "$fp_deny" 2>/dev/null || true
      fp_missing="$(printf '%s\n' "$FP_INDEX" | LC_ALL=C awk -F'\t' -v ledger="$FP_LEDGER" -v denyfile="$fp_deny" '
        function keep(p,   rest, s, first) {
          if (substr(p, 1, 1) == "\"") return 0
          if (p in exact) return 1
          if (substr(p, 1, 15) == ".agents/skills/") return 1
          if (substr(p, 1, 8) == ".claude/" || substr(p, 1, 7) == ".codex/" || substr(p, 1, 10) == ".opencode/" || substr(p, 1, 8) == ".cursor/") return 1
          if (substr(p, 1, 5) == ".tad/") {
            rest = substr(p, 6)
            if (rest in topdeny) return 0
            s = index(rest, "/")
            if (s == 0) return 1
            first = substr(rest, 1, s - 1)
            if (first in deny) return 0
            return 1
          }
          return 0
        }
        BEGIN {
          exact["AGENTS.md"] = 1; exact["CLAUDE.md"] = 1
          topdeny["sync-registry.yaml"] = 1; topdeny["brain-index.md"] = 1
          while ((getline line < denyfile) > 0) deny[line] = 1
          close(denyfile)
          while ((getline line < ledger) > 0) { if (line !~ /^#/) { split(line, f, "\t"); have[f[1]] = 1 } }
          close(ledger)
        }
        NF >= 2 {
          split($1, m, " "); mode = m[1]; id = m[2]; p = $2
          if (mode != "100644" && mode != "100755") next
          if (!keep(p)) next
          if (!(id in have)) print p "\t" id
        }')"
      rm -f "$fp_deny"
      if [ -n "$fp_missing" ]; then
        fp_n="$(printf '%s\n' "$fp_missing" | wc -l | tr -d ' ')"
        printf '%s\n' "$fp_missing" | head -n 20 | while IFS="$(printf '\t')" read -r fp_p fp_b; do
          echo "  not in ledger: $fp_p ($fp_b)" >&2
        done
        [ "$fp_n" -gt 20 ] && echo "  ... and $((fp_n - 20)) more not in ledger" >&2
        fp_fail "$fp_n index entr(ies) not in the ledger; regenerate it with .tad/scripts/gen-framework-provenance.sh after committing"
      else echo "  ✓ every selected index file is in the ledger"; fi
      # (4) the HEAD installer heredoc is a row
      fp_hk="$(mktemp "${TMPDIR:-/tmp}/tad-fp-hk.XXXXXX")" || exit 2
      git -C "$FP_REPO" show "HEAD:tad.sh" 2>/dev/null | sed -n "/<< *'HOOKS_EOF'/,/^ *HOOKS_EOF\$/p" | sed '1d;$d' > "$fp_hk" || true
      if [ -s "$fp_hk" ]; then
        fp_hid="$(fp_blob_id "$fp_hk")"
        if grep -q "^${fp_hid}	" "$FP_LEDGER"; then echo "  ✓ the HEAD hooks.json heredoc is a row ($fp_hid)"
        else fp_fail "the HEAD tad.sh hooks.json heredoc ($fp_hid) is not a row; regenerate the ledger"; fi
      else fp_fail "no HOOKS_EOF heredoc found in HEAD:tad.sh"; fi
      rm -f "$fp_hk"
      # (5) committed
      if [ -n "$(git -C "$FP_REPO" status --porcelain -- .tad/provenance/framework-released.tsv .tad/provenance/framework-released.sha1 2>/dev/null)" ]; then
        fp_fail ".tad/provenance/framework-released.* has uncommitted changes; commit the ledger so it ships with the release"
      else echo "  ✓ the ledger is committed"; fi
    fi
    echo "-----------------------------------------"
    if [ "$fpfails" -eq 0 ]; then
      echo "VERDICT: framework-provenance PASS (exit 0)"
      exit 0
    else
      echo "VERDICT: framework-provenance FAIL — $fpfails check(s) failed (exit 1)"
      exit 1
    fi
    ;;

  # ───────────────────────── state-surface ─────────────────────────
  state-surface)
    # TASK-20261004 mechanism 3 (design §2.2/§2.3): release-closeout
    # delegation to the detect-only state-surface check. This arm only
    # forwards; all check logic lives in state-surface-check.sh.
    if [ $# -gt 2 ]; then usage; exit 2; fi
    SS_REPO="$SCRIPT_DIR/../../.."
    if [ $# -eq 2 ]; then SS_REPO="$2"; fi
    exec bash "$SCRIPT_DIR/state-surface-check.sh" --repo "$SS_REPO"
    ;;

  # ───────────────────────── path-refs ─────────────────────────
  path-refs)
    # Dangling-reference check: .tad/... and .claude/... paths named in tracked text files that
    # point at nothing. All logic lives in .tad/scripts/check-path-refs.mjs (allow-list beside it).
    # Not wired into any aggregate gate; run it on demand.
    if [ $# -gt 2 ]; then usage; exit 2; fi
    PR_REPO="$SCRIPT_DIR/../../.."
    if [ $# -eq 2 ]; then PR_REPO="$2"; fi
    PR_TOOL="$SCRIPT_DIR/../../scripts/check-path-refs.mjs"
    if [ ! -f "$PR_TOOL" ]; then echo "ERROR: check-path-refs.mjs not found at $PR_TOOL" >&2; exit 2; fi
    if ! command -v node >/dev/null 2>&1; then echo "ERROR: node is required for path-refs" >&2; exit 2; fi
    echo "========================================="
    echo "PATH-REFS (dangling .tad/ and .claude/ references)"
    echo "  REPO: $PR_REPO"
    echo "========================================="
    pr_rc=0
    node "$PR_TOOL" --root "$PR_REPO" || pr_rc=$?
    case "$pr_rc" in
      0) echo "VERDICT: path-refs PASS (exit 0)"; exit 0 ;;
      1) echo "VERDICT: path-refs FAIL — dangling reference(s) listed above (exit 1)"; exit 1 ;;
      *) echo "VERDICT: path-refs ERROR — check-path-refs.mjs exited $pr_rc (exit 2)"; exit 2 ;;
    esac
    ;;

  # ───────────────────────── archive-links ─────────────────────────
  archive-links)
    # Release-archive link gate. Builds (ref form) or takes (--tarball form) the archive
    # GitHub serves for a tag and fails when it carries an escaping link or member.
    # Two predicates must both pass:
    #   (a) an independent literal check written here (absolute or dot-dot COMPONENT in any
    #       member path, symlink target or hard-link target; same component rule as tad.sh);
    #   (b) the ref's own validate_tar_members (extracted from tad.sh at that commit and
    #       evaluated with a log_error stub) as the same-predicate cross-check.
    # TRUST: (b) evaluates code taken from the ref. Run it only on a reviewed commit.
    # --tarball has no ref: (b) uses HEAD:tad.sh of the repo this script lives in; that HEAD
    #   must equal the commit the tarball was built from.
    # Ref form builds with `git archive` from the COMMITTED .gitattributes (no
    #   --worktree-attributes), as GitHub does. GIT_CONFIG_GLOBAL needs git >= 2.32 (older git
    #   ignores it); $GIT_DIR/info/attributes is still read locally, keep it empty on the
    #   release machine.
    # Exit 0 = both pass; 1 = either rejects; 2 = usage / not a git repo / ref unresolved /
    #   archive build or function extraction failure.
    al_gate() { echo "GATE: release-verify archive-links exit=$1"; exit "$1"; }
    al_literal_check() {
      # $1 = tarball. Prints offenders; returns 1 if any, 2 if the listing fails.
      local tb="$1" lst vlst m vl lt bad=0
      lst="$(tar -tzf "$tb" 2>/dev/null)" || return 2
      vlst="$(tar -tvzf "$tb" 2>/dev/null)" || return 2
      while IFS= read -r m; do
        [ -n "$m" ] || continue
        case "$m" in
          /*) echo "  literal: absolute member: $m"; bad=1 ;;
        esac
        case "$m" in
          ..|../*|*/../*|*/..) echo "  literal: dot-dot member: $m"; bad=1 ;;
        esac
      done <<< "$lst"
      while IFS= read -r vl; do
        lt=""
        case "$vl" in
          *" -> "*) lt="${vl##* -> }" ;;
          *"link to "*) lt="${vl##*link to }" ;;
        esac
        [ -n "$lt" ] || continue
        case "$lt" in
          /*) echo "  literal: absolute link target: $vl"; bad=1 ;;
        esac
        case "$lt" in
          ..|../*|*/../*|*/..) echo "  literal: dot-dot link target: $vl"; bad=1 ;;
        esac
      done <<< "$vlst"
      return "$bad"
    }
    AL_TMP="$(mktemp -d)" || { echo "ERROR: mktemp failed" >&2; al_gate 2; }
    trap 'rm -rf "$AL_TMP"' EXIT
    AL_TB=""; AL_FN_REPO=""; AL_FN_REF=""
    if [ "${2:-}" = "--tarball" ]; then
      if [ $# -ne 3 ]; then usage; exit 2; fi
      AL_TB="$3"
      if [ ! -f "$AL_TB" ]; then echo "ERROR: tarball not found: $AL_TB" >&2; al_gate 2; fi
      AL_FN_REPO="$(cd "$SCRIPT_DIR/../../.." && pwd)"
      AL_FN_REF="HEAD"
      echo "archive-links: tarball $AL_TB (cross-check uses tad.sh from $AL_FN_REPO HEAD)"
    else
      if [ $# -lt 2 ] || [ $# -gt 3 ]; then usage; exit 2; fi
      AL_REPO="$2"; AL_REF="${3:-HEAD}"
      if ! git -C "$AL_REPO" rev-parse --git-dir >/dev/null 2>&1; then
        echo "ERROR: not a git repo: $AL_REPO" >&2; al_gate 2
      fi
      AL_COMMIT="$(git -C "$AL_REPO" rev-parse --verify -q "$AL_REF^{commit}" 2>/dev/null)" || AL_COMMIT=""
      if [ -z "$AL_COMMIT" ]; then echo "ERROR: ref does not resolve: $AL_REF" >&2; al_gate 2; fi
      AL_TB="$AL_TMP/archive.tar.gz"
      if ! GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git -C "$AL_REPO" archive --format=tar.gz --prefix=TAD-verify/ "$AL_COMMIT" > "$AL_TB"; then
        echo "ERROR: git archive failed for $AL_COMMIT" >&2; al_gate 2
      fi
      AL_FN_REPO="$AL_REPO"; AL_FN_REF="$AL_COMMIT"
      echo "archive-links: $AL_REPO @ $AL_COMMIT"
    fi
    if ! tar -tzf "$AL_TB" >/dev/null 2>&1; then echo "ERROR: archive is not a readable tar.gz" >&2; al_gate 2; fi
    AL_NLINKS="$(tar -tvzf "$AL_TB" 2>/dev/null | grep -cE ' -> |link to ' || true)"
    echo "  link members (informational): $AL_NLINKS"
    # (b) function extraction first, so a wiring failure is exit 2 before any verdict.
    # capture first: awk exits early, which would SIGPIPE `git show` and fail the pipeline under pipefail
    AL_TADSH="$(git -C "$AL_FN_REPO" show "$AL_FN_REF:tad.sh" 2>/dev/null)" || AL_TADSH=""
    AL_FN="$(printf '%s\n' "$AL_TADSH" | awk '/^validate_tar_members\(\) \{/{f=1} f{print} f&&/^}/{exit}' || true)"
    if [ -z "$AL_FN" ]; then echo "ERROR: validate_tar_members not found in $AL_FN_REF:tad.sh" >&2; al_gate 2; fi
    AL_PENULT="$(printf '%s\n' "$AL_FN" | tail -n 2 | head -n 1 | tr -d '[:space:]')"
    if [ "$AL_PENULT" != "return0" ]; then echo "ERROR: extracted function does not end with return 0" >&2; al_gate 2; fi
    log_error() { printf '%s\n' "$*" >&2; }
    eval "$AL_FN"
    if ! type validate_tar_members >/dev/null 2>&1; then echo "ERROR: validate_tar_members not defined after eval" >&2; al_gate 2; fi
    al_rc=0
    # (a) independent literal check
    al_lit_rc=0
    al_lit_out="$(al_literal_check "$AL_TB")" || al_lit_rc=$?
    if [ "$al_lit_rc" -eq 2 ]; then echo "ERROR: archive listing failed" >&2; al_gate 2; fi
    if [ "$al_lit_rc" -ne 0 ]; then
      echo "FAIL (a) literal check:"; printf '%s\n' "$al_lit_out"; al_rc=1
    else
      echo "PASS (a) literal check"
    fi
    # (b) shipped-guard cross-check
    al_vt_rc=0
    al_vt_out="$(validate_tar_members "$AL_TB" 2>&1)" || al_vt_rc=$?
    if [ "$al_vt_rc" -ne 0 ]; then
      echo "FAIL (b) validate_tar_members:"; printf '%s\n' "$al_vt_out"; al_rc=1
    else
      echo "PASS (b) validate_tar_members"
    fi
    if [ "$al_rc" -ne 0 ]; then echo "VERDICT: archive-links FAIL (exit 1)"; al_gate 1; fi
    echo "VERDICT: archive-links PASS (exit 0)"
    exit 0
    ;;

  # ───────────────────────── release-notes ─────────────────────────
  release-notes)
    # Upgrade release-notes gate (4.0.13): does the installer's "What changed:" reader see
    # any line of the <version> section? The bullet pattern is READ from tad.sh's own
    # `_bre='...'` line (capture_release_notes), never restated here; the section rule is
    # the reader's: `^##[[:space:]]+\[x.y.z\]` opens, the next `## ` line closes.
    if [ $# -ne 3 ]; then usage; exit 2; fi
    rn_root="$2"; rn_ver="$3"
    rn_sh="$rn_root/tad.sh"; rn_cl="$rn_root/CHANGELOG.md"
    if [ ! -f "$rn_sh" ] || [ ! -f "$rn_cl" ]; then
      echo "ERROR: release-notes needs tad.sh and CHANGELOG.md under $rn_root" >&2; usage; exit 2
    fi
    rn_bre="$(sed -n "s/^[[:space:]]*_bre='\(.*\)'[[:space:]]*\$/\1/p" "$rn_sh" | head -1)"
    if [ -z "$rn_bre" ]; then
      echo "ERROR: no _bre='...' line in $rn_sh (the installer's bullet pattern)" >&2; usage; exit 2
    fi
    rn_hre='^##[[:space:]]+\[([0-9]+\.[0-9]+\.[0-9]+)\]'
    rn_in=0; rn_seen=0; rn_n=0
    while IFS= read -r rn_line || [ -n "$rn_line" ]; do
      if [[ "$rn_line" =~ ^##[[:space:]] ]]; then
        rn_in=0
        if [[ "$rn_line" =~ $rn_hre ]] && [ "${BASH_REMATCH[1]}" = "$rn_ver" ]; then rn_in=1; rn_seen=1; fi
        continue
      fi
      [ "$rn_in" = 1 ] || continue
      if [[ "$rn_line" =~ $rn_bre ]]; then rn_n=$((rn_n + 1)); fi
    done < "$rn_cl"
    if [ "$rn_seen" = 0 ]; then
      echo "RELEASE-NOTES: $rn_ver no section"; exit 1
    fi
    if [ "$rn_n" -ge 1 ]; then
      echo "RELEASE-NOTES: $rn_ver $rn_n line(s) the installer reads"; exit 0
    fi
    echo "RELEASE-NOTES: $rn_ver 0 lines the installer reads (pattern from tad.sh _bre)"; exit 1
    ;;

  # ───────────────────────── agents-size ─────────────────────────
  agents-size)
    # Read-only. Warn (exit 0) above 24576 bytes; the Codex default limit is 32768.
    as_root="${2:-}"
    as_file="$as_root/AGENTS.md"
    if [ $# -ne 2 ] || [ -z "$as_root" ] || [ ! -f "$as_file" ] || [ ! -r "$as_file" ]; then
      echo "ERROR agents-size: AGENTS.md not found in $as_root" >&2
      echo "GATE: release-verify agents-size exit=2" >&2
      exit 2
    fi
    as_n=$(( $(LC_ALL=C wc -c < "$as_file") ))
    if [ "$as_n" -gt 24576 ]; then
      echo "WARN agents-size: AGENTS.md $as_n bytes > 24576 (Codex project_doc_max_bytes default 32768; https://learn.chatgpt.com/docs/agent-configuration/agents-md)"
    else
      echo "PASS agents-size: AGENTS.md $as_n bytes <= 24576"
    fi
    exit 0
    ;;

  *)
    usage
    exit 2
    ;;
esac
