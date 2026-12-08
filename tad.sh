#!/bin/bash

# TAD Framework - Unified Install & Upgrade Script v2.3
# Codex-first, multi-harness neutral
# One command for all scenarios: fresh install, upgrade, or migration

set -euo pipefail

# ============================================
# D1: one interpreter decision at installer entry (before argument parsing)
# ============================================
# Every bash level of this run is /bin/bash (else the running interpreter), never a
# PATH `bash` found first (a Homebrew bash 5.3 exits 139 in the migration engine).
# One decision here, inherited by every nested script at any depth, no call site
# edited: a private dir whose only entry `bash` links to the chosen interpreter is put
# first on PATH. Started by another bash from a real file, the script re-executes under
# the chosen one. A nested tad.sh inherits TAD_BASH_PINNED and skips the block.
# The process that made the dir (TAD_BASH_PIN_OWNER, kept across exec) removes it.
tad_pin_cleanup() {
    local _d="${TAD_BASH_PINNED:-}" _t="${TMPDIR:-/tmp}"
    [ "$$" = "${TAD_BASH_PIN_OWNER:-}" ] || return 0
    [ -n "$_d" ] && [ -d "$_d" ] || return 0
    _t="${_t%/}"; [ -n "$_t" ] || _t="/tmp"
    case "${_d##*/}" in tad-bash-pin.*) ;; *) return 0 ;; esac
    [ "$(dirname "$_d")" = "$_t" ] || return 0
    rm -rf -- "$_d" # RM-OK:tad-bash-pin-dir
    return 0
}
if [ -z "${TAD_BASH_PINNED:-}" ]; then
    TAD_BASH="/bin/bash"
    [ -x "$TAD_BASH" ] || TAD_BASH="$BASH"
    _pin_tmp="${TMPDIR:-/tmp}"; _pin_tmp="${_pin_tmp%/}"; [ -n "$_pin_tmp" ] || _pin_tmp="/tmp"
    _pin_dir="$(mktemp -d "$_pin_tmp/tad-bash-pin.XXXXXX")" || {
        echo "TAD_BASH: cannot create pin dir under ${TMPDIR:-/tmp}" >&2; exit 1; }
    if ! ln -s "$TAD_BASH" "$_pin_dir/bash"; then
        echo "TAD_BASH: cannot create pin dir under ${TMPDIR:-/tmp}" >&2
        rmdir "$_pin_dir" 2>/dev/null || true # RM-OK:tad-bash-pin-mk-fail
        exit 1
    fi
    PATH="$_pin_dir:$PATH"
    TAD_BASH_PINNED="$_pin_dir"
    TAD_BASH_PIN_OWNER="$$"
    export PATH TAD_BASH TAD_BASH_PINNED TAD_BASH_PIN_OWNER
    trap tad_pin_cleanup EXIT
    case "$0" in
        */*)
            if [ "$BASH" != "$TAD_BASH" ] && [ -f "$0" ]; then
                echo "TAD_BASH: re-exec $BASH -> $TAD_BASH" >&2
                exec "$TAD_BASH" "$0" "$@"
            fi ;;
    esac
elif [ "$$" = "${TAD_BASH_PIN_OWNER:-}" ]; then
    # The re-executed owner: a trap does not survive exec, so install it again.
    trap tad_pin_cleanup EXIT
fi

# Colors — empty when stdout is not a terminal or NO_COLOR is set, so a piped or
# captured log (the update report a conversation reads) carries no ANSI bytes.
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    CYAN='\033[0;36m'
    NC='\033[0m'
else
    RED=''; GREEN=''; YELLOW=''; BLUE=''; CYAN=''; NC=''
fi

# Version — fallback only. The AUTHORITATIVE value is derived from the source
# repo's .tad/version.txt at download time (see derive_target_version). This
# literal is a banner/fallback value: the state gate MUST NOT rely on it, because
# the gate runs BEFORE the source is fetched — a stale literal here silently
# freezes downstream upgrades (the 2.19.1-class hand-edit straggler, twice).
# The gate's "already latest" decision is made by probe_remote_version (success)
# or the ROOT FIX block in main() (failure), never from this literal.
# It is used ONLY before the source is fetched (banner) and as a last-resort
# fallback if the source version.txt is unreadable.
TARGET_VERSION="4.0.14"
REPO_URL="https://github.com/Sheldon-92/TAD"
DOWNLOAD_URL="https://github.com/Sheldon-92/TAD/archive/refs/heads/main.tar.gz"
VERSION_URL="https://raw.githubusercontent.com/Sheldon-92/TAD/main/.tad/version.txt"

# derive_target_version <src> — set TARGET_VERSION from the source tree's
# .tad/version.txt (authoritative). Keeps the hardcoded literal as fallback.
derive_target_version() {
    local src="$1"
    if [ -f "$src/.tad/version.txt" ]; then
        local v
        v=$(head -1 "$src/.tad/version.txt" | tr -d '[:space:]')
        if [ -n "$v" ]; then
            TARGET_VERSION="$v"
        fi
    fi
}

PROBE_OK=0
# probe_remote_version — 在状态闸之前取得权威版本。成功 → 覆盖 TARGET_VERSION 并置
# PROBE_OK=1；任何失败（网络/超时/非法载荷）→ 两者均不动，PROBE_OK 保持 0。
# 这是 OPTIMIZATION 而非正确性来源：它只为保住「已是最新」的快速退出。正确性由
# main() 里 derive_target_version 之后的权威复判保证（见 M7）。
probe_remote_version() {
    local v
    v=$(curl -sSL --max-time 10 "$VERSION_URL" 2>/dev/null | head -1 | tr -d '[:space:]') || true
    # 载荷必须先验证再采信：404 会返回一整页 HTML，不加这道正则就会把 HTML 当版本号。
    if [[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        TARGET_VERSION="$v"
        PROBE_OK=1
    fi
}

# Global variables
BACKUP_PATH=""
DETECTED_PLATFORMS=""
RELEASE_REF=""
EXPECTED_VERSION=""
PINNED_MODE=0
# FR-1 --source offline mode (Phase 2 remainder).
# SOURCE_ARG = flag value (--source <dir>); TAD_SOURCE_DIR env fills ONLY when
# flag absent (flag wins, never silent env override — env use is logged).
# SOURCE_MODE=1 iff validated --source effective; TAD_SOURCE_RESOLVED = physical
# resolved source dir (cd && pwd -P); TAD_SRC/DOWNLOADED/TMP_ROOT runtime state.
SOURCE_ARG=""
SOURCE_MODE=0
TAD_SOURCE_RESOLVED=""
TAD_SRC=""
TAD_SRC_DOWNLOADED=0
TAD_TMP_ROOT=""
# F-06 rollback state (absolutized at snapshot time; see take_rollback_snapshot).
TARGET_ROOT=""
BACKUP_PATH_ABS=""
# Backup-root state (resolved once per run by resolve_backup_root and consumed
# by backup_existing; rollback step-1 reads TAD_BACKUP_ROOT_ABS in-process —
# it is never re-derived from the environment at rollback time).
TAD_BACKUP_ROOT_ABS=""
BACKUP_GROUP=""
ROLLBACK_SNAP=""
MERGE_CREATED_BACKUP=""
ROLLBACK_CREATED_TOP=""
ROLLBACK_PRE_TOP=""
# v4.0.11 failure naming: the last stage, the named failure, the saved exit
# status and command (set by the EXIT trap), and the pre-run records the
# rollback conclusion is measured against. All read as ${VAR:-} so an
# extracted rollback_on_failure (the fixture) works without them.
INSTALL_STEP="start"
INSTALL_FAIL_NAMED=0
INSTALL_LAST_STATUS=""
INSTALL_LAST_CMD=""
INSTALL_SIGNAL=""
ROLLBACK_SNAP_PENDING=0
ROLLBACK_AUDIT_GAPS=""
ROLLBACK_PRE_MIGRATE=" "
ROLLBACK_PRE_BACKUP_STATE="absent"
ROLLBACK_PRE_BACKUP_TOP=""
KEPT_STAGE_N=0
KEPT_STAGE_PATH=""
KEPT_STAGE_NOTE=""
KEPT_STAGE_LEFTOVER=""
# Migration snapshot captured once as a UNIQUE path; every later migration read
# and the final report use this same variable (FR-1: never reuse a fixed name
# that a pre-existing recovery copy may already own).
MIGRATE_BACKUP_DIR=""

# ============================================
# FR-1 --source offline mode (Phase 2 remainder)
# ============================================
# --source <dir> = fully-TRUSTED local tree. The installer runs (bash/sources)
# engine scripts from it — never point it at an unreviewed checkout.
# Validation runs at arg-parse time, BEFORE probe/download/trap-arm/backup and
# the first bash/source of anything under the tree. On violation: usage error
# (exit 1) with ZERO mutations (nothing has run yet by construction).
resolve_tmpdir() {
    # Fail-closed to /tmp unless TMPDIR is absolute + existing + writable.
    # Trailing slashes are stripped (this host exports a trailing-slash TMPDIR).
    case "${TMPDIR:-}" in
        /*) if [ -d "$TMPDIR" ] && [ -w "$TMPDIR" ]; then
                local _t="${TMPDIR%/}"
                [ -n "$_t" ] || _t="/tmp"
                printf '%s' "$_t"
                return 0
            fi ;;
    esac
    printf '/tmp'
}

# cleanup_source_tree — the SINGLE chokepoint allowed to remove $TAD_SRC.
# User-supplied --source dirs (TAD_SRC_DOWNLOADED=0) are NEVER removed here:
# the EXIT trap and rollback stay inert for them (FR-1b regression-pinned).
# Defense in depth (R2 P1-5): downloaded trees must additionally live under
# the mktemp root (basename tad-update.*, literal prefix) — a corrupted
# TAD_SRC value refuses LOUDLY instead of deleting.
cleanup_source_tree() {
    if [ "${TAD_SRC_DOWNLOADED:-0}" = "1" ] && [ -n "${TAD_SRC:-}" ] && [ -d "${TAD_SRC:-}" ] \
       && [ -n "${TAD_TMP_ROOT:-}" ] && [ -d "${TAD_TMP_ROOT:-}" ]; then
        case "$(basename "$TAD_TMP_ROOT")" in
            tad-update.*)
                if _literal_has_prefix "$TAD_SRC/" "$TAD_TMP_ROOT/"; then
                    rm -rf "$TAD_SRC" # RM-OK:source-chokepoint-downloaded-only
                else
                    log_error "cleanup_source_tree REFUSED: TAD_SRC outside mktemp root: $TAD_SRC"
                fi
                ;;
            *)
                log_error "cleanup_source_tree REFUSED: unexpected tmp root basename: $TAD_TMP_ROOT"
                ;;
        esac
    fi
}

# discard_tmp_root <dir> — guarded removal for mktemp-created pinned/unpinned
# download roots (basename must carry the tad-update. mktemp template).
discard_tmp_root() {
    local _d="${1:-}"
    if [ -n "$_d" ] && [ -d "$_d" ]; then
        case "$(basename "$_d")" in
            tad-update.*) rm -rf "$_d" ;; # RM-OK:pinned-tmp-discard
        esac
    fi
}

# cleanup_installer_temp — EXIT-trap removal of the verified download root's
# parent temp dir (set ONLY by the download paths from mktemp; never user input).
cleanup_installer_temp() {
    local _t="${TAD_TMP_ROOT:-}"
    if [ -n "$_t" ] && [ -d "$_t" ]; then
        case "$(basename "$_t")" in
            tad-update.*) rm -rf "$_t" ;; # RM-OK:installer-tmp-root
        esac
    fi
    # Claude projection temp files that an interrupt (SIGINT/SIGTERM) could leave
    # behind between mktemp and mv. Paths are recorded in globals by the writers;
    # only a regular, non-symlink file with the expected temp name is removed.
    claude_adopt_cleanup_work
    case "${PROC_PRE:-}" in
        */tad-procfp-pre.*) [ ! -f "$PROC_PRE" ] || rm -f -- "$PROC_PRE" ;; # RM-OK:process-fingerprint-interrupt
    esac
    local _ct
    for _ct in "${CLAUDE_MD_TMP:-}" "${CLAUDE_PTR_TMP:-}" "${CLAUDE_AGENT_TMP:-}"; do
        [ -n "$_ct" ] || continue
        case "${_ct##*/}" in
            .tad-claude-md.*|.tad-pointer.*|.tad-agent.*)
                if [ -f "$_ct" ] && [ ! -L "$_ct" ]; then
                    rm -f -- "$_ct" || true # RM-OK:claude-interrupt-temp
                fi ;;
        esac
    done
    return 0
}

# validate_tar_members <archive> — tar-slip gate for BOTH extract paths.
# Rejects pre-extraction (zero outside writes): absolute members, dot-dot
# members, and symlink/hardlink members whose `->` target escapes
# (absolute or dot-dot). See N5 adjudication (evidence appendix) for the
# `->` predicate rationale + residual.
validate_tar_members() {
    local archive="$1"
    local listing
    listing="$(tar -tzf "$archive" 2>/dev/null)" || { log_error "Downloaded payload is not a valid tar archive — refusing to extract"; return 1; }
    if [ -z "$listing" ]; then
        log_error "Archive member listing is empty — refusing to extract"
        return 1
    fi
    local member
    while IFS= read -r member; do
        [ -n "$member" ] || continue
        case "$member" in
            /*) log_error "tar-slip rejected: absolute member: $member"; return 1 ;;
        esac
        case "$member" in
            ..|../*|*/../*|*/..) log_error "tar-slip rejected: dot-dot member: $member"; return 1 ;;
        esac
    done <<< "$listing"
    local vline linktarget
    # NOTE: the verbose listing is captured ONCE with fail-closed error check
    # (a failed/empty second listing must refuse, never skip the loop into
    # a vacuous PASS). BSD + GNU tar both render symlinks as `-> target` and
    # hardlinks as `link to target` — BOTH forms are checked with identical
    # escaping rules. Filenames containing ` -> ` cannot smuggle an outside
    # write: the worst parse yields a relative target (passes) while the
    # member-name loop above still rejects absolute/dot-dot members, and any
    # absolute/dot-dot fragment from a newline-split name rejects fail-closed.
    local vlisting
    vlisting="$(tar -tvzf "$archive" 2>/dev/null)" || { log_error "Downloaded payload verbose listing failed — refusing to extract"; return 1; }
    if [ -z "$vlisting" ]; then
        log_error "Downloaded payload verbose listing is empty — refusing to extract"
        return 1
    fi
    while IFS= read -r vline; do
        case "$vline" in
            *" -> "*)
                linktarget="${vline##* -> }"
                case "$linktarget" in
                    /*) log_error "tar-slip rejected: escaping link target: $vline"; return 1 ;;
                esac
                case "$linktarget" in
                    ..|../*|*/../*|*/..) log_error "tar-slip rejected: escaping link target: $vline"; return 1 ;;
                esac
                ;;
            *"link to "*)
                linktarget="${vline##*link to }"
                case "$linktarget" in
                    /*) log_error "tar-slip rejected: escaping hardlink target: $vline"; return 1 ;;
                esac
                case "$linktarget" in
                    ..|../*|*/../*|*/..) log_error "tar-slip rejected: escaping hardlink target: $vline"; return 1 ;;
                esac
                ;;
        esac
    done <<< "$vlisting"
    return 0
}

# resolve_source_mode — flag/env resolution + full validation. Called once,
# after the pinned-contract block (mutual exclusion needs PINNED verdicts)
# and before probe/download/trap-arm/backup/first-exec.
resolve_source_mode() {
    # TAD_SOURCE_DIR env fills ONLY when the flag is absent (flag wins);
    # env use is logged, never silent.
    if [ -z "$SOURCE_ARG" ] && [ -n "${TAD_SOURCE_DIR:-}" ]; then
        SOURCE_ARG="$TAD_SOURCE_DIR"
        echo "tad.sh: using source tree from TAD_SOURCE_DIR=$TAD_SOURCE_DIR (flag --source absent; flag wins when both are given)" >&2
    fi
    if [ -z "$SOURCE_ARG" ]; then
        return 0
    fi
    if [ -n "${RELEASE_REF:-}" ] || [ -n "${EXPECTED_VERSION:-}" ]; then
        echo "tad.sh: --source is mutually exclusive with --release-ref/--expected-version" >&2
        exit 1
    fi
    if [ -L "$SOURCE_ARG" ]; then
        echo "tad.sh: --source must not be a symlink: $SOURCE_ARG" >&2
        exit 1
    fi
    if [ ! -d "$SOURCE_ARG" ]; then
        echo "tad.sh: --source is not a directory: $SOURCE_ARG" >&2
        exit 1
    fi
    TAD_SOURCE_RESOLVED="$(cd "$SOURCE_ARG" && pwd -P)" || { echo "tad.sh: --source cannot be physically resolved: $SOURCE_ARG" >&2; exit 1; }
    local _s
    for _s in tad.sh .tad .agents; do
        if [ ! -e "$TAD_SOURCE_RESOLVED/$_s" ]; then
            echo "tad.sh: --source tree is missing sentinel '$_s': $TAD_SOURCE_RESOLVED" >&2
            exit 1
        fi
    done
    # version.txt is REQUIRED (R2 P1-3): without it derive_target_version
    # silently falls back to a baked literal while the download paths exit 1
    # on the same condition — fail closed here too.
    if [ ! -f "$TAD_SOURCE_RESOLVED/.tad/version.txt" ]; then
        echo "tad.sh: --source tree is missing '.tad/version.txt': $TAD_SOURCE_RESOLVED" >&2
        exit 1
    fi
    local _target_phys _lsrc _ltgt
    _target_phys="$(pwd -P)" || { echo "tad.sh: cannot resolve target directory" >&2; exit 1; }
    # Case-normalised compare (APFS case-aliases; LC_ALL=C so tr classes are
    # locale-stable — R2 P1-10); residual: exotic Unicode-normalisation
    # aliases are NOT folded — documented, not silent.
    _lsrc="$(printf '%s' "$TAD_SOURCE_RESOLVED" | LC_ALL=C tr '[:upper:]' '[:lower:]')"
    _ltgt="$(printf '%s' "$_target_phys" | LC_ALL=C tr '[:upper:]' '[:lower:]')"
    if [ "$_lsrc" = "$_ltgt" ]; then
        echo "tad.sh: --source == target (post-resolution): $TAD_SOURCE_RESOLVED" >&2
        exit 1
    fi
    # Literal-prefix containment (R2 P1-1/P1-2: messages corrected AND glob
    # injection closed — _literal_has_prefix escapes metachars in paths).
    if _literal_has_prefix "$_lsrc/" "$_ltgt/"; then
        echo "tad.sh: --source is inside target (self-nesting refused): target=$_target_phys source=$TAD_SOURCE_RESOLVED" >&2
        exit 1
    fi
    if _literal_has_prefix "$_ltgt/" "$_lsrc/"; then
        echo "tad.sh: target is inside --source (self-nesting refused): target=$_target_phys source=$TAD_SOURCE_RESOLVED" >&2
        exit 1
    fi
    SOURCE_MODE=1
    TAD_SRC="$TAD_SOURCE_RESOLVED"
    TAD_SRC_DOWNLOADED=0
    derive_target_version "$TAD_SRC"
}

# _literal_has_prefix <haystack> <needle> — 0 iff haystack starts with needle,
# byte-literal (NO glob interpretation: needle's *?[\ are escaped first).
# Rationale (R2 P1-2): `case x in "$var"/*)` treats metachars IN THE PATH
# (/tmp/[a]/x) as patterns — a path can bypass or misfire containment.
# macOS awk is unusable here (CJK equality collapse), so shell + sed-escape.
_literal_has_prefix() {
    local _lhp_s="$1" _lhp_p="$2" _lhp_esc
    _lhp_esc="$(printf '%s' "$_lhp_p" | sed -e 's/[[*?\\]/\\&/g')"
    case "$_lhp_s" in
        $_lhp_esc*) return 0 ;;
        *) return 1 ;;
    esac
}

# assert_under_root <path> — defense-in-depth for rollback removals (R2 P1-5):
# non-empty, not /, literally under $TARGET_ROOT. Callers still keep their
# own guards; this is the second bar, not the first.
assert_under_root() {
    local _aur_t="${TARGET_ROOT:-}" _aur_p="${1:-}"
    [ -n "$_aur_p" ] && [ "$_aur_p" != "/" ] && [ -n "$_aur_t" ] \
        && _literal_has_prefix "$_aur_p/" "$_aur_t/"
}

# Argument parsing — while-loop + shift (supports --key value two-token args).
# --yes/-y skips the interactive confirmation prompt (non-TTY: harness Bash,
# CI, curl|bash). "$@" is set -u-safe even with zero args.
AUTO_YES=0
VERIFY_DENYLIST=0
DOCTOR=0
FORCE=0
PLATFORM=""
# Claude Code projection state (Epic multi-harness-restore, Phase 2). ALL of
# these live at top level: the EXIT trap can reach rollback_claude_projection on
# any platform and the script runs under `set -u`. CLAUDE_PROJECTION is the
# gate: 1 only after resolve_platform picked `claude-code`. Lists are
# space-separated; skill names with whitespace are skipped before they get here.
CLAUDE_PROJECTION=0
CLAUDE_DIR_CREATED=0           # this run created .claude (checked BEFORE mkdir)
CLAUDE_SKILLS_DIR_CREATED=0    # this run created .claude/skills (checked BEFORE mkdir)
CLAUDE_SETTINGS_CREATED=0      # set BEFORE cp of settings.json, so a half-written file is rolled back
CLAUDE_CREATED_LINKS=""        # skill names whose .claude/skills/<name> symlink this run created
CLAUDE_CREATED_PTRS=""         # skill names whose pointer directory this run created
CLAUDE_NEW_COUNT=0             # entries created this run (links + pointer dirs)
CLAUDE_KEPT_LIST=""            # "<name> (<reason>)" items, ";"-separated, entries kept as user-owned
CLAUDE_KEPT_NAMES=" "          # space-delimited bare names of kept entries (for the self-check)
CLAUDE_KEPT_COUNT=0
CLAUDE_SKILLS_SKIPPED=0        # 1 = whole skill projection skipped (parent is a symlink / not a dir)
CLAUDE_SKILLS_SKIP_REASON=""
CLAUDE_HOOKS_STATE=""          # registered | current | kept | skipped
CLAUDE_HOOKS_REASON=""
CLAUDE_MD_STATE=""             # appended | present | skipped | none
CLAUDE_MD_REASON=""
CLAUDE_MD_SNAP_MODE=""         # octal permission bits of CLAUDE.md captured at snapshot time
CLAUDE_MD_TMP=""                # path of the in-flight CLAUDE.md temp file (removed by the EXIT-trap cleanup if interrupted)
CLAUDE_PTR_TMP=""               # path of the in-flight pointer temp file (same purpose)
# Phase 4a-2: sub-agent definitions and platform stickiness (top level for the same reason).
CLAUDE_STICKY=0                # 1 = a run for another platform that only maintains the skill links
CLAUDE_AGENTS_DIR_CREATED=0    # this run created .claude/agents (set BEFORE mkdir)
CLAUDE_CREATED_AGENTS=""       # definition file names this run created in .claude/agents, newline-separated
CLAUDE_AGENT_KEPT_NAMES=""     # space-delimited definition file names kept as they were (for the self-check)
CLAUDE_AGENT_TMP=""            # path of the in-flight definition temp file (removed by the EXIT-trap cleanup if interrupted)
CLAUDE_AGENTS_STATE=""         # done | skipped | "" (not run or nothing to project)
CLAUDE_AGENTS_REASON=""
CLAUDE_AGENTS_NEW=0
CLAUDE_AGENTS_CURRENT=0
CLAUDE_AGENTS_KEPT=0
# Legacy Claude Code install adoption (Phase 4a). Top level for the same reason:
# the EXIT trap can reach rollback_claude_adoption on any platform under set -u.
CLAUDE_ADOPT_ARG=""            # --claude-adopt value as given on the command line
CLAUDE_ADOPT_MODE="apply"      # apply | plan | off | report (report = degraded: classify and report only)
CLAUDE_ADOPT_REASON=""         # why a run was degraded to report-only
CLAUDE_ADOPT_SRC=""            # the source tree (for hook template / source skills)
CLAUDE_ADOPT_WORK=""           # private work directory (plan, listings, result); removed by the EXIT trap
CLAUDE_ADOPT_PLAN=""           # plan.tsv inside the work directory
CLAUDE_ADOPT_DIR=""            # archive directory outside the project (set once the archive is open)
CLAUDE_ADOPT_SET=" "           # skills the install projects (space-delimited)
CLAUDE_ADOPT_SRCNAMES=" "      # directory names under the source .agents/skills (space-delimited)
CLAUDE_ADOPT_KEPT_TOMBS=""     # tombstones the commit step kept, newline-separated
CLAUDE_ADOPT_WF_DONE=0         # a workflow file was vacated by this run
CLAUDE_ADOPT_SETTINGS_DONE=0   # .claude/settings.json was vacated by this run
CLAUDE_ADOPT_MD_DONE=0         # the TAD part of CLAUDE.md was removed by this run
CLAUDE_TOMB_SK=""              # tombstone directory under .claude/skills created by this run
CLAUDE_TOMB_WF=""              # tombstone directory under .claude/workflows created by this run
CLAUDE_TOMB_OUT=""             # result slot of claude_adopt_tomb_dir
CLAUDE_VAC_OK=0                # result slot of claude_adopt_vacate (1 = the entry now sits in its tombstone)
CLAUDE_V_VERDICT=""            # result slots of the claude_adopt_classify_* functions
CLAUDE_V_DETAIL=""
CLAUDE_V_FAILS=""
CLAUDE_V_NFAIL=0
CLAUDE_V_N=""
CLAUDE_ADOPT_LEDGER_ONLY=0     # 1 = the skill proof may not use cmp against the source (ledger only)
CLAUDE_SHA1_TOOL=""            # shasum | sha1sum | openssl; empty = none usable
CLAUDE_SHA1_PROBED=0
CLAUDE_LEDGER=""               # path of the validated provenance ledger; empty = unusable
CLAUDE_LEDGER_CHECKED=0
CLAUDE_LEDGER_WHY=""
CLAUDE_KEPT_MOD=0              # kept directories that are modified legacy copies
CLAUDE_KEPT_NOTSEL=0           # kept directories that are pristine copies of skills this install did not select
CLAUDE_LEGACY_NOTE=""          # CLAUDE-LEGACY-DETECTED line for non-claude platforms, printed with the summary
PACKS=""
RESOLVE_STRATEGY=""
FORK_PACK=""
UNFORK_PACK=""
LIST_PACKS=0
while [ $# -gt 0 ]; do
  case "$1" in
    --yes|-y)  AUTO_YES=1; shift ;;
    --force)   FORCE=1; shift ;;
    --verify-denylist) VERIFY_DENYLIST=1; shift ;;
    --doctor) DOCTOR=1; shift ;;
    --quarantine-pk)
      shift
      _qp_self_dir="$(cd "$(dirname "$0")" && pwd)"
      exec bash "$_qp_self_dir/.tad/hooks/lib/quarantine-framework-pk.sh" "$@"
      ;;
    --platform)
      [ -z "${2:-}" ] && echo "tad.sh: --platform requires a value" >&2 && exit 1
      PLATFORM="$2"; shift 2 ;;
    --packs)
      [ -z "${2:-}" ] && echo "tad.sh: --packs requires a value" >&2 && exit 1
      PACKS="$2"; shift 2 ;;
    --claude-adopt=*) CLAUDE_ADOPT_ARG="${1#--claude-adopt=}"; shift ;;
    --claude-adopt)
      [ -z "${2:-}" ] && echo "tad.sh: --claude-adopt requires a value (apply|plan|off)" >&2 && exit 1
      CLAUDE_ADOPT_ARG="$2"; shift 2 ;;
    --resolve=*) RESOLVE_STRATEGY="${1#--resolve=}"; shift ;;
    --fork-pack)
      [ -z "${2:-}" ] && echo "tad.sh: --fork-pack requires a pack name" >&2 && exit 1
      FORK_PACK="$2"; shift 2 ;;
    --unfork-pack)
      [ -z "${2:-}" ] && echo "tad.sh: --unfork-pack requires a pack name" >&2 && exit 1
      UNFORK_PACK="$2"; shift 2 ;;
    --list-packs) LIST_PACKS=1; shift ;;
    --release-ref)
      [ -z "${2:-}" ] && echo "tad.sh: --release-ref requires a value" >&2 && exit 1
      RELEASE_REF="$2"; shift 2 ;;
    --source)
      [ -z "${2:-}" ] && echo "tad.sh: --source requires a value" >&2 && exit 1
      SOURCE_ARG="$2"; shift 2 ;;
    --source=*)
      [ -z "${1#--source=}" ] && echo "tad.sh: --source requires a value" >&2 && exit 1
      SOURCE_ARG="${1#--source=}"; shift ;;
    --expected-version)
      [ -z "${2:-}" ] && echo "tad.sh: --expected-version requires a value" >&2 && exit 1
      EXPECTED_VERSION="$2"; shift 2 ;;
    --help|-h)
      echo "Usage: tad.sh [--yes|-y] [--force] [--platform <name>] [--packs <list>] [--resolve=MODE] [--claude-adopt=MODE] [--verify-denylist] [--doctor] [--quarantine-pk]"
      echo "       tad.sh --fork-pack <name> | --unfork-pack <name> | --list-packs"
      echo "       tad.sh --release-ref vX.Y.Z --expected-version X.Y.Z [--yes]  (pinned update)"
      echo "       tad.sh --source <dir> [--platform <name>] --yes  (offline install from local tree)"
      echo "  --yes              skip the interactive confirmation prompt"
      echo "  --force            reinstall even if already on the same version"
      echo "  --platform <name>  target platform (codex|opencode|cursor|claude-code). Default: codex"
      echo "  --packs <list>     comma-separated pack names to install (default: all)"
      echo "  --claude-adopt=MODE  with --platform claude-code: archive and replace a legacy Claude Code install"
      echo "                     (apply = default, plan = print the plan and change nothing, off = Phase 2 behaviour)."
      echo "                     TAD_CLAUDE_ADOPT env is equivalent; the flag wins"
      echo "  --resolve=MODE     conflict strategy: local (keep yours), upstream (take new), ask (interactive)"
      echo "                     default: ask, or local with --yes"
      echo "  --fork-pack <name> mark a pack as forked (skipped on future installs)"
      echo "  --unfork-pack <name> unmark a forked pack (follows upstream again)"
      echo "  --list-packs       show all installed packs with sync status"
      echo "  --verify-denylist  (TAD repo only) assert tad.sh's inlined DENY_LIST == derive-sync-set.sh"
      echo "  --quarantine-pk    quarantine legacy framework project-knowledge pollution (opt-in)"
      echo "  --doctor           health check: WARN-only brain-index freshness advisory (always exits 0)"
      echo "  --release-ref/--expected-version  pinned immutable-tag update (must be a matching pair)"
      echo "  --source <dir>     offline source tree (fully-TRUSTED: the installer runs engine scripts"
      echo "                     from it — never point at unreviewed checkouts). Bypasses the network"
      echo "                     download + version probe; TAD_SOURCE_DIR env fills ONLY when the flag is"
      echo "                     absent (flag wins). Mutually exclusive with --release-ref."
      exit 0 ;;
    *) echo "tad.sh: unknown option '$1' (use --help)" >&2; exit 1 ;;
  esac
done

# --claude-adopt / TAD_CLAUDE_ADOPT: validated here, before any mutation. The
# flag wins over the environment. Accepted but inert unless --platform claude-code.
if [ -z "$CLAUDE_ADOPT_ARG" ] && [ -n "${TAD_CLAUDE_ADOPT:-}" ]; then CLAUDE_ADOPT_ARG="$TAD_CLAUDE_ADOPT"; fi
case "$CLAUDE_ADOPT_ARG" in
    ""|apply) CLAUDE_ADOPT_MODE="apply" ;;
    plan) CLAUDE_ADOPT_MODE="plan" ;;
    off) CLAUDE_ADOPT_MODE="off" ;;
    *) echo "tad.sh: --claude-adopt must be apply, plan or off (got: $CLAUDE_ADOPT_ARG)" >&2; exit 1 ;;
esac

# ============================================
# Pinned release contract validation (FR-2)
# ============================================
# --release-ref and --expected-version must be a matching pair: the ref is the
# immutable GitHub tag archive selector, the expected version is the strict
# SemVer that the downloaded source's .tad/version.txt MUST equal. Neither may
# appear alone. Strict syntax only — no version-prefix or ref-prefix guessing.
# Pinned mode never calls probe_remote_version; the mutable-main target is
# deliberately not consumed (a main that advertises a different version must
# not leak into the decision).
PINNED_MODE=0
if [ -n "${RELEASE_REF:-}" ] || [ -n "${EXPECTED_VERSION:-}" ]; then
    if [ -z "${RELEASE_REF:-}" ] || [ -z "${EXPECTED_VERSION:-}" ]; then
        echo "tad.sh: --release-ref and --expected-version must be provided as a matching pair" >&2
        exit 1
    fi
    case "$RELEASE_REF" in
        v[0-9]*.[0-9]*.[0-9]*)
            if [[ ! "$RELEASE_REF" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
                echo "tad.sh: --release-ref must be strict vMAJOR.MINOR.PATCH (got: $RELEASE_REF)" >&2
                exit 1
            fi ;;
        *) echo "tad.sh: --release-ref must be strict vMAJOR.MINOR.PATCH (got: $RELEASE_REF)" >&2; exit 1 ;;
    esac
    case "$EXPECTED_VERSION" in
        [0-9]*.[0-9]*.[0-9]*)
            if [[ ! "$EXPECTED_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
                echo "tad.sh: --expected-version must be strict MAJOR.MINOR.PATCH (got: $EXPECTED_VERSION)" >&2
                exit 1
            fi ;;
        *) echo "tad.sh: --expected-version must be strict MAJOR.MINOR.PATCH (got: $EXPECTED_VERSION)" >&2; exit 1 ;;
    esac
    if [ "v${EXPECTED_VERSION}" != "$RELEASE_REF" ]; then
        echo "tad.sh: --release-ref and --expected-version mismatch (v${EXPECTED_VERSION} != $RELEASE_REF)" >&2
        exit 1
    fi
    PINNED_MODE=1
fi

# Validate --resolve parameter
if [ -n "$RESOLVE_STRATEGY" ]; then
    case "$RESOLVE_STRATEGY" in
        local|upstream|ask) ;;
        *) echo "tad.sh: --resolve must be local, upstream, or ask" >&2; exit 1 ;;
    esac
fi

# FR-1 --source resolution: flag/env + full trust validation, at arg-parse
# time — BEFORE probe, download, trap-arm side effects, backup, and the first
# bash/source of anything under the tree. Usage-error exits here leave ZERO
# mutations (nothing has run yet by construction).
resolve_source_mode

# ============================================
# Logging Functions
# ============================================
log_info() {
    echo -e "${BLUE}ℹ ${NC}$1"
}

log_success() {
    echo -e "${GREEN}✓ ${NC}$1"
}

log_warn() {
    echo -e "${YELLOW}⚠ ${NC}$1"
}

log_error() {
    echo -e "${RED}✗ ${NC}$1"
}

# ============================================
# Phase 1: Environment Validation
# ============================================
validate_environment() {
    log_info "Validating environment..."

    # Check bash version
    if [[ "${BASH_VERSION%%.*}" -lt 4 ]]; then
        log_warn "Bash 4+ recommended, current: $BASH_VERSION"
    fi

    # Check required tools
    for cmd in grep sed curl tar; do
        if ! command -v "$cmd" &> /dev/null; then
            log_error "Required command not found: $cmd"
            exit 1
        fi
    done

    log_success "Environment validated"
}

# ============================================
# Phase 2: Backup Existing Config
# ============================================
# resolve_backup_root — resolve + validate the backup root (C1). Result in
# the global TAD_BACKUP_ROOT_ABS (physical path). The root defaults to
# $HOME/.tad-backups (built from $HOME — a literal "~" carried as data never
# expands, shell-portability 2026-08-06) and TAD_BACKUP_ROOT may override it.
# Refuses (return 1, caller aborts BEFORE any project mutation): a relative
# root, an uncreatable root, or a root that is the target root or inside it.
# "Target root" here is the cwd at backup time, as a physical path:
# backup_existing works cwd-relative, and $TARGET_ROOT is still empty at
# backup time (it is first set by take_rollback_snapshot, AFTER the backup —
# SUPPLEMENT-1 N2). The physical (symlink-resolved) landing point is judged
# BEFORE any mkdir/chmod effect, so an inside-target refusal — including via
# a symlink alias onto an existing directory — leaves zero trace (NFR1).
resolve_backup_root() {
    local _root="${TAD_BACKUP_ROOT:-$HOME/.tad-backups}"
    case "$_root" in
        /*) ;;
        *) log_error "TAD_BACKUP_ROOT must be an absolute path: '$_root'"; return 1 ;;
    esac
    local _tgt
    _tgt="$(pwd -P)" || { log_error "resolve_backup_root: cannot resolve target root"; return 1; }
    # Fast-path refusal on the raw strings (no filesystem write has happened
    # yet, so the common inside-target mistake leaves zero trace).
    if [ "$_root" = "$_tgt" ] || _literal_has_prefix "$_root/" "$_tgt/"; then
        log_error "backup root must not be the target root or inside it: $_root (target: $_tgt)"
        return 1
    fi
    # Physical resolution BEFORE any mkdir/chmod effect (Gate 3 SAFETY
    # F-S1): an existing root is resolved read-only; a not-yet-existing root
    # is resolved through its nearest existing ancestor (read-only), so the
    # physical landing point is fully judged before anything is created or
    # re-permissioned. The mkdir + chmod 700 below therefore only ever run
    # on a root that has already passed the refusal check: a root this call
    # creates, or a legitimate existing root outside the target (whose
    # tightening to 700 is C1 behaviour, applied only after the check).
    local _abs _rest _probe
    if [ -d "$_root" ]; then
        _abs="$(cd "$_root" && pwd -P)" || { log_error "cannot resolve backup root: $_root"; return 1; }
    elif [ -e "$_root" ] || [ -L "$_root" ]; then
        log_error "backup root exists but is not a directory: $_root"
        return 1
    else
        _rest=""
        _probe="$_root"
        while [ ! -d "$_probe" ]; do
            _rest="/$(basename "$_probe")$_rest"
            _probe="$(dirname "$_probe")"
        done
        _abs="$(cd "$_probe" && pwd -P)" || { log_error "cannot resolve backup root: $_root"; return 1; }
        [ "$_abs" = "/" ] && _abs=""
        _abs="$_abs$_rest"
    fi
    if [ -z "$_abs" ] || [ "$_abs" = "/" ]; then
        log_error "unsafe backup root: '$_abs'"
        return 1
    fi
    # Authoritative physical check (catches symlink aliases the raw-string
    # fast path cannot see) — still before any filesystem effect.
    if [ "$_abs" = "$_tgt" ] || _literal_has_prefix "$_abs/" "$_tgt/"; then
        log_error "backup root must not be the target root or inside it: $_abs (target: $_tgt)"
        return 1
    fi
    mkdir -p "$_root" || { log_error "cannot create backup root: $_root"; return 1; }
    chmod 700 "$_root" || { log_error "cannot chmod 700 backup root: $_root"; return 1; }
    TAD_BACKUP_ROOT_ABS="$_abs"
    return 0
}

# repo_group_key <target_root_physical> — compute the per-repo backup group
# key into the global BACKUP_GROUP (C2). The target basename is sanitized to
# [A-Za-z0-9._-]; a basename holding any non-ASCII byte (a CJK name) instead
# keeps its readable UTF-8 text: <slug>-<hash8 of the target path>, and the
# legacy all-underscore group of that project (if complete and owned by this
# path) is recorded in BACKUP_GROUP_LEGACY for a read-only notice. If the
# plain group already belongs to a DIFFERENT target
# root (same basename, another repo), the key gains a cksum suffix of the
# target path. Only COMPLETE backups speak for their group (SUPPLEMENT-1
# N5): origin.txt is read only next to a manifest.txt; a group with no
# readable origin is treated as this repo's own. This function also creates
# + permissions the group dir (N5: component-owned, AC3's 700 is claimed
# here for the group and in resolve_backup_root for the root).
repo_group_key() {
    local _tgt="$1"
    local _base _key _gdir _f _origin _slug _lkey _lg
    BACKUP_GROUP_LEGACY=""
    _base="$(basename "$_tgt")"
    _key="$(printf '%s' "$_base" | LC_ALL=C tr -c 'A-Za-z0-9._-' '_')"
    [ -n "$_key" ] || _key="repo"
    # Non-ASCII basename (any byte >= 0x80; tr -d is portable, a grep byte
    # class is not on BSD): readable slug + path hash, never the lossy key.
    if [ "$(printf '%s' "$_base" | LC_ALL=C tr -d '\200-\377')" != "$_base" ]; then
        _lkey="$_key"
        _slug="$(printf '%s' "$_base" | LC_ALL=C tr '\000-\037\177' '_')"
        case "$_slug" in .*|-*) _slug="_${_slug#?}" ;; esac
        if [ "$(printf '%s' "$_slug" | wc -c | tr -d ' ')" -gt 64 ] || ! { printf '%s' "$_slug" | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1; }; then
            _slug="$(printf '%s' "$_lkey" | LC_ALL=C tr -s '_' | sed 's/^_//;s/_$//')"
            [ -n "$_slug" ] || _slug="project"
        fi
        _key="${_slug}-$(printf '%08x' "$(printf '%s' "$_tgt" | cksum | cut -d' ' -f1)")"
        # Legacy group (read-only): today's lossy key, plain or with its
        # collision cksum suffix, complete and owned by this very path.
        for _lg in "$TAD_BACKUP_ROOT_ABS/$_lkey" "$TAD_BACKUP_ROOT_ABS/$_lkey-$(printf '%s' "$_tgt" | cksum | cut -d' ' -f1 | cut -c1-8)"; do
            for _f in "$_lg"/*/origin.txt; do
                [ -f "$_f" ] || continue
                [ -f "$(dirname "$_f")/manifest.txt" ] || continue
                _origin="$(cat "$_f" 2>/dev/null || true)"
                if [ "$_origin" = "$_tgt" ]; then BACKUP_GROUP_LEGACY="$_lg"; break; fi
            done
            [ -z "$BACKUP_GROUP_LEGACY" ] || break
        done
    fi
    _gdir="$TAD_BACKUP_ROOT_ABS/$_key"
    if [ -d "$_gdir" ]; then
        for _f in "$_gdir"/*/origin.txt; do
            [ -f "$_f" ] || continue
            [ -f "$(dirname "$_f")/manifest.txt" ] || continue
            _origin="$(cat "$_f" 2>/dev/null || true)"
            if [ -n "$_origin" ] && [ "$_origin" != "$_tgt" ]; then
                _key="${_key}-$(printf '%s' "$_tgt" | cksum | cut -d' ' -f1 | cut -c1-8)"
                break
            fi
        done
    fi
    BACKUP_GROUP="$_key"
    _gdir="$TAD_BACKUP_ROOT_ABS/$BACKUP_GROUP"
    mkdir -p "$_gdir" || { log_error "cannot create backup group dir: $_gdir"; return 1; }
    chmod 700 "$_gdir" || { log_error "cannot chmod 700 backup group dir: $_gdir"; return 1; }
    return 0
}

# prune_backups <group_dir> <just_written_backup> — retention (C4, FR-4):
# after a backup completes, trim its group to the newest 2 COMPLETE backups
# plus the newest complete backup whose version= differs from the newest
# backup's version= (the last pre-version-change backup, max 3 survivors), so
# same-version --force reruns cannot prune the only pre-upgrade backup.
# A dir counts as a backup only under the strict timestamp name pattern; a
# pattern dir WITHOUT manifest.txt is an interrupted run's residue (the
# manifest is written last) — removed first, never counted. Deletion victims
# are exactly: this group + name pattern + outside the keep set (REQ-2).
# Sort key is (timestamp, NUMERIC suffix) — a plain byte sort orders .10
# before .2 and would prune a newer backup (SUPPLEMENT-1 N1). A deletion
# failure warns and continues: pruning NEVER fails the backup (FR-4).
prune_backups() {
    local _gdir="$1" _new="$2"
    [ -d "$_gdir" ] || return 0
    local _path _name _ts _sfx _line _v _complete=""
    local _pp _gp="" _vname _hd _hid _hit _hn _hok _hproj
    for _path in "$_gdir"/*; do
        [ -d "$_path" ] || continue
        _name="$(basename "$_path")"
        printf '%s' "$_name" | grep -Eq '^[0-9]{8}_[0-9]{6}(\.[0-9]+)?$' || continue
        if [ ! -f "$_path/manifest.txt" ]; then
            if [ "$(dirname "$_path")" = "$_gdir" ]; then
                if rm -rf "$_path"; then # RM-OK:tad-backup-retention-residue
                    log_info "Pruned incomplete backup residue: $_path"
                else
                    log_warn "prune: could not remove incomplete backup residue (left in place): $_path"
                fi
            fi
            continue
        fi
        _ts="${_name%%.*}"
        case "$_name" in
            *.*) _sfx="${_name##*.}" ;;
            *) _sfx="0" ;;
        esac
        case "$_sfx" in ''|*[!0-9]*) _sfx="0" ;; esac
        # 3rd field: the backup's version= (spaces/tabs stripped; empty -> "-").
        _v="$(sed -n 's/^version=//p' "$_path/manifest.txt" | tail -1 | tr -d ' \t')"
        [ -n "$_v" ] || _v="-"
        _line="$(printf '%s %012d %s %s' "$_ts" "$_sfx" "$_v" "$_path")"
        _complete="${_complete}${_line}
"
    done
    local _sorted="" _victim _keep1="" _keep2="" _keep3="" _vn="" _vl=""
    _sorted="$(printf '%s' "$_complete" | LC_ALL=C sort)"
    # Keep set = the newest 2 by (timestamp, numeric suffix) plus the version-
    # change keep below. Belt (N1): if
    # the just-written backup is not among them (its name cannot be made
    # oldest by construction anymore, but a backwards clock jump still
    # could), it takes the second keep slot — the count invariant holds and
    # the newest backup is never a victim.
    while IFS= read -r _line; do
        [ -n "$_line" ] || continue
        _keep1="$_keep2"
        _keep2="$(printf '%s' "$_line" | cut -d' ' -f4-)"
        _vn="$(printf '%s' "$_line" | cut -d' ' -f3)"
    done <<< "$_sorted"
    if [ "$_new" != "$_keep1" ] && [ "$_new" != "$_keep2" ] \
       && printf '%s\n' "$_sorted" | cut -d' ' -f4- | grep -Fxq -e "$_new"; then
        _keep1="$_new"
    fi
    # Third keep: walk newest -> oldest for the first backup whose version
    # differs from the newest backup's (_vn). Equal versions everywhere
    # (e.g. empty manifests) leave _keep3 empty: keep 2, as before.
    while IFS= read -r _line; do
        [ -n "$_line" ] || continue
        _vl="$(printf '%s' "$_line" | cut -d' ' -f3)"
        if [ "$_vl" != "$_vn" ]; then
            _keep3="$(printf '%s' "$_line" | cut -d' ' -f4-)"
            break
        fi
    done <<< "$(printf '%s\n' "$_sorted" | LC_ALL=C sort -r)"
    while IFS= read -r _line; do
        [ -n "$_line" ] || continue
        _victim="$(printf '%s' "$_line" | cut -d' ' -f4-)"
        if [ "$_victim" = "$_keep1" ] || [ "$_victim" = "$_keep2" ] || { [ -n "$_keep3" ] && [ "$_victim" = "$_keep3" ]; }; then
            continue
        fi
        if [ "$(dirname "$_victim")" != "$_gdir" ]; then
            log_warn "prune: refusing out-of-group path: $_victim"
            continue
        fi
        # Phase 3 (D7 c): a retention victim is HELD, never deleted. The holding area sits in this group
        # as holding/h<time>[.n]/payload/<victim>; only a listed yes clears it (tad-backups.sh). Every
        # step follows the anchor rule (handoff 4.7): the base is resolved once here, each dir is made
        # one level under a dir whose physical path equals the expected string before anything goes in
        # or comes out of it. This block uses no function of this file (fixtures extract prune_backups).
        if [ -z "$_gp" ]; then
            _pp="$(cd "$(dirname "$_gdir")" 2>/dev/null && pwd -P)" || _pp=""
            _gp="$_pp/$(basename "$_gdir")"
            if [ -z "$_pp" ] || [ "$_gp" != "$(cd "$_gdir" 2>/dev/null && pwd -P)" ]; then _gp="!"; fi
        fi
        _vname="$(basename "$_victim")"
        if [ "$_gp" = "!" ]; then
            log_warn "prune: backup group path does not resolve to itself; old backup left in place: $_victim"
            continue
        fi
        _hd="$_gp/holding"
        if [ ! -e "$_hd" ] && [ ! -L "$_hd" ]; then
            if mkdir "$_hd" 2>/dev/null; then
                chmod 700 "$_hd" 2>/dev/null || true
                if [ "$(cd "$_hd" 2>/dev/null && pwd -P)" = "$_hd" ] && [ ! -e "$_hd/.tad-holding" ] && [ ! -L "$_hd/.tad-holding" ]; then
                    printf '%s\n' "$(pwd -P)" > "$_hd/.tad-holding" || true
                fi
            fi
        fi
        if [ ! -d "$_hd" ] || [ "$(cd "$_hd" 2>/dev/null && pwd -P)" != "$_hd" ]; then
            log_warn "prune: holding area is not a real directory; old backup left in place: $_victim"
            continue
        fi
        _hid="h$(date +%Y%m%d-%H%M%S)"; _hit="$_hid"; _hn=0; _hok=0
        while [ "$_hn" -le 99 ]; do
            if mkdir "$_hd/$_hit" 2>/dev/null; then _hok=1; break; fi
            _hn=$((_hn + 1)); _hit="$_hid.$_hn"
        done
        if [ "$_hok" != "1" ] || [ "$(cd "$_hd/$_hit" 2>/dev/null && pwd -P)" != "$_hd/$_hit" ]; then
            log_warn "prune: could not create a holding item; old backup left in place: $_victim"
            continue
        fi
        chmod 700 "$_hd/$_hit" 2>/dev/null || true
        _hproj="$(pwd -P)"
        printf 'kind\tbackup\norigin\t%s\nproject\t%s\nheld\t%s\n' "$_victim" "$_hproj" "$(date +%Y-%m-%d)" > "$_hd/$_hit/item.tsv" || true
        if mkdir "$_hd/$_hit/payload" 2>/dev/null && [ "$(cd "$_hd/$_hit/payload" 2>/dev/null && pwd -P)" = "$_hd/$_hit/payload" ] \
           && mv "$_gp/$_vname" "$_hd/$_hit/payload/$_vname"; then
            log_info "Held old backup in $_hd/$_hit (retention: latest 2 + last pre-version-change backup per repo; deleted only with your yes): $_victim"
        else
            log_warn "prune: could not hold old backup (left in place): $_victim"
        fi
    done <<< "$_sorted"
    return 0
}

# alloc_backup_dir <group_dir> — create and print a new backup dir name
# <group>/<YYYYmmdd_HHMMSS>[.<n>] (FR-5). The suffix is max(existing)+1 for this
# timestamp, NOT the first free slot: retention may have freed the base name, and
# reusing it would stamp the NEWEST backup with the OLDEST name — inverting the
# (timestamp, suffix) order prune sorts by (found by the grokbox retention run: 4
# same-second runs left 3 backups, the newest wearing the base name). Used by
# backup_existing and by the reduction after a successful run (D6).
alloc_backup_dir() {
    local _gdir="$1"
    local _base="$_gdir/$(date +%Y%m%d_%H%M%S)"
    local _bdir="$_base" _n _sib _sfx _max=-1
    [ -e "$_base" ] && _max=0
    for _sib in "$_base".*; do
        [ -e "$_sib" ] || continue
        _sfx="${_sib##*.}"
        case "$_sfx" in ''|*[!0-9]*) continue ;; esac
        if [ "$_sfx" -gt "$_max" ]; then _max="$_sfx"; fi
    done
    if [ "$_max" -ge 0 ]; then
        _n=$((_max + 1))
        _bdir="${_base}.$_n"
        while [ -e "$_bdir" ]; do
            _n=$((_n + 1))
            _bdir="${_base}.$_n"
        done
    fi
    mkdir -p "$_bdir" || return 1
    printf '%s' "$_bdir"
}

backup_existing() {
    if [ ! -d ".tad" ]; then
        return 0
    fi
    # Validate the destination BEFORE any project mutation (NFR1): a bad
    # root refuses here and the run aborts with the project untouched.
    resolve_backup_root || return 1
    local _tgt
    _tgt="$(pwd -P)" || { log_error "cannot resolve target root for backup"; return 1; }
    repo_group_key "$_tgt" || return 1
    if [ -n "${BACKUP_GROUP_LEGACY:-}" ]; then
        log_info "Older backups of this project (from before 4.0.5) are in $BACKUP_GROUP_LEGACY; this update moves its complete backups into the holding area of this project's backups (deleted only with your yes); its claude-adopt/ archive stays where it is."
    fi
    # D16 (c): backups and the holding area hold CLAUDE.md and settings bytes; say so once when the root sits in a git work tree.
    if command -v git >/dev/null 2>&1 && git -C "$TAD_BACKUP_ROOT_ABS" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        log_warn "the backup root $TAD_BACKUP_ROOT_ABS is inside a git work tree: backups and the holding area there hold CLAUDE.md and settings file bytes; keep them out of any commit"
    fi
    local _gdir="$TAD_BACKUP_ROOT_ABS/$BACKUP_GROUP"
    # Unique destination (FR-5): same-second reruns must never overwrite or nest
    # into an existing backup; the one allocator is alloc_backup_dir.
    local _bdir
    _bdir="$(alloc_backup_dir "$_gdir")" || { log_error "cannot allocate a backup dir under: $_gdir"; return 1; }
    mkdir -p "$_bdir/.tad" || { log_error "cannot create backup dir: $_bdir"; return 1; }

    log_info "Backing up existing .tad/ framework surface and every surface root (reduced to the files this run changes or removes once it succeeds; the final backup path is printed in the report)"

    # The copy set IS the installer's deny-list derivation (D-1): backup set
    # == installer write set BY CONSTRUCTION — no second list lives here.
    # One enumeration feeds both the copy and the manifest, so the two can
    # never disagree. Data surfaces are excluded by the derivation itself;
    # the exclusion side is the load-bearing one (principles 2026-06-01).
    local _entries="" _e
    while IFS= read -r _e; do
        [ -n "$_e" ] || continue
        # Redundant defense (§4.1): a backup-shaped entry is never copied,
        # whatever the derivation says.
        case "$_e" in .tad.backup.*|.tad-migrate-backup.*) continue ;; esac
        if [ "$_e" = "$TAD_REGISTRY_ONLY" ]; then
            # Registry-only special case (SUPPLEMENT-1 S2.1): copy ONLY the
            # registry file, never the pack tree — mirrors copy_framework_files.
            if [ -f ".tad/$TAD_REGISTRY_ONLY/$TAD_REGISTRY_FILE" ]; then
                mkdir -p "$_bdir/.tad/$TAD_REGISTRY_ONLY" || return 1
                cp ".tad/$TAD_REGISTRY_ONLY/$TAD_REGISTRY_FILE" \
                   "$_bdir/.tad/$TAD_REGISTRY_ONLY/$TAD_REGISTRY_FILE" || return 1
                _entries="${_entries}${TAD_REGISTRY_ONLY}/${TAD_REGISTRY_FILE}
"
            fi
        elif [ -d ".tad/$_e" ]; then
            # Uppercase -R: on BSD/macOS, lowercase -r dereferences a
            # dangling symlink and fails under set -e. -R preserves the
            # link and succeeds. A failed backup MUST abort (return 1)
            # before any project mutation.
            cp -R ".tad/$_e" "$_bdir/.tad/$_e" || return 1
            _entries="${_entries}${_e}
"
        fi
    done <<< "$(derive_framework_dirs ".")"
    while IFS= read -r _e; do
        [ -n "$_e" ] || continue
        case "$_e" in .tad.backup.*|.tad-migrate-backup.*) continue ;; esac
        cp ".tad/$_e" "$_bdir/.tad/$_e" || return 1
        _entries="${_entries}${_e}
"
    done <<< "$(derive_framework_top_files ".")"

    # D6 (1): every existing surface root outside .tad/ gets a pre-image here, before
    # manifest.txt, so this one full backup holds the pre-image of every path
    # changes.tsv can list. Links stay links (-R, destination absent). A copy failure
    # aborts before any mutation, as the .tad copy above. manifest.txt entry lines stay
    # the .tad derivation only: rollback reads them as <backup>/.tad/<entry>.
    local _sr
    for _sr in $TAD_SURFACE_ROOTS; do
        if [ -e "$_sr" ] || [ -L "$_sr" ]; then
            mkdir -p "$_bdir/$(dirname "$_sr")" || { log_error "backup: cannot copy $_sr: nothing was changed; fix its permissions and run the update again"; return 1; }
            cp -R "$_sr" "$_bdir/$_sr" || { log_error "backup: cannot copy $_sr: nothing was changed; fix its permissions and run the update again"; return 1; }
        fi
    done

    # pre-top.txt (SUPPLEMENT-1 S3.1): the FULL top-level enumeration of
    # .tad at backup time — including entries no derivation can see
    # (dangling symlinks, FIFOs). It is the existence proof rollback's
    # created-entry sweep judges by (S3.4).
    ls -A ".tad" | LC_ALL=C sort > "$_bdir/pre-top.txt" || return 1
    # pre-tree.txt (R2): the FULL .tad tree enumeration at backup time —
    # every entry at every depth (dirs, files, symlink bodies, dotfiles),
    # relative paths, LC_ALL=C sorted. pre-top.txt proves top-level
    # existence only; nested run-created entries inside pre-existing dirs
    # are invisible to it, so rollback's created-entry sweep judges by
    # pre-tree.txt (see rollback_on_failure step 1b).
    ( cd ".tad" && find . -mindepth 1 | sed 's|^\./||' | LC_ALL=C sort ) > "$_bdir/pre-tree.txt" || return 1
    printf '%s\n' "$_tgt" > "$_bdir/origin.txt" || return 1
    # manifest.txt is written LAST: its presence is the completeness marker
    # read by retention (C4), the rollback gate (C5), and the restore set
    # (C6). Entry lines are the derivation entries, LC_ALL=C sorted, with
    # the registry-only component as its registry path (S2.2); the final
    # line is version=<.tad/version.txt content>.
    local _ver=""
    if [ -f ".tad/version.txt" ]; then
        _ver="$(tr -d '[:space:]' < ".tad/version.txt")"
    fi
    { printf '%s' "$_entries" | LC_ALL=C sort
      printf 'version=%s\n' "$_ver"
    } > "$_bdir/manifest.txt" || return 1

    BACKUP_PATH="$_bdir"
    log_success "Backup complete (data surfaces excluded; surface roots included)"
    prune_backups "$_gdir" "$_bdir"
    # FR8: legacy in-root backups from older versions are history — one
    # notice line, zero reads/writes (D-5: nothing reads them automatically).
    local _legacy
    for _legacy in .tad.backup.*; do
        [ -e "$_legacy" ] || continue
        log_info "Note: legacy backup '$_legacy' in the project root is left untouched; new backups live under $TAD_BACKUP_ROOT_ABS"
        break
    done
    return 0
}

# surface_roots — the TAD areas: one root path per line (the .tad framework dirs, the .tad top files, then every
# TAD_SURFACE_ROOTS entry). surface_snapshot walks exactly these, and the update report reads the same list to tell
# TAD's areas from the project's own files; there is no second list.
surface_roots() {
    local _d _f
    while IFS= read -r _d; do
        [ -n "$_d" ] || continue
        if [ "$_d" = "$TAD_REGISTRY_ONLY" ]; then
            printf '%s\n' ".tad/$_d/$TAD_REGISTRY_FILE"
        else
            printf '%s\n' ".tad/$_d"
        fi
    done <<< "$(derive_framework_dirs ".")"
    while IFS= read -r _f; do
        [ -n "$_f" ] || continue
        printf '%s\n' ".tad/$_f"
    done <<< "$(derive_framework_top_files ".")"
    for _f in $TAD_SURFACE_ROOTS; do
        printf '%s\n' "$_f"
    done
}

# surface_snapshot — print "<path><TAB><sig>" for every file or link of the
# installer's write surface (the framework dirs/files the backup derivation
# names, plus the platform projection roots), LC_ALL=C sorted. Used twice per
# run (before the first mutation, after success) to build changes.tsv.
# sig: link -> L:<link text>; regular file <= 1 MiB -> F:<cksum>:<size>;
# larger -> S:<size> (no content read); listed but unreadable -> U:unreadable.
# No row is dropped. Paths holding a newline or TAB are excluded in the find
# predicate itself (-path matches the whole path), before any batching.
surface_snapshot() {
    local _nl _tab _tmp _r _d _f _p _sz
    _nl=$'\n'
    _tab=$'\t'
    _tmp="$(mktemp -d "${TMPDIR:-/tmp}/tad-surface.XXXXXX")" || return 1
    surface_roots > "$_tmp/roots"
    : > "$_tmp/links"; : > "$_tmp/small"; : > "$_tmp/bigl"; : > "$_tmp/allf"
    while IFS= read -r _r; do
        [ -n "$_r" ] || continue
        if [ ! -e "$_r" ] && [ ! -L "$_r" ]; then continue; fi
        find "$_r" -type l ! -path "*${_nl}*" ! -path "*${_tab}*" >> "$_tmp/links" 2>/dev/null || true
        find "$_r" -type f ! -path "*${_nl}*" ! -path "*${_tab}*" >> "$_tmp/allf" 2>/dev/null || true
        find "$_r" -type f ! -size +2048 ! -path "*${_nl}*" ! -path "*${_tab}*" -exec cksum {} + >> "$_tmp/small" 2>/dev/null || true
        find "$_r" -type f -size +2048 ! -path "*${_nl}*" ! -path "*${_tab}*" >> "$_tmp/bigl" 2>/dev/null || true
    done < "$_tmp/roots"
    {
        while IFS= read -r _p; do
            [ -n "$_p" ] || continue
            printf '%s\tL:%s\n' "$_p" "$(readlink "$_p" 2>/dev/null | LC_ALL=C tr '\n\t' '??')"
        done < "$_tmp/links"
        LC_ALL=C sed -e "s/^\([0-9][0-9]*\) \([0-9][0-9]*\) \(.*\)\$/\3${_tab}F:\1:\2/" "$_tmp/small"
        while IFS= read -r _p; do
            [ -n "$_p" ] || continue
            _sz="$({ wc -c < "$_p"; } 2>/dev/null | tr -d ' ')"
            [ -n "$_sz" ] || continue
            printf '%s\tS:%s\n' "$_p" "$_sz"
        done < "$_tmp/bigl"
    } > "$_tmp/rows"
    LC_ALL=C sort "$_tmp/allf" > "$_tmp/allf.s"
    cut -f1 "$_tmp/rows" | LC_ALL=C sort > "$_tmp/have.s"
    LC_ALL=C comm -23 "$_tmp/allf.s" "$_tmp/have.s" > "$_tmp/unread"
    while IFS= read -r _p; do
        [ -n "$_p" ] || continue
        printf '%s\tU:unreadable\n' "$_p" >> "$_tmp/rows"
    done < "$_tmp/unread"
    LC_ALL=C sort "$_tmp/rows"
    rm -rf -- "$_tmp" # RM-OK:surface-snapshot-tmp
    return 0
}

# sig_diff_rows <pre.tsv> <post.tsv> — print "added|changed|removed<TAB>path" rows for
# two "<path><TAB><sig>" listings (each kind sorted). Path sets are cut per column
# and sorted LC_ALL=C separately. Shared by the change list and the process-file check.
sig_diff_rows() {
    local _pre="$1" _post="$2" _tab _tmp
    _tab=$'\t'
    _tmp="$(mktemp -d "${TMPDIR:-/tmp}/tad-sigdiff.XXXXXX")" || return 1
    LC_ALL=C sort "$_pre" > "$_tmp/pre.s"
    LC_ALL=C sort "$_post" > "$_tmp/post.s"
    cut -f1 "$_tmp/pre.s" | LC_ALL=C sort > "$_tmp/pre.p"
    cut -f1 "$_tmp/post.s" | LC_ALL=C sort > "$_tmp/post.p"
    LC_ALL=C comm -23 "$_tmp/pre.p" "$_tmp/post.p" > "$_tmp/removed.p"
    LC_ALL=C comm -13 "$_tmp/pre.p" "$_tmp/post.p" > "$_tmp/added.p"
    LC_ALL=C comm -12 "$_tmp/pre.p" "$_tmp/post.p" > "$_tmp/common.p"
    # comm -3 indents column-2 lines with one TAB: strip it before cutting.
    LC_ALL=C comm -3 "$_tmp/pre.s" "$_tmp/post.s" | LC_ALL=C sed "s/^${_tab}//" | cut -f1 | LC_ALL=C sort -u > "$_tmp/diff.p"
    LC_ALL=C comm -12 "$_tmp/diff.p" "$_tmp/common.p" > "$_tmp/changed.p"
    LC_ALL=C sed "s/^/added${_tab}/" "$_tmp/added.p"
    LC_ALL=C sed "s/^/changed${_tab}/" "$_tmp/changed.p"
    LC_ALL=C sed "s/^/removed${_tab}/" "$_tmp/removed.p"
    rm -rf -- "$_tmp" # RM-OK:sig-diff-tmp
    return 0
}

# write_changes_tsv — after a successful run, diff the pre-run snapshot kept in
# the backup dir (pre-surface.tsv) against a fresh one and write changes.tsv
# next to it: header "kind<TAB>path", then added / changed / removed rows (each
# kind sorted). D6 (2): built in a temp file in the backup dir and moved into place,
# so changes.tsv is present only when complete (header-only = a real zero-change run).
write_changes_tsv() {
    local _pre _out _tmp
    [ -n "${BACKUP_PATH_ABS:-}" ] || return 0
    _pre="$BACKUP_PATH_ABS/pre-surface.tsv"
    _out="$BACKUP_PATH_ABS/changes.tsv"
    [ -f "$_pre" ] || return 0
    _tmp="$(mktemp -d "${TMPDIR:-/tmp}/tad-changes.XXXXXX")" || return 1
    if ! surface_snapshot > "$_tmp/post.tsv"; then
        rm -rf -- "$_tmp" # RM-OK:changes-tsv-tmp-1
        return 1
    fi
    {
        printf 'kind\tpath\n'
        sig_diff_rows "$_pre" "$_tmp/post.tsv"
    } > "$_out.tmp" || { rm -rf -- "$_tmp"; return 1; } # RM-OK:changes-tsv-tmp-2
    rm -rf -- "$_tmp" # RM-OK:changes-tsv-tmp-3
    mv -f "$_out.tmp" "$_out" || return 1
    return 0
}

# ============================================
# Update flow (Phase 1): process-file check, changed-only backup, report
# ============================================
# project_fingerprint — Phase 3 D12. Print "<path><TAB><sig>" for every file and link under the project root
# (the current directory), pruning every dir named .git or node_modules at any depth, LC_ALL=C sorted, paths
# relative with no leading "./". sig = F:<size>:<mtime> (regular file, no content read: cost) or L:<link text>.
# There is no model of what TAD writes: any path whose row differs, appears or vanishes is a change. Paths
# holding a newline or TAB are excluded in the find predicate and counted in PROJ_UNLISTED (the larger of the
# calls). Directories are not fingerprinted.
PROJ_UNLISTED=0
project_fingerprint() {
    local _nl _tab _tmp _p _u _gnu=0
    _nl=$'\n'
    _tab=$'\t'
    _tmp="$(mktemp -d "${TMPDIR:-/tmp}/tad-projfp.XXXXXX")" || return 1
    : > "$_tmp/links"; : > "$_tmp/rows"
    if stat -c '%s' /dev/null >/dev/null 2>&1; then _gnu=1; fi
    find . \( -name .git -o -name node_modules \) -prune -o -type l ! -path "*${_nl}*" ! -path "*${_tab}*" -print >> "$_tmp/links" 2>/dev/null || true
    if [ "$_gnu" = "1" ]; then
        find . \( -name .git -o -name node_modules \) -prune -o -type f ! -path "*${_nl}*" ! -path "*${_tab}*" -exec stat -c "%n${_tab}F:%s:%Y" {} + >> "$_tmp/rows" 2>/dev/null || true
    else
        find . \( -name .git -o -name node_modules \) -prune -o -type f ! -path "*${_nl}*" ! -path "*${_tab}*" -exec stat -f "%N${_tab}F:%z:%m" {} + >> "$_tmp/rows" 2>/dev/null || true
    fi
    while IFS= read -r _p; do
        [ -n "$_p" ] || continue
        printf '%s\tL:%s\n' "$_p" "$(readlink "$_p" 2>/dev/null | LC_ALL=C tr '\n\t' '??')" >> "$_tmp/rows"
    done < "$_tmp/links"
    _u="$(find . \( -name .git -o -name node_modules \) -prune -o \( -type f -o -type l \) \( -path "*${_nl}*" -o -path "*${_tab}*" \) -print0 2>/dev/null | LC_ALL=C tr -cd '\000' | wc -c | tr -d ' ')"
    case "$_u" in ''|*[!0-9]*) _u=0 ;; esac
    if [ "$_u" -gt "$PROJ_UNLISTED" ]; then PROJ_UNLISTED="$_u"; fi
    LC_ALL=C sed 's|^\./||' "$_tmp/rows" | LC_ALL=C sort
    rm -rf -- "$_tmp" # RM-OK:project-fingerprint-tmp
    return 0
}

# rows_by_roots <field> <1|0> — stdin tab rows; keep the rows whose <field> path lies under one of the roots in
# FILTER_ROOTS (1) or under none of them (0). Prefix test with index() only: awk string equality is wrong for CJK.
rows_by_roots() {
    FILTER_ROOTS="${FILTER_ROOTS:-}" LC_ALL=C awk -F'\t' -v col="$1" -v want="$2" '
        BEGIN { n = split(ENVIRON["FILTER_ROOTS"], R, "\n") }
        { p = $col; hit = 0
          for (i = 1; i <= n; i++) { if (R[i] == "") continue; if (index(p "/", R[i] "/") == 1) { hit = 1; break } }
          if (hit == want) print }'
}

# dir_bytes <dir> — total size in bytes of the regular files under <dir> (exact, no awk).
dir_bytes() {
    local _d="$1" _n _rest _s=0
    while read -r _n _rest; do
        case "$_n" in ''|*[!0-9]*) continue ;; esac
        _s=$((_s + _n))
    done <<< "$(find "$_d" -type f -exec wc -c {} + 2>/dev/null | { grep -v ' total$' || true; })"
    printf '%s' "$_s"
}

# reduce_backup — D6 (3)-(4). After the run, build the changed-only copy of this run's full
# backup as a NEW ordinary backup (same allocator, manifest.txt last) and only then retire
# the full one through the unchanged assert_under_backup_root. Sets REDUCE_LAYOUT
# (changed-only|full), REDUCE_REASON, REDUCE_FILES, REDUCE_BYTES, REDUCE_NOTBACKED. Never
# fails the run: any problem keeps the full backup and says why. An unfinished new dir has no
# manifest.txt, which is the existing residue prune_backups removes on the next backup.
REDUCE_LAYOUT="full"
REDUCE_REASON="-"
REDUCE_FILES=0
REDUCE_BYTES=0
REDUCE_NOTBACKED=0
reduce_backup() {
    REDUCE_LAYOUT="full"; REDUCE_REASON="-"; REDUCE_FILES=0; REDUCE_BYTES=0; REDUCE_NOTBACKED=0
    local _full="${BACKUP_PATH_ABS:-}" _chg _gdir _new _f _tab _kind _p _src _files=0 _nb=0 _from
    if [ -z "$_full" ] || [ ! -d "$_full" ]; then REDUCE_REASON="no backup directory for this run"; return 0; fi
    _tab=$'\t'
    _chg="$_full/changes.tsv"
    if [ ! -f "$_chg" ] || [ ! -r "$_chg" ]; then REDUCE_REASON="the change list (changes.tsv) is not available"; return 0; fi
    if [ "$(head -n 1 "$_chg")" != "kind${_tab}path" ]; then REDUCE_REASON="the change list has an unexpected header"; return 0; fi
    _gdir="$(dirname "$_full")"
    _new="$(alloc_backup_dir "$_gdir")" || { REDUCE_REASON="could not allocate the reduced backup dir"; return 0; }
    for _f in origin.txt pre-top.txt pre-tree.txt pre-surface.tsv changes.tsv; do
        if [ -e "$_full/$_f" ]; then
            cp "$_full/$_f" "$_new/$_f" || { REDUCE_REASON="could not copy $_f into the reduced backup; unfinished dir left for the next backup to prune: $_new"; return 0; }
        fi
    done
    while IFS="$_tab" read -r _kind _p; do
        case "$_kind" in changed|removed) ;; *) continue ;; esac
        [ -n "$_p" ] || continue
        _src="$_full/$_p"
        if [ -e "$_src" ] || [ -L "$_src" ]; then
            mkdir -p "$_new/$(dirname "$_p")" || { REDUCE_REASON="could not create a directory in the reduced backup; unfinished dir left for the next backup to prune: $_new"; return 0; }
            cp -R -P "$_src" "$_new/$_p" || { REDUCE_REASON="could not copy a pre-image into the reduced backup; unfinished dir left for the next backup to prune: $_new"; return 0; }
            _files=$((_files + 1))
        else
            printf '%s\t%s\n' "$_p" "no pre-image in the full backup" >> "$_new/not-backed-up.txt" || true
            _nb=$((_nb + 1))
        fi
    done < "$_chg"
    _from="$(sed -n 's/^version=//p' "$_full/manifest.txt" 2>/dev/null | tail -1 | tr -d ' \t')"
    REDUCE_BYTES="$(dir_bytes "$_new")"
    {
        printf 'layout=changed-only\n'
        printf 'files=%s\n' "$_files"
        printf 'bytes=%s\n' "$REDUCE_BYTES"
        printf 'version=%s\n' "$_from"
    } > "$_new/manifest.txt" || { REDUCE_REASON="could not write the reduced backup manifest; unfinished dir left for the next backup to prune: $_new"; return 0; }
    REDUCE_LAYOUT="changed-only"; REDUCE_FILES="$_files"; REDUCE_NOTBACKED="$_nb"
    # Retire the full backup only now that the reduced one is complete (manifest.txt exists).
    if [ "$_full" != "$_new" ] && assert_under_backup_root "$_full"; then
        if rm -rf "$_full"; then # RM-OK:tad-backup-reduced-retire
            log_info "Backup reduced to the files this update changed or removed: $_new"
        else
            log_warn "could not retire the full backup $_full; both backups are complete, retention prunes the older later"
        fi
    else
        log_warn "full backup $_full not retired (path check refused); both backups are complete"
    fi
    BACKUP_PATH="$_new"
    BACKUP_PATH_ABS="$_new"
    return 0
}

# Report state (filled by finalize_update, read by the two printers).
PROC_PRE=""
PROC_STATE="not-compared"        # unchanged | changed | not-compared | unknown
PROC_ROWS=""                     # "<kind><TAB><path>" lines
PROC_TOTAL=0
PROC_NCHG=0
CHANGES_N="-"
REPORT_FILE=""
AGENTS_MD_STATE="unchanged"      # unchanged | released-replaced | project-content-kept | unknown-kept | created | skipped-symlink
# ---- Phase 3: whole-project guarantee and backup lifecycle (read by the two printers)
PROJ_STATE="not-compared"        # unchanged | changed | not-compared | unknown  (existing files outside TAD's areas)
PROJ_CHECKED=0                   # existing files checked (rows before the run)
PROJ_OUT_CHANGED=""              # "<kind><TAB><path>" changed or removed outside TAD's areas
PROJ_OUT_ADDED=""                # paths added outside TAD's areas
TAD_EDITS=""                     # paths of TAD-area pre-images the project had edited (class edited or differs)
FRAMEWORK_LEDGER_DIR=""          # mktemp dir holding the release's ledger copy until the lifecycle step has run
HOLD_PATH="-"; HOLD_ITEMS="-"; HOLD_BYTES="-"; HOLD_MOVED="-"; HOLD_REVIEW="-"; HOLD_GIT="-"
WHATCHANGED_MORE=0
AGENTS_MD_SAVED="-"
SKILL_ENTRY_LINES=""

# ---- After-update block (Phase 2): what the conversation re-reads, what changed, what needs a new session.
WHATCHANGED_LINES=""             # newline-separated bold leads of the release's CHANGELOG bullets (max 10)
AFTER_STATE="fresh"              # fresh | ok | unknown-changes | unknown-table
AFTER_REREAD=""                  # every changed/added SKILL.md and root instruction file (newline list)
AFTER_NOW=""                     # the bounded set printed on the "Re-read now" line (comma list)
AFTER_OTHER_N=0                  # changed/added SKILL.md files not on the "Re-read now" line
AFTER_NS=""                      # "<harness><TAB><new-session kinds><TAB><not-measured kinds>" per harness

# capture_release_notes — read the release tree's CHANGELOG.md into WHATCHANGED_LINES BEFORE
# cleanup_source_tree removes the tree. Sections with version > from and <= to; a release
# stamps its own section, so there is no [Unreleased] case. Nothing is written to disk.
capture_release_notes() {
    local _cl="${TAD_SRC:-}/CHANGELOG.md" _line _in=0 _v _n=0 _lead _hre _bre _semver
    WHATCHANGED_LINES=""; WHATCHANGED_MORE=0
    _semver='^[0-9]+\.[0-9]+\.[0-9]+$'
    [[ "${CURRENT_VERSION:-}" =~ $_semver ]] || return 0
    [[ "${TARGET_VERSION:-}" =~ $_semver ]] || return 0
    [ -f "$_cl" ] && [ -r "$_cl" ] || return 0
    _hre='^##[[:space:]]+\[([0-9]+\.[0-9]+\.[0-9]+)\]'
    _bre='^-[[:space:]]+\*\*([^*]+)\*\*'
    while IFS= read -r _line || [ -n "$_line" ]; do
        if [[ "$_line" =~ ^##[[:space:]] ]]; then
            _in=0
            if [[ "$_line" =~ $_hre ]]; then
                _v="${BASH_REMATCH[1]}"
                if [ "$(_tad_ver_cmp "$_v" "$CURRENT_VERSION")" = "1" ] && [ "$(_tad_ver_cmp "$_v" "$TARGET_VERSION")" != "1" ]; then _in=1; fi
            fi
            continue
        fi
        [ "$_in" = "1" ] || continue
        if [[ "$_line" =~ $_bre ]]; then
            _lead="$(printf '%s' "${BASH_REMATCH[1]}" | tr '\t' ' ' | tr -d '\000-\037\177')"
            _n=$((_n + 1))
            if [ "$_n" -le 10 ]; then
                WHATCHANGED_LINES="${WHATCHANGED_LINES:+$WHATCHANGED_LINES
}$_lead"
            else
                WHATCHANGED_MORE=$((WHATCHANGED_MORE + 1))
            fi
        fi
    done < "$_cl"
    return 0
}

# after_kind_name <kind> — the words the block prints for a kind
after_kind_name() {
    case "$1" in
        skill_body) printf 'changed skills' ;;
        skill_new) printf 'new skills' ;;
        reference) printf 'changed skill references' ;;
        agents_md) printf 'AGENTS.md' ;;
        claude_md) printf 'CLAUDE.md' ;;
        hook_wiring) printf 'hook wiring' ;;
        unmeasured_surface) printf 'files under .claude/ .codex/ .cursor/ .opencode/ other than the ones above' ;;
        *) printf '%s' "$1" ;;
    esac
}

# after_effect <table> <harness> <kind> — live | new-session | not-measured (a missing row is not-measured)
after_effect() {
    LR_H="$2" LR_K="$3" awk -F'\t' 'BEGIN { h = ENVIRON["LR_H"]; k = ENVIRON["LR_K"] } NR > 1 && $1 == h && $2 == k { print $3; f = 1; exit } END { if (!f) print "not-measured" }' "$1"
}

# compute_after_update — D2 kinds from changes.tsv x D1 table; fills the AFTER_* state. Cannot fail the install.
compute_after_update() {
    local _t=$'\t' _tbl=".tad/runtime-compat/live-reload.tsv" _cf _k _p _r _x _kind _present=" " _h _ef _ns _nm _hs _skillsn=0 _sk
    AFTER_STATE="ok"; AFTER_REREAD=""; AFTER_NOW=""; AFTER_OTHER_N=0; AFTER_NS=""
    if [ "${CURRENT_VERSION:-none}" = "none" ]; then AFTER_STATE="fresh"; return 0; fi
    _cf="${BACKUP_PATH_ABS:-}/changes.tsv"
    if [ "$CHANGES_N" = "-" ] || [ ! -f "$_cf" ]; then AFTER_STATE="unknown-changes"; return 0; fi
    while IFS="$_t" read -r _k _p; do
        case "$_k" in added|changed) ;; *) continue ;; esac
        [ -n "$_p" ] || continue
        _kind=""
        case "$_p" in
            .agents/skills/*)
                _r="${_p#.agents/skills/}"
                if [ "${_r%/SKILL.md}" != "$_r" ] && [ "${_r%/SKILL.md}" = "${_r%%/*}" ]; then
                    if [ "$_k" = "changed" ]; then _kind="skill_body"; else _kind="skill_new"; fi
                    AFTER_REREAD="${AFTER_REREAD:+$AFTER_REREAD
}$_p"
                    _skillsn=$((_skillsn + 1))
                    case "$_p" in
                        .agents/skills/tad-update/SKILL.md|.agents/skills/cora/SKILL.md) AFTER_NOW="${AFTER_NOW:+$AFTER_NOW, }$_p" ;;
                    esac
                else
                    _kind="reference"
                fi ;;
            AGENTS.md|CLAUDE.md)
                if [ "$_p" = "AGENTS.md" ]; then _kind="agents_md"; else _kind="claude_md"; fi
                AFTER_REREAD="${AFTER_REREAD:+$AFTER_REREAD
}$_p"
                AFTER_NOW="$_p${AFTER_NOW:+, $AFTER_NOW}" ;;
            .claude/settings.json|.codex/hooks.json|.cursor/hooks.json|.opencode/plugins/tad-hooks.ts) _kind="hook_wiring" ;;
            .claude/skills/*) _kind="" ;;
            .claude/*|.codex/*|.cursor/*|.opencode/*) _kind="unmeasured_surface" ;;
        esac
        [ -z "$_kind" ] || case "$_present" in *" $_kind "*) ;; *) _present="$_present$_kind " ;; esac
    done < "$_cf"
    # skills counted for "Other changed skills": every changed/added SKILL.md minus the ones named on the Re-read line
    _sk=0
    while IFS= read -r _x; do
        [ -n "$_x" ] || continue
        case "$_x" in .agents/skills/tad-update/SKILL.md|.agents/skills/cora/SKILL.md) ;; .agents/skills/*) _sk=$((_sk + 1)) ;; esac
    done <<< "$AFTER_REREAD"
    AFTER_OTHER_N="$_sk"
    if [ ! -f "$_tbl" ] || [ ! -r "$_tbl" ] || [ "$(head -n 1 "$_tbl")" != "harness${_t}kind${_t}effect${_t}measured${_t}evidence" ]; then
        AFTER_STATE="unknown-table"; return 0
    fi
    _hs=""
    [ "$(report_claude_state)" = "absent" ] || _hs="claude-code"
    case ",${PLATFORM_LIST:-}," in *,codex,*) _hs="${_hs:+$_hs }codex" ;; esac
    _hs="${_hs:+$_hs }cursor opencode"
    for _h in $_hs; do
        _ns=""; _nm=""
        for _kind in skill_body skill_new reference agents_md claude_md hook_wiring unmeasured_surface; do
            case "$_present" in *" $_kind "*) ;; *) continue ;; esac
            if [ "$_kind" = "unmeasured_surface" ]; then _ef="not-measured"; else _ef="$(after_effect "$_tbl" "$_h" "$_kind")"; fi
            case "$_ef" in
                live) ;;
                new-session) _ns="${_ns:+$_ns,}$_kind" ;;
                *) _nm="${_nm:+$_nm,}$_kind" ;;
            esac
        done
        AFTER_NS="${AFTER_NS:+$AFTER_NS
}$_h$_t${_ns:--}$_t${_nm:--}"
    done
    return 0
}

after_harness_label() {
    case "$1" in
        claude-code) printf 'Claude Code' ;;
        codex) printf 'Codex' ;;
        cursor) printf 'Cursor' ;;
        opencode) printf 'OpenCode' ;;
        *) printf '%s' "$1" ;;
    esac
}

# after_kinds_words <comma list of kinds> — readable list
after_kinds_words() {
    local _l="$1" _out="" _k _rest
    while [ -n "$_l" ]; do
        _k="${_l%%,*}"
        if [ "$_k" = "$_l" ]; then _l=""; else _l="${_l#*,}"; fi
        _out="${_out:+$_out, }$(after_kind_name "$_k")"
    done
    printf '%s' "$_out"
}

# print_after_update_block — the block the conversation acts on (the installed skill text may be the old one).
print_after_update_block() {
    local _t=$'\t' _h _ns _nm _line _txt
    [ "$AFTER_STATE" != "fresh" ] || return 0
    echo ""
    echo "After this update (same conversation):"
    case "$AFTER_STATE" in
        unknown-changes)
            echo "  Re-read now: unknown (change list not available): re-read AGENTS.md, CLAUDE.md and the tad-update and cora SKILL.md files"
            echo "  New session needed: unknown (change list not available): start a new session to be sure" ;;
        *)
            if [ -n "$AFTER_NOW" ]; then
                echo "  Re-read now: $AFTER_NOW"
            else
                echo "  Re-read now: nothing (no instruction file or update skill changed)"
            fi
            if [ "${AFTER_OTHER_N:-0}" -gt 0 ]; then
                echo "  Other changed skills: $AFTER_OTHER_N — read a skill's SKILL.md with the file-read tool before using it again here (full list in the report file)"
            fi
            if [ "$AFTER_STATE" = "unknown-table" ]; then
                echo "  New session needed: unknown (live-reload table missing)"
            else
                while IFS="$_t" read -r _h _ns _nm; do
                    [ -n "$_h" ] || continue
                    _txt=""
                    if [ "$_ns" != "-" ]; then _txt="$(after_kinds_words "$_ns")"; fi
                    if [ "$_nm" != "-" ]; then _txt="${_txt:+$_txt; }not measured: $(after_kinds_words "$_nm"), start a new session to be sure"; fi
                    [ -n "$_txt" ] || _txt="no"
                    echo "  New session needed ($(after_harness_label "$_h")): $_txt"
                done <<< "$AFTER_NS"
            fi ;;
    esac
    if [ -n "$WHATCHANGED_LINES" ]; then
        echo "  What changed:"
        printf '%s\n' "$WHATCHANGED_LINES" | sed 's/^/    /'
        if [ "${WHATCHANGED_MORE:-0}" -gt 0 ]; then echo "    ... and $WHATCHANGED_MORE more (CHANGELOG.md)"; fi
    else
        echo "  What changed: no release notes for ${TARGET_VERSION:--}"
    fi
    return 0
}

# write_after_update_keys — additive update-report.tsv keys (D4): reread*, new_session*, new_session_not_measured*, what_changed*
write_after_update_keys() {
    local _t=$'\t' _l _h _ns _nm
    if [ -n "$AFTER_REREAD" ]; then
        while IFS= read -r _l; do [ -n "$_l" ] || continue; printf 'reread%s%s\n' "$_t" "$_l"; done <<< "$AFTER_REREAD"
    else
        printf 'reread%s-\n' "$_t"
    fi
    case "$AFTER_STATE" in
        ok)
            while IFS="$_t" read -r _h _ns _nm; do
                [ -n "$_h" ] || continue
                printf 'new_session%s%s %s\n' "$_t" "$_h" "$_ns"
                printf 'new_session_not_measured%s%s %s\n' "$_t" "$_h" "$_nm"
            done <<< "$AFTER_NS" ;;
        fresh) printf 'new_session%s-\nnew_session_not_measured%s-\n' "$_t" "$_t" ;;
        *) printf 'new_session%sunknown\nnew_session_not_measured%sunknown\n' "$_t" "$_t" ;;
    esac
    if [ -n "$WHATCHANGED_LINES" ]; then
        while IFS= read -r _l; do [ -n "$_l" ] || continue; printf 'what_changed%s%s\n' "$_t" "$_l"; done <<< "$WHATCHANGED_LINES"
    else
        printf 'what_changed%s-\n' "$_t"
    fi
    printf 'what_changed_more%s%s\n' "$_t" "${WHATCHANGED_MORE:-0}"
    return 0
}

# capture_framework_ledger — copy the release's ledger (and its .sha1) out of the release tree BEFORE
# cleanup_source_tree removes it; the lifecycle step in finalize_update classifies with this copy. Nothing
# is written inside the project. A release tree without a ledger leaves FRAMEWORK_LEDGER_DIR empty
# (every class then reads unknown; nothing becomes clearable).
capture_framework_ledger() {
    local _s="${TAD_SRC:-}/.tad/provenance" _d
    FRAMEWORK_LEDGER_DIR=""
    [ -f "$_s/framework-released.tsv" ] && [ -f "$_s/framework-released.sha1" ] || return 0
    _d="$(mktemp -d "${TMPDIR:-/tmp}/tad-ledger.XXXXXX")" || return 0
    if cp "$_s/framework-released.tsv" "$_s/framework-released.sha1" "$_d/" 2>/dev/null; then
        FRAMEWORK_LEDGER_DIR="$_d"
    else
        rm -rf -- "$_d" # RM-OK:framework-ledger-capture-fail
    fi
    return 0
}

# run_backup_lifecycle — D8. After the backup reduction: the project's own tad-backups.sh (installed by this
# release) ensures the holding area, stores the run backup's classes, applies the caps by holding the excess and
# classifies every held item with the captured ledger. It prints key<TAB>value lines read with cut -f2-.
# Never fails the run. Fresh install or no backup: skipped, keys stay "-".
run_backup_lifecycle() {
    local _out _k _v _t _gdir _led
    _t=$'\t'
    HOLD_PATH="-"; HOLD_ITEMS="-"; HOLD_BYTES="-"; HOLD_MOVED="-"; HOLD_REVIEW="-"; HOLD_GIT="-"
    TAD_EDITS=""
    if [ -z "${BACKUP_PATH_ABS:-}" ] || [ ! -d "$BACKUP_PATH_ABS" ]; then return 0; fi
    if [ ! -f ".tad/scripts/tad-backups.sh" ]; then log_warn "backup lifecycle skipped: .tad/scripts/tad-backups.sh is not installed"; return 0; fi
    _gdir="$(dirname "$BACKUP_PATH_ABS")"
    _led=""
    [ -z "$FRAMEWORK_LEDGER_DIR" ] || _led="$FRAMEWORK_LEDGER_DIR/framework-released.tsv"
    if [ -n "${BACKUP_GROUP_LEGACY:-}" ]; then
        _out="$("$TAD_BASH" .tad/scripts/tad-backups.sh lifecycle --project "$(pwd -P)" --group-dir "$_gdir" --run-backup "$BACKUP_PATH_ABS" --ledger "$_led" --legacy-group "$BACKUP_GROUP_LEGACY")" || { log_warn "backup lifecycle step reported a problem (the update itself is done)"; _out="${_out:-}"; }
    else
        _out="$("$TAD_BASH" .tad/scripts/tad-backups.sh lifecycle --project "$(pwd -P)" --group-dir "$_gdir" --run-backup "$BACKUP_PATH_ABS" --ledger "$_led")" || { log_warn "backup lifecycle step reported a problem (the update itself is done)"; _out="${_out:-}"; }
    fi
    while IFS="$_t" read -r _k _v; do
        case "$_k" in
            holding_path) HOLD_PATH="${_v:--}" ;;
            holding_items) HOLD_ITEMS="${_v:--}" ;;
            holding_bytes) HOLD_BYTES="${_v:--}" ;;
            holding_moved) HOLD_MOVED="${_v:--}" ;;
            holding_review) HOLD_REVIEW="${_v:--}" ;;
            holding_git_tracked) HOLD_GIT="${_v:--}" ;;
        esac
    done <<< "$_out"
    if [ -f "$BACKUP_PATH_ABS/classes.tsv" ]; then
        local _c _l _p
        while IFS="$_t" read -r _c _l _p; do
            case "$_c" in edited|differs) [ -z "$_p" ] || TAD_EDITS="${TAD_EDITS:+$TAD_EDITS
}$_p" ;; esac
        done < "$BACKUP_PATH_ABS/classes.tsv"
    fi
    return 0
}

# finalize_update — after write_changes_tsv: the whole-project comparison (D12; the Process line is the
# subset under the Phase 1 domain), the backup reduction (D6), the backup lifecycle (D8), then the report
# (D11) printed and, when a backup exists, saved beside it.
# Nothing here can fail the install: every step degrades to a warning.
finalize_update() {
    local _post _cl _d _k _p _roots
    if [ -n "$PROC_PRE" ] && [ -f "$PROC_PRE" ]; then
        _post="$(mktemp "${TMPDIR:-/tmp}/tad-procfp-post.XXXXXX")" || _post=""
        if [ -n "$_post" ] && project_fingerprint > "$_post" 2>/dev/null; then
            local _rows
            _rows="$(sig_diff_rows "$PROC_PRE" "$_post" 2>/dev/null || true)"
            PROJ_CHECKED="$(wc -l < "$PROC_PRE" | tr -d ' ')"
            # Process line: the rows and paths under the Phase 1 domain (zero-touch dirs, NEXT.md, PROJECT_CONTEXT.md)
            _roots=""
            while IFS= read -r _d; do [ -n "$_d" ] || continue; _roots="${_roots:+$_roots
}.tad/$_d"; done <<< "$TAD_ZERO_TOUCH"
            _roots="${_roots:+$_roots
}NEXT.md
PROJECT_CONTEXT.md"
            PROC_ROWS="$(printf '%s\n' "$_rows" | FILTER_ROOTS="$_roots" rows_by_roots 2 1 | sed '/^$/d')"
            PROC_TOTAL="$(cat "$PROC_PRE" "$_post" | cut -f1 | LC_ALL=C sort -u | FILTER_ROOTS="$_roots" rows_by_roots 1 1 | wc -l | tr -d ' ')"
            if [ -n "$PROC_ROWS" ]; then
                PROC_STATE="changed"
                PROC_NCHG="$(printf '%s\n' "$PROC_ROWS" | wc -l | tr -d ' ')"
            else
                PROC_STATE="unchanged"; PROC_NCHG=0
            fi
            # Whole project: rows outside TAD's areas (the roots surface_snapshot walks) are the project's own files.
            _roots="$(surface_roots)"
            PROJ_OUT_CHANGED="$(printf '%s\n' "$_rows" | FILTER_ROOTS="$_roots" rows_by_roots 2 0 | { grep -E '^(changed|removed)'"$(printf '\t')" || true; })"
            PROJ_OUT_ADDED="$(printf '%s\n' "$_rows" | FILTER_ROOTS="$_roots" rows_by_roots 2 0 | { grep -E '^added'"$(printf '\t')" || true; } | cut -f2)"
            if [ -n "$PROJ_OUT_CHANGED" ]; then PROJ_STATE="changed"; else PROJ_STATE="unchanged"; fi
        else
            PROC_STATE="unknown"; PROJ_STATE="unknown"
        fi
        [ -z "$_post" ] || rm -f -- "$_post" # RM-OK:process-fingerprint-post-tmp
        rm -f -- "$PROC_PRE" # RM-OK:process-fingerprint-pre-tmp
        PROC_PRE=""
    fi
    if [ -n "${BACKUP_PATH_ABS:-}" ] && [ -f "${BACKUP_PATH_ABS}/changes.tsv" ]; then
        _cl="$(tail -n +2 "$BACKUP_PATH_ABS/changes.tsv" | wc -l | tr -d ' ')"
        CHANGES_N="$_cl"
    fi
    reduce_backup || log_warn "backup reduction skipped"
    run_backup_lifecycle || log_warn "backup lifecycle skipped"
    if [ -n "$FRAMEWORK_LEDGER_DIR" ]; then
        rm -rf -- "$FRAMEWORK_LEDGER_DIR" # RM-OK:framework-ledger-tmp
        FRAMEWORK_LEDGER_DIR=""
    fi
    compute_after_update || AFTER_STATE="unknown-changes"
    if [ -n "${BACKUP_PATH_ABS:-}" ] && [ -d "$BACKUP_PATH_ABS" ]; then
        if [ "$REDUCE_LAYOUT" != "changed-only" ]; then
            REDUCE_BYTES="$(dir_bytes "$BACKUP_PATH_ABS")"
            REDUCE_FILES="$(find "$BACKUP_PATH_ABS" -type f 2>/dev/null | wc -l | tr -d ' ')"
        fi
        REPORT_FILE="$BACKUP_PATH_ABS/update-report.tsv"
        write_report_file > "$REPORT_FILE.tmp" 2>/dev/null && mv -f "$REPORT_FILE.tmp" "$REPORT_FILE" || { log_warn "report file not written"; REPORT_FILE=""; }
    fi
    print_update_report
    return 0
}

# report_claude_state — full | sticky | absent
report_claude_state() {
    if [ "${CLAUDE_PROJECTION:-0}" = "1" ]; then
        if [ "${CLAUDE_STICKY:-0}" = "1" ]; then echo "sticky"; else echo "full"; fi
    else
        echo "absent"
    fi
}

# report_covered_text — the one coverage statement (printed `covered:` line and the `covered` report key)
report_covered_text() {
    printf '%s' "every existing file except .git/ and node_modules/ is checked before and after; TAD's areas (.tad/ framework files, $TAD_SURFACE_ROOTS) are listed in changes.tsv and their changed files backed up"
}

# write_report_file — update-report.tsv content: "key<TAB>value" per line, repeatable keys
# repeat; no value is empty ("-" when none). Phase 2 reads it with cut -f2- per key.
write_report_file() {
    local _t _l _k _p
    _t=$'\t'
    printf 'report_version%s1\n' "$_t"
    printf 'from%s%s\n' "$_t" "${CURRENT_VERSION:--}"
    printf 'to%s%s\n' "$_t" "${TARGET_VERSION:--}"
    printf 'platforms%s%s\n' "$_t" "${PLATFORM_LIST:--}"
    printf 'claude_code%s%s\n' "$_t" "$(report_claude_state)"
    printf 'skill_entries_unresolved%s%s\n' "$_t" "${SKILL_ENTRY_UNRESOLVED:-0}"
    if [ -n "$SKILL_ENTRY_LINES" ]; then
        while IFS= read -r _l; do
            [ -n "$_l" ] || continue
            printf 'unresolved_entry%s%s\n' "$_t" "$_l"
        done <<< "$SKILL_ENTRY_LINES"
    else
        printf 'unresolved_entry%s-\n' "$_t"
    fi
    printf 'process_files_checked%s%s\n' "$_t" "${PROC_TOTAL:-0}"
    case "$PROC_STATE" in
        unchanged) printf 'process_files_unchanged%syes\n' "$_t" ;;
        changed)   printf 'process_files_unchanged%sno\n' "$_t" ;;
        *)         printf 'process_files_unchanged%sunknown\n' "$_t" ;;
    esac
    if [ -n "$PROC_ROWS" ]; then
        while IFS="$_t" read -r _k _p; do
            [ -n "$_k" ] || continue
            printf 'process_file_changed%s%s %s\n' "$_t" "$_k" "$_p"
        done <<< "$PROC_ROWS"
    else
        printf 'process_file_changed%s-\n' "$_t"
    fi
    printf 'covered%s%s\n' "$_t" "$(report_covered_text)"
    printf 'project_files_checked%s%s\n' "$_t" "${PROJ_CHECKED:-0}"
    case "$PROJ_STATE" in
        unchanged) printf 'project_files_unchanged%syes\n' "$_t" ;;
        changed)   printf 'project_files_unchanged%sno\n' "$_t" ;;
        *)         printf 'project_files_unchanged%sunknown\n' "$_t" ;;
    esac
    printf 'project_files_unlisted%s%s\n' "$_t" "${PROJ_UNLISTED:-0}"
    if [ -n "$PROJ_OUT_CHANGED" ]; then
        while IFS="$_t" read -r _k _p; do
            [ -n "$_k" ] || continue
            printf 'project_file_changed%s%s %s\n' "$_t" "$_k" "$_p"
        done <<< "$PROJ_OUT_CHANGED"
    else
        printf 'project_file_changed%s-\n' "$_t"
    fi
    if [ -n "$PROJ_OUT_ADDED" ]; then
        while IFS= read -r _p; do
            [ -n "$_p" ] || continue
            printf 'project_file_added%s%s\n' "$_t" "$_p"
        done <<< "$PROJ_OUT_ADDED"
    else
        printf 'project_file_added%s-\n' "$_t"
    fi
    if [ -n "$TAD_EDITS" ]; then
        while IFS= read -r _p; do
            [ -n "$_p" ] || continue
            printf 'tad_file_edit%s%s\n' "$_t" "$_p"
        done <<< "$TAD_EDITS"
    else
        printf 'tad_file_edit%s-\n' "$_t"
    fi
    printf 'holding_path%s%s\n' "$_t" "${HOLD_PATH:--}"
    printf 'holding_items%s%s\n' "$_t" "${HOLD_ITEMS:--}"
    printf 'holding_bytes%s%s\n' "$_t" "${HOLD_BYTES:--}"
    printf 'holding_moved%s%s\n' "$_t" "${HOLD_MOVED:--}"
    printf 'holding_review%s%s\n' "$_t" "${HOLD_REVIEW:--}"
    printf 'holding_git_tracked%s%s\n' "$_t" "${HOLD_GIT:--}"
    printf 'agents_md%s%s\n' "$_t" "$AGENTS_MD_STATE"
    printf 'agents_md_saved%s%s\n' "$_t" "${AGENTS_MD_SAVED:--}"
    printf 'backup_path%s%s\n' "$_t" "${BACKUP_PATH_ABS:--}"
    printf 'backup_layout%s%s\n' "$_t" "$REDUCE_LAYOUT"
    printf 'backup_layout_reason%s%s\n' "$_t" "${REDUCE_REASON:--}"
    printf 'backup_bytes%s%s\n' "$_t" "${REDUCE_BYTES:-0}"
    printf 'backup_files%s%s\n' "$_t" "${REDUCE_FILES:-0}"
    printf 'not_backed_up%s%s\n' "$_t" "${REDUCE_NOTBACKED:-0}"
    printf 'changes%s%s\n' "$_t" "${CHANGES_N:--}"
    write_after_update_keys
    return 0
}

# print_capped <lines> <prefix> — at most 10 lines on screen, the rest named by count (all of them are in update-report.tsv)
print_capped() {
    local _l _n=0 _all
    _all="$(printf '%s\n' "$1" | sed '/^$/d' | wc -l | tr -d ' ')"
    while IFS= read -r _l; do
        [ -n "$_l" ] || continue
        _n=$((_n + 1))
        if [ "$_n" -le 10 ]; then echo "$2$_l"; fi
    done <<< "$1"
    if [ "$_all" -gt 10 ]; then echo "$2... and $((_all - 10)) more (update-report.tsv)"; fi
}

# print_project_guarantee — D12/D13: the whole-project lines of the report
print_project_guarantee() {
    local _n
    case "$PROJ_STATE" in
        unchanged) echo "Project files: unchanged (${PROJ_CHECKED:-0} existing files checked: every file except .git/ and node_modules/)" ;;
        changed)
            _n="$(printf '%s\n' "$PROJ_OUT_CHANGED" | sed '/^$/d' | wc -l | tr -d ' ')"
            echo "Project files: CHANGED - $_n existing files outside TAD's areas changed or removed (no backup copy):"
            print_capped "$(printf '%s\n' "$PROJ_OUT_CHANGED" | tr '\t' ' ')" "  " ;;
        unknown) echo "Project files: not verified (the before/after check could not run)" ;;
        *) echo "Project files: not compared (no earlier install to compare against)" ;;
    esac
    if [ "${PROJ_UNLISTED:-0}" -gt 0 ]; then echo "  not checked: ${PROJ_UNLISTED} paths holding a newline or a tab"; fi
    if [ "$PROJ_STATE" = "unchanged" ] || [ "$PROJ_STATE" = "changed" ]; then
        if [ -n "$PROJ_OUT_ADDED" ]; then
            _n="$(printf '%s\n' "$PROJ_OUT_ADDED" | sed '/^$/d' | wc -l | tr -d ' ')"
            echo "Added outside TAD's areas: $_n"
            print_capped "$PROJ_OUT_ADDED" "  "
        fi
        if [ -n "$TAD_EDITS" ]; then
            _n="$(printf '%s\n' "$TAD_EDITS" | sed '/^$/d' | wc -l | tr -d ' ')"
            echo "Your edits in TAD files: $_n replaced by the release copy, each kept in the backup (say \"看备份\"):"
            print_capped "$TAD_EDITS" "  "
        else
            echo "Your edits in TAD files: none"
        fi
    fi
}

# print_holding_lines — D13: the holding area line (nothing for a fresh install)
print_holding_lines() {
    [ "$HOLD_ITEMS" != "-" ] || return 0
    if [ "$HOLD_ITEMS" = "0" ]; then
        echo "Holding area: empty"
        return 0
    fi
    echo "Holding area: $HOLD_PATH ($HOLD_ITEMS items, $(( (${HOLD_BYTES:-0} + 1023) / 1024 )) KB; $HOLD_MOVED moved in by this update; $HOLD_REVIEW held for review; deleted only with your yes)"
    if [ "${HOLD_GIT:-0}" != "-" ] && [ "${HOLD_GIT:-0}" -gt 0 ] 2>/dev/null; then
        echo "  tracked by git: $HOLD_GIT of the moved paths; git status shows them deleted; they stay in history"
    fi
}

# print_update_report — the report block (printed after every run that reaches the end).
print_update_report() {
    local _kb _t _k _p _size
    _t=$'\t'
    echo ""
    echo "TAD update report"
    echo "Version: ${CURRENT_VERSION:--} -> ${TARGET_VERSION:--}"
    echo "Platforms refreshed: $(printf '%s' "$PLATFORM_LIST" | sed 's/,/, /g') (+ OpenCode/Cursor wiring)"
    case "$(report_claude_state)" in
        full) echo "Claude Code: full" ;;
        sticky) echo "Claude Code: skill links refreshed (a full refresh: confirm claude-code on the next update's check)" ;;
        *) echo "Claude Code: not installed" ;;
    esac
    echo "Skill entries unresolved: ${SKILL_ENTRY_UNRESOLVED:-0}"
    if [ -n "$SKILL_ENTRY_LINES" ]; then
        printf '%s\n' "$SKILL_ENTRY_LINES" | sed '/^$/d;s/^/  /'
    fi
    case "$PROC_STATE" in
        unchanged) echo "Process files: unchanged ($PROC_TOTAL checked: zero-touch dirs, NEXT.md, PROJECT_CONTEXT.md)" ;;
        changed)
            echo "Process files: CHANGED ($PROC_NCHG of $PROC_TOTAL)"
            while IFS="$_t" read -r _k _p; do
                [ -n "$_k" ] || continue
                echo "  $_k $_p"
            done <<< "$PROC_ROWS" ;;
        unknown) echo "Process files: not verified (the before/after check could not run)" ;;
        *) echo "Process files: not compared (no earlier install to compare against)" ;;
    esac
    if [ "$CHANGES_N" = "-" ]; then
        echo "TAD areas: change list not available"
    else
        echo "TAD areas: $CHANGES_N paths added, changed or removed (changes.tsv; pre-images of changed/removed in the backup)"
    fi
    echo "  covered: $(report_covered_text)"
    print_project_guarantee
    case "$AGENTS_MD_STATE" in
        released-replaced) echo "AGENTS.md: released copy replaced" ;;
        project-content-kept) echo "AGENTS.md: project content kept at $AGENTS_MD_SAVED" ;;
        unknown-kept) echo "AGENTS.md: project content kept at $AGENTS_MD_SAVED (could not be checked against the TAD releases)" ;;
        created) echo "AGENTS.md: created" ;;
        skipped-symlink) echo "AGENTS.md: is a symlink; left untouched (the release copy was not written)" ;;
        *) echo "AGENTS.md: unchanged" ;;
    esac
    if [ -n "${BACKUP_PATH_ABS:-}" ] && [ -d "${BACKUP_PATH_ABS}" ]; then
        _kb=$(( (${REDUCE_BYTES:-0} + 1023) / 1024 ))
        _size="${_kb} KB"
        if [ "$REDUCE_LAYOUT" = "changed-only" ]; then
            echo "Backup: $BACKUP_PATH_ABS ($_size, $REDUCE_FILES files: only what this update changed or removed)"
        else
            echo "Backup: $BACKUP_PATH_ABS ($_size, full copy kept: $REDUCE_REASON)"
        fi
        echo "Not backed up: ${REDUCE_NOTBACKED:-0}"
        print_holding_lines
        if [ -f "$BACKUP_PATH_ABS/changes.tsv" ]; then echo "Change list: $BACKUP_PATH_ABS/changes.tsv"; fi
        if [ -n "$REPORT_FILE" ]; then echo "Report file: $REPORT_FILE"; else echo "Report file: not written"; fi
    else
        echo "Backup: none (fresh install: nothing existed to back up)"
        echo "Not backed up: 0"
        echo "Report file: none (no backup directory)"
    fi
    print_after_update_block
    return 0
}

# ============================================
# Phase 3: Platform Detection & Validation
# ============================================
# Valid platforms are read from platform-codes.yaml AFTER download. At parse time
# (before source exists), we validate only against a static known set. This avoids
# the ordering problem (detect runs before download on a fresh machine).
# ⚠️ DRIFT: must match platforms: keys in .tad/platform-codes.yaml. Adding a new
# platform requires updating BOTH this list AND platform-codes.yaml.
# Future: release-verify.sh could add a --verify-platforms check.
KNOWN_PLATFORMS="codex opencode cursor claude-code"

# v3.1: `opencode` / `cursor` are accepted targets — the installer body is
# platform-agnostic (same .agents/skills tree, same packs, same .tad/ core),
# so these values only relax the fail-before-mutation gate.
# v3.3 (Epic multi-harness-restore, Phase 2): `claude-code` is accepted again,
# EXACT match only. It is the one platform that gets a gated projection into
# .claude/ and CLAUDE.md (see CLAUDE_PROJECTION below).
# v3.2 (Epic P3): lifecycle hooks now land for both — the OpenCode hooks
# plugin (.opencode/plugins/tad-hooks.ts) and the Cursor hooks wiring
# (.cursor/hooks.json) are projected byte-identically above; residual
# per-runtime boundaries are named in AGENTS.md Known Gaps and docs/MULTI-PLATFORM.md (P2/P4 rows).
# `both` and every other value containing `claude` (claude, claudecode,
# claude-code,codex, "claude-code " with trailing space, ...) stay rejected
# before any mutation: only the exact string `claude-code` is accepted, in the
# first arm, which sits ahead of the tombstone arm.
validate_platform() {
    local p="$1"
    case "$p" in
        codex|opencode|cursor|claude-code) return 0 ;;
        both|*claude*)
            log_error "Platform '$p' is not a valid target (the combined 'both' target and ambiguous claude* spellings were removed in TAD v3.0.0)."
            echo "  Recovery — re-run with an explicit single target (--platform claude-code, or --platform codex):" >&2
            echo "    /bin/bash .tad/scripts/tad-update.sh --yes --platform claude-code" >&2
            echo "    npx tad-framework@latest --platform claude-code" >&2
            echo "    curl -fsSL https://raw.githubusercontent.com/Sheldon-92/TAD/main/tad.sh | bash -s -- --platform claude-code --yes" >&2
            echo "    (Codex users: the same commands with --platform codex.)" >&2
            echo "  No files were changed by this run." >&2
            exit 1
            ;;
        *)
            log_error "Unknown platform: '$p'. Valid platforms: $KNOWN_PLATFORMS"
            exit 1
            ;;
    esac
}

# D3: --platform takes a list (comma, no spaces). Each element is validated exactly as a
# single value always was (`both` and every other *claude* spelling are refused before
# any mutation), duplicates are dropped, and the set is kept in canonical order
# `codex, claude-code, opencode, cursor`. PLATFORM_LIST holds it; a single value
# behaves as before. platform_has <name> is the one membership test every consumer uses.
PLATFORM_LIST=""
platform_has() {
    case ",${PLATFORM_LIST}," in *",$1,"*) return 0 ;; esac
    return 1
}

# platform_extra_deny_all / platform_root_files_all <yaml> — the per-platform parsers
# called once per element of the set, results unioned (LC_ALL=C sort -u).
platform_extra_deny_all() {
    local _y="$1" _p
    while IFS= read -r _p; do
        [ -n "$_p" ] || continue
        parse_platform_extra_deny "$_y" "$_p"
    done <<< "$(printf '%s\n' "$PLATFORM_LIST" | tr ',' '\n')" | LC_ALL=C sort -u
}
platform_root_files_all() {
    local _y="$1" _p
    while IFS= read -r _p; do
        [ -n "$_p" ] || continue
        parse_platform_root_files "$_y" "$_p"
    done <<< "$(printf '%s\n' "$PLATFORM_LIST" | tr ',' '\n')" | LC_ALL=C sort -u
}

resolve_platform() {
    if [ -n "$PLATFORM" ]; then
        local _el _c
        case "$PLATFORM" in
            ,*|*,|*,,*) validate_platform "" ;;
        esac
        while IFS= read -r _el; do
            validate_platform "$_el"
        done <<< "$(printf '%s\n' "$PLATFORM" | tr ',' '\n')"
        PLATFORM_LIST=""
        for _c in codex claude-code opencode cursor; do
            case ",${PLATFORM}," in
                *",$_c,"*) PLATFORM_LIST="${PLATFORM_LIST:+$PLATFORM_LIST,}$_c" ;;
            esac
        done
        PLATFORM="$PLATFORM_LIST"
        log_info "Platform (explicit): $PLATFORM"
    else
        PLATFORM="codex"
        PLATFORM_LIST="codex"
        log_info "No platform specified. Using default platform: codex"
    fi
    # The Claude projection gate: every Claude function returns at its first
    # line unless this is 1.
    if platform_has claude-code; then
        CLAUDE_PROJECTION=1
    elif [ -n "$CLAUDE_ADOPT_ARG" ]; then
        # Accepted but inert: say so, because a "plan" that goes on to install would surprise.
        log_warn "--claude-adopt=$CLAUDE_ADOPT_ARG only applies with --platform claude-code; it is ignored for platform '$PLATFORM' and this run installs normally"
    fi
}

# ============================================
# Deny-list derivation — INLINED copy of derive-sync-set.sh
# ============================================
# tad.sh runs via `curl | bash` on a FRESH machine where .tad/hooks/lib/ does
# NOT yet exist, so it CANNOT `source` derive-sync-set.sh. The derivation is
# therefore EMBEDDED here verbatim (per the lib's "P2 embeddability" note).
#
# ⚠️ MUST stay == derive-sync-set.sh DENY_LIST — drift-checked at release
#    (P2 AC: `bash tad.sh --verify-denylist`, run from the TAD repo, NOT at
#    install time). If you edit DENY_LIST in either file, edit BOTH or the
#    drift-check FAILS the release.
#
# SYNC_DIRS = { ls -d .tad/*/ } - DENY_LIST  → a new framework dir auto-copies.
# ─────────────────────────────────────────────────────────────────────────────
# Category A — zero-touch (preserve each target's own copy; NEVER sync):
TAD_ZERO_TOUCH="project-knowledge
active
archive
evidence
pair-testing
decisions
dependencies
github-registry
research-notebooks
skill-library
skillify-candidates
memory"
# Category C — transient / main-only (do NOT sync; not part of framework surface):
TAD_TRANSIENT="working
spike-v3
reports
checklists
domains
provenance"
# DENY_LIST = A ∪ C (the full set excluded from SYNC).
TAD_DENY_LIST="$TAD_ZERO_TOUCH
$TAD_TRANSIENT"
# Top-level deny (FILES, not dirs):
TAD_TOP_DENY="sync-registry.yaml
brain-index.md"
# The ONE dir with a sub-path rule: sync ONLY its registry index, never the tree.
TAD_REGISTRY_ONLY="capability-packs"
# D6: the project paths outside .tad/ that an install can write (space-separated, one list).
# surface_snapshot reads it to build the change list, backup_existing reads it to copy a
# pre-image of every one before the run mutates anything. Keep it inside this block:
# fixtures extract this block together with the backup functions.
TAD_SURFACE_ROOTS=".agents/skills .claude/skills .claude/agents .claude/commands .claude/workflows AGENTS.md CLAUDE.md .claude/settings.json .codex/hooks.json .opencode/commands/tad-update.md .opencode/plugins/tad-hooks.ts .cursor/hooks.json .tad/brain-index.md"
TAD_REGISTRY_FILE="pack-registry.yaml"

# derive_framework_dirs <src> — emit one SYNC dir basename per line
# (live .tad/ dirs MINUS the deny-list), LC_ALL=C sorted. Mirrors
# derive-sync-set.sh emit_dirs() exactly.
# (`|| true` keeps the pipeline rc=0 even when the grep -vxE filter matches
#  nothing — a source with only deny-listed dirs would otherwise return 1
#  under pipefail; harmless in the here-string loops but unsafe in if/pipe.)
derive_framework_dirs() {
    local src="$1"
    local deny_re
    deny_re="$(printf '%s' "$TAD_DENY_LIST" | LC_ALL=C sort -u | paste -sd '|' -)"
    ls -d "$src"/.tad/*/ 2>/dev/null \
        | sed 's|.*/\.tad/||;s|/$||' \
        | { grep -vxE "$deny_re" || true; } \
        | LC_ALL=C sort
}

# derive_framework_top_files <src> — emit one top-level .tad/ FILE basename per
# line (every regular file directly under $src/.tad/ MINUS the top-level deny-set),
# LC_ALL=C sorted. DENY-LIST derived, NOT an extension allow-list — a new top-level
# framework file of ANY extension (.sh/.json/.yaml/.md/…) is auto-copied. This
# kills the 2nd surviving hardcoded list (the old `*.yaml *.md *.txt` glob that
# silently dropped .tad/portable-extract.sh). TAD_TOP_DENY = the excluded files
# (newline-delimited set: sync-registry.yaml + brain-index.md).
derive_framework_top_files() {
    local src="$1"
    local f bn
    for f in "$src"/.tad/*; do
        [ -f "$f" ] || continue
        bn="$(basename "$f")"
        printf '%s\n' "$TAD_TOP_DENY" | grep -Fxq -e "$bn" && continue
        printf '%s\n' "$bn"
    done | LC_ALL=C sort
}

# ============================================
# Platform-aware helpers (simple YAML parsing — no yq dependency)
# ============================================

# parse_platform_extra_deny <yaml_file> <platform> — emit extra_deny paths, one per line
parse_platform_extra_deny() {
    local yaml="$1" plat="$2"
    local in_platform=0 in_deny=0
    while IFS= read -r line; do
        if printf '%s' "$line" | grep -qE "^  ${plat}:"; then
            in_platform=1; in_deny=0; continue
        fi
        if [ "$in_platform" = "1" ] && printf '%s' "$line" | grep -qE '^  [a-z]'; then
            in_platform=0; in_deny=0; continue
        fi
        if [ "$in_platform" = "1" ] && printf '%s' "$line" | grep -qE '^[[:space:]]+extra_deny:'; then
            if printf '%s' "$line" | grep -qE '\[\]'; then
                in_deny=0; continue
            fi
            in_deny=1; continue
        fi
        if [ "$in_platform" = "1" ] && printf '%s' "$line" | grep -qE '^[[:space:]]+extra_root_files:'; then
            in_deny=0; continue
        fi
        if [ "$in_platform" = "1" ] && [ "$in_deny" = "1" ]; then
            if printf '%s' "$line" | grep -qE '^[[:space:]]+-[[:space:]]+'; then
                printf '%s\n' "$line" | sed -E 's/^[[:space:]]+-[[:space:]]+"?//;s/"?[[:space:]]*$//'
            fi
        fi
    done < "$yaml"
}

# parse_platform_root_files <yaml_file> <platform> — emit extra_root_files, one per line
parse_platform_root_files() {
    local yaml="$1" plat="$2"
    local in_platform=0 in_root=0
    while IFS= read -r line; do
        if printf '%s' "$line" | grep -qE "^  ${plat}:"; then
            in_platform=1; in_root=0; continue
        fi
        if [ "$in_platform" = "1" ] && printf '%s' "$line" | grep -qE '^  [a-z]'; then
            in_platform=0; in_root=0; continue
        fi
        if [ "$in_platform" = "1" ] && printf '%s' "$line" | grep -qE '^[[:space:]]+extra_root_files:'; then
            if printf '%s' "$line" | grep -qE '\[\]'; then
                in_root=0; continue
            fi
            in_root=1; continue
        fi
        if [ "$in_platform" = "1" ] && printf '%s' "$line" | grep -qE '^[[:space:]]+extra_deny:'; then
            in_root=0; continue
        fi
        if [ "$in_platform" = "1" ] && [ "$in_root" = "1" ]; then
            if printf '%s' "$line" | grep -qE '^[[:space:]]+-[[:space:]]+'; then
                printf '%s\n' "$line" | sed -E 's/^[[:space:]]+-[[:space:]]+"?//;s/"?[[:space:]]*$//'
            fi
        fi
    done < "$yaml"
}

# is_denied <path> <deny_list_newline_separated> — return 0 if path matches any deny entry
is_denied() {
    local path="$1" deny_list="$2"
    [ -z "$deny_list" ] && return 1
    local entry
    while IFS= read -r entry; do
        [ -z "$entry" ] && continue
        # Exact match or directory-boundary prefix match (prevents .../alex matching .../alex-utils)
        if [ "$path" = "$entry" ] || [ "${path#"${entry}/"}" != "$path" ]; then
            return 0
        fi
    done <<< "$deny_list"
    return 1
}

# is_pack_skill <skill_name> <src> — return 0 if this skill comes from a capability pack
is_pack_skill() {
    local name="$1" src="$2"
    # A skill is a "pack skill" if it has a matching entry in pack-registry.yaml
    # Uses grep -F (fixed string) to avoid regex injection from directory names
    if [ -f "$src/.tad/capability-packs/pack-registry.yaml" ]; then
        grep -qF "name: \"${name}\"" "$src/.tad/capability-packs/pack-registry.yaml" 2>/dev/null
        return $?
    fi
    return 1
}

# generate_pack_meta <tgt_dir> [<src_dir>] — write .tad-pack-meta.yaml with SHA-256 hashes
# When src_dir is provided, list and hash files from src_dir (upstream) instead of tgt_dir.
# This ensures the meta records upstream content hashes, so customized target files are
# correctly detected as modified on subsequent installs.
generate_pack_meta() {
    local skill_dir="$1"
    local hash_dir="${2:-$skill_dir}"
    skill_dir="${skill_dir%/}"
    hash_dir="${hash_dir%/}"
    local meta_file="$skill_dir/.tad-pack-meta.yaml"
    local version="$TARGET_VERSION"
    local today
    today="$(date +%Y-%m-%d)"

    local sha_cmd
    if command -v shasum >/dev/null 2>&1; then
        sha_cmd="shasum -a 256"
    else
        sha_cmd="sha256sum"
    fi

    local existing_policy="upstream"
    local existing_baseline="fresh_install"
    if [ -f "$meta_file" ]; then
        local ep
        ep="$(grep '^sync_policy:' "$meta_file" 2>/dev/null | sed 's/sync_policy:[[:space:]]*//' | tr -d '[:space:]"' || true)"
        [ -n "$ep" ] && existing_policy="$ep"
    else
        existing_baseline="migrated"
    fi

    # Generated content lands by stage → verify → rename like every other
    # framework write (HANDOFF §4.1): the block writes the stage sibling,
    # a write failure removes the stage and returns 1 (the caller no
    # longer swallows it), and only a complete, non-empty stage replaces
    # the live meta file. The 2026-11-01 printf storm truncated live
    # meta files in place; through the stage it can only lose the stage.
    local _meta_stage="$(dirname "$meta_file")/.$(basename "$meta_file").tad-new.$$"
    local _pm_out _pm_rc=0
    # The redirect's own error text is captured without a temp file: stderr goes
    # to the capture, stdout to the stage (so it works on a full disk too).
    _pm_out="$( { generate_pack_meta_body "$hash_dir" "$version" "$today" "$existing_policy" "$existing_baseline" "$sha_cmd"; } 2>&1 > "$_meta_stage" )" || _pm_rc=$?
    if [ "$_pm_rc" != "0" ]; then
        install_fail_line pack-meta-stage "$meta_file" "$_pm_out"
        rm -f "$_meta_stage" # RM-OK:pack-meta-stage-write-fail
        return 1
    fi
    if [ -n "$_pm_out" ]; then printf '%s\n' "$_pm_out" >&2; fi
    if [ ! -s "$_meta_stage" ]; then
        install_fail_line pack-meta-stage "$meta_file" "the generated stage is empty"
        rm -f "$_meta_stage" # RM-OK:pack-meta-stage-empty
        return 1
    fi
    _pm_rc=0
    _pm_out="$(mv -f -- "$_meta_stage" "$meta_file" 2>&1)" || _pm_rc=$?
    if [ "$_pm_rc" != "0" ]; then
        install_fail_line swap "$meta_file" "$_pm_out"
        keep_failed_stage "$_meta_stage" "$meta_file"
        return 1
    fi
    return 0
}

# generate_pack_meta_body <hash_dir> <version> <today> <policy> <baseline> <sha_cmd>
# — the bytes of one .tad-pack-meta.yaml on stdout. A function so no large
# block sits inside $( ) in generate_pack_meta (bash 3.2 parsing).
generate_pack_meta_body() {
    local hash_dir="$1" version="$2" today="$3" existing_policy="$4" existing_baseline="$5" sha_cmd="$6"
    printf '# Auto-generated by tad.sh — do not edit manually\n'
    printf 'installed_version: "%s"\n' "$version"
    printf 'installed_date: "%s"\n' "$today"
    printf 'sync_policy: %s\n' "$existing_policy"
    printf 'baseline_source: %s\n' "$existing_baseline"
    printf 'files:\n'
    find "$hash_dir" -type f -not -name '.tad-pack-meta.yaml' -not -path '*/local/*' | sort | while read -r f; do
        local rel
        rel="${f#"$hash_dir"/}"
        local hash
        hash="$($sha_cmd "$f" 2>/dev/null | cut -d' ' -f1)" || continue
        printf '  - path: "%s"\n' "$rel"
        printf '    sha256: "%s"\n' "$hash"
    done
}

# resolve_conflict <skill_name> <rel> <tgt_file> <src_file> — handle three-way conflict
# Modifies caller's local: modified, updated. Requires PACK_STATS_CONFLICTS in outer scope.
resolve_conflict() {
    local skill_name="$1" rel="$2" tgt_file="$3" src_file="$4"
    PACK_STATS_CONFLICTS=$((PACK_STATS_CONFLICTS + 1))

    local strategy="$RESOLVE_STRATEGY"
    if [ -z "$strategy" ] && [ "$AUTO_YES" = "1" ]; then
        strategy="local"
    fi

    case "$strategy" in
        local)
            log_warn "    $skill_name/$rel: CONFLICT (both changed, local preserved)"
            modified=$((modified + 1))
            ;;
        upstream)
            cp "$tgt_file" "$tgt_file.tad-conflict-backup" 2>/dev/null || true
            log_warn "    $skill_name/$rel: CONFLICT (both changed, upstream applied; backup: ${rel}.tad-conflict-backup)"
            atomic_install_file "$src_file" "$tgt_file" || return 1
            updated=$((updated + 1))
            ;;
        *)
            log_warn "    $skill_name/$rel: CONFLICT — both local and upstream changed"
            echo "    --- diff (first 30 lines) ---"
            diff -u --label "LOCAL: $skill_name/$rel" --label "UPSTREAM: $skill_name/$rel" \
                "$tgt_file" "$src_file" 2>/dev/null | head -30 || true
            echo "    ---"
            local choice=""
            read -p "    Keep YOUR version (l) / Use NEW upstream (u) / Full diff (d)? [l]: " choice </dev/tty 2>/dev/null || { choice="l"; log_warn "    (non-TTY: defaulting to local)"; }
            case "$choice" in
                u|U)
                    cp "$tgt_file" "$tgt_file.tad-conflict-backup" 2>/dev/null || true
                    atomic_install_file "$src_file" "$tgt_file" || return 1
                    updated=$((updated + 1))
                    log_info "    (backup saved: ${rel}.tad-conflict-backup)"
                    ;;
                d|D)
                    diff -u --label "LOCAL: $skill_name/$rel" --label "UPSTREAM: $skill_name/$rel" \
                        "$tgt_file" "$src_file" 2>/dev/null || true
                    echo "    File: $skill_name/$rel"
                    local choice2=""
                    read -p "    Keep YOUR version (l) / Use NEW upstream (u)? [l]: " choice2 </dev/tty 2>/dev/null || { choice2="l"; log_warn "    (non-TTY: defaulting to local)"; }
                    if [ "$choice2" = "u" ] || [ "$choice2" = "U" ]; then
                        cp "$tgt_file" "$tgt_file.tad-conflict-backup" 2>/dev/null || true
                        atomic_install_file "$src_file" "$tgt_file" || return 1
                        updated=$((updated + 1))
                        log_info "    (backup saved: ${rel}.tad-conflict-backup)"
                    else
                        modified=$((modified + 1))
                    fi
                    ;;
                *)
                    modified=$((modified + 1))
                    ;;
            esac
            ;;
    esac
}

# resolve_pack_dir <name> — find the skill dir under .agents/skills
resolve_pack_dir() {
    local name="$1"
    if [ -d ".agents/skills/$name" ]; then echo ".agents/skills/$name"
    else return 1
    fi
}

# fork_pack <name> — mark a pack as forked (skipped on future installs)
fork_pack() {
    local name="$1"
    case "$name" in */*|..|.) echo "tad.sh: invalid pack name '$name'" >&2; exit 1 ;; esac

    local skill_dir
    skill_dir="$(resolve_pack_dir "$name")" || {
        echo "tad.sh: pack '$name' not found in .agents/skills/" >&2; exit 1
    }
    local meta_file="$skill_dir/.tad-pack-meta.yaml"

    if [ ! -f "$meta_file" ]; then
        echo "tad.sh: no meta file for '$name'. Run 'tad.sh --yes' first to generate baseline." >&2; exit 1
    fi

    local current
    current="$(grep '^sync_policy:' "$meta_file" 2>/dev/null | sed 's/sync_policy:[[:space:]]*//' | tr -d '[:space:]"' || true)"
    if [ "$current" = "forked" ]; then
        echo "'$name' is already forked"; exit 0
    fi
    # A meta with no sync_policy line (0 bytes or damaged): the sed below would
    # change nothing, so refuse instead of reporting a false success.
    if ! grep -q '^sync_policy:' "$meta_file" 2>/dev/null; then
        echo "tad.sh: cannot fork '$name': .agents/skills/$name/.tad-pack-meta.yaml has no sync_policy line (the file is empty or damaged); nothing was changed. Restore it from a backup made before it was damaged, or run the update with --force to write a new one, then run --fork-pack again." >&2
        exit 1
    fi

    sed -i.bak "s/^sync_policy:.*/sync_policy: forked/" "$meta_file" && rm -f "$meta_file.bak" # RM-OK:fork-sed-bak
    echo "✓ '$name' forked — will be skipped on future installs"
}

# unfork_pack <name> — restore a forked pack to upstream
unfork_pack() {
    local name="$1"
    case "$name" in */*|..|.) echo "tad.sh: invalid pack name '$name'" >&2; exit 1 ;; esac

    local skill_dir
    skill_dir="$(resolve_pack_dir "$name")" || {
        echo "tad.sh: pack '$name' not found in .agents/skills/" >&2; exit 1
    }
    local meta_file="$skill_dir/.tad-pack-meta.yaml"

    if [ ! -f "$meta_file" ]; then
        echo "tad.sh: no meta file for '$name'." >&2; exit 1
    fi

    local current
    current="$(grep '^sync_policy:' "$meta_file" 2>/dev/null | sed 's/sync_policy:[[:space:]]*//' | tr -d '[:space:]"' || true)"
    if [ "$current" != "forked" ]; then
        echo "'$name' is not forked (current: ${current:-upstream})"; exit 0
    fi

    sed -i.bak "s/^sync_policy:.*/sync_policy: upstream/" "$meta_file" && rm -f "$meta_file.bak" # RM-OK:unfork-sed-bak
    echo "✓ '$name' unforked — will follow upstream on next install"
}

# list_packs — show all installed packs with sync status
list_packs() {
    local skill_base=".agents/skills"
    [ ! -d "$skill_base" ] && echo "No .agents/skills/ directory found" >&2 && exit 1

    printf '%-24s %-11s %-15s %s\n' "Pack" "Policy" "Baseline" "Files"
    printf '%.0s─' {1..60}; echo

    local total=0 forked_count=0
    local sd
    for sd in "$skill_base"/*/; do
        [ -d "$sd" ] || continue
        local name
        name="$(basename "$sd")"
        local meta="$sd/.tad-pack-meta.yaml"
        [ ! -f "$meta" ] && [ ! -f ".tad/capability-packs/pack-registry.yaml" ] && continue
        if [ -f ".tad/capability-packs/pack-registry.yaml" ]; then
            grep -qF "name: \"${name}\"" ".tad/capability-packs/pack-registry.yaml" 2>/dev/null || continue
        elif [ ! -f "$meta" ]; then
            continue
        fi

        total=$((total + 1))
        local policy="—" baseline="—" file_count="—"
        if [ -f "$meta" ]; then
            policy="$(grep '^sync_policy:' "$meta" 2>/dev/null | sed 's/sync_policy:[[:space:]]*//' | tr -d '[:space:]"' || true)"
            [ -z "$policy" ] && policy="upstream"
            baseline="$(grep '^baseline_source:' "$meta" 2>/dev/null | sed 's/baseline_source:[[:space:]]*//' | tr -d '[:space:]"' || true)"
            [ -z "$baseline" ] && baseline="—"
            file_count="$(grep -c '^  - path:' "$meta" 2>/dev/null)" || file_count=0
            [ "$policy" = "forked" ] && forked_count=$((forked_count + 1))
        else
            policy="no meta"
        fi
        printf '%-24s %-11s %-15s %s\n' "$name" "$policy" "$baseline" "$file_count"
    done

    printf '%.0s─' {1..60}; echo
    local upstream_count=$((total - forked_count))
    echo "$total packs ($upstream_count upstream, $forked_count forked)"
}

# pack_meta_empty_precheck <src> — read-only: before the first project write, name the
# pack metas in the target skill dir that are 0 bytes (count and names), then go on.
# Reads names and sizes only: opens no meta, writes nothing, never stops the run.
pack_meta_empty_precheck() {
    local src="$1"
    local skill_base="${TARGET_SKILL_DIR:-}"
    [ -n "$skill_base" ] || return 0
    [ -d "$skill_base" ] || return 0
    local m d name found=""
    for m in "$skill_base"/*/.tad-pack-meta.yaml; do
        if [ -f "$m" ] && [ ! -s "$m" ]; then
            d="${m%/.tad-pack-meta.yaml}"
            name="${d##*/}"
            if is_pack_skill "$name" "$src"; then
                found="${found}${name}
"
            fi
        fi
    done
    [ -n "$found" ] || return 0
    # Sort in the C locale; count and join in this shell (no paste, no pipe into while).
    local sorted k=0 list="" n old_ifs="$IFS"
    sorted="$(printf '%s' "$found" | LC_ALL=C sort)"
    IFS='
'
    for n in $sorted; do
        [ -n "$n" ] || continue
        k=$((k + 1))
        if [ -z "$list" ]; then
            list="$n"
        else
            list="$list, $n"
        fi
    done
    IFS="$old_ifs"
    if [ "$k" -gt 0 ]; then
        log_warn "PACK-META-EMPTY: $k pack meta file(s) in .agents/skills are empty (0 bytes): $list"
        log_warn "PACK-META-EMPTY: an empty meta records no hashes and no fork setting, so this update keeps the files these packs already have and writes them a new meta with sync_policy: upstream (a pack you had forked is no longer marked forked: run --fork-pack <name> again for it); to have them updated instead, restore each .agents/skills/<name>/.tad-pack-meta.yaml from a backup made before it was emptied, then run the update again with --force"
    fi
    return 0
}

# Released-copy rule (4.0.13). An upgrade keeps a pack file whose bytes differ from the pack
# meta's record (Case 3 "migrated" never overwrites; Case 4 keeps "customized" files and
# conflicts). A file whose git blob id is a row of the release ledger
# $src/.tad/provenance/framework-released.tsv is an unmodified copy of a released file, so it
# is replaced from upstream instead. Never an empty file (the empty blob is a ledger row and a
# user may blank a file on purpose). Named limit: the ledger has no path column, so a file
# reverted by hand to some released copy is also updated. The ledger is validated once per
# run like claude_provenance_ready (no symlink; header rows = data rows; blob id = .sha1);
# not usable => no file is treated as released and behaviour is exactly as before.
PACK_REL_CHECKED=0
PACK_REL_LEDGER=""
PACK_REL_WHY=""
pack_released_ready() { # $1 = release source root
    local _src="$1" _l _m _want _have _hdr _rows
    if [ "$PACK_REL_CHECKED" = "1" ]; then return 0; fi
    PACK_REL_CHECKED=1
    PACK_REL_LEDGER=""
    PACK_REL_WHY=""
    if [ "${CLAUDE_SHA1_PROBED:-0}" != "1" ]; then claude_sha1_probe || true; fi
    _l="$_src/.tad/provenance/framework-released.tsv"
    _m="$_src/.tad/provenance/framework-released.sha1"
    if [ -z "${CLAUDE_SHA1_TOOL:-}" ]; then
        PACK_REL_WHY="no SHA-1 tool available"
    elif [ -L "$_l" ] || [ ! -f "$_l" ] || [ -L "$_m" ] || [ ! -f "$_m" ]; then
        PACK_REL_WHY="release ledger missing"
    else
        _want=$(LC_ALL=C tr -d ' \t\r\n' < "$_m" 2>/dev/null) || _want=""
        _have=$(claude_blob_id "$_l") || _have=""
        if [ -z "$_have" ] || [ "$_have" != "$_want" ]; then
            PACK_REL_WHY="release ledger does not match framework-released.sha1"
        else
            _hdr=$(sed -n '1s/^# schema=1 rows=\([0-9][0-9]*\)$/\1/p' "$_l" 2>/dev/null) || _hdr=""
            _rows=$(grep -vc '^#' "$_l" 2>/dev/null || true)
            _rows=$(printf '%s' "$_rows" | tr -d ' ')
            if [ -z "$_hdr" ] || [ "$_hdr" != "$_rows" ]; then
                PACK_REL_WHY="release ledger row count mismatch"
            else
                PACK_REL_LEDGER="$_l"
            fi
        fi
    fi
    if [ -z "$PACK_REL_LEDGER" ]; then
        log_warn "pack files: release ledger not usable ($PACK_REL_WHY); files that differ from the pack meta are kept as before"
    fi
    return 0
}
# pack_is_released_copy <target file> — 0 when the ledger is ready, the file is a non-empty
# regular file and its blob id is the first field of a ledger row (whole-field match).
pack_is_released_copy() {
    local _f="$1" _b
    [ -n "$PACK_REL_LEDGER" ] || return 1
    [ -f "$_f" ] && [ ! -L "$_f" ] && [ -s "$_f" ] || return 1
    _b=$(claude_blob_id "$_f") || return 1
    [ -n "$_b" ] || return 1
    PR_B="$_b" LC_ALL=C awk -F'\t' 'BEGIN { b = ENVIRON["PR_B"] } !/^#/ && $1 == b { f = 1; exit } END { exit !f }' "$PACK_REL_LEDGER" 2>/dev/null
}
# pack_released_differs <src file> <target file> — the target differs from upstream and is a released copy
pack_released_differs() {
    cmp -s -- "$1" "$2" && return 1
    pack_is_released_copy "$2"
}

# copy_pack_skill_smart <src_dir> <tgt_dir> — smart copy: compare hashes, skip customized files
# Requires PACK_STATS_* counters declared as local in the caller (bash dynamic scoping).
copy_pack_skill_smart() {
    local src_dir="$1" tgt_dir="$2"
    src_dir="${src_dir%/}"
    local skill_name
    skill_name="$(basename "$src_dir")"
    local meta_file="$tgt_dir/.tad-pack-meta.yaml"

    # Case 1a: No target dir → first install
    if [ ! -d "$tgt_dir" ]; then
        atomic_install_tree "$src_dir" "$tgt_dir" || return 1
        PACK_STATS_NEW=$((PACK_STATS_NEW + 1))
        return 0
    fi
    # Case 1b: Target exists but no meta → pre-Phase-1 install, content copy
    if [ ! -f "$meta_file" ]; then
        atomic_install_tree "$src_dir" "$tgt_dir" || return 1
        PACK_STATS_NEW=$((PACK_STATS_NEW + 1))
        return 0
    fi

    local policy baseline
    policy="$(grep '^sync_policy:' "$meta_file" 2>/dev/null | sed 's/sync_policy:[[:space:]]*//' | tr -d '[:space:]"' || true)"
    baseline="$(grep '^baseline_source:' "$meta_file" 2>/dev/null | sed 's/baseline_source:[[:space:]]*//' | tr -d '[:space:]"' || true)"

    # Case 2: Forked → skip entirely
    if [ "$policy" = "forked" ]; then
        PACK_STATS_FORKED=$((PACK_STATS_FORKED + 1))
        log_info "    $skill_name: forked (skipped)"
        return 0
    fi

    # Released-copy rule: the release source root is <src>/.agents/skills/<name> cut back.
    pack_released_ready "${src_dir%/.agents/skills/*}"

    # Case 3: Migrated → only add new files, never overwrite
    if [ "$baseline" = "migrated" ]; then
        local src_file
        while IFS= read -r src_file; do
            [ -n "$src_file" ] || continue
            local rel
            rel="${src_file#"$src_dir"/}"
            if [ ! -f "$tgt_dir/$rel" ]; then
                mkdir -p "$(dirname "$tgt_dir/$rel")"
                atomic_install_file "$src_file" "$tgt_dir/$rel" || return 1
            elif pack_released_differs "$src_file" "$tgt_dir/$rel"; then
                atomic_install_file "$src_file" "$tgt_dir/$rel" || return 1
                log_info "    $skill_name/$rel: released copy updated"
            fi
        done <<< "$(find "$src_dir" -type f -not -name '.tad-pack-meta.yaml' -not -path '*/local/*')"
        PACK_STATS_MIGRATED=$((PACK_STATS_MIGRATED + 1))
        return 0
    fi

    # Case 4: fresh_install → per-file hash comparison
    local sha_cmd
    if command -v shasum >/dev/null 2>&1; then
        sha_cmd="shasum -a 256"
    else
        sha_cmd="sha256sum"
    fi

    local modified=0 updated=0
    local src_file
    while IFS= read -r src_file; do
        [ -n "$src_file" ] || continue
        local rel
        rel="${src_file#"$src_dir"/}"

        # New upstream file (not in target) → install
        if [ ! -f "$tgt_dir/$rel" ]; then
            mkdir -p "$(dirname "$tgt_dir/$rel")"
            atomic_install_file "$src_file" "$tgt_dir/$rel" || return 1
            updated=$((updated + 1))
            continue
        fi

        # Look up installed hash from meta
        local installed_hash
        installed_hash="$(awk -v p="$rel" '
            index($0, "path: \""p"\"") > 0 {found=1; next}
            found && /sha256:/ {gsub(/.*sha256:[[:space:]]*"|"/, ""); print; exit}
        ' "$meta_file")"

        # No hash in meta → treat as customized (unknown state)
        if [ -z "$installed_hash" ]; then
            if pack_released_differs "$src_file" "$tgt_dir/$rel"; then
                atomic_install_file "$src_file" "$tgt_dir/$rel" || return 1
                log_info "    $skill_name/$rel: released copy updated"
                updated=$((updated + 1))
                continue
            fi
            modified=$((modified + 1))
            continue
        fi

        # Compare current target hash with meta's recorded hash
        local current_hash
        current_hash="$($sha_cmd "$tgt_dir/$rel" 2>/dev/null | cut -d' ' -f1)" || continue

        if [ "$current_hash" = "$installed_hash" ]; then
            # Pristine → safe to overwrite
            atomic_install_file "$src_file" "$tgt_dir/$rel" || return 1
            updated=$((updated + 1))
        elif pack_released_differs "$src_file" "$tgt_dir/$rel"; then
            # Not a local edit: an unmodified copy of a released file -> upstream
            atomic_install_file "$src_file" "$tgt_dir/$rel" || return 1
            log_info "    $skill_name/$rel: released copy updated"
            updated=$((updated + 1))
        else
            # Local was modified. Check if upstream also changed.
            local source_hash
            source_hash="$($sha_cmd "$src_file" 2>/dev/null | cut -d' ' -f1)" || { log_warn "    $skill_name/$rel: hash failed, preserving local"; modified=$((modified + 1)); continue; }

            if [ "$source_hash" = "$installed_hash" ]; then
                # Only local changed → preserve (Phase 2 behavior)
                modified=$((modified + 1))
                log_warn "    $skill_name/$rel: customized (preserved)"
            else
                # CONFLICT: both local AND upstream changed
                resolve_conflict "$skill_name" "$rel" "$tgt_dir/$rel" "$src_file"
            fi
        fi
    done <<< "$(find "$src_dir" -type f -not -name '.tad-pack-meta.yaml' -not -path '*/local/*')"

    if [ "$modified" -gt 0 ]; then
        PACK_STATS_CUSTOMIZED=$((PACK_STATS_CUSTOMIZED + 1))
    else
        PACK_STATS_UPDATED=$((PACK_STATS_UPDATED + 1))
    fi
}

# is_selected_pack <name> — return 0 if name is in the comma-separated PACKS list
is_selected_pack() {
    local name="$1"
    local IFS=','
    local p
    for p in $PACKS; do
        [ "$p" = "$name" ] && return 0
    done
    return 1
}

# verify_denylist_drift — release-time drift check (run from the TAD repo via
# `bash tad.sh --verify-denylist`). Asserts tad.sh's INLINED DENY_LIST is
# byte-identical (as a sorted set) to derive-sync-set.sh's authoritative one.
# Prevents the two copies from silently diverging (the stale-list disease at the
# installer). Exit 0 == in sync; exit 1 == DRIFT (fail the release). This is NOT
# run on a fresh install — only when the lib is present (TAD repo / dev tree).
verify_denylist_drift() {
    local lib=".tad/hooks/lib/derive-sync-set.sh"
    if [ ! -f "$lib" ]; then
        # Try alongside this script (when run from a checkout root).
        local self_dir
        self_dir="$(cd "$(dirname "$0")" && pwd)"
        lib="$self_dir/.tad/hooks/lib/derive-sync-set.sh"
    fi
    if [ ! -f "$lib" ]; then
        log_error "--verify-denylist: derive-sync-set.sh not found (run from the TAD repo root)"
        return 2
    fi

    # tad.sh's inlined DENY_LIST as a sorted set.
    local here_set lib_set
    here_set="$(printf '%s' "$TAD_DENY_LIST" | LC_ALL=C sort -u)"
    # The lib's DENY_LIST = --zero-touch ∪ --transient. Reconstruct it off the lib's
    # PUBLIC FLAG INTERFACE (cr-P1-1) rather than awk-scraping internal variable
    # names — a benign lib refactor (rename ZERO_TOUCH/TRANSIENT, fold lists, switch
    # quoting) no longer silently breaks the drift-check. The lib runs from its own
    # checkout dir; pass that as the root so its `.tad` existence guard is satisfied.
    local lib_root
    lib_root="$(cd "$(dirname "$lib")/../../.." && pwd)"
    lib_set="$(
        { bash "$lib" --zero-touch "$lib_root"
          bash "$lib" --transient "$lib_root"
        } | LC_ALL=C sort -u
    )"

    if [ "$here_set" = "$lib_set" ]; then
        log_success "--verify-denylist: tad.sh inlined DENY_LIST == derive-sync-set.sh ($(printf '%s\n' "$here_set" | grep -c . ) entries)"
        return 0
    else
        log_error "--verify-denylist: DRIFT detected between tad.sh and derive-sync-set.sh"
        echo "  --- only in tad.sh ---"  >&2
        LC_ALL=C comm -23 <(printf '%s\n' "$here_set") <(printf '%s\n' "$lib_set") | sed 's/^/    /' >&2
        echo "  --- only in derive-sync-set.sh ---" >&2
        LC_ALL=C comm -13 <(printf '%s\n' "$here_set") <(printf '%s\n' "$lib_set") | sed 's/^/    /' >&2
        return 1
    fi
}

# write_genesis_manifest — record the one-time genesis anchor for a fresh
# install (item 1.6). The migration engine uses this target-side file to
# distinguish "installed at this version; no earlier shipped hop exists" from
# a real chain gap. Never overwrite an existing anchor: its provenance is the
# original installation, not the latest upgrade.
write_genesis_manifest() {
    local genesis_file=".tad/migrations/genesis.yaml"
    if [ -e "$genesis_file" ]; then
        log_info "  → Preserving existing genesis manifest: $genesis_file"
        return 0
    fi

    mkdir -p .tad/migrations
    local installed_at install_form
    installed_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    if [ "${SOURCE_MODE:-0}" = "1" ]; then
        install_form="source"
    else
        install_form="download"
    fi

    cat > "$genesis_file" <<EOF
schema_version: 1
kind: genesis
installed_version: "$TARGET_VERSION"
installed_at: "$installed_at"
install_form: "$install_form"
installer: "tad.sh"
note: |
  Genesis anchor: this repository was fresh-installed at the version above.
  It has no pre-genesis migration history. Written once by the installer;
  upgrades never rewrite it.
EOF
    log_info "  → Wrote genesis manifest: $genesis_file"
}

# generate_target_brain_index — brain-index.md is intentionally not copied
# from the source tree (deny-listed); generate it in the target so the
# AGENTS.md Knowledge Ingress route points at a file that exists (item 1.9).
# A failure is surfaced as a warning, never silently swallowed.
generate_target_brain_index() {
    INSTALL_STEP="brain-index"
    local generator=".tad/hooks/lib/brain-index-gen.sh"
    if [ ! -f "$generator" ]; then
        log_warn "brain-index generator not present in target tree: $generator — .tad/brain-index.md was not generated"
        return 0
    fi
    if ! bash "$generator"; then
        log_warn "brain-index generation failed in target tree — .tad/brain-index.md may be missing; run bash $generator in the target repository"
    fi
}

# ============================================
# Atomic Framework Writes (v4.0.10, TASK-20261101-HF1)
# ============================================
# install_fail_line <step> <file> <reason> — the one failure line every write
# point prints before the rollback starts (v4.0.11). Printed with printf %s,
# never log_error (its echo -e would corrupt a backslash in a path). The reason
# comes last; several lines are joined with " | " and nothing is cut.
install_fail_line() {
    local _step="$1" _file="$2" _reason="${3:-}" _nl=$'\n'
    _file="${_file#./}"
    if [ -n "${TARGET_ROOT:-}" ]; then _file="${_file#"$TARGET_ROOT"/}"; fi
    _reason="${_reason%"$_nl"}"
    _reason="${_reason//$_nl/ | }"
    if [ -z "$_reason" ]; then _reason="no message from the system"; fi
    INSTALL_FAIL_NAMED=1
    printf '%s\n' "INSTALL-WRITE-FAILED step=${_step} file=${_file} reason=${_reason}"
    return 0
}

# keep_failed_stage <stage> <dst> — keep the bytes of a stage that failed
# verification or the swap in the rollback snapshot (a place the rollback's
# sweep and directory restore never reach), then remove the stage from the
# project. The snapshot dir is temp and not reboot-safe; the log says so.
# Never exits and always returns 0; what happened goes into KEPT_STAGE_*.
keep_failed_stage() {
    local _stage="$1" _dst="$2" _ok=0 _why="" _o _kept
    KEPT_STAGE_PATH=""; KEPT_STAGE_NOTE=""
    if [ -n "${ROLLBACK_SNAP:-}" ] && [ -d "$ROLLBACK_SNAP" ]; then
        case "$(basename "$ROLLBACK_SNAP")" in tad-rollback.*) _ok=1 ;; esac
    fi
    if [ "$_ok" = "1" ]; then
        KEPT_STAGE_N=$((KEPT_STAGE_N + 1))
        _kept="$ROLLBACK_SNAP/.failed-stage/${KEPT_STAGE_N}-$(basename "$_dst")"
        if ! _o="$(mkdir -p "$ROLLBACK_SNAP/.failed-stage" 2>&1)"; then
            _why="$_o"
        elif ! _o="$(cp -p -- "$_stage" "$_kept" 2>&1)"; then
            _why="$_o"
        elif ! cmp -s -- "$_stage" "$_kept"; then
            _why="the kept copy differs from the stage"
        fi
    else
        _why="no rollback snapshot exists to hold it"
    fi
    if [ -z "$_why" ]; then
        KEPT_STAGE_PATH="$_kept"
        printf '%s\n' "INSTALL-STAGE-KEPT path=${_kept} (inside the rollback snapshot in temp; not reboot-safe)"
    else
        _why="${_why//$'\n'/ | }"
        KEPT_STAGE_NOTE="$_why"
        printf '%s\n' "INSTALL-STAGE-LOST file=${_dst#./} reason=${_why}; the failed stage bytes are gone"
    fi
    if ! rm -f -- "$_stage"; then # RM-OK:kept-stage-removed
        KEPT_STAGE_LEFTOVER="${TARGET_ROOT:-$PWD}/${_stage#./}"
    fi
    return 0
}

# atomic_install_file <src_file> <dst_file> — land a framework file by
# stage → verify → rename, generalizing the update-helper swap above and
# the rollback restore helpers below: the stage lives in the DESTINATION
# directory (same filesystem, so the rename is atomic), is byte-verified
# against the source with cmp, and only then replaces the live file. A
# failed or partial write therefore never modifies the live file's bytes
# (2026-11-01 incidents: a cp EPERM truncated AGENTS.md to 0 bytes
# mid-"successful" install; a printf storm truncated pack meta files).
# The landed file carries the SOURCE's mode (cp -p): framework files are
# source-owned and replaced wholesale (Gate 2 ruling Q1). cp output is
# NOT suppressed. Returns 1 on the first failure; callers stop there.
atomic_install_file() {
    local _src="$1" _dst="$2"
    local _stage="$(dirname "$_dst")/.$(basename "$_dst").tad-new.$$"
    local _out _rc=0 _cm _sa _sb
    _out="$(cp -p -- "$_src" "$_stage" 2>&1)" || _rc=$?
    if [ "$_rc" != "0" ]; then
        install_fail_line copy "$_dst" "$_out"
        rm -f "$_stage" # RM-OK:atomic-stage-copy-fail
        return 1
    fi
    # A successful copy that still printed something (a warning) stays visible.
    if [ -n "$_out" ]; then printf '%s\n' "$_out" >&2; fi
    if ! cmp -s -- "$_src" "$_stage"; then
        _cm="$(cmp -- "$_src" "$_stage" 2>&1)" || true
        _sa="$(wc -c < "$_src" 2>/dev/null | tr -d ' ')" || _sa=""
        _sb="$(wc -c < "$_stage" 2>/dev/null | tr -d ' ')" || _sb=""
        install_fail_line verify "$_dst" "${_cm:-cmp gave no text}; source-bytes=${_sa:-unknown} stage-bytes=${_sb:-unknown}"
        keep_failed_stage "$_stage" "$_dst"
        return 1
    fi
    _rc=0
    _out="$(mv -f -- "$_stage" "$_dst" 2>&1)" || _rc=$?
    if [ "$_rc" != "0" ]; then
        install_fail_line swap "$_dst" "$_out"
        keep_failed_stage "$_stage" "$_dst"
        return 1
    fi
    if [ -n "$_out" ]; then printf '%s\n' "$_out" >&2; fi
    return 0
}

# atomic_install_tree <src_dir> <dst_dir> — merge a source tree into the
# destination with the same per-entry discipline: directories are
# created, regular files land via atomic_install_file, and symlinks are
# staged as links and renamed (tested with [ -L ] BEFORE [ -f ] so a
# dangling link travels as a link — the restore helpers' own ordering).
# Merge semantics: target-only files are never deleted, as with the
# plain recursive copies this replaces. The file walk runs in the
# current shell (herestring, the codebase idiom) so the first failure
# returns 1 immediately instead of dying in a pipeline subshell.
atomic_install_tree() {
    local _src="$1" _dst="$2"
    local _rel _s _d _stage _o
    if ! _o="$(mkdir -p "$_dst" 2>&1)"; then install_fail_line mkdir "$_dst" "$_o"; return 1; fi
    while IFS= read -r _rel; do
        [ -n "$_rel" ] || continue
        if ! _o="$(mkdir -p "$_dst/$_rel" 2>&1)"; then install_fail_line mkdir "$_dst/$_rel" "$_o"; return 1; fi
    done <<< "$(cd "$_src" && find . -mindepth 1 -type d | sed 's|^\./||')"
    while IFS= read -r _rel; do
        [ -n "$_rel" ] || continue
        _s="$_src/$_rel"; _d="$_dst/$_rel"
        if [ -L "$_s" ]; then
            _stage="$(dirname "$_d")/.$(basename "$_d").tad-new.$$"
            rm -f "$_stage" # RM-OK:atomic-link-stage-preclean
            if ! _o="$(ln -s "$(readlink "$_s")" "$_stage" 2>&1)"; then
                install_fail_line link-stage "$_d" "$_o"
                return 1
            fi
            if ! _o="$(mv -f -- "$_stage" "$_d" 2>&1)"; then
                install_fail_line link-swap "$_d" "$_o"
                rm -f "$_stage" # RM-OK:atomic-link-swap-fail
                return 1
            fi
        else
            atomic_install_file "$_s" "$_d" || return 1
        fi
    done <<< "$(cd "$_src" && find . -mindepth 1 \( -type f -o -type l \) | sed 's|^\./||')"
    return 0
}

# atomic_stamp_version <src> — the version stamp (HANDOFF §4.4): the
# target's .tad/version.txt is written exactly once per install /
# upgrade / migrate run, as the LAST write of the copy/migration
# sequence, through the atomic helper, and byte-verified against the
# source afterwards. The top-file copy loops skip version.txt and
# verify_install_complete excludes it, so a failed run leaves the
# pre-run version standing and the version advances only when the
# whole tree landed.
atomic_stamp_version() {
    local _src="$1"
    INSTALL_STEP="stamp"
    atomic_install_file "$_src/.tad/version.txt" .tad/version.txt || return 1
    if ! cmp -s "$_src/.tad/version.txt" .tad/version.txt; then
        install_fail_line stamp-verify .tad/version.txt "version.txt differs from the source after the install"
        return 1
    fi
    return 0
}

# ============================================
# Phase 4: Copy ALL Framework Files
# ============================================
# Replaces manual file-by-file copy with comprehensive sync.
# Project-specific data (active/, archive/, evidence/, project-knowledge/,
# pair-testing/, …) — the deny-list — is never overwritten.
copy_framework_files() {
    local src="$1"
    log_info "  → Syncing framework files from source..."

    # Pack smart-copy counters (visible to copy_pack_skill_smart via bash dynamic scoping
    # — do NOT call that function from a subshell/pipeline)
    local PACK_STATS_UPDATED=0 PACK_STATS_CUSTOMIZED=0 PACK_STATS_NEW=0
    local PACK_STATS_FORKED=0 PACK_STATS_MIGRATED=0 PACK_STATS_CONFLICTS=0

    # --- .tad/ framework files (copy everything except project data) ---

    # Top-level config & metadata files — DENY-LIST derived (every regular file
    # under $src/.tad/ EXCEPT TAD_TOP_DENY), NOT a fixed extension allow-list.
    # A new top-level framework file (.sh/.json/…) auto-copies — this is what
    # makes .tad/portable-extract.sh land on a fresh machine.
    #
    # AC2.6 version-floor: capture the PRE-SYNC target version BEFORE this
    # loop overwrites .tad/version.txt with the source version.
    # apply_deprecations compares deprecation entries against the OLD
    # (pre-install) version — entries newer than what the target ran are
    # inert for this run (pinned: old=2.2.0 → 2.3.0 inert; old=2.3.1 → applies).
    local pre_sync_version=""
    if [ -f ".tad/version.txt" ]; then
        pre_sync_version="$(head -1 .tad/version.txt | tr -d '[:space:]')"
    fi
    local tf
    INSTALL_STEP="sync-tad-top"
    while IFS= read -r tf; do
        [ -n "$tf" ] || continue
        # version.txt is the version stamp: it is NOT copied here — it is
        # written exactly once, last, by atomic_stamp_version (HANDOFF §4.4).
        if [ "$tf" = "version.txt" ]; then continue; fi
        atomic_install_file "$src/.tad/$tf" ".tad/$tf" || return 1
    done <<< "$(derive_framework_top_files "$src")"

    # The update helper may be the very script that started this run. Replace it by rename
    # (temp file in the same directory + mv), never by an in-place write: a running old copy
    # keeps reading its old inode and finishes with its own exit status and message.
    if [ -f ".tad/scripts/tad-update.sh" ] && [ -f "$src/.tad/scripts/tad-update.sh" ] && [ ! -L ".tad/scripts/tad-update.sh" ]; then
        local _hv_tmp=".tad/scripts/.tad-update.sh.new.$$"
        if cp "$src/.tad/scripts/tad-update.sh" "$_hv_tmp" 2>/dev/null; then
            mv -f "$_hv_tmp" ".tad/scripts/tad-update.sh" 2>/dev/null || rm -f "$_hv_tmp" # RM-OK:update-helper-swap-fail
        else
            rm -f "$_hv_tmp" # RM-OK:update-helper-copy-fail
        fi
    fi

    # Framework subdirectories — DERIVED (deny-list), not hardcoded.
    # A new framework dir (e.g. codex, capability-packs, cross-model) is
    # auto-included with ZERO edits here — fixes the omission disease that
    # the old 14-dir allow-list caused.
    local dir
    INSTALL_STEP="sync-tad-dirs"
    while IFS= read -r dir; do
        [ -n "$dir" ] || continue
        # registry-only special case: copy ONLY the registry index file, not the tree.
        if [ "$dir" = "$TAD_REGISTRY_ONLY" ]; then
            mkdir -p ".tad/$dir"
            atomic_install_file "$src/.tad/$dir/$TAD_REGISTRY_FILE" ".tad/$dir/$TAD_REGISTRY_FILE" || return 1
            continue
        fi
        if [ -d "$src/.tad/$dir" ]; then
            mkdir -p ".tad/$dir"
            # Merge the dir CONTENTS including dotfiles (.gitkeep), which a
            # bare "/*" glob misses; every entry lands atomically (HANDOFF §4.1).
            atomic_install_tree "$src/.tad/$dir" ".tad/$dir" || return 1
        fi
    done <<< "$(derive_framework_dirs "$src")"

    # --- .agents/skills framework files ---
    INSTALL_STEP="sync-skills"
    # Read extra_deny from platform-codes.yaml (file exists in $src at this point).
    local platform_deny=""
    if [ -f "$src/.tad/platform-codes.yaml" ]; then
        platform_deny="$(platform_extra_deny_all "$src/.tad/platform-codes.yaml")"
    fi

    # v3.0.0: single target (codex). No cross-platform remnant warning —
    # pre-existing downstream .claude/ trees are always left intact (never deleted).

    mkdir -p "$TARGET_SKILL_DIR"
    # Copy skill directories — respecting platform deny + pack selection
    # v3.0.0 SSOT: source is $src/.agents/skills (sole source, no mirror).
    if [ -d "$src/.agents/skills" ]; then
        local skill_dir
        for skill_dir in "$src"/.agents/skills/*/; do
            [ -d "$skill_dir" ] || continue
            local skill_name
            skill_name="$(basename "$skill_dir")"
            # Platform deny check — uses SOURCE path (.agents/skills/) to match deny-list entries
            if is_denied ".agents/skills/$skill_name" "$platform_deny"; then
                continue
            fi
            # Pack selection check (if --packs specified, only copy selected packs + non-pack skills)
            if [ -n "$PACKS" ] && is_pack_skill "$skill_name" "$src"; then
                if ! is_selected_pack "$skill_name"; then
                    continue
                fi
            fi
            # Project skill protection (knowledge-seam isolation): never
            # overwrite the project-owned `local/` tree or any skill that
            # declares `ownership: project-owned` (bare, single- or
            # double-quoted YAML forms). The `local/` skip applies only when
            # the target tree already exists — a fresh install still seeds
            # the framework `local/` scaffolds (required by the post-install
            # self-check); a re-sync never touches the project's own tree.
            if [ "$skill_name" = "local" ] && [ -e "$TARGET_SKILL_DIR/$skill_name" ]; then
                log_info "  → Preserving project skill tree: $skill_name"
                continue
            fi
            if [ -f "$TARGET_SKILL_DIR/$skill_name/SKILL.md" ] && \
               grep -qE '^[[:space:]]*ownership:[[:space:]]*["'"'"']?project-owned["'"'"']?' "$TARGET_SKILL_DIR/$skill_name/SKILL.md"; then
                log_info "  → Preserving project-owned skill: $skill_name"
                continue
            fi
            # F-06: record run-created skill dirs for rollback removal (the
            # atomic snap-restore covers pre-existing trees; these notes cover
            # surfaces that did not exist pre-run).
            local _skill_new=0
            if [ ! -e "$TARGET_SKILL_DIR/$skill_name" ]; then _skill_new=1; fi
            # Repair a self-nested copy left by an older installer under GNU cp
            # (a copy of the skill INSIDE itself). Never when the source really
            # has one, and never through a symlinked skill dir or nested symlink.
            if [ -d "$TARGET_SKILL_DIR/$skill_name/$skill_name" ] && [ ! -L "$TARGET_SKILL_DIR/$skill_name" ] \
               && [ ! -L "$TARGET_SKILL_DIR/$skill_name/$skill_name" ] \
               && [ ! -e "$src/.agents/skills/$skill_name/$skill_name" ]; then
                log_info "  → Repairing nested skill copy: $skill_name/$skill_name"
                rm -rf "$TARGET_SKILL_DIR/$skill_name/$skill_name" # RM-OK:skill-self-nested-repair
            fi
            if is_pack_skill "$skill_name" "$src"; then
                copy_pack_skill_smart "$skill_dir" "$TARGET_SKILL_DIR/$skill_name"
            else
                # Merge the CONTENTS into the existing target dir; every
                # entry lands atomically (HANDOFF §4.1).
                mkdir -p "$TARGET_SKILL_DIR/$skill_name"
                atomic_install_tree "${skill_dir%/}" "$TARGET_SKILL_DIR/$skill_name" || return 1
            fi
            if [ "$_skill_new" = "1" ] && [ -e "$TARGET_SKILL_DIR/$skill_name" ]; then
                note_created_top "$TARGET_SKILL_DIR/$skill_name"
            fi
        done
    fi
    # v3.0.0: Claude Code settings.json + workflows removed (no copy target).
    # --- Deprecation cleanup (v2.8.2) ---
    # Read .tad/deprecation.yaml and delete files listed for deprecation
    # versions ≤ current TARGET_VERSION. Previously no deprecation processing,
    # which caused 2.8.1 command file cleanup to never execute on downstream projects.
    INSTALL_STEP="deprecations"
    apply_deprecations "$src" "$pre_sync_version"

    # --- Root files from platform extra_root_files ---
    # 2026-08-16 (EPIC-20260816 Phase 2): deprecation.yaml v2.3.0 曾列 AGENTS.md，
    # 那会删除【用户拥有】的文件（agents.md 是跨厂商标准）。该条目已移除——
    # 现在 v2.3.0 只列 TAD 自己写入的文件。本段仍负责按平台安装 TAD 版根文件，
    # 但已改为「内容不同则先备份」而非无声覆盖（见下方 FR-4b 注释）。
    local root_files=""
    INSTALL_STEP="sync-root-files"
    if [ -f "$src/.tad/platform-codes.yaml" ]; then
        root_files="$(platform_root_files_all "$src/.tad/platform-codes.yaml")"
    fi
    if [ -n "$root_files" ]; then
        local rf
        local _rf_backup=""
        local _rf_ts=""
        local _rf_n=1
        local _rf_new=0
        while IFS= read -r rf; do
            [ -n "$rf" ] || continue
            if [ "$rf" = "AGENTS.md" ] && [ -L "./$rf" ] && [ -f "$src/$rf" ]; then
                # D16 (a): a symlinked AGENTS.md is the project's own link: never written through, left as it is.
                AGENTS_MD_STATE="skipped-symlink"
                log_warn "AGENTS.md: is a symlink; left untouched (the release copy was not written)"
                continue
            fi
            if [ -f "$src/$rf" ]; then
                # FR-4b (EPIC-20260816 Phase 2 / 审计 F-01 衍生): 这些是【用户可能已有】的
                # 根文件（如 AGENTS.md —— 跨厂商 agents.md 标准，Codex/Cursor/Aider/Zed 都读）。
                # 原实现用裸 cp 直接覆盖，用户版本无声丢失。改为：已存在且内容不同时先备份。
                _rf_new=0
                if [ ! -e "./$rf" ]; then _rf_new=1; fi
                if [ "$rf" = "AGENTS.md" ]; then
                    if [ "$_rf_new" = "1" ]; then AGENTS_MD_STATE="created"; else AGENTS_MD_STATE="unchanged"; fi
                fi
                if [ -f "./$rf" ] && ! cmp -s "$src/$rf" "./$rf"; then
                    # D7: AGENTS.md that is a copy TAD ever released (provenance ledger kind
                    # agents-md) is replaced without a .pre-tad copy (the run's backup holds
                    # it); one that matches no release, or cannot be checked, is kept.
                    local _rf_released=0
                    if [ "$rf" = "AGENTS.md" ] && [ ! -L "./$rf" ] && projected_released "$src" "agents-md" "$rf" "-"; then
                        _rf_released=1
                        AGENTS_MD_STATE="released-replaced"
                    fi
                    if [ "$_rf_released" != "1" ]; then
                        _rf_ts="$(date +%Y%m%d-%H%M%S)"
                        _rf_backup="./${rf}.pre-tad.${_rf_ts}"
                        _rf_n=1
                        while [ -e "$_rf_backup" ]; do _rf_backup="./${rf}.pre-tad.${_rf_ts}.$_rf_n"; _rf_n=$((_rf_n + 1)); done
                        cp "./$rf" "$_rf_backup" 2>/dev/null \
                            && { log_info "  → Backed up existing $rf → $(basename "$_rf_backup")"; note_created_top "${_rf_backup#./}"; }
                        if [ "$rf" = "AGENTS.md" ]; then
                            AGENTS_MD_SAVED="${_rf_backup#./}"
                            if [ -n "$CLAUDE_LEDGER" ]; then AGENTS_MD_STATE="project-content-kept"; else AGENTS_MD_STATE="unknown-kept"; fi
                        fi
                    fi
                fi
                atomic_install_file "$src/$rf" "./$rf" || return 1
                # F-06: a root file this run created (no pre-existing bytes)
                # is rollback-removed (snapshot restore covers the rest).
                if [ "$_rf_new" = "1" ] && [ -e "./$rf" ]; then
                    note_created_top "$rf"
                fi
            fi
        done <<< "$root_files"
    fi

    # --- Pack meta generation (Phase 1: hash manifest) ---
    INSTALL_STEP="pack-meta"
    # v3.0.0: single skill tree — meta targets only $TARGET_SKILL_DIR.
    if [ -f "$src/.tad/capability-packs/pack-registry.yaml" ]; then
        local meta_targets="$TARGET_SKILL_DIR"
        local mt
        for mt in $meta_targets; do
            [ -d "$mt" ] || continue
            local skill_dir_m
            for skill_dir_m in "$mt"/*/; do
                [ -d "$skill_dir_m" ] || continue
                local sn
                sn="$(basename "$skill_dir_m")"
                is_pack_skill "$sn" "$src" || continue
                [ -d "$src/.agents/skills/$sn" ] || { log_info "  → Pack meta skipped for $sn: no upstream skill dir"; continue; }
                generate_pack_meta "$skill_dir_m" "$src/.agents/skills/$sn"
            done
        done
    fi

    # --- Pack status summary ---
    local pack_total=$((PACK_STATS_UPDATED + PACK_STATS_CUSTOMIZED + PACK_STATS_NEW + PACK_STATS_FORKED + PACK_STATS_MIGRATED))
    if [ "$pack_total" -gt 0 ]; then
        log_info "  → Pack status: $PACK_STATS_UPDATED updated, $PACK_STATS_CUSTOMIZED customized (preserved), $PACK_STATS_NEW new, $PACK_STATS_FORKED forked, $PACK_STATS_MIGRATED migrated"
    fi
    if [ "$PACK_STATS_CONFLICTS" -gt 0 ]; then
        local effective_strategy="${RESOLVE_STRATEGY:-local}"
        if [ "$AUTO_YES" = "1" ] && [ "$effective_strategy" = "local" ]; then
            log_warn "  ⚠ $PACK_STATS_CONFLICTS file-level conflict(s) auto-preserved (local kept). Run 'tad.sh --resolve=ask' to review."
        elif [ "$effective_strategy" = "upstream" ]; then
            log_warn "  ⚠ $PACK_STATS_CONFLICTS file-level conflict(s) resolved to upstream. Backups saved as .tad-conflict-backup."
        else
            log_warn "  ⚠ $PACK_STATS_CONFLICTS file-level conflict(s) detected."
        fi
    fi

    # Codex hooks.json generation (v3.0.0: codex is the only target)
    INSTALL_STEP="hooks"
    if platform_has codex; then
        mkdir -p .codex
        # F-06: a generated hooks.json with no pre-existing bytes is
        # rollback-removed (snapshot restore covers the pre-existing case).
        local _hooks_new=0
        if [ ! -e ".codex/hooks.json" ]; then _hooks_new=1; fi
        if [ "$_hooks_new" = "1" ]; then note_created_top ".codex/hooks.json"; fi
        # Canonical copy: repo-root `.codex/hooks.json` — edit both together; drift judged semantically per publish-ops §2.5.
        # Generated via stage → rename like every framework write (HANDOFF §4.1).
        local _hooks_stage=".codex/.hooks.json.tad-new.$$"
        local _hooks_json="" _hk_out _hk_rc=0
        # Read from the heredoc, written with printf: no heredoc inside $( ), so the
        # redirect's own error can be captured without a temp file (bash 3.2).
        IFS= read -r -d '' _hooks_json <<'HOOKS_EOF' || true
{
  "description": "TAD lifecycle hooks",
  "hooks": {
    "SessionStart": [
      {
        "matcher": "startup|resume|compact",
        "hooks": [
          {
            "type": "command",
            "command": "bash .tad/hooks/startup-health.sh",
            "timeout": 30
          }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "^apply_patch$",
        "hooks": [
          {
            "type": "command",
            "command": "bash .tad/hooks/post-write-sync.sh",
            "timeout": 30
          }
        ]
      },
      {
        "matcher": "^ask_user_question$",
        "hooks": [
          {
            "type": "command",
            "command": "bash .tad/hooks/lib/askuser-capture.sh",
            "timeout": 30
          }
        ]
      }
    ]
  }
}
HOOKS_EOF
        _hk_out="$( { printf '%s' "$_hooks_json"; } 2>&1 > "$_hooks_stage" )" || _hk_rc=$?
        if [ "$_hk_rc" != "0" ]; then
            install_fail_line hooks-stage .codex/hooks.json "$_hk_out"
            rm -f "$_hooks_stage" # RM-OK:hooks-stage-write-fail
            return 1
        fi
        _hk_rc=0
        _hk_out="$(mv -f -- "$_hooks_stage" .codex/hooks.json 2>&1)" || _hk_rc=$?
        if [ "$_hk_rc" != "0" ]; then
            install_fail_line swap .codex/hooks.json "$_hk_out"
            keep_failed_stage "$_hooks_stage" .codex/hooks.json
            return 1
        fi
        log_info "  → Generated .codex/hooks.json (Codex lifecycle hooks)"
    fi

    # Count installed files for verification (exclude the zero-touch deny-list dirs).
    local count
    count=$(find .tad -type f \
        -not -path ".tad/active/*" -not -path ".tad/archive/*" \
        -not -path ".tad/evidence/*" -not -path ".tad/project-knowledge/*" \
        -not -path ".tad/pair-testing/*" | wc -l | tr -d ' ')
    log_success "  → Synced $count framework files to .tad/"

    # --- OpenCode updater-only projection (exact single-file copy + compare) ---
    project_opencode_command "$src"

    # --- Epic P3: OpenCode hooks plugin + Cursor hooks projections ---
    project_opencode_hooks_plugin "$src"
    project_cursor_hooks "$src"

    INSTALL_STEP="projection"
    # --- Claude Code projection (gated: no-ops unless --platform claude-code).
    # Order is deliberate: CLAUDE.md before hooks, so a failure in the last
    # stage leaves the first two stages' output on disk for rollback to undo.
    claude_adopt_apply "$src"
    project_claude_skills
    project_claude_md_ref
    project_claude_hooks "$src"
    project_claude_agents "$src"

    # --- AC3: post-install completeness self-check ---
    INSTALL_STEP="verify"
    verify_install_complete "$src"
}

# ============================================
# Phase 4c: Post-install completeness self-check (P2 AC3)
# ============================================
# For each DERIVED framework dir AND each DERIVED top-level file, assert it landed
# in the target. Reuses the SAME deny-list derivations so it checks exactly what was
# meant to be copied — a new framework dir/file is auto-verified, an omission is caught.
#
# Dirs are verified by `_tad_missing_from "$src/.tad/$dir" ".tad/$dir"` (the
# source tree is LOCAL at install time): an existence probe over EVERY source
# entry (dirs, files, symlink bodies, dotfiles) — this catches PARTIAL copies
# (1-of-50 files), not just an empty dir. A recursive-diff check cannot serve
# here: GNU diff dereferences symlinks during directory comparison and exits
# 2 on a DANGLING symlink (a legitimate framework payload), and BSD diff has
# no --no-dereference (see _tad_tree_equal). The presence + non-empty check
# is kept as the first branch when the dir is missing entirely.
#
# Top-level files (P1: portable-extract.sh class) are verified by `cmp -s` against
# the source — so a future top-level framework file omission is now CAUGHT here,
# closing the gap where the dir-only self-check (and P1 release-verify.sh structural)
# were blind to top-level files.
#
# FATAL under main: `return 1` propagates to set -e + the ERR trap → rollback_on_failure.
# This is the desired behavior — a broken/partial source must fail the install rather
# than leave a silently-incomplete tree.
verify_install_complete() {
    local src="$1"
    log_info "  → Post-install self-check (derived completeness + content diff)..."

    # Platform deny for skills verification scope
    local platform_deny=""
    if [ -f "$src/.tad/platform-codes.yaml" ]; then
        platform_deny="$(platform_extra_deny_all "$src/.tad/platform-codes.yaml")"
    fi

    local missing=0 checked=0 dir
    while IFS= read -r dir; do
        [ -n "$dir" ] || continue
        checked=$((checked + 1))
        if [ "$dir" = "$TAD_REGISTRY_ONLY" ]; then
            # registry-only: only the index file must exist + match source.
            if [ ! -f ".tad/$dir/$TAD_REGISTRY_FILE" ]; then
                log_warn "    ✗ MISSING: .tad/$dir/$TAD_REGISTRY_FILE (registry index)"
                missing=$((missing + 1))
            elif [ -f "$src/.tad/$dir/$TAD_REGISTRY_FILE" ] \
                 && ! cmp -s "$src/.tad/$dir/$TAD_REGISTRY_FILE" ".tad/$dir/$TAD_REGISTRY_FILE"; then
                log_warn "    ✗ MISMATCH: .tad/$dir/$TAD_REGISTRY_FILE differs from source"
                missing=$((missing + 1))
            fi
            continue
        fi
        # The source must have had the dir for us to expect it in the target.
        [ -d "$src/.tad/$dir" ] || continue
        if [ ! -d ".tad/$dir" ] || [ -z "$(ls -A ".tad/$dir" 2>/dev/null)" ]; then
            log_warn "    ✗ MISSING or EMPTY: .tad/$dir/"
            missing=$((missing + 1))
        elif ! _tad_missing_from "$src/.tad/$dir" ".tad/$dir"; then
            # One-directional existence only: flag entries MISSING from target
            # (source has but target doesn't). Target-only files (project-local
            # additions) are expected on upgrades — not an error.
            log_warn "    ✗ PARTIAL: .tad/$dir/ missing source entries (one-directional existence probe)"
            missing=$((missing + 1))
        fi
    done <<< "$(derive_framework_dirs "$src")"

    # Top-level framework files (DENY-LIST derived, any extension) — closes the
    # portable-extract.sh gap. A source top-level file missing from the target FAILS.
    local tf top_checked=0
    while IFS= read -r tf; do
        [ -n "$tf" ] || continue
        # version.txt is excluded (HANDOFF §4.4): at verify time it still
        # legitimately holds the OLD version — the stamp owns its check.
        if [ "$tf" = "version.txt" ]; then continue; fi
        top_checked=$((top_checked + 1))
        if [ ! -f ".tad/$tf" ]; then
            log_warn "    ✗ MISSING top-level file: .tad/$tf"
            missing=$((missing + 1))
        elif ! cmp -s "$src/.tad/$tf" ".tad/$tf"; then
            log_warn "    ✗ MISMATCH top-level file: .tad/$tf differs from source"
            missing=$((missing + 1))
        fi
    done <<< "$(derive_framework_top_files "$src")"

    # Verify skills — check TARGET path (platform-aware), deny with SOURCE path
    if [ -d "$src/.agents/skills" ]; then
        local skill_dir skill_name
        for skill_dir in "$src"/.agents/skills/*/; do
            [ -d "$skill_dir" ] || continue
            skill_name="$(basename "$skill_dir")"
            # Skip if denied by platform — uses SOURCE path for deny-list matching
            if is_denied ".agents/skills/$skill_name" "$platform_deny"; then
                continue
            fi
            # Skip if not a selected pack (when --packs is specified)
            if [ -n "$PACKS" ] && is_pack_skill "$skill_name" "$src"; then
                if ! is_selected_pack "$skill_name"; then
                    continue
                fi
            fi
            checked=$((checked + 1))
            if [ ! -d "$TARGET_SKILL_DIR/$skill_name" ]; then
                log_warn "    ✗ MISSING skill: $TARGET_SKILL_DIR/$skill_name/"
                missing=$((missing + 1))
            elif [ "$skill_name" != "local" ] && [ ! -L "$TARGET_SKILL_DIR/$skill_name" ] \
                 && [ -d "$TARGET_SKILL_DIR/$skill_name/$skill_name" ] \
                 && [ ! -L "$TARGET_SKILL_DIR/$skill_name/$skill_name" ] \
                 && [ ! -e "$src/.agents/skills/$skill_name/$skill_name" ] \
                 && ! { [ -f "$TARGET_SKILL_DIR/$skill_name/SKILL.md" ] && \
                        grep -qE '^[[:space:]]*ownership:[[:space:]]*["'"'"']?project-owned["'"'"']?' "$TARGET_SKILL_DIR/$skill_name/SKILL.md"; }; then
                # One level only (<name>/<name>), same predicates as the copy loop.
                log_warn "    ✗ NESTED skill: $TARGET_SKILL_DIR/$skill_name/$skill_name"
                missing=$((missing + 1))
            fi
        done
    fi

    # OpenCode updater-only command — the source owns it, so the target MUST
    # carry it byte-identically (FR-4 completeness).
    local src_op_f="$src/.opencode/commands/tad-update.md"
    if [ -f "$src_op_f" ]; then
        checked=$((checked + 1))
        if [ ! -f ".opencode/commands/tad-update.md" ]; then
            log_warn "    ✗ MISSING OpenCode command: .opencode/commands/tad-update.md"
            missing=$((missing + 1))
        elif ! cmp -s "$src_op_f" ".opencode/commands/tad-update.md"; then
            log_warn "    ✗ MISMATCH OpenCode command: .opencode/commands/tad-update.md differs from source"
            missing=$((missing + 1))
        fi
    fi

    # OpenCode hooks plugin (Epic P3) — source-owned, byte-identical required.
    local src_op_hooks_f="$src/.opencode/plugins/tad-hooks.ts"
    if [ -f "$src_op_hooks_f" ]; then
        checked=$((checked + 1))
        if [ ! -f ".opencode/plugins/tad-hooks.ts" ]; then
            log_warn "    ✗ MISSING OpenCode hooks plugin: .opencode/plugins/tad-hooks.ts"
            missing=$((missing + 1))
        elif ! cmp -s "$src_op_hooks_f" ".opencode/plugins/tad-hooks.ts"; then
            log_warn "    ✗ MISMATCH OpenCode hooks plugin: .opencode/plugins/tad-hooks.ts differs from source"
            missing=$((missing + 1))
        fi
    fi

    # Cursor hooks wiring (Epic P3) — source-owned, byte-identical required.
    local src_cu_hooks_f="$src/.cursor/hooks.json"
    if [ -f "$src_cu_hooks_f" ]; then
        checked=$((checked + 1))
        if [ ! -f ".cursor/hooks.json" ]; then
            log_warn "    ✗ MISSING Cursor hooks: .cursor/hooks.json"
            missing=$((missing + 1))
        elif ! cmp -s "$src_cu_hooks_f" ".cursor/hooks.json"; then
            log_warn "    ✗ MISMATCH Cursor hooks: .cursor/hooks.json differs from source"
            missing=$((missing + 1))
        fi
    fi

    # Claude Code projection (gated). Checks ONLY what this run claims to have
    # done: entries kept as user-owned, a skipped stage, a kept settings.json and
    # a skipped CLAUDE.md are not "missing".
    if [ "$CLAUDE_PROJECTION" = "1" ]; then
        local _cv_n _cv_names _cv_c
        # (1) skills: every skill in the shared set that was not kept has a SKILL.md behind its entry
        if [ "$CLAUDE_SKILLS_SKIPPED" != "1" ]; then
            _cv_names=$(claude_skill_set) || _cv_names=""
            while IFS= read -r _cv_n; do
                [ -n "$_cv_n" ] || continue
                case "$CLAUDE_KEPT_NAMES" in *" $_cv_n "*) continue ;; esac
                checked=$((checked + 1))
                if [ ! -f ".claude/skills/$_cv_n/SKILL.md" ]; then
                    log_warn "    ✗ MISSING Claude skill entry: .claude/skills/$_cv_n/SKILL.md"
                    missing=$((missing + 1))
                fi
            done <<EOF
$_cv_names
EOF
        fi
        # (2) hooks: when this run neither kept nor skipped, the file is the template
        case "$CLAUDE_HOOKS_STATE" in
            registered|current)
                checked=$((checked + 1))
                if [ -L ".claude/settings.json" ] || [ ! -f ".claude/settings.json" ]; then
                    log_warn "    ✗ MISSING Claude hooks: .claude/settings.json"
                    missing=$((missing + 1))
                elif ! cmp -s "$src/.tad/templates/claude/settings.json" ".claude/settings.json"; then
                    log_warn "    ✗ MISMATCH Claude hooks: .claude/settings.json differs from the template"
                    missing=$((missing + 1))
                fi ;;
        esac
        # (2b) adoption: every adopted skill is now a link to the canonical copy (or a TAD
        #      pointer), an adopted settings.json is the template, an adopted CLAUDE.md
        #      carries the reference. Entries already moved back (REVERTED) do not count.
        if [ -n "$CLAUDE_ADOPT_DIR" ] && [ -f "$CLAUDE_ADOPT_DIR/done.tsv" ]; then
            local _cv_rel _cv_tomb _cv_name _cv_set
            _cv_set=" $(claude_skill_set | tr '\n' ' ') "
            while IFS=$'\t' read -r _cv_rel _cv_tomb; do
                [ -n "$_cv_rel" ] || continue
                if [ "$_cv_rel" = "REVERTED" ]; then continue; fi
                if grep -F -x -q -e "$(printf 'REVERTED\t%s' "$_cv_rel")" -- "$CLAUDE_ADOPT_DIR/done.tsv" 2>/dev/null; then continue; fi
                case "$_cv_rel" in
                    .claude/skills/*)
                        _cv_name="${_cv_rel##*/}"
                        case "$_cv_set" in *" $_cv_name "*) ;; *) continue ;; esac
                        checked=$((checked + 1))
                        if [ -L "$_cv_rel" ]; then
                            if [ "$(readlink "$_cv_rel" 2>/dev/null || true)" != "../../.agents/skills/$_cv_name" ]; then
                                log_warn "    ✗ ADOPTED skill $_cv_name does not point at .agents/skills/$_cv_name"
                                missing=$((missing + 1))
                            fi
                        elif [ -d "$_cv_rel" ] && claude_is_tad_pointer "$_cv_rel" "$_cv_name"; then :
                        else
                            log_warn "    ✗ ADOPTED skill $_cv_name was not replaced by a link or a TAD pointer"
                            missing=$((missing + 1))
                        fi ;;
                    .claude/settings.json)
                        checked=$((checked + 1))
                        if [ -L "$_cv_rel" ] || [ ! -f "$_cv_rel" ] || ! cmp -s "$src/.tad/templates/claude/settings.json" "$_cv_rel"; then
                            log_warn "    ✗ ADOPTED .claude/settings.json is not the current template"
                            missing=$((missing + 1))
                        fi ;;
                esac
            done < "$CLAUDE_ADOPT_DIR/done.tsv"
        fi
        if [ "$CLAUDE_ADOPT_MD_DONE" = "1" ]; then
            checked=$((checked + 1))
            if [ -L "CLAUDE.md" ] || [ ! -f "CLAUDE.md" ] || [ "$(grep -Ec '^@AGENTS\.md[[:space:]]*$' CLAUDE.md || true)" -lt 1 ]; then
                log_warn "    ✗ ADOPTED CLAUDE.md carries no @AGENTS.md reference"
                missing=$((missing + 1))
            fi
        fi
        # (2c) sub-agents: each valid source definition is identical in the target,
        #      was kept as it was, or the whole stage was skipped. Not checked under sticky.
        if [ "${CLAUDE_STICKY:-0}" != "1" ] && [ "$CLAUDE_AGENTS_STATE" = "done" ]; then
            local _cv_af _cv_an
            for _cv_af in "$src"/.tad/agents/claude/*.md; do
                if [ -L "$_cv_af" ] || [ ! -f "$_cv_af" ]; then continue; fi
                _cv_an="${_cv_af##*/}"
                claude_skill_name_ok "${_cv_an%.md}" || continue
                case " $CLAUDE_AGENT_KEPT_NAMES" in *" $_cv_an "*) continue ;; esac
                checked=$((checked + 1))
                if [ -L ".claude/agents/$_cv_an" ] || ! cmp -s "$_cv_af" ".claude/agents/$_cv_an"; then
                    log_warn "    ✗ MISSING Claude agent definition: .claude/agents/$_cv_an"
                    missing=$((missing + 1))
                fi
            done
        fi
        # (3) CLAUDE.md reference: only when not skipped, CLAUDE.md and AGENTS.md are regular files
        if [ "$CLAUDE_MD_STATE" != "skipped" ] && [ ! -L "CLAUDE.md" ] && [ -f "CLAUDE.md" ] \
           && [ ! -L "AGENTS.md" ] && [ -f "AGENTS.md" ]; then
            checked=$((checked + 1))
            _cv_c=$(grep -Ec '^@AGENTS\.md[[:space:]]*$' CLAUDE.md || true)
            if [ "${_cv_c:-0}" -lt 1 ]; then
                log_warn "    ✗ MISSING CLAUDE.md reference: no @AGENTS.md line"
                missing=$((missing + 1))
            fi
        fi
    fi

    if [ "$missing" -eq 0 ]; then
        log_success "    ✓ Self-check passed: $checked derived paths (diff-clean) + $top_checked top-level files present (platform: $PLATFORM)"
    else
        log_error "    ✗ Self-check FAILED: $missing missing/partial/mismatched derived path(s)"
        log_error "      The install is INCOMPLETE — re-run the installer or report this."
        return 1
    fi
}

# ============================================
# Phase 4a: Migration Engine
# ============================================
# Calls migration-engine.sh to apply version-specific migrations (delete/rename).
# Engine is the SOLE executor of migration logic — no inline delete/rename here.
# Exit codes: 0=success, 1=execution error (warn), 2=manifest invalid (warn).
# Uses || to suppress ERR trap (bash 3.2: set +e does NOT suppress armed trap).
call_migration_engine() {
    INSTALL_STEP="migration"
    local src="$1"
    local old_ver="$2"
    local new_ver="$3"

    # Skip if no old version (fresh install) or same version
    if [ "$old_ver" = "none" ] || [ "$old_ver" = "$new_ver" ]; then
        return 0
    fi

    local engine="$src/.tad/hooks/lib/migration-engine.sh"
    if [ ! -f "$engine" ]; then
        log_warn "  → Migration engine not found in source; skipping migration"
        return 0
    fi

    log_info "  → Running migration engine ($old_ver → $new_ver)..."

    # ERR trap bypass: || engine_rc=$? is POSIX-guaranteed to suppress
    # the ERR trap in bash 3.2 (set +e does NOT suppress an armed trap).
    local engine_rc=0
    bash "$engine" --from "$old_ver" --to "$new_ver" --target . --source "$src" || engine_rc=$?

    case $engine_rc in
        0)
            log_success "  → Migration completed successfully"
            ;;
        2)
            log_warn "  → Migration skipped: manifest invalid or chain gap (exit 2)"
            log_warn "    If upgrading from a very old version, consider a clean reinstall"
            ;;
        1)
            log_warn "  → Migration had execution errors (exit 1)"
            log_warn "    Backup exists in .tad-backup/ for recovery"
            ;;
        *)
            log_warn "  → Migration returned unexpected exit code: $engine_rc"
            ;;
    esac
}

# ============================================
# Phase 4b: Apply Deprecations (v2.8.2+)
# ============================================
# Reads .tad/deprecation.yaml and removes files listed for versions ≤ the
# comparison version: the pre-install target version when the target had one
# (AC2.6 floor — entries newer than what the target ran are inert for this
# run), else the source version (fresh install). Simple semver parser — no
# yq dependency. Safe: deletion errors are non-fatal.
apply_deprecations() {
    local src="$1"
    local old_version="${2:-}"
    local dep_file="$src/.tad/deprecation.yaml"

    [ -f "$dep_file" ] || return 0

    # AC2.6 version-floor: compare against the OLD (pre-install, pre-sync)
    # target version passed by the caller. Entries newer than what the target
    # ran are inert for this run (old=2.2.0 → 2.3.0 inert; old=2.3.1 → the 3
    # TAD-owned 2.3.0 paths apply). Empty old (fresh install) falls back to
    # the file reads below (post-sync source version — inert by absence).
    local current_version
    if [ -n "$old_version" ]; then
        current_version="$old_version"
    elif [ -f ".tad/version.txt" ]; then
        current_version=$(head -1 .tad/version.txt | tr -d '[:space:]')
    elif [ -f "$src/.tad/version.txt" ]; then
        current_version=$(head -1 "$src/.tad/version.txt" | tr -d '[:space:]')
    else
        current_version="${TARGET_VERSION}"
    fi

    log_info "  → Applying deprecations for versions ≤ $current_version..."

    # ── F-02: route deletions through migration-engine's guard chain ──────────
    # Rationale: apply_deprecations previously deleted with an unguarded recursive
    # remove, bypassing the containment + zero-touch guards that already exist in
    # migration-engine.sh. Guarding must live at the EXECUTION point (after path
    # resolution), not at the declaration layer — see
    # patterns/ac-verification.md "五版全败" (2026-08-16).
    #
    # Sourced INSIDE this function (not at top level): the engine defines main(),
    # which at top level would silently replace the installer's main() and make the
    # installer print engine usage and exit 2 (Gate 2 round-3 sandbox finding).
    # The engine's `main "$@"` is BASH_SOURCE-guarded so sourcing does not run it.
    local engine="$src/.tad/hooks/lib/migration-engine.sh"
    local backup_base=""
    if [ -f "$engine" ]; then
        # shellcheck source=/dev/null
        source "$engine"
        # Engine line 15 resets TARGET/SOURCE/FROM_VER/TO_VER on source →
        # these MUST be assigned AFTER the source, not before.
        TARGET="$(pwd)"
        SOURCE="$src"
        # do_backup reads TARGET/M_FROM/M_TO (all three REQUIRED — an unset one is a
        # fatal `unbound variable` that neither `|| rc=$?` nor the ERR trap can catch).
        # <from>-to-<to>-deprecations keeps this backup namespace distinct from
        # call_migration_engine's (${old_ver}-to-${new_ver}), so paths present in both
        # manifests are not refused by do_backup's "refuse to overwrite existing
        # backup" check. from = the pre-install version (or "none" on a fresh install),
        # to = the version being installed; a same-version run is <v>-to-<v>-deprecations.
        # do_backup's containment check builds the path from M_FROM/M_TO, so the real
        # backup_base below must use the same two values.
        M_FROM="${old_version:-none}"
        M_TO="${TARGET_VERSION}-deprecations"
        backup_base="$TARGET/.tad-backup/${M_FROM}-to-${M_TO}"
        # ZT_LIST must come from derive-sync-set.sh (FR-4). Omitting this call fails
        # OPEN: an empty ZT_LIST makes check_zero_touch pass everything.
        #
        # load_zero_touch exits 2 when the authority is unreadable — a hard exit that
        # bypasses `|| rc=$?` AND the rollback trap, killing the installer mid-run and
        # leaving a half-updated target (files copied, version.txt not yet updated).
        # Fail-closed is the right DIRECTION for a deletion path, but killing the whole
        # install is disproportionate and asymmetric with the engine-missing branch below.
        # So: probe the authority in a SUBSHELL first (its exit 2 dies with the subshell),
        # and degrade to warn+skip when it is unusable. Skipping deprecations is equally
        # fail-closed — no authority means nothing gets deleted.
        # `trap - ERR` inside the probe: the subshell inherits the armed rollback trap,
        # and rollback_on_failure runs with cwd=target (it would wipe .tad). No command
        # in load_zero_touch can currently trip it, but disarming costs one word and
        # removes the whole class.
        if ( trap - ERR; load_zero_touch "$src" ) >/dev/null 2>&1; then
            load_zero_touch "$src"
        else
            log_warn "  → Zero-touch authority unavailable; deprecations skipped (nothing deleted)"
            return 0
        fi
    else
        log_warn "  → Migration engine not found in source; deprecations skipped (guarded deletion unavailable)"
        return 0
    fi

    local deleted=0
    local refused=0
    local current_dep_version=""
    local in_files=0

    # Very simple YAML parser: we process one deprecation version at a time.
    # When we encounter a version key (e.g. "  \"2.8.2\":"), we record it.
    # When we encounter "    files:", we start reading file paths.
    # File paths are lines starting with "      - " (YAML list item).
    while IFS= read -r line; do
        # Match version key: e.g.   "2.8.2":
        if printf '%s' "$line" | grep -qE '^[[:space:]]+"[0-9]+\.[0-9]+\.[0-9]+":'; then
            current_dep_version=$(printf '%s' "$line" | sed -E 's/^[[:space:]]+"([0-9]+\.[0-9]+\.[0-9]+)".*/\1/')
            in_files=0
            continue
        fi
        # Match files: line
        if printf '%s' "$line" | grep -qE '^[[:space:]]+files:[[:space:]]*$'; then
            in_files=1
            continue
        fi
        # Non-file line (description, date, note) → exit files section
        if [ "$in_files" = "1" ] && printf '%s' "$line" | grep -qE '^[[:space:]]+[a-z_]+:'; then
            in_files=0
            continue
        fi
        # File list item: e.g.       - ".codex/hooks.json"
        if [ "$in_files" = "1" ] && printf '%s' "$line" | grep -qE '^[[:space:]]+-[[:space:]]+'; then
            # Only process if dep_version ≤ current_version (version_le uses sort -V)
            if version_le "$current_dep_version" "$current_version"; then
                local target
                target=$(printf '%s' "$line" | sed -E 's/^[[:space:]]+-[[:space:]]+//' | tr -d '"')
                # claude-code platform only: entries under .claude/ and the
                # .codex/hooks.json entry are skipped. They match by FILE NAME
                # (e.g. .claude/commands/research.md) and would remove user files
                # in the directory where Claude Code users keep their own commands;
                # the .codex entry would drop Codex hook wiring that this platform
                # does not regenerate. Other platforms keep the existing behaviour.
                if [ "${CLAUDE_PROJECTION:-0}" = "1" ]; then
                    case "$target" in
                        .claude|.claude/*|.codex/hooks.json)
                            if [ -e "$target" ] || [ -L "$target" ]; then
                                log_info "CLAUDE-DEPRECATION-SKIPPED $target"
                            fi
                            continue ;;
                    esac
                fi
                # Other platforms: a deprecated .claude/commands/<file> is deleted only
                # when the provenance ledger proves TAD shipped exactly these bytes.
                # A file the user put there under the same name stays.
                case "$target" in
                    .claude/commands/*)
                        if [ -e "$target" ] || [ -L "$target" ]; then
                            local _cmd_why
                            claude_provenance_ready "$src"
                            _cmd_why="$(claude_cmd_keep_reason "$src" "$target")"
                            if [ -n "$_cmd_why" ]; then
                                log_warn "CLAUDE-CMD-KEPT $target ($_cmd_why)"
                                continue
                            fi
                        fi ;;
                esac
                if [ -e "$target" ]; then
                    local rc=0
                    # Traversal / self-reference pre-check BEFORE do_backup.
                    # check_containment only inspects the PARENT of "$base/$p", which
                    # degenerates for paths that resolve back to base itself ("..", ".",
                    # "./", "a/./"), so such an entry would reach do_backup and get
                    # cp -a'd — for "./" that is a RECURSIVE self-copy of the whole
                    # target into its own .tad-backup (nests until the path is too long)
                    # and makes every later entry in the run fail with "backup already
                    # exists". Predicate (^|/)\.\.?(/|$) covers "." and ".." in every
                    # position; plain names like "..foo" / "..." / ".foo" stay allowed.
                    # Deliberately NARROWER than the engine's validate_path: that one
                    # also enforces a prefix allow-list and rejects trailing slashes,
                    # which would refuse the legitimate entry ".tad/codex/schemas/"
                    # (1 of 82) and break NFR4. Verified: this predicate rejects 0 of
                    # the 82 real manifest entries.
                    if printf '%s' "$target" | grep -qE '(^|/)\.\.?(/|$)'; then
                        printf 'REJECT: path traversal or self-reference: %s\n' "$target" >&2
                        rc=1
                    fi
                    # ERR trap bypass: `|| rc=$?` is POSIX-guaranteed to suppress the
                    # armed ERR trap (set +e does NOT). Without this, a single refused
                    # entry would fire rollback_on_failure (which wipes .tad and exits 1),
                    # destroying the whole install (FR-3 / hard-prohibition #5).
                    #
                    # do_backup runs BEFORE the guards (same order as the engine's own
                    # delete flow, migration-engine.sh:898-899), so a refused entry has
                    # already been cp -a'd into .tad-backup by the time we learn it is
                    # refused. For a zero-touch path that means a COPY of the user's
                    # private data (e.g. .tad/memory) is left behind in a directory the
                    # target project does not necessarily gitignore — the guard saved the
                    # original but leaked a duplicate. So: if this run created the backup
                    # and the entry was then refused, remove that copy again.
                    local backup_preexisted=0
                    [ -e "$backup_base/$target" ] && backup_preexisted=1
                    [ "$rc" -eq 0 ] && { do_backup "$target" "$backup_base" || rc=$?; }
                    [ "$rc" -eq 0 ] && { guarded_remove "$TARGET/$target" "$backup_base/$target" "$target" "$TARGET" || rc=$?; }
                    if [ "$rc" -ne 0 ] && [ "$backup_preexisted" -eq 0 ] && [ -e "$backup_base/$target" ]; then
                        # find -depth -delete (not a recursive rm) so the AC that forbids
                        # unguarded recursive removal inside this function stays meaningful:
                        # the only thing removed here is the copy THIS run just made under
                        # .tad-backup, never anything in the target project itself.
                        # `|| true` because find exits 1 when the path is already gone,
                        # which would trip the ERR trap under set -e.
                        find "$backup_base/$target" -depth -delete 2>/dev/null || true # RM-OK:deprecation-backup-copy-purge
                    fi
                    if [ "$rc" -eq 0 ]; then
                        deleted=$(( deleted + 1 ))
                        # removed.txt: one removed path per line, in removal order.
                        printf '%s\n' "$target" >> "$backup_base/removed.txt" || log_warn "  ⚠ could not append to $backup_base/removed.txt"
                    else
                        refused=$(( refused + 1 ))
                        log_warn "  ⚠ refused (rc=$rc): $target"
                    fi
                fi
            fi
        fi
    done < "$dep_file"

    if [ "$deleted" -gt 0 ]; then
        log_success "  → Removed $deleted deprecated file(s)"
    else
        log_info "  → No deprecated files to remove"
    fi
    if [ "$refused" -gt 0 ]; then
        log_warn "  → $refused deprecated path(s) refused by guards (see ABORT lines above)"
    fi
}

# Compare two semver versions: returns 0 if $1 ≤ $2, 1 otherwise
version_le() {
    local v1="$1"
    local v2="$2"
    # Sort the two versions and see if v1 comes first (or equal)
    [ "$(printf '%s\n%s\n' "$v1" "$v2" | sort -V | head -1)" = "$v1" ]
}

# ============================================
# Phase 6b: Validation
# ============================================
validate_generated_configs() {
    log_info "Validating generated configurations..."

    local errors=0

    # Check required files exist
    for file in ".tad/config.yaml" ".tad/version.txt"; do
        if [ ! -f "$file" ]; then
            log_error "Missing required file: $file"
            ((errors++))
        fi
    done

    # Check skills directory
    if [ ! -d ".tad/skills" ]; then
        log_error "Missing skills directory"
        ((errors++))
    fi

    # Check agents directory
    if [ ! -d ".tad/agents" ]; then
        log_error "Missing agents directory"
        ((errors++))
    fi

    # Check templates directory
    if [ ! -d ".tad/templates" ]; then
        log_error "Missing templates directory"
        ((errors++))
    fi

    # Check skills directory (commands migrated to skills in v2.8.1)
    if [ ! -d "$TARGET_SKILL_DIR" ]; then
        log_error "Missing $TARGET_SKILL_DIR directory"
        ((errors++))
    fi

    if [ $errors -gt 0 ]; then
        return 1
    fi

    log_success "All configurations validated"
}

# ============================================
# Phase 7: Rollback on Failure (F-06: coverage-extended, absolutized, atomic)
# ============================================
# snap_one <relpath> — copy an existing target surface into ROLLBACK_SNAP and
# record its EXACT relpath in .manifest. Step-2 restores manifest entries at
# their recorded granularity ONLY (R2 P0-1: a snapshotted FILE must never
# trigger a wholesale restore of its parent dir — that wiped unsnapshotted
# user siblings like .codex/config.toml).
snap_one() {
    local _p="$1"
    if [ -e "$_p" ]; then
        mkdir -p "$ROLLBACK_SNAP/$(dirname "$_p")"
        cp -R "$_p" "$ROLLBACK_SNAP/$_p"
        printf '%s\n' "$_p" >> "$ROLLBACK_SNAP/.manifest"
    fi
}

# take_rollback_snapshot — capture the absolute target root, absolutize
# BACKUP_PATH (a relative BACKUP_PATH is cwd-sensitive: the red defect), and
# snapshot EVERY surface mutated after NEED_ROLLBACK=1: .tad/ is covered by
# BACKUP_PATH; AGENTS.md + timestamped backup, skills trees, root files,
# .codex/hooks.json are snapshotted here. Runs once,
# immediately after NEED_ROLLBACK=1, before the first project mutation.
take_rollback_snapshot() {
    TARGET_ROOT="$(pwd -P)" || { log_error "cannot resolve target root for rollback snapshot"; exit 1; }
    if [ -z "$TARGET_ROOT" ] || [ "$TARGET_ROOT" = "/" ]; then
        log_error "refusing to snapshot: unsafe TARGET_ROOT ('$TARGET_ROOT')"
        exit 1
    fi
    if [ -n "${BACKUP_PATH:-}" ]; then
        case "$BACKUP_PATH" in
            /*) BACKUP_PATH_ABS="$BACKUP_PATH" ;;
            *) BACKUP_PATH_ABS="$TARGET_ROOT/$BACKUP_PATH" ;;
        esac
    fi
    # Record which top-level framework surfaces pre-exist: on rollback, a
    # framework top dir that did NOT pre-exist is entirely run-created and is
    # removed wholesale (step 4); pre-existing ones restore file-precisely.
    # v4.0.11 (D17): these records, and the D7 lists of recovery copies that
    # already existed, are made BEFORE mktemp, so a snapshot that fails later
    # never leaves them empty to be read as "did not exist". Nothing here can exit.
    local _pre _nl=$'\n'
    ROLLBACK_PRE_TOP=""
    for _pre in AGENTS.md GEMINI.md .tad .agents .codex .opencode; do
        if [ -e "$_pre" ] || [ -L "$_pre" ]; then ROLLBACK_PRE_TOP="${ROLLBACK_PRE_TOP}${_pre} "; fi
    done
    ROLLBACK_PRE_MIGRATE=" "
    for _pre in .tad-migrate-backup.*; do
        if [ -e "$_pre" ] || [ -L "$_pre" ]; then ROLLBACK_PRE_MIGRATE="${ROLLBACK_PRE_MIGRATE}${_pre} "; fi
    done
    ROLLBACK_PRE_BACKUP_STATE="absent"
    ROLLBACK_PRE_BACKUP_TOP=""
    if [ -d ".tad-backup" ]; then
        ROLLBACK_PRE_BACKUP_STATE="listed"
        ROLLBACK_PRE_BACKUP_TOP="$(ls -A .tad-backup 2>/dev/null)" || {
            ROLLBACK_PRE_BACKUP_STATE="failed"
            ROLLBACK_AUDIT_GAPS="${ROLLBACK_AUDIT_GAPS}the pre-run listing of .tad-backup failed, so this run's recovery copies cannot be told from older ones${_nl}"
        }
    fi
    ROLLBACK_SNAP="$(mktemp -d "$(resolve_tmpdir)/tad-rollback.XXXXXX")" || { log_error "rollback snapshot mktemp failed"; exit 1; }
    chmod 700 "$ROLLBACK_SNAP"
    snap_one "AGENTS.md"
    snap_one "GEMINI.md"
    snap_one ".codex/hooks.json"
    snap_one ".agents/skills"
    # D6 (6): a released copy of a projected file is now replaced in place (D8), and a
    # full Claude refresh rewrites .claude/settings.json and the agent definitions, so a
    # failed run restores them too. .claude/skills is deliberately NOT snapped: the
    # projection only creates links there (rollback_claude_projection undoes exactly
    # those) and a wholesale restore would fight the adoption tombstones.
    snap_one ".opencode/commands/tad-update.md"
    snap_one ".opencode/plugins/tad-hooks.ts"
    snap_one ".cursor/hooks.json"
    if [ "$CLAUDE_PROJECTION" = "1" ] && [ "${CLAUDE_STICKY:-0}" != "1" ]; then
        if [ -d ".claude/agents" ] && [ ! -L ".claude/agents" ]; then snap_one ".claude/agents"; fi
        if [ -f ".claude/settings.json" ] && [ ! -L ".claude/settings.json" ]; then snap_one ".claude/settings.json"; fi
    fi
    # Claude projection edits a user file in place (CLAUDE.md), so it needs a
    # snapshot. snap_one copies without -p, so the permission bits are recorded
    # separately and put back by rollback_claude_projection. A symlinked or
    # non-regular CLAUDE.md is never touched, so not snapped.
    if [ "$CLAUDE_PROJECTION" = "1" ] && [ "${CLAUDE_STICKY:-0}" != "1" ] && [ ! -L "CLAUDE.md" ] && [ -f "CLAUDE.md" ]; then
        CLAUDE_MD_SNAP_MODE=$(claude_file_mode "CLAUDE.md") || CLAUDE_MD_SNAP_MODE=""
        snap_one "CLAUDE.md"
    fi
    # D6: a pre-run copy of the generated .tad/brain-index.md, under a name outside
    # the manifest, so the audit can compare it after the restore. A copy that
    # cannot be made is recorded as a gap (never as a pass). Each statement is
    # guarded: this function runs under set -e inside the EXIT trap's path.
    if [ -f ".tad/brain-index.md" ]; then
        cp -p ".tad/brain-index.md" "$ROLLBACK_SNAP/.pre-brain-index" 2>/dev/null \
            || ROLLBACK_AUDIT_GAPS="${ROLLBACK_AUDIT_GAPS}the pre-run copy of .tad/brain-index.md could not be made, so it was not compared${_nl}"
    else
        : > "$ROLLBACK_SNAP/.pre-brain-index.absent" 2>/dev/null \
            || ROLLBACK_AUDIT_GAPS="${ROLLBACK_AUDIT_GAPS}the pre-run state of .tad/brain-index.md could not be recorded, so it was not compared${_nl}"
    fi
    # NOTE (R2 P0-2): NO snap of anything under .tad/ — .tad/ is owned SOLELY
    # by step-1 (BACKUP_PATH_ABS whole-dir restore / fresh-install removal).
    # A snap entry under .tad/ would make step-2 restore $SNAP/.tad wholesale
    # and clobber the full tree down to one file. The manifest loop below
    # additionally skips any .tad entry as defense in depth.
    # D17: this is the LAST statement. Every project write comes after it.
    ROLLBACK_SNAP_PENDING=0
}

# discard_rollback_snap — success-path only: the install verified complete,
# so the snapshot (a recovery copy) is consumed. Failure paths NEVER call
# this (a failed restore must preserve its recovery sources).
discard_rollback_snap() {
    local _s="${ROLLBACK_SNAP:-}"
    if [ -n "$_s" ] && [ -d "$_s" ]; then
        case "$(basename "$_s")" in
            tad-rollback.*) rm -rf "$_s" ;; # RM-OK:rollback-snap-consumed
        esac
    fi
    ROLLBACK_SNAP=""
}

# note_created_top <relpath> — record a run-created top-level file for
# rollback removal (only files this run created, never pre-existing bytes).
note_created_top() {
    ROLLBACK_CREATED_TOP="${ROLLBACK_CREATED_TOP:-}${1}
"
}

# _tad_missing_from <src> <dst> — one-directional EXISTENCE probe: returns
# 1 iff some entry under <src> has no counterpart in <dst>, 0 otherwise.
# The enumeration is EVERY entry `find` lists (directories themselves,
# regular files, symlink bodies, dotfiles) — deliberately NOT the
# whole-tree equality semantics of _tad_tree_equal: the caller (install
# completeness self-check) asks only "did everything that was meant to be
# copied arrive", never "are the trees identical" (target-only project
# files are legitimate). Existence is judged `[ -e ] || [ -L ]`, so a
# DANGLING symlink counts as present on either side — the exact case the
# previous recursive-diff-based check misjudged (GNU diff exits 2 on it).
_tad_missing_from() {
    local _src="$1" _dst="$2" _rel
    [ -d "$_src" ] || return 0
    while IFS= read -r _rel; do
        [ -n "$_rel" ] || continue
        if [ ! -e "$_dst/$_rel" ] && [ ! -L "$_dst/$_rel" ]; then
            return 1
        fi
    done <<< "$(cd "$_src" && find . -mindepth 1 | sed 's|^\./||')"
    return 0
}

# _tad_tree_equal <a> <b> — byte-exact tree equality probe used by the
# restore helpers' stage verification. `diff -rq` cannot serve here: GNU
# diff dereferences symlinks during directory comparison and exits 2 on a
# DANGLING symlink (a legitimate framework payload — a framework dir
# holding one failed every restore at the verify step), and BSD diff has
# no --no-dereference. This probe compares entry types, regular-file bytes
# (cmp), and symlink targets, with POSIX tools only. The restore helpers'
# contract is unchanged — only the equality probe becomes link-safe.
_tad_tree_equal() {
    local _a="$1" _b="$2"
    if [ -L "$_a" ] || [ -L "$_b" ]; then
        [ -L "$_a" ] && [ -L "$_b" ] && [ "$(readlink "$_a")" = "$(readlink "$_b")" ]
        return $?
    fi
    if [ -d "$_a" ] && [ -d "$_b" ]; then
        local _ea _eb _rel
        _ea="$(cd "$_a" && find . | LC_ALL=C sort)"
        _eb="$(cd "$_b" && find . | LC_ALL=C sort)"
        [ "$_ea" = "$_eb" ] || return 1
        while IFS= read -r _rel; do
            [ "$_rel" = "." ] && continue
            _tad_tree_equal "$_a/$_rel" "$_b/$_rel" || return 1
        done <<< "$_ea"
        return 0
    fi
    if [ -f "$_a" ] && [ -f "$_b" ]; then
        cmp -s "$_a" "$_b"
        return $?
    fi
    # Type disagreement (or a special file): never equal while either side
    # exists — callers fail loudly instead of mis-restoring.
    [ ! -e "$_a" ] && [ ! -e "$_b" ]
}

# restore_dir_entry <snap_entry> <dst_path> — atomic DIRECTORY restore via a
# same-filesystem staging dir + rename (never diff-output parsing, never a
# merging cp-over that would leave run-created extras behind): stage ← snap,
# verify stage, clear dst, rename stage → dst, re-verify. ANY failure returns
# 1 with the recovery source (snap entry / backup) ALWAYS preserved — the
# caller prints the explicit failed-state message naming it.
restore_dir_entry() {
    local _snap_e="$1" _dst="$2"
    local _stage="${_dst}.rollback-staging"
    assert_under_root "$_dst" || { log_error "Rollback REFUSED: dir restore target escapes project root: $_dst"; return 1; }
    rm -rf "$_stage" # RM-OK:rollback-stage-preclean
    if cp -R "$_snap_e" "$_stage" 2>/dev/null \
       && _tad_tree_equal "$_snap_e" "$_stage" >/dev/null 2>&1; then
        if rm -rf "$_dst"; then # RM-OK:rollback-dst-clear
            mkdir -p "$(dirname "$_dst")"
            if mv "$_stage" "$_dst" \
               && _tad_tree_equal "$_snap_e" "$_dst" >/dev/null 2>&1; then
                return 0
            fi
        fi
    fi
    rm -rf "$_stage" 2>/dev/null # RM-OK:rollback-stage-abort
    return 1
}

# restore_file_entry <snap_file> <dst_path> — atomic FILE restore (R2 P0-3):
# stage-verify-rename, never in-place cp-over (ENOSPC mid-copy truncated
# AGENTS.md/GEMINI.md with the snap preserved but dst lost).
# ANY failure returns 1 with dst either intact or explicitly failed — the
# caller prints the failed-state message naming the preserved snapshot.
restore_file_entry() {
    local _snap_f="$1" _dst="$2"
    local _stage="${_dst}.rollback-staging"
    assert_under_root "$_dst" || { log_error "Rollback REFUSED: file restore target escapes project root: $_dst"; return 1; }
    rm -f "$_stage" # RM-OK:rollback-file-stage-preclean
    if cp -R "$_snap_f" "$_stage" 2>/dev/null \
       && _tad_tree_equal "$_snap_f" "$_stage" >/dev/null 2>&1; then
        mkdir -p "$(dirname "$_dst")"
        if mv "$_stage" "$_dst" \
           && _tad_tree_equal "$_snap_f" "$_dst" >/dev/null 2>&1; then
            return 0
        fi
    fi
    rm -f "$_stage" 2>/dev/null # RM-OK:rollback-file-stage-abort
    return 1
}

# assert_under_backup_root <path> — step-1's gate for the backup path (C5).
# The pre-fix step-1 gated on assert_under_root, which by construction
# REFUSES every new-root backup (the root lives outside the project) — and
# would ACCEPT a forged backup planted inside the project. This gate checks
# the backup root instead. The root value is TAD_BACKUP_ROOT_ABS, resolved
# in-process by resolve_backup_root during this same run; it is never
# re-derived from the environment at rollback time. Three bars, all must
# pass: (1) the normalized path is strictly under the normalized backup
# root (prefix + '/' boundary); (2) the basename matches the strict
# timestamp name pattern; (3) manifest.txt is present (a complete backup —
# the manifest is written last).
assert_under_backup_root() {
    local _p="${1:-}" _root="${TAD_BACKUP_ROOT_ABS:-}"
    [ -n "$_p" ] && [ -n "$_root" ] || return 1
    local _pn _rn
    _pn="$(cd "$_p" 2>/dev/null && pwd -P)" || return 1
    _rn="$(cd "$_root" 2>/dev/null && pwd -P)" || return 1
    [ -n "$_pn" ] && [ "$_pn" != "/" ] && [ "$_pn" != "$_rn" ] || return 1
    _literal_has_prefix "$_pn/" "$_rn/" || return 1
    printf '%s' "$(basename "$_pn")" | grep -Eq '^[0-9]{8}_[0-9]{6}(\.[0-9]+)?$' || return 1
    [ -f "$_pn/manifest.txt" ] || return 1
    return 0
}

rollback_on_failure() {
    # v4.0.11: no further signal may stop a restore midway and lose the
    # conclusion (SIGKILL stays available). Everything new below is inline on
    # purpose: the fixture sources this function alone with a few stubs.
    trap '' INT TERM HUP
    local _nl=$'\n'
    if [ "${INSTALL_FAIL_NAMED:-0}" != "1" ]; then
        # Catch-all: no write point named the failure. Say what is known and
        # that the reason was not captured; never name a file as the failed one.
        local _ie_st _ie_cmd
        if [ -n "${INSTALL_SIGNAL:-}" ]; then
            _ie_st="signal ${INSTALL_SIGNAL} (${INSTALL_LAST_STATUS:-unavailable})"
        elif [ -z "${INSTALL_LAST_STATUS:-}" ] || [ "${INSTALL_LAST_STATUS:-}" = "0" ]; then
            _ie_st="unavailable"
        else
            _ie_st="$INSTALL_LAST_STATUS"
        fi
        _ie_cmd="${INSTALL_LAST_CMD:-unknown}"
        _ie_cmd="${_ie_cmd//$_nl/ | }"
        printf '%s\n' "INSTALL-EXIT step=${INSTALL_STEP:-unknown} status=${_ie_st} last-command=${_ie_cmd} (unexpanded source text) reason=not captured"
    fi
    log_error "Installation failed. Rolling back..."
    log_info "Signals INT, TERM and HUP are ignored until this rollback ends (pid $$; kill -9 stops it)."
    if [ -z "${TARGET_ROOT:-}" ]; then
        TARGET_ROOT="$(pwd -P 2>/dev/null)" || TARGET_ROOT=""
    fi
    local _restored_list="" _kept_list="" _removed_list=""
    local _rb_failed_list="" _rb_backup_state="" _left_paths="" _left_untouched=""
    local _rb_skip=0 _rb_root_unsafe=0 _rb_snap_skipped=0
    if [ -z "${TARGET_ROOT:-}" ] || [ "$TARGET_ROOT" = "/" ]; then
        # D12: an unsafe root no longer exits without a result; it is a failed
        # (refused) rollback with its own conclusion below.
        log_error "Rollback REFUSED: unsafe target root ('${TARGET_ROOT:-<empty>}'). Backup preserved at '${BACKUP_PATH_ABS:-${BACKUP_PATH:-<none>}}' / snapshot '${ROLLBACK_SNAP:-<none>}'. Restore manually."
        _rb_skip=1; _rb_root_unsafe=1
        _rb_failed_list="target-root(refused) "
        if [ -n "${BACKUP_PATH_ABS:-${BACKUP_PATH:-}}" ]; then _rb_backup_state="preserved"; fi
    elif [ "${ROLLBACK_SNAP_PENDING:-0}" = "1" ]; then
        # D17: the snapshot never completed, so nothing in the project has been
        # written yet and what existed before cannot be told. Restore and remove
        # nothing; the backup stays where it is.
        log_error "Rollback: the snapshot did not complete; nothing in the project was written, so nothing is restored or removed."
        _rb_skip=1; _rb_snap_skipped=1
        local _bk_skip="${BACKUP_PATH_ABS:-${BACKUP_PATH:-}}"
        if [ -n "$_bk_skip" ] && [ -d "$_bk_skip" ]; then
            _kept_list="backup-outside-project "
            _left_paths="${_bk_skip}${_nl}"
        fi
    fi

    if [ "$_rb_skip" = "0" ]; then
    # 1. .tad/ via the absolutized backup — MANIFEST-DOMAIN restore (C6):
    # only the entries the backup actually holds are restored, each at its
    # recorded granularity (atomic stage-verify-rename per entry). The data
    # surfaces (evidence/archive/active/project-knowledge/...) are NOT in
    # the manifest by construction and are never touched here (risk card
    # REQ-3). The gate is assert_under_backup_root: the backup lives OUTSIDE
    # the project root now, so the old assert_under_root gate would refuse
    # every restore — and accept a forged in-project path instead. A failed
    # restore NEVER deletes the backup — the failed-state messages name the
    # preserved path and the failed entry.
    if [ -n "${BACKUP_PATH_ABS:-}" ] && [ -d "$BACKUP_PATH_ABS" ] \
       && [ "$BACKUP_PATH_ABS" != "/" ] && assert_under_backup_root "$BACKUP_PATH_ABS"; then
        local _rb_ok=1 _rb_e _rb_src _rb_dst _rb_kind _rb_entry_ok
        _rb_backup_state="preserved"
        # 1a. Restore each manifest entry (the version= trailer is metadata,
        # not an entry). Routing is by the BACKUP-side payload type
        # (SUPPLEMENT-1 N3) — the surviving witness of the entry's recorded
        # kind. A payload/target type disagreement is a flip: name it and
        # fail the step, never let a staging mv misland into a foreign dir.
        while IFS= read -r _rb_e; do
            [ -n "$_rb_e" ] || continue
            case "$_rb_e" in version=*) continue ;; esac
            _rb_src="$BACKUP_PATH_ABS/.tad/$_rb_e"
            _rb_dst="$TARGET_ROOT/.tad/$_rb_e"
            # Per-entry accounting (v4.0.10, HANDOFF §4.5): a failed entry
            # is recorded and the restore CONTINUES with the next entry —
            # the old break-on-first-failure left later entries unrestored
            # and unaccounted (the 2026-11-01 rollback reported FAILED
            # with restored [none] over a partially-restorable tree).
            _rb_entry_ok=1
            if [ "$_rb_e" = "$TAD_REGISTRY_ONLY/$TAD_REGISTRY_FILE" ]; then
                _rb_kind="file"   # registry-only component: file route, always (S2.3)
            elif [ -d "$_rb_src" ] && [ ! -L "$_rb_src" ]; then
                _rb_kind="dir"
            elif [ -e "$_rb_src" ] || [ -L "$_rb_src" ]; then
                _rb_kind="file"
            else
                log_error "Rollback FAILED for .tad/$_rb_e — backup payload missing; backup PRESERVED at $BACKUP_PATH_ABS; restore manually."
                _rb_entry_ok=0
            fi
            if [ "$_rb_entry_ok" = "1" ]; then
                if [ "$_rb_kind" = "dir" ]; then
                    if [ -e "$_rb_dst" ] && [ ! -d "$_rb_dst" ] && [ ! -L "$_rb_dst" ]; then
                        log_error "Rollback FAILED for .tad/$_rb_e — type flip: backup holds a directory, target holds a non-directory; backup PRESERVED at $BACKUP_PATH_ABS; restore manually."
                        _rb_entry_ok=0
                    elif ! restore_dir_entry "$_rb_src" "$_rb_dst"; then
                        log_error "Rollback FAILED for .tad/$_rb_e (stage, rename, or verify failed) — backup PRESERVED at $BACKUP_PATH_ABS; restore manually."
                        _rb_entry_ok=0
                    fi
                else
                    if [ -d "$_rb_src" ] && [ ! -L "$_rb_src" ]; then
                        log_error "Rollback FAILED for .tad/$_rb_e — backup payload is a directory where a file was recorded (flipped); backup PRESERVED at $BACKUP_PATH_ABS; restore manually."
                        _rb_entry_ok=0
                    elif [ -d "$_rb_dst" ]; then
                        log_error "Rollback FAILED for .tad/$_rb_e — type flip: backup holds a file, target holds a directory; backup PRESERVED at $BACKUP_PATH_ABS; restore manually."
                        _rb_entry_ok=0
                    elif ! restore_file_entry "$_rb_src" "$_rb_dst"; then
                        log_error "Rollback FAILED for .tad/$_rb_e (stage, rename, or verify failed) — backup PRESERVED at $BACKUP_PATH_ABS; restore manually."
                        _rb_entry_ok=0
                    fi
                fi
            fi
            if [ "$_rb_entry_ok" = "1" ]; then
                _restored_list="${_restored_list}.tad/$_rb_e "
            else
                _rb_ok=0
                _rb_failed_list="${_rb_failed_list}.tad/$_rb_e "
            fi
        done < "$BACKUP_PATH_ABS/manifest.txt"
        if [ "$_rb_ok" = "1" ]; then
            # 1b. Remove run-created .tad entries at EVERY depth (R2;
            # extends SUPPLEMENT-1 S3.4, which swept the top level only):
            # an entry is run-created iff it is absent from pre-tree.txt
            # (the backup-time FULL tree enumeration) and outside the
            # manifest domain (recorded entries, their ancestor dirs, and
            # dir entries' backup-payload subtrees — the restore step has
            # just made the target match the payload there). Existence is
            # judged by the enumerations themselves, so a created DANGLING
            # symlink is swept like any created entry and its target is
            # never touched. Deny-list surfaces are user-data territory
            # and are never swept (judged by top component); the
            # registry-only dir is deliberately NOT exempted — a
            # run-created pack tree is swept while a pre-existing one
            # keeps its body (only its registry file was restored).
            # Backups without pre-tree.txt (pre-R2) skip the sweep with a
            # WARN and delete NOTHING.
            if [ -f "$BACKUP_PATH_ABS/pre-tree.txt" ]; then
                local _rb_keep _rb_cur _rb_top _rb_mf _rb_anc
                _rb_keep="$(mktemp)"
                cat "$BACKUP_PATH_ABS/pre-tree.txt" > "$_rb_keep"
                while IFS= read -r _rb_mf; do
                    [ -n "$_rb_mf" ] || continue
                    case "$_rb_mf" in version=*) continue ;; esac
                    printf '%s\n' "$_rb_mf" >> "$_rb_keep"
                    _rb_anc="$_rb_mf"
                    while [ "$_rb_anc" != "${_rb_anc%/*}" ]; do
                        _rb_anc="${_rb_anc%/*}"
                        printf '%s\n' "$_rb_anc" >> "$_rb_keep"
                    done
                    if [ -d "$BACKUP_PATH_ABS/.tad/$_rb_mf" ] && [ ! -L "$BACKUP_PATH_ABS/.tad/$_rb_mf" ]; then
                        ( cd "$BACKUP_PATH_ABS/.tad/$_rb_mf" && find . -mindepth 1 | sed "s|^\./|$_rb_mf/|" ) >> "$_rb_keep"
                    fi
                done < "$BACKUP_PATH_ABS/manifest.txt"
                LC_ALL=C sort -u -o "$_rb_keep" "$_rb_keep"
                while IFS= read -r _rb_cur; do
                    [ -n "$_rb_cur" ] || continue
                    _rb_top="${_rb_cur%%/*}"
                    if printf '%s\n%s\n' "$TAD_DENY_LIST" "$TAD_TOP_DENY" | grep -Fxq -e "$_rb_top"; then
                        # User-data territory: no file or non-empty directory is ever
                        # touched. Only an EMPTY directory that is absent from the
                        # backup-time tree (this run's own mkdir -p of the data skeleton)
                        # goes, so a failed run leaves the tree as it found it.
                        if [ -d "$TARGET_ROOT/.tad/$_rb_cur" ] && [ ! -L "$TARGET_ROOT/.tad/$_rb_cur" ] \
                           && ! grep -Fxq -e "$_rb_cur" "$_rb_keep" && assert_under_root "$TARGET_ROOT/.tad/$_rb_cur"; then
                            rmdir "$TARGET_ROOT/.tad/$_rb_cur" 2>/dev/null || true # RM-OK:rollback-sweep-created-empty-userdir
                        fi
                        continue
                    fi
                    grep -Fxq -e "$_rb_cur" "$_rb_keep" && continue
                    if assert_under_root "$TARGET_ROOT/.tad/$_rb_cur"; then
                        if [ -d "$TARGET_ROOT/.tad/$_rb_cur" ] && [ ! -L "$TARGET_ROOT/.tad/$_rb_cur" ]; then
                            # Children were enumerated first (find -depth):
                            # A directory goes away only once it is empty,
                            # so a dir still holding kept entries survives.
                            rmdir "$TARGET_ROOT/.tad/$_rb_cur" 2>/dev/null || continue # RM-OK:rollback-sweep-created-dir
                        else
                            rm -f "$TARGET_ROOT/.tad/$_rb_cur" # RM-OK:rollback-sweep-created-file
                        fi
                        _removed_list="${_removed_list}.tad/$_rb_cur "
                    fi
                done <<< "$(cd "$TARGET_ROOT/.tad" && find . -mindepth 1 -depth | sed 's|^\./||')"
                rm -f "$_rb_keep" # RM-OK:rollback-sweep-keeplist-tmp
            else
                log_warn "Rollback: $BACKUP_PATH_ABS/pre-tree.txt missing (pre-R2 backup) — created-entry sweep skipped; NOTHING is deleted without the backup-time full-tree enumeration."
            fi
            rm -rf "$BACKUP_PATH_ABS" # RM-OK:rollback-backup-consumed
            _rb_backup_state="consumed"
            log_info "Restored from backup: $BACKUP_PATH_ABS (manifest domain verified, backup consumed)"
        else
            # Failure contract: the backup is preserved, entries already
            # restored stay restored, and the created-entry sweep does NOT
            # run on a half-restored tree (SUPPLEMENT-1 N4).
            _kept_list="${_kept_list}backup-outside-project "
            _left_paths="${_left_paths}${BACKUP_PATH_ABS}${_nl}"
        fi
    elif [ -z "${BACKUP_PATH_ABS:-}" ] && [ -d "$TARGET_ROOT/.tad" ]; then
        # Fresh install: .tad/ is entirely run-created → guarded removal.
        rm -rf "$TARGET_ROOT/.tad" # RM-OK:rollback-fresh-tad-created
        log_info "Removed run-created .tad/ (fresh-install rollback)"
        _removed_list="${_removed_list}.tad/ "
    elif [ -n "${BACKUP_PATH_ABS:-}" ]; then
        # Set but unsafe (missing / / / outside-root): refuse LOUDLY, never
        # silently skip — the operator must restore manually from the backup.
        log_error "Rollback REFUSED for .tad/: backup path unsafe ('$BACKUP_PATH_ABS'). Backup PRESERVED; restore manually."
        _rb_backup_state="preserved"
        _rb_failed_list="${_rb_failed_list}.tad/(refused) "
    fi

    # 2. Manifest-driven snapshot restore (R2 P0-1/P0-2): each recorded entry
    # restores at its RECORDED granularity — a snapshotted file restores the
    # file (never its parent dir, which would wipe unsnapshotted siblings);
    # a snapshotted dir restores wholesale (its content was fully captured).
    # `.tad` entries are skipped (owned by step-1 only). The snapshot is the
    # recovery copy — PRESERVED here regardless of outcome.
    if [ -n "${ROLLBACK_SNAP:-}" ] && [ -d "$ROLLBACK_SNAP" ] && [ -f "$ROLLBACK_SNAP/.manifest" ]; then
        local _rel _top
        while IFS= read -r _rel; do
            [ -n "$_rel" ] || continue
            case "$_rel" in .tad|.tad/*) continue ;; esac
            _top="$ROLLBACK_SNAP/$_rel"
            [ -e "$_top" ] || continue
            if [ -d "$_top" ] && [ ! -L "$_top" ]; then
                if restore_dir_entry "$_top" "$TARGET_ROOT/$_rel"; then
                    _restored_list="${_restored_list}${_rel} "
                else
                    log_error "Rollback FAILED for $_rel — snapshot PRESERVED at $ROLLBACK_SNAP/$_rel; restore manually."
                    _rb_failed_list="${_rb_failed_list}snap-$_rel "
                fi
            else
                if restore_file_entry "$_top" "$TARGET_ROOT/$_rel"; then
                    _restored_list="${_restored_list}${_rel} "
                else
                    log_error "Rollback FAILED for $_rel — snapshot PRESERVED at $ROLLBACK_SNAP/$_rel; restore manually."
                    _rb_failed_list="${_rb_failed_list}snap-$_rel "
                fi
            fi
        done < "$ROLLBACK_SNAP/.manifest"
    fi

    # 3. Undo exactly the OpenCode command this run created (FR-4 rollback):
    # pre-existing OpenCode content was never touched by construction.
    if [ "${OPCODE_CREATED_FILE:-0}" = "1" ]; then
        rollback_opencode_projection
        _removed_list="${_removed_list}.opencode/commands/tad-update.md "
    fi
    if [ "${OPCODE_HOOKS_CREATED_FILE:-0}" = "1" ]; then
        rollback_opencode_hooks_projection
        _removed_list="${_removed_list}.opencode/plugins/tad-hooks.ts "
    fi
    if [ "${CURSOR_HOOKS_CREATED_FILE:-0}" = "1" ]; then
        rollback_cursor_hooks_projection
        _removed_list="${_removed_list}.cursor/hooks.json "
    fi
    # Claude Code projection: only what this run created (links, pointer dirs,
    # settings.json, empty .claude dirs) plus CLAUDE.md permission bits.
    if [ "${CLAUDE_PROJECTION:-0}" = "1" ]; then
        rollback_claude_projection
        _removed_list="${_removed_list}.claude(projection) "
        rollback_claude_adoption
    fi

    # 4. Remove exactly the files THIS run created (merge backup, fresh
    # PROJECT_CONTEXT.md/NEXT.md, .pre-tad backups) — never user bytes.
    if [ -n "${MERGE_CREATED_BACKUP:-}" ] && [ -e "$TARGET_ROOT/$MERGE_CREATED_BACKUP" ]; then
        rm -f "$TARGET_ROOT/$MERGE_CREATED_BACKUP" # RM-OK:rollback-merge-backup
        _removed_list="${_removed_list}${MERGE_CREATED_BACKUP} "
    fi
    local _c
    while IFS= read -r _c; do
        [ -n "$_c" ] || continue
        case "$_c" in ""|.|/|.|..) continue ;; esac
        case "$_c" in /*|*..*) continue ;; esac
        if [ -e "$TARGET_ROOT/$_c" ] && assert_under_root "$TARGET_ROOT/$_c"; then
            rm -rf "$TARGET_ROOT/$_c" # RM-OK:rollback-created-top
            _removed_list="${_removed_list}${_c} "
        fi
    done <<< "${ROLLBACK_CREATED_TOP:-}"

    # 4b. Framework top dirs that did NOT pre-exist are entirely run-created
    # (.tad is owned by step 1; the rest fall here). Fixed names under the
    # absolutized root — pre-existing dirs are exempt via ROLLBACK_PRE_TOP,
    # so user content inside them is never touched by this sweep.
    local _td
    for _td in .agents .codex .opencode; do
        case " ${ROLLBACK_PRE_TOP:-} " in
            *" $_td "*) ;;
            *)
                if [ -e "$TARGET_ROOT/$_td" ] && assert_under_root "$TARGET_ROOT/$_td"; then
                    rm -rf "$TARGET_ROOT/$_td" # RM-OK:rollback-fresh-top-dirs
                    _removed_list="${_removed_list}${_td}/ "
                fi
                ;;
        esac
    done
    # 4c. Possibly-emptied parents (run-created skill/workflow dirs removed
    # above can leave empty shells): rmdir removes ONLY empty dirs, never
    # content — a non-empty dir (user content) stays, silently by design.
    rmdir "$TARGET_ROOT/.agents/skills" 2>/dev/null || true # RM-OK:rollback-rmdir-agents-skills
    # 4d. Recovery copies (v4.0.11, D7). Only what THIS run added is counted as
    # preserved and listed as left-by-this-run; copies that existed before the
    # run (recorded at snapshot time) are left-untouched and change nothing.
    local _mb _mbn _bk_e
    for _mb in "$TARGET_ROOT"/.tad-migrate-backup.*; do
        if [ -e "$_mb" ] || [ -L "$_mb" ]; then
            _mbn="$(basename "$_mb")"
            case "${ROLLBACK_PRE_MIGRATE:- }" in
                *" $_mbn "*) _left_untouched="${_left_untouched}${_mbn} " ;;
                *) _kept_list="${_kept_list}${_mbn} "; _left_paths="${_left_paths}${_mb}${_nl}" ;;
            esac
        fi
    done
    if [ -d "$TARGET_ROOT/.tad-backup" ] || [ -L "$TARGET_ROOT/.tad-backup" ]; then
        if [ "${ROLLBACK_PRE_BACKUP_STATE:-absent}" = "failed" ]; then
            :   # the gap was recorded at snapshot time; it is reported as an exception
        else
            while IFS= read -r _bk_e; do
                [ -n "$_bk_e" ] || continue
                if [ "${ROLLBACK_PRE_BACKUP_STATE:-absent}" = "listed" ] \
                   && printf '%s\n' "${ROLLBACK_PRE_BACKUP_TOP:-}" | grep -Fxq -e "$_bk_e"; then
                    _left_untouched="${_left_untouched}.tad-backup/${_bk_e} "
                else
                    _kept_list="${_kept_list}.tad-backup/${_bk_e} "
                    _left_paths="${_left_paths}${TARGET_ROOT}/.tad-backup/${_bk_e}${_nl}"
                fi
            done <<< "$(ls -A "$TARGET_ROOT/.tad-backup" 2>/dev/null || true)"
        fi
    fi
    fi   # end of the restore and removal steps (skipped when _rb_skip=1)

    # 5. Downloaded source residue via the single chokepoint (user-supplied
    # --source trees stay inert here by construction).
    cleanup_source_tree

    # D6 audit — read only, restores nothing. Re-check each FILE entry of the
    # snapshot manifest against the live tree (-L before -e, so a restored
    # dangling link is not reported missing), plus the generated brain-index
    # against its pre-run copy. Directories were verified by restore_dir_entry
    # and are not re-walked. Each difference is a named exception that carries
    # the path holding the pre-run bytes. Gaps recorded at snapshot time are
    # exceptions too, never passes. Nothing here may exit early.
    local _ex_text="" _ex_n=0 _ex_act=0 _ex_rec="" _gap _arel _atop _alive _adiff _ex_gap=0 _ex_stage=0
    if [ "$_rb_snap_skipped" = "1" ]; then
        _ex_text="rollback snapshot incomplete — nothing was restored, removed or verified${_nl}"
    elif [ "$_rb_skip" = "0" ]; then
        while IFS= read -r _gap; do
            if [ -n "$_gap" ]; then _ex_text="${_ex_text}${_gap}${_nl}"; _ex_gap=1; fi
        done <<< "${ROLLBACK_AUDIT_GAPS:-}"
        if [ -n "${ROLLBACK_SNAP:-}" ] && [ -f "$ROLLBACK_SNAP/.manifest" ]; then
            while IFS= read -r _arel; do
                if [ -z "$_arel" ]; then continue; fi
                case "$_arel" in .tad|.tad/*) continue ;; esac
                case " ${_rb_failed_list:-} " in *" snap-$_arel "*) continue ;; esac
                _atop="$ROLLBACK_SNAP/$_arel"
                if [ -d "$_atop" ] && [ ! -L "$_atop" ]; then continue; fi
                if [ ! -e "$_atop" ] && [ ! -L "$_atop" ]; then continue; fi
                _alive="$TARGET_ROOT/$_arel"
                _adiff=""
                if [ ! -e "$_alive" ] && [ ! -L "$_alive" ]; then
                    _adiff="missing"
                elif [ -L "$_atop" ]; then
                    if [ ! -L "$_alive" ] || [ "$(readlink "$_atop")" != "$(readlink "$_alive")" ]; then _adiff="differs"; fi
                elif [ -L "$_alive" ] || [ -d "$_alive" ] || ! cmp -s -- "$_atop" "$_alive" 2>/dev/null; then
                    _adiff="differs"
                fi
                if [ "$_adiff" = "missing" ]; then
                    _ex_text="${_ex_text}${_arel} is missing after the rollback; its pre-run bytes are at ${_atop}${_nl}"
                    _ex_act=1; _ex_rec="${_ex_rec}${_atop}${_nl}"
                elif [ "$_adiff" = "differs" ]; then
                    _ex_text="${_ex_text}${_arel} differs from its pre-run bytes after the rollback; the pre-run bytes are at ${_atop}${_nl}"
                    _ex_act=1; _ex_rec="${_ex_rec}${_atop}${_nl}"
                fi
            done < "$ROLLBACK_SNAP/.manifest"
        fi
        if [ -n "${ROLLBACK_SNAP:-}" ] && [ -f "$ROLLBACK_SNAP/.pre-brain-index" ]; then
            if [ ! -e "$TARGET_ROOT/.tad/brain-index.md" ] && [ ! -L "$TARGET_ROOT/.tad/brain-index.md" ]; then
                _ex_text="${_ex_text}.tad/brain-index.md is missing after the rollback (a generated file; the pre-run copy is at ${ROLLBACK_SNAP}/.pre-brain-index)${_nl}"
            elif [ -L "$TARGET_ROOT/.tad/brain-index.md" ] || ! cmp -s -- "$ROLLBACK_SNAP/.pre-brain-index" "$TARGET_ROOT/.tad/brain-index.md" 2>/dev/null; then
                _ex_text="${_ex_text}.tad/brain-index.md differs from its pre-run bytes (a generated file; the pre-run copy is at ${ROLLBACK_SNAP}/.pre-brain-index)${_nl}"
            fi
        elif [ -n "${ROLLBACK_SNAP:-}" ] && [ -f "$ROLLBACK_SNAP/.pre-brain-index.absent" ]; then
            if [ -e "$TARGET_ROOT/.tad/brain-index.md" ] || [ -L "$TARGET_ROOT/.tad/brain-index.md" ]; then
                _ex_text="${_ex_text}.tad/brain-index.md exists after the rollback although it did not exist before the run (a generated file)${_nl}"
            fi
        fi
        if [ -n "${KEPT_STAGE_LEFTOVER:-}" ]; then
            _ex_text="${_ex_text}a failed stage file could not be removed and is left in the project: ${KEPT_STAGE_LEFTOVER}${_nl}"
            _ex_stage=1
        fi
    fi
    while IFS= read -r _gap; do
        if [ -n "$_gap" ]; then _ex_n=$((_ex_n + 1)); fi
    done <<< "$_ex_text"

    # Coverage-enumerating message (R2 P0-1: coverage wins over message-only —
    # every surface is listed as restored / removed / recovery copy).
    log_info "Rollback coverage — restored: [${_restored_list:-none}] removed-run-created: [${_removed_list:-none}] recovery-copies-from-this-run: [${_kept_list:-none}] left-untouched: [${_left_untouched:-none}]"

    # Machine-greppable verdict (HANDOFF v4.0.11 D10). Counts come from the
    # SAME lists the coverage line prints, plus the failed list and the audit.
    # Globbing is off while counting so a recorded path can never expand.
    local _rb_n_restored=0 _rb_n_failed=0 _rb_n_removed=0 _rb_n_preserved=0 _rb_verdict _rb_w
    set -f
    for _rb_w in ${_restored_list:-}; do _rb_n_restored=$((_rb_n_restored + 1)); done
    for _rb_w in ${_rb_failed_list:-}; do _rb_n_failed=$((_rb_n_failed + 1)); done
    for _rb_w in ${_removed_list:-}; do _rb_n_removed=$((_rb_n_removed + 1)); done
    for _rb_w in ${_kept_list:-}; do _rb_n_preserved=$((_rb_n_preserved + 1)); done
    set +f
    if [ "$_rb_snap_skipped" = "1" ]; then
        _rb_verdict="none"
    elif [ "$_rb_n_failed" = "0" ] && [ "$_ex_n" = "0" ]; then
        _rb_verdict="full"
    elif [ "$_rb_n_failed" != "0" ] && [ "$_rb_n_restored" = "0" ] && [ "$_rb_n_removed" = "0" ]; then
        _rb_verdict="none"
    else
        _rb_verdict="partial"
    fi
    log_info "ROLLBACK-RESULT: $_rb_verdict restored=$_rb_n_restored failed=$_rb_n_failed removed=$_rb_n_removed preserved=$_rb_n_preserved exceptions=$_ex_n"

    local _need_action=0
    if [ "$_rb_n_failed" != "0" ] || [ "$_ex_act" = "1" ]; then _need_action=1; fi
    if [ "$_need_action" = "1" ]; then
        # Recovery block (per-copy statements — the backup and the snapshot are
        # COMPLEMENTARY copies, neither is claimed complete on its own). It
        # prints iff ACTION-NEEDED is yes (D12).
        log_error "MANUAL-RECOVERY: this rollback did not fully restore the project — recover by hand from the preserved copies below."
        if [ "$_rb_backup_state" = "preserved" ]; then
            log_error "  backup: ${BACKUP_PATH_ABS:-${BACKUP_PATH:-none}} — the durable recovery source: it holds the pre-run bytes of the .tad surfaces this run backed up (the changed/deleted set recorded by backup_existing). Restore from here first."
        elif [ "$_rb_backup_state" = "consumed" ]; then
            log_error "  backup: consumed by this rollback — it was fully restored from; nothing remains to recover from it."
        else
            log_error "  backup: none was taken this run."
        fi
        if [ -n "${ROLLBACK_SNAP:-}" ] && [ -d "$ROLLBACK_SNAP" ]; then
            log_error "  snapshot: $ROLLBACK_SNAP — holds the mutation-start state of the snapshot surfaces (root files and projection surfaces recorded by take_rollback_snapshot); it is in the temp directory, not a durable place: the system or a reboot may remove it, so copy what you need first."
        else
            log_error "  snapshot: none was taken this run."
        fi
        if [ "$_rb_n_failed" != "0" ]; then
            log_error "  failed entries: ${_rb_failed_list}"
        fi
    fi
    log_error "Rollback complete."

    # Snapshot disposal (report-upgrades Phase 5, D8): the snapshot stays exactly when a printed
    # line may send someone to it (a failed entry, an exception that names a path in it, a kept
    # stage); otherwise it is removed here, silently. Only ${VAR:-} reads: the fixture runs this
    # function alone. A removal that fails prints one line naming the path (and no command).
    local _snap_keep=0 _snap_rc=0
    if [ "$_rb_n_failed" != "0" ]; then _snap_keep=1; fi # P5-KEEP-FAILED
    if [ -n "${ROLLBACK_SNAP:-}" ]; then case "$_ex_text" in *"${ROLLBACK_SNAP}"*) _snap_keep=1 ;; esac; fi # P5-KEEP-NAMED
    if [ -n "${KEPT_STAGE_PATH:-}" ] || { [ -n "${ROLLBACK_SNAP:-}" ] && [ -e "${ROLLBACK_SNAP}/.failed-stage" ]; }; then _snap_keep=1; fi # P5-KEEP-STAGE
    if [ "$_snap_keep" = "0" ] && [ -n "${ROLLBACK_SNAP:-}" ] && [ -d "${ROLLBACK_SNAP}" ] && [ ! -L "${ROLLBACK_SNAP}" ]; then # P5-SNAP-GUARD
        case "$(basename "${ROLLBACK_SNAP}")" in
            tad-rollback.*) # P5-SNAP-GUARD
                chmod -R u+w "${ROLLBACK_SNAP}" 2>/dev/null || true
                rm -rf "${ROLLBACK_SNAP}" 2>/dev/null || _snap_rc=$? # RM-OK:rollback-snap-unneeded
                if [ "$_snap_rc" = "0" ] && [ ! -e "${ROLLBACK_SNAP}" ]; then
                    ROLLBACK_SNAP=""
                else
                    if [ "$_snap_rc" = "0" ]; then _snap_rc=1; fi
                    printf '%s\n' "ROLLBACK-SNAPSHOT-LEFT: ${ROLLBACK_SNAP} — could not be deleted (exit ${_snap_rc}); nothing below sends you to it and nothing in it is needed; it holds copies of this project's configuration files; delete that directory yourself when convenient" # P5-LEFT-LINE
                fi ;;
        esac
    fi

    # The conclusion (D11): always the last output. printf %s, never echo -e.
    local _state _sentence _action _rp _rp_shown=0
    if [ "$_rb_n_failed" != "0" ]; then
        _state="not-intact"
        _sentence="the rollback could not restore everything; the failed entries are listed in the line above and in the result line"
    elif [ "$_rb_snap_skipped" = "1" ]; then
        _state="intact-with-exceptions"
        _sentence="the run stopped before its first project write"
    elif [ "$_ex_n" != "0" ]; then
        _state="intact-with-exceptions"
        _sentence="the project was restored except the exceptions named below"
    elif [ "$_rb_n_preserved" != "0" ]; then
        _state="intact-with-exceptions"
        _sentence="the project was restored; $_rb_n_preserved recovery copy/copies made by this run remain and are listed below as left-by-this-run"
    else
        _state="intact"
        _sentence="the project matches its pre-run state"
    fi
    printf '%s\n' "PROJECT-STATE: ${_state} — ${_sentence}"
    while IFS= read -r _gap; do
        if [ -n "$_gap" ]; then printf '%s\n' "exception: ${_gap}"; fi
    done <<< "$_ex_text"
    while IFS= read -r _gap; do
        if [ -n "$_gap" ]; then printf '%s\n' "left-by-this-run: ${_gap}"; fi
    done <<< "$_left_paths"
    if [ "$_need_action" = "1" ]; then
        if [ "$_rb_n_failed" != "0" ]; then
            _action="yes — recover the failed entries from the paths below"
        else
            _action="yes — restore the named file(s) from the path(s) below"
        fi
    elif [ "$_rb_snap_skipped" = "1" ]; then
        _action="no — the project was not touched; rerun after the named fault is fixed"
    elif [ "$_ex_stage" = "1" ] || [ "$_ex_gap" = "1" ]; then
        # Exceptions that are neither generated files nor recovery copies: say
        # what they are, so the sentence is true for each kind.
        _action="no — nothing needs restoring"
        if [ "$_ex_stage" = "1" ]; then _action="${_action}; the leftover stage file named above was made by this run and is safe to delete"; fi
        if [ "$_ex_gap" = "1" ]; then _action="${_action}; the pre-run checks named above could not be made, so those items were not compared"; fi
    elif [ "$_ex_n" != "0" ]; then
        _action="no — only generated files or recovery copies are named; nothing needs restoring"
    else
        _action="no — nothing to do"
    fi
    printf '%s\n' "ACTION-NEEDED: ${_action}"
    if [ "$_need_action" = "1" ]; then
        if [ "$_rb_backup_state" = "preserved" ] && [ -n "${BACKUP_PATH_ABS:-${BACKUP_PATH:-}}" ]; then
            _rp="${BACKUP_PATH_ABS:-$BACKUP_PATH}"
            if [ -e "$_rp" ]; then printf '%s\n' "RECOVER-FROM: ${_rp}"; _rp_shown=1
            else printf '%s\n' "recovery-source-missing: ${_rp}"; fi
        fi
        if [ "$_rb_n_failed" != "0" ] && [ -n "${ROLLBACK_SNAP:-}" ]; then
            if [ -e "$ROLLBACK_SNAP" ]; then printf '%s\n' "RECOVER-FROM: ${ROLLBACK_SNAP}"; _rp_shown=1
            else printf '%s\n' "recovery-source-missing: ${ROLLBACK_SNAP}"; fi
        fi
        while IFS= read -r _rp; do
            if [ -n "$_rp" ]; then
                if [ -e "$_rp" ] || [ -L "$_rp" ]; then printf '%s\n' "RECOVER-FROM: ${_rp}"; _rp_shown=1
                else printf '%s\n' "recovery-source-missing: ${_rp}"; fi
            fi
        done <<< "$_ex_rec"
        if [ "$_rp_shown" = "0" ]; then printf '%s\n' "RECOVER-FROM: none exists — no recovery copy could be found on disk"; fi
    else
        printf '%s\n' "RECOVER-FROM: not needed"
    fi
    if [ -n "${KEPT_STAGE_PATH:-}" ] && { [ -e "$KEPT_STAGE_PATH" ] || [ -L "$KEPT_STAGE_PATH" ]; }; then
        printf '%s\n' "KEPT-STAGE: ${KEPT_STAGE_PATH}"
    elif [ -n "${KEPT_STAGE_PATH:-}" ]; then
        printf '%s\n' "KEPT-STAGE: not kept — the kept path ${KEPT_STAGE_PATH} no longer exists"
    elif [ -n "${KEPT_STAGE_NOTE:-}" ]; then
        printf '%s\n' "KEPT-STAGE: not kept — ${KEPT_STAGE_NOTE}"
    fi
    exit 1
}

# --verify-denylist: release-time drift check. Runs BEFORE the rollback trap is
# set (it must never trigger rollback) and exits immediately — it never installs.
if [ "$VERIFY_DENYLIST" = "1" ]; then
    verify_denylist_drift
    exit $?
fi

# tad_doctor — lightweight health check. WARN-only: prints advisories, ALWAYS
# exits 0. Currently covers brain-index.md freshness vs .tad/project-knowledge/.
# It MUST NOT fail gates, block acceptance, or trigger rollback.
tad_doctor() {
    if [ -f ".tad/brain-index.md" ] && [ -d ".tad/project-knowledge" ]; then
        local _newer
        _newer="$(find .tad/project-knowledge -type f -newer .tad/brain-index.md -print -quit 2>/dev/null || true)"
        if [ -n "$_newer" ]; then
            log_warn "⚠️ brain-index.md is older than project-knowledge ($_newer is newer; run bash .tad/hooks/lib/brain-index-gen.sh to refresh)"
        else
            log_success "brain-index.md is fresh (newer than project-knowledge)"
        fi
    else
        log_warn "doctor: .tad/brain-index.md or .tad/project-knowledge/ not found — skipping freshness check"
    fi
    return 0
}

# --doctor: health check. Runs BEFORE the rollback trap is set (it must never
# trigger rollback) and exits immediately — it never installs or modifies.
if [ "$DOCTOR" = "1" ]; then
    tad_doctor
    exit 0
fi

# archive_old_skill_mds <skills_dir> — F-08: move legacy top-level *.md skill
# files (except doc-organization.md) into a UNIQUE timestamped _archived.<ts>
# dir (backup_existing()-style increment loop — skip-if-exists is WRONG per
# audit: it silently drops the 2nd run's files). No legacy files → no dir is
# created. A failed move is LOUD (return 1 → set -e → rollback restores the
# skills tree from snapshot); the silent `mv || true` swallowing is removed
# (scoped purge per MQ5 covers ONLY these two _archived call sites' success
# path — there is no `|| true` left on the move itself).
archive_old_skill_mds() {
    local skill_base="$1"
    [ -d "$skill_base" ] || return 0
    local f found=0
    for f in "$skill_base"/*.md; do
        [ -f "$f" ] || continue
        [ "$(basename "$f")" = "doc-organization.md" ] && continue
        found=1
        break
    done
    [ "$found" = "1" ] || return 0
    local ts base dest n
    ts="$(date +%Y%m%d_%H%M%S)"
    base="$skill_base/_archived.$ts"
    dest="$base"; n=1
    while [ -e "$dest" ]; do dest="${base}.$n"; n=$((n + 1)); done
    mkdir -p "$dest"
    note_created_top "$dest"
    local moved=0
    for f in "$skill_base"/*.md; do
        [ -f "$f" ] || continue
        [ "$(basename "$f")" = "doc-organization.md" ] && continue
        if mv "$f" "$dest/"; then
            moved=$((moved + 1))
        else
            log_error "archive move failed: $f → $dest/ (refusing to swallow; rollback restores the skills tree)"
            return 1
        fi
    done
    log_info "  → Archived $moved legacy skill file(s) → $(basename "$dest")"
}

# Standalone pack management commands — exit before install flow
if [ -n "$FORK_PACK" ]; then fork_pack "$FORK_PACK"; exit 0; fi
if [ -n "$UNFORK_PACK" ]; then unfork_pack "$UNFORK_PACK"; exit 0; fi
if [ "$LIST_PACKS" = "1" ]; then list_packs; exit 0; fi

# Set trap for automatic rollback
# ⚠️ 2026-09-02 (v2.43.1): ERR trap does NOT fire for failures inside a
# `case` branch (verified: `case x in x) g;; esac` where g returns 1 exits
# via set -e with NO ERR trap). ACTION-branch steps
# therefore never triggered rollback. Rollback now lives on the EXIT trap,
# gated by NEED_ROLLBACK — set immediately before the first project mutation
# and cleared on the success path. Every exit (set -e, explicit, signal) that
# happens while NEED_ROLLBACK=1 restores the project.
NEED_ROLLBACK=0
# v4.0.11: the first statements save the exit status and the failing command
# ($? reads 0 on a signal unless a signal trap exits with 128+n), then ignore
# further signals so a second one cannot stop the cleanups or the restore.
trap 'INSTALL_LAST_STATUS=$?; INSTALL_LAST_CMD=$BASH_COMMAND; trap "" INT TERM HUP; tad_pin_cleanup; cleanup_installer_temp; cleanup_source_tree; if [ "${NEED_ROLLBACK:-0}" = "1" ]; then rollback_on_failure; fi' EXIT
trap 'INSTALL_SIGNAL=INT; exit 130' INT
trap 'INSTALL_SIGNAL=TERM; exit 143' TERM
trap 'INSTALL_SIGNAL=HUP; exit 129' HUP

# ============================================
# v3.0.0: CLAUDE.md merge removed (Claude Code runtime path deleted).
# A pre-existing downstream CLAUDE.md is user-owned and left byte-identical.
# ============================================

# ============================================
# Detect current state
# ============================================
# numeric semver compare. echoes -1 if $1<$2, 0 if ==, 1 if $1>$2. Pure bash, BSD-safe.
_tad_ver_cmp() {
    [ "$1" = "$2" ] && { echo 0; return; }
    local IFS=.; local -a A=($1) B=($2); local i ai bi
    for i in 0 1 2; do
        ai="${A[i]:-0}"; bi="${B[i]:-0}"
        [[ "$ai" =~ ^[0-9]+$ ]] || ai=0
        [[ "$bi" =~ ^[0-9]+$ ]] || bi=0
        if [ "$ai" -gt "$bi" ]; then echo 1; return; fi
        if [ "$ai" -lt "$bi" ]; then echo -1; return; fi
    done
    echo 0
}

detect_state() {
    if [ ! -d ".tad" ] && [ ! -d ".agents/skills" ]; then
        echo "fresh"
    elif [ -f ".tad/version.txt" ]; then
        local ver; ver=$(cat .tad/version.txt)
        ver="${ver//[$'\r\n ']/}"               # CRLF/whitespace trim (safe equality)
        local tmaj="${TARGET_VERSION%%.*}"       # TARGET_VERSION is a trusted constant (not separately guarded by design)
        local vmaj="${ver%%.*}"
        if [ "$ver" = "$TARGET_VERSION" ]; then
            echo "current"
        elif ! [[ "$vmaj" =~ ^[0-9]+$ ]]; then
            echo "old"                            # unparseable → fail-safe to migrate path
        elif [ "$(_tad_ver_cmp "$ver" "$TARGET_VERSION")" = "1" ]; then
            echo "current"                        # installed NEWER than target → no-op (never downgrade)
        elif [ "$vmaj" -eq "$tmaj" ]; then
            echo "upgrade"                         # same major, older → plain upgrade
        else
            # installed major < target major → cross-major migration territory.
            # GLOB SAFETY: use dot-bounded patterns (1.8|1.8.*), NOT prefix globs (1.8*).
            # Prefix globs match across minor boundaries (1.8* matches 1.80.0).
            case "$ver" in
                1.8|1.8.*)          echo "v1.8" ;;  # preserve existing v1.x granular routing
                1.6|1.6.*|1.5|1.5.*) echo "v1.6" ;;
                1.4|1.4.*)          echo "v1.4" ;;
                *)                  echo "old" ;;   # incl. v2-into-newer-major → migrate (gets .tad-migrate-backup)
            esac
        fi
    elif [ -d ".tad" ]; then
        echo "old"
    else
        echo "partial"
    fi
}

# ============================================
# Pinned-source download (FR-2 immutable release binding)
# ============================================
# Downloads the immutable tag archive into a private mode-0700 temp root OUTSIDE
# the project, validates the payload, discovers exactly one safe extracted source
# root (no symlinked / escaping / multiple roots), and compares the derived
# authoritative version against the pinned expected version BEFORE any project
# state detection or mutation. On failure: prints the error, trap-cleans the
# temp root, and exits 1 — the project tree is never touched.
# Sets TAD_SRC (the verified root) and TAD_TMP_ROOT (cleaned by the EXIT trap).
# discover_single_source_root <tmp_root> — print the exactly-one safe extracted
# source root (real directory, not a link). Fail CLOSED otherwise.
discover_single_source_root() {
    local tmp_root="$1"
    local roots=0 root=""
    local entry
    for entry in "$tmp_root"/src/*; do
        [ -e "$entry" ] || continue
        if [ ! -d "$entry" ] || [ -L "$entry" ]; then
            log_error "Unsafe extracted root: $entry (must be a real directory, not a link)"
            return 1
        fi
        roots=$((roots + 1))
        root="$entry"
    done
    if [ "$roots" -ne 1 ]; then
        log_error "Expected exactly one extracted source root, found $roots"
        return 1
    fi
    printf '%s' "$root"
}

download_pinned_source() {
    local ref="$1" expected="$2"
    TAD_SRC_DOWNLOADED=0
    local tmp_root
    tmp_root=$(mktemp -d "$(resolve_tmpdir)/tad-update.XXXXXX") || { log_error "mktemp failed for pinned download"; exit 1; }
    chmod 700 "$tmp_root"
    local archive="$tmp_root/tad.tar.gz"
    local tag_url="https://github.com/Sheldon-92/TAD/archive/refs/tags/${ref}.tar.gz"

    log_info "  → Downloading pinned tag archive ${ref}..."
    curl -fsSL --max-time 60 "$tag_url" -o "$archive" 2>/dev/null || {
        log_error "Download failed for ${tag_url}"
        discard_tmp_root "$tmp_root"; exit 1
    }
    if [ ! -s "$archive" ]; then
        log_error "Downloaded archive is empty — refusing to continue"
        discard_tmp_root "$tmp_root"; exit 1
    fi
    # F-07: tar-slip member validation BEFORE extraction (both paths).
    validate_tar_members "$archive" || { discard_tmp_root "$tmp_root"; exit 1; }
    mkdir -p "$tmp_root/src"
    tar -xzf "$archive" -C "$tmp_root/src" 2>/dev/null || {
        log_error "Archive extraction failed"
        discard_tmp_root "$tmp_root"; exit 1
    }

    local root
    root="$(discover_single_source_root "$tmp_root")" || { discard_tmp_root "$tmp_root"; exit 1; }
    if [ ! -f "$root/.tad/version.txt" ]; then
        log_error "Pinned source has no .tad/version.txt — refusing to install"
        discard_tmp_root "$tmp_root"; TAD_SRC=""; exit 1
    fi

    TAD_SRC="$root"
    TAD_TMP_ROOT="$tmp_root"

    # Authoritative version comparison BEFORE any project mutation. Fail CLOSED
    # on a missing/empty version.txt: derive_target_version's literal fallback
    # must never stand in for an unverifiable archive version (FR-2 binding).
    derive_target_version "$TAD_SRC"
    if [ "$TARGET_VERSION" != "$expected" ]; then
        log_error "Pinned version mismatch: expected ${expected}, archive source contains ${TARGET_VERSION}"
        discard_tmp_root "$tmp_root"; TAD_SRC=""; TAD_TMP_ROOT=""; exit 1
    fi
    log_info "  → Pinned source verified: v${TARGET_VERSION} (ref ${ref})"
}

# download_unpinned_source — F-07: the mutable-main path extracts into a
# private mode-0700 temp root (TMPDIR-validated), never into the project cwd.
# Tar-slip members are rejected pre-extraction with zero outside writes.
download_unpinned_source() {
    TAD_SRC_DOWNLOADED=0
    local tmp_root
    tmp_root=$(mktemp -d "$(resolve_tmpdir)/tad-update.XXXXXX") || { log_error "mktemp failed for download"; exit 1; }
    chmod 700 "$tmp_root"
    local archive="$tmp_root/tad.tar.gz"

    log_info "  → Downloading TAD Framework v${TARGET_VERSION}..."
    curl -sSL --max-time 60 "$DOWNLOAD_URL" -o "$archive" 2>/dev/null \
        || curl -sSL --http1.1 --max-time 60 "$DOWNLOAD_URL" -o "$archive" 2>/dev/null \
        || {
            log_error "Download failed for $DOWNLOAD_URL"
            discard_tmp_root "$tmp_root"; exit 1
        }
    if [ ! -s "$archive" ]; then
        log_error "Downloaded archive is empty — refusing to continue"
        discard_tmp_root "$tmp_root"; exit 1
    fi
    # F-07: tar-slip member validation BEFORE extraction (both paths).
    validate_tar_members "$archive" || { discard_tmp_root "$tmp_root"; exit 1; }
    mkdir -p "$tmp_root/src"
    tar -xzf "$archive" -C "$tmp_root/src" 2>/dev/null || {
        log_error "Archive extraction failed"
        discard_tmp_root "$tmp_root"; exit 1
    }

    local root
    root="$(discover_single_source_root "$tmp_root")" || { discard_tmp_root "$tmp_root"; exit 1; }
    if [ ! -f "$root/.tad/version.txt" ]; then
        log_error "Downloaded source has no .tad/version.txt — refusing to install"
        discard_tmp_root "$tmp_root"; exit 1
    fi

    TAD_SRC="$root"
    TAD_TMP_ROOT="$tmp_root"
    TAD_SRC_DOWNLOADED=1

    derive_target_version "$TAD_SRC"
    log_info "  → Source version: v${TARGET_VERSION}"
}

# ============================================
# OpenCode updater-only projection (FR-4)
# ============================================
# Every install/upgrade mode projects exactly ONE TAD-owned command into
# .opencode/commands/: tad-update.md. This function:
#   - PREFLIGHT: if the target file already exists and differs from the source,
#     fail before ANY .tad/.agents/root-file/.opencode mutation and print
#     the deterministic recovery instruction. Identical content is accepted.
#   - PROJECT: create parent dirs as needed, copy only that one file, and compare
#     it with the source (byte-identical).
#   - ROLLBACK: if this run created the file, record that fact so rollback can
#     remove exactly that TAD-created file (and empty TAD-created parents),
#     never pre-existing OpenCode content.
# Never deletes or recursively synchronizes .opencode.
OPCODE_CREATED_FILE=0

# projected_released <src> <kind> <relpath> <key> — D7/D8. True when the file at <relpath>
# in the project is, byte for byte, a copy TAD has ever released: its git blob id is a
# ledger row <kind><TAB><id><TAB><key> (kind agents-md for AGENTS.md, kind projected for the
# three projected files, key = their path). False when the file is not a regular file,
# the ledger is unusable or no SHA-1 tool exists: callers then keep today's strict behaviour.
projected_released() {
    local _src="$1" _kind="$2" _rel="$3" _key="$4" _id
    if [ -L "$_rel" ] || [ ! -f "$_rel" ]; then return 1; fi
    claude_provenance_ready "$_src"
    [ -n "$CLAUDE_LEDGER" ] || return 1
    _id="$(claude_blob_id "$_rel")" || return 1
    [ -n "$_id" ] || return 1
    claude_adopt_in_ledger "$_kind" "$_id" "$_key"
}

opencode_preflight() {
    local src="$1"
    local src_f="$src/.opencode/commands/tad-update.md"
    local tgt_f=".opencode/commands/tad-update.md"
    [ -f "$src_f" ] || return 0
    if [ -f "$tgt_f" ] && ! cmp -s "$src_f" "$tgt_f" && ! projected_released "$src" "projected" "$tgt_f" "$tgt_f"; then
        log_error "OpenCode conflict: .opencode/commands/tad-update.md already exists and differs from TAD's copy."
        echo "  Recovery: rename or remove your file, then re-run the installer. Example:"
        echo "    mv .opencode/commands/tad-update.md .opencode/commands/tad-update.md.local"
        echo "  No files were changed by this run."
        exit 1
    fi
}

project_opencode_command() {
    local src="$1"
    local src_f="$src/.opencode/commands/tad-update.md"
    [ -f "$src_f" ] || return 0
    local tgt_f=".opencode/commands/tad-update.md"

    if [ ! -f "$tgt_f" ]; then
        OPCODE_CREATED_FILE=1
    fi
    mkdir -p .opencode/commands
    atomic_install_file "$src_f" "$tgt_f" || return 1
    if ! cmp -s "$src_f" "$tgt_f"; then
        log_error "OpenCode projection verification FAILED: .opencode/commands/tad-update.md differs from source"
        return 1
    fi
    log_success "  → Projected .opencode/commands/tad-update.md (updater-only)"
}

# Rollback of an OpenCode command created by THIS run: remove exactly the file
# this run created plus empty TAD-created parent directories. Never touches
# pre-existing OpenCode content (the preflight guarantees a divergent file was
# never reached, so only a fresh creation can be undone here).
rollback_opencode_projection() {
    if [ "$OPCODE_CREATED_FILE" = "1" ]; then
        # F-06: absolute-target-only (the pre-fix relative form is the
        # foreign-cwd clobber class). Empty-dir rmdirs keep `|| true`: a
        # non-empty dir (user content) must NOT fail the rollback.
        local _t="${TARGET_ROOT:-.}"
        rm -f "$_t/.opencode/commands/tad-update.md" # RM-OK:rollback-opencode-created
        rmdir "$_t/.opencode/commands" 2>/dev/null || true # RM-OK:rollback-opencode-rmdir-commands
        rmdir "$_t/.opencode" 2>/dev/null || true # RM-OK:rollback-opencode-rmdir-root
    fi
}

# ============================================
# Phase 3 (Epic P3): OpenCode hooks plugin + Cursor hooks projections
# ============================================
# Same single-file projection discipline as the OpenCode updater command
# above (preflight FATAL on divergence -> exact copy + cmp -> symmetric
# rollback), extended to two more source-owned files:
#   - .opencode/plugins/tad-hooks.ts  (OpenCode lifecycle hooks adapter)
#   - .cursor/hooks.json              (Cursor lifecycle hooks wiring)
# The source owns both files, so the target MUST carry them byte-identically.
# Never deletes or recursively synchronizes .opencode or .cursor.
OPCODE_HOOKS_CREATED_FILE=0
CURSOR_HOOKS_CREATED_FILE=0

opencode_hooks_preflight() {
    local src="$1"
    local src_f="$src/.opencode/plugins/tad-hooks.ts"
    local tgt_f=".opencode/plugins/tad-hooks.ts"
    [ -f "$src_f" ] || return 0
    if [ -f "$tgt_f" ] && ! cmp -s "$src_f" "$tgt_f" && ! projected_released "$src" "projected" "$tgt_f" "$tgt_f"; then
        log_error "OpenCode conflict: .opencode/plugins/tad-hooks.ts already exists and differs from TAD's copy."
        echo "  Recovery: rename or remove your file, then re-run the installer. Example:"
        echo "    mv .opencode/plugins/tad-hooks.ts .opencode/plugins/tad-hooks.ts.local"
        echo "  No files were changed by this run."
        exit 1
    fi
}

project_opencode_hooks_plugin() {
    local src="$1"
    local src_f="$src/.opencode/plugins/tad-hooks.ts"
    [ -f "$src_f" ] || return 0
    local tgt_f=".opencode/plugins/tad-hooks.ts"

    if [ ! -f "$tgt_f" ]; then
        OPCODE_HOOKS_CREATED_FILE=1
    fi
    mkdir -p .opencode/plugins
    atomic_install_file "$src_f" "$tgt_f" || return 1
    if ! cmp -s "$src_f" "$tgt_f"; then
        log_error "OpenCode projection verification FAILED: .opencode/plugins/tad-hooks.ts differs from source"
        return 1
    fi
    log_success "  → Projected .opencode/plugins/tad-hooks.ts (lifecycle hooks adapter)"
}

rollback_opencode_hooks_projection() {
    if [ "$OPCODE_HOOKS_CREATED_FILE" = "1" ]; then
        local _t="${TARGET_ROOT:-.}"
        rm -f "$_t/.opencode/plugins/tad-hooks.ts" # RM-OK:rollback-opencode-hooks-created
        rmdir "$_t/.opencode/plugins" 2>/dev/null || true # RM-OK:rollback-opencode-rmdir-plugins
        rmdir "$_t/.opencode" 2>/dev/null || true # RM-OK:rollback-opencode-rmdir-root-hooks
    fi
}

cursor_hooks_preflight() {
    local src="$1"
    local src_f="$src/.cursor/hooks.json"
    local tgt_f=".cursor/hooks.json"
    [ -f "$src_f" ] || return 0
    if [ -f "$tgt_f" ] && ! cmp -s "$src_f" "$tgt_f" && ! projected_released "$src" "projected" "$tgt_f" "$tgt_f"; then
        log_error "Cursor conflict: .cursor/hooks.json already exists and differs from TAD's copy."
        echo "  Recovery: rename or remove your file, then re-run the installer. Example:"
        echo "    mv .cursor/hooks.json .cursor/hooks.json.local"
        echo "  No files were changed by this run."
        exit 1
    fi
}

project_cursor_hooks() {
    local src="$1"
    local src_f="$src/.cursor/hooks.json"
    [ -f "$src_f" ] || return 0
    local tgt_f=".cursor/hooks.json"

    if [ ! -f "$tgt_f" ]; then
        CURSOR_HOOKS_CREATED_FILE=1
    fi
    mkdir -p .cursor
    atomic_install_file "$src_f" "$tgt_f" || return 1
    if ! cmp -s "$src_f" "$tgt_f"; then
        log_error "Cursor projection verification FAILED: .cursor/hooks.json differs from source"
        return 1
    fi
    log_success "  → Projected .cursor/hooks.json (lifecycle hooks wiring)"
}

rollback_cursor_hooks_projection() {
    if [ "$CURSOR_HOOKS_CREATED_FILE" = "1" ]; then
        local _t="${TARGET_ROOT:-.}"
        rm -f "$_t/.cursor/hooks.json" # RM-OK:rollback-cursor-hooks-created
        rmdir "$_t/.cursor" 2>/dev/null || true # RM-OK:rollback-cursor-rmdir-root
    fi
}

# ============================================
# Claude Code projection (Epic multi-harness-restore, Phase 2)
# ============================================
# Only for `--platform claude-code` (CLAUDE_PROJECTION=1). Three writes into the
# user's project, in this order, each one a small bounded allow-list:
#   1. .claude/skills/<name>   one relative symlink per skill (pointer file as
#                              fallback), pointing at .agents/skills/<name>
#   2. CLAUDE.md               a marked "@AGENTS.md" block, appended ONLY to a
#                              CLAUDE.md that already exists
#   3. .claude/settings.json   copied from .tad/templates/claude/settings.json
#                              ONLY when the target has none
# Rules every function below follows:
#   - first line of every worker is the gate; nothing under .claude or CLAUDE.md is
#     read before it. The small helpers (claude_file_mode, claude_skill_set,
#     claude_note_kept, claude_pointer_body, claude_is_tad_pointer,
#     claude_write_pointer) are only ever called from gated workers.
#   - every existence test is symlink-first (-L, then -d/-f, then -e); a symlink,
#     live or dangling, at .claude, .claude/skills, .claude/skills/<name>,
#     .claude/settings.json, CLAUDE.md or AGENTS.md is never written through,
#     replaced or removed (the one exception: claude_prune_stale, which removes
#     a provably stale TAD-made link). assert_under_root is a literal prefix
#     comparison and is NOT a symlink defence; these tests are.
#   - failures that are only warnings are written errexit-safe (if/||), because
#     the script runs under set -e and the EXIT trap rolls back on NEED_ROLLBACK.

# claude_file_mode <file> — print the octal permission bits (BSD stat, then GNU).
claude_file_mode() {
    local _m
    _m=$(stat -f '%Lp' "$1" 2>/dev/null) || _m=""
    case "$_m" in
        [0-7][0-7][0-7]|[0-7][0-7][0-7][0-7]) printf '%s' "$_m"; return 0 ;;
    esac
    _m=$(stat -c '%a' "$1" 2>/dev/null) || _m=""
    case "$_m" in
        [0-7][0-7][0-7]|[0-7][0-7][0-7][0-7]) printf '%s' "$_m"; return 0 ;;
    esac
    return 1
}

# claude_skill_name_ok <name> — the allow-list for names that become Claude
# entries (skills here, definition file names in project_claude_agents): ASCII
# letters, digits, ".", "_", "-", starting with a letter or digit, at most 64
# characters. A `case` on purpose: grep matches per line, so a name holding a
# newline could slip past it. Shared by every place that builds a Claude skill
# name set.
claude_skill_name_ok() {
    local LC_ALL=C _n="$1"
    case "$_n" in
        ''|[!A-Za-z0-9]*|*[!A-Za-z0-9._-]*) return 1 ;;
    esac
    [ "${#_n}" -le 64 ] || return 1
    return 0
}

# claude_skill_set [warn] — print, one per line, the skills that get an entry:
# directories under the TARGET's .agents/skills that are not symlinks and carry
# a regular (non-symlink) SKILL.md, and whose name passes claude_skill_name_ok.
# Target-based on purpose: project-owned and `local` skills get entries too;
# `_archived*` (no SKILL.md) fall out by themselves; packs left out by --packs
# are simply not in the target. Dot-directories are never matched by the glob
# and are not reported. The name is judged last, so only a real skill directory
# with a bad name is reported (warn mode only: the one call from
# project_claude_skills; every other caller stays quiet).
# The projection, the self-check, the stale prune and the same-version hint all
# call THIS function so that they agree on the set.
claude_skill_set() {
    local _d _n
    for _d in .agents/skills/*/; do
        _d="${_d%/}"
        _n="${_d##*/}"
        if [ -L "$_d" ]; then continue; fi
        if [ ! -d "$_d" ]; then continue; fi
        if [ -L "$_d/SKILL.md" ]; then continue; fi
        if [ ! -f "$_d/SKILL.md" ]; then continue; fi
        if ! claude_skill_name_ok "$_n"; then
            # Warnings go to stderr: this function runs inside $(...) and anything on
            # stdout would become a bogus skill name.
            if [ "${1:-}" = "warn" ]; then
                log_warn "CLAUDE-SKILL-SKIPPED $(claude_adopt_clean "$_n") (name not allowed)" >&2
            fi
            continue
        fi
        printf '%s\n' "$_n"
    done
}

# claude_projection_incomplete — read-only. True when this is a claude-code run,
# the .claude layout is one we could project into, and either settings.json or
# some skill entry is absent (and not a symlink). Used only to print the
# CLAUDE-HINT line on the unchanged same-version gate.
claude_projection_incomplete() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 1
    local _n _names
    if [ -L ".claude" ]; then return 1; fi
    if [ -e ".claude" ] && [ ! -d ".claude" ]; then return 1; fi
    if [ -L ".claude/skills" ]; then return 1; fi
    if [ -e ".claude/skills" ] && [ ! -d ".claude/skills" ]; then return 1; fi
    if [ ! -L ".claude/settings.json" ] && [ ! -e ".claude/settings.json" ]; then return 0; fi
    _names=$(claude_skill_set) || _names=""
    while IFS= read -r _n; do
        [ -n "$_n" ] || continue
        if [ ! -L ".claude/skills/$_n" ] && [ ! -e ".claude/skills/$_n" ]; then return 0; fi
    done <<EOF
$_names
EOF
    return 1
}

# claude_hint_if_incomplete — one extra line before the unchanged "Nothing to do"
# exit of the same-version gates. Never changes the exit code or flow.
claude_hint_if_incomplete() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    [ "$(_tad_ver_cmp "${CURRENT_VERSION:-}" "${TARGET_VERSION:-}")" = "0" ] || return 0
    if claude_projection_incomplete; then
        echo "CLAUDE-HINT: this project has TAD v${CURRENT_VERSION:-?} but no Claude Code projection yet — re-run with --platform claude-code --force to add it."
    fi
    return 0
}

# claude_note_kept <name> <reason> — record an entry kept as user-owned.
claude_note_kept() {
    log_warn "CLAUDE-SKILL-KEPT $1 ($2)"
    CLAUDE_KEPT_LIST="${CLAUDE_KEPT_LIST}$1 ($2); "
    CLAUDE_KEPT_NAMES="${CLAUDE_KEPT_NAMES}$1 "
    CLAUDE_KEPT_COUNT=$((CLAUDE_KEPT_COUNT + 1))
    case "$2" in
        "legacy copy, modified") CLAUDE_KEPT_MOD=$((CLAUDE_KEPT_MOD + 1)) ;;
        "not selected") CLAUDE_KEPT_NOTSEL=$((CLAUDE_KEPT_NOTSEL + 1)) ;;
    esac
}

# claude_pointer_body <name> — the exact text the installer writes after the
# closing "---" of a pointer SKILL.md (a blank line and two sentences). Used by
# the generator AND by the ownership test, so they cannot drift apart.
claude_pointer_body() {
    printf '%s\n' ''
    printf '%s\n' 'This entry is generated by the TAD installer. The skill body is not here.'
    printf '%s\n' "Read \`.agents/skills/$1/SKILL.md\` now and follow it exactly as if it were this file."
}

# claude_is_tad_pointer <dir> <name> — the "TAD pointer" judgement. All must
# hold, otherwise the directory is user-owned: SKILL.md is a regular non-symlink
# file of at most 40 lines; a line exactly "tad_pointer: true" sits inside the
# frontmatter (between the first "---" line and the next); and everything AFTER
# the closing "---" is byte-identical to claude_pointer_body for <name>. A user
# who edits a generated pointer, even by one line, thereby owns it.
claude_is_tad_pointer() {
    local _f="$1/SKILL.md"
    if [ -L "$_f" ]; then return 1; fi
    if [ ! -f "$_f" ]; then return 1; fi
    if ! awk 'END { exit (NR > 40) }' "$_f"; then return 1; fi
    if ! awk 'NR == 1 { if ($0 != "---") exit 1; fm = 1; next }
              fm && $0 == "---" { closed = 1; exit (marker ? 0 : 1) }
              fm && $0 == "tad_pointer: true" { marker = 1 }
              END { if (!closed) exit 1 }' "$_f"; then return 1; fi
    if [ "$(awk 'f { print } $0 == "---" && ++c == 2 { f = 1 }' "$_f"; printf x)" != "$(claude_pointer_body "$2"; printf x)" ]; then return 1; fi
    return 0
}

# claude_write_pointer <name> <outfile> — generate the pointer SKILL.md. The
# canonical frontmatter lines (line 2 up to the closing "---", at most 30 lines,
# closing line within the first 40) are copied; otherwise name/description are
# synthesized. The skill name never goes into a sed replacement string and is
# only ever a printf argument. The skill body is never copied.
claude_write_pointer() {
    local _n="$1" _o="$2" _fm="" _um
    if ! _fm=$(awk 'NR == 1 { if ($0 != "---") exit 1; next }
                    NR > 40 { exit 1 }
                    $0 == "---" { found = 1; exit 0 }
                    { if (k < 30) { print; k++ } }
                    END { if (!found) exit 1 }' ".agents/skills/$_n/SKILL.md" 2>/dev/null); then
        _fm=""
    fi
    {
        printf '%s\n' '---'
        if [ -n "$_fm" ]; then
            printf '%s\n' "$_fm"
        else
            printf '%s\n' "name: $_n" "description: TAD skill $_n (pointer)"
        fi
        printf '%s\n' 'tad_pointer: true' '---'
        claude_pointer_body "$_n"
    } > "$_o" || return 1
    # mktemp creates 0600; a pointer is an ordinary file, so give it the mode a
    # normal file gets under the caller's umask (644 under 022).
    _um=$(umask) || return 1
    chmod "$(printf '%o' $((0666 & ~_um)))" "$_o" || return 1
}

# project_claude_skills — skill entry projection (handoff section 4.2).
# State table per .claude/skills/<name>, first match wins:
#   symlink == ../../.agents/skills/<name>          leave
#   other symlink (foreign or dangling)             KEPT (foreign symlink)
#   directory passing claude_is_tad_pointer         regenerate; write only if bytes differ
#   any other directory                             KEPT (user-owned)
#   file or other type                              KEPT (user-owned)
#   absent                                          create (link, or pointer dir)
# TAD_CLAUDE_SKILL_MODE=pointer forces pointer dirs for NEW entries only.
project_claude_skills() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    local _n _names _e _t _mode _created _tmp _link_ok
    local _new=0 _kept=0
    CLAUDE_SKILLS_SKIPPED=0

    # Parent preconditions: a symlink, or a non-directory, skips the whole stage.
    if [ -L ".claude" ]; then
        CLAUDE_SKILLS_SKIPPED=1; CLAUDE_SKILLS_SKIP_REASON=".claude is a symlink"
        log_warn "CLAUDE-SKILLS-SKIPPED .claude is a symlink (left untouched)"; return 0
    fi
    if [ -e ".claude" ] && [ ! -d ".claude" ]; then
        CLAUDE_SKILLS_SKIPPED=1; CLAUDE_SKILLS_SKIP_REASON=".claude is not a directory"
        log_warn "CLAUDE-SKILLS-SKIPPED .claude exists but is not a directory (left untouched)"; return 0
    fi
    if [ -e ".claude" ] && [ -L ".claude/skills" ]; then
        CLAUDE_SKILLS_SKIPPED=1; CLAUDE_SKILLS_SKIP_REASON=".claude/skills is a symlink"
        log_warn "CLAUDE-SKILLS-SKIPPED .claude/skills is a symlink (left untouched)"; return 0
    fi
    if [ -e ".claude/skills" ] && [ ! -d ".claude/skills" ]; then
        CLAUDE_SKILLS_SKIPPED=1; CLAUDE_SKILLS_SKIP_REASON=".claude/skills is not a directory"
        log_warn "CLAUDE-SKILLS-SKIPPED .claude/skills exists but is not a directory (left untouched)"; return 0
    fi
    # "newly created by this run" is decided BEFORE mkdir (neither a symlink nor
    # present), never from mkdir's return value.
    if [ ! -L ".claude" ] && [ ! -e ".claude" ]; then
        CLAUDE_DIR_CREATED=1
        if ! mkdir ".claude"; then
            log_error "CLAUDE-SKILLS-FAILED could not create .claude (is the project root writable?)"
            return 1
        fi
    fi
    if [ ! -L ".claude/skills" ] && [ ! -e ".claude/skills" ]; then
        CLAUDE_SKILLS_DIR_CREATED=1
        if ! mkdir ".claude/skills"; then
            log_error "CLAUDE-SKILLS-FAILED could not create .claude/skills (is .claude writable?)"
            return 1
        fi
    fi

    _mode="link"
    case "${TAD_CLAUDE_SKILL_MODE:-}" in
        ""|link) ;;
        pointer) _mode="pointer" ;;
        *) log_warn "TAD_CLAUDE_SKILL_MODE has an unknown value; using link mode" ;;
    esac

    _names=$(claude_skill_set warn) || _names=""
    while IFS= read -r _n; do
        [ -n "$_n" ] || continue
        _e=".claude/skills/$_n"
        _t="../../.agents/skills/$_n"

        if [ -L "$_e" ]; then
            if [ "$(readlink "$_e" 2>/dev/null || true)" = "$_t" ]; then continue; fi
            claude_note_kept "$_n" "foreign symlink"; _kept=$((_kept + 1)); continue
        fi
        if [ -d "$_e" ]; then
            if claude_is_tad_pointer "$_e" "$_n"; then
                # Regenerate in the same directory, replace only when the bytes differ.
                if ! _tmp=$(mktemp "$_e/.tad-pointer.XXXXXX"); then
                    log_error "CLAUDE-SKILLS-FAILED $_n (cannot refresh pointer)"; return 1
                fi
                CLAUDE_PTR_TMP="$_tmp"   # removed by the EXIT-trap cleanup if interrupted before mv/cleanup below
                if ! claude_write_pointer "$_n" "$_tmp"; then
                    rm -f -- "$_tmp" # RM-OK:claude-pointer-refresh-tmp-write-fail
                    log_error "CLAUDE-SKILLS-FAILED $_n (cannot refresh pointer)"; return 1
                fi
                if cmp -s "$_tmp" "$_e/SKILL.md"; then
                    rm -f -- "$_tmp" # RM-OK:claude-pointer-refresh-tmp-same
                else
                    if ! mv -f -- "$_tmp" "$_e/SKILL.md"; then
                        rm -f -- "$_tmp" # RM-OK:claude-pointer-refresh-tmp-mv-fail
                        log_error "CLAUDE-SKILLS-FAILED $_n (cannot refresh pointer)"; return 1
                    fi
                fi
                CLAUDE_PTR_TMP=""
                continue
            fi
            claude_note_kept "$_n" "$(claude_adopt_kept_label "$_n")"; _kept=$((_kept + 1)); continue
        fi
        if [ -e "$_e" ]; then
            claude_note_kept "$_n" "user-owned"; _kept=$((_kept + 1)); continue
        fi

        # Absent (and not a symlink): create.
        _created=0; _link_ok=0
        if [ "$_mode" != "pointer" ]; then
            if ln -s -- "$_t" "$_e" 2>/dev/null; then _created=1; fi
            if [ "$_created" = "1" ] && [ -L "$_e" ] && [ -f "$_e/SKILL.md" ]; then _link_ok=1; fi
        fi
        if [ "$_link_ok" = "1" ]; then
            CLAUDE_CREATED_LINKS="${CLAUDE_CREATED_LINKS}${_n}"$'\n'
            _new=$((_new + 1)); CLAUDE_NEW_COUNT=$((CLAUDE_NEW_COUNT + 1))
            continue
        fi
        # Fallback: undo ONLY a link this very call just created and that points
        # exactly where we pointed it; never anything else.
        if [ "$_created" = "1" ] && [ -L "$_e" ] && [ "$(readlink "$_e" 2>/dev/null || true)" = "$_t" ]; then
            rm -f -- "$_e" # RM-OK:claude-undo-unreadable-link
        fi
        if ! mkdir "$_e"; then
            log_error "CLAUDE-SKILLS-FAILED $_n (cannot create entry in .claude/skills; is it writable?)"; return 1
        fi
        # Record BEFORE writing the file, so a half-written pointer is rolled back.
        CLAUDE_CREATED_PTRS="${CLAUDE_CREATED_PTRS}${_n}"$'\n'
        if ! claude_write_pointer "$_n" "$_e/SKILL.md"; then
            log_error "CLAUDE-SKILLS-FAILED $_n (cannot write pointer SKILL.md)"; return 1
        fi
        _new=$((_new + 1)); CLAUDE_NEW_COUNT=$((CLAUDE_NEW_COUNT + 1))
    done <<EOF
$_names
EOF
    log_success "CLAUDE-SKILLS-DONE new=$_new kept=$_kept (.claude/skills, mode: $_mode)"
    return 0
}

# project_claude_md_ref — CLAUDE.md reference block (handoff section 4.3).
# Appends ONLY to a CLAUDE.md that already exists; never creates one. Result =
# original bytes (+ a newline if the file did not end with one) + a blank line +
# the three managed lines. Built in a same-directory temp file and moved over
# the original; permission bits are copied from the original. NOTE: mv swaps the
# inode, so hard links and extended attributes of CLAUDE.md are not preserved.
# A user who deletes the block gets it back on the next installer run that
# actually executes (the test is "is there an @AGENTS.md line").
project_claude_md_ref() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    [ "${CLAUDE_STICKY:-0}" != "1" ] || return 0   # sticky run: CLAUDE.md is neither read nor written
    local _tmp _mode _last
    CLAUDE_MD_STATE=""
    if [ -L "CLAUDE.md" ]; then
        CLAUDE_MD_STATE="skipped"; CLAUDE_MD_REASON="symlink"
        log_warn "CLAUDE-MD-SKIPPED (symlink)"; return 0
    fi
    if [ ! -e "CLAUDE.md" ]; then CLAUDE_MD_STATE="none"; return 0; fi
    if [ ! -f "CLAUDE.md" ]; then
        CLAUDE_MD_STATE="skipped"; CLAUDE_MD_REASON="not a regular file"
        log_warn "CLAUDE-MD-SKIPPED (not a regular file)"; return 0
    fi
    if [ -L "AGENTS.md" ] || [ ! -f "AGENTS.md" ]; then
        CLAUDE_MD_STATE="skipped"; CLAUDE_MD_REASON="no regular AGENTS.md"
        log_warn "CLAUDE-MD-SKIPPED (no regular AGENTS.md)"; return 0
    fi
    if grep -Eq '^@AGENTS\.md[[:space:]]*$' CLAUDE.md 2>/dev/null; then
        CLAUDE_MD_STATE="present"; return 0
    fi
    if [ ! -w "CLAUDE.md" ]; then
        CLAUDE_MD_STATE="skipped"; CLAUDE_MD_REASON="read-only"
        log_warn "CLAUDE-MD-SKIPPED (read-only)"; return 0
    fi
    if ! _mode=$(claude_file_mode CLAUDE.md); then
        log_error "CLAUDE.md: cannot read permission bits; refusing to rewrite it"; return 1
    fi
    if ! _tmp=$(mktemp "./.tad-claude-md.XXXXXX"); then
        log_error "CLAUDE.md: cannot create a temp file in the project root"; return 1
    fi
    CLAUDE_MD_TMP="$_tmp"   # removed by the EXIT-trap cleanup if interrupted before the mv
    if ! cat -- CLAUDE.md > "$_tmp"; then
        rm -f -- "$_tmp" # RM-OK:claude-md-tmp-copy-fail
        log_error "CLAUDE.md: copy to temp file failed"; return 1
    fi
    if [ -s "CLAUDE.md" ]; then
        _last=$(tail -c 1 CLAUDE.md | od -An -tx1 | tr -d ' \n') || _last=""
        if [ "$_last" != "0a" ]; then
            if ! printf '\n' >> "$_tmp"; then
                rm -f -- "$_tmp" # RM-OK:claude-md-tmp-nl-fail
                log_error "CLAUDE.md: write to temp file failed"; return 1
            fi
        fi
    fi
    # A zero-byte CLAUDE.md (for example after the legacy TAD body was adopted
    # away) gets exactly the three-line block, no leading blank line.
    if [ -s "CLAUDE.md" ]; then _last="blank"; else _last="bare"; fi
    if ! { if [ "$_last" = "blank" ]; then printf '\n'; fi; printf '%s\n%s\n%s\n' \
            '<!-- TAD:AGENTS-REF:BEGIN (managed by tad.sh) -->' \
            '@AGENTS.md' \
            '<!-- TAD:AGENTS-REF:END -->'; } >> "$_tmp"; then
        rm -f -- "$_tmp" # RM-OK:claude-md-tmp-append-fail
        log_error "CLAUDE.md: write to temp file failed"; return 1
    fi
    if ! chmod "$_mode" "$_tmp"; then
        rm -f -- "$_tmp" # RM-OK:claude-md-tmp-chmod-fail
        log_error "CLAUDE.md: chmod of temp file failed"; return 1
    fi
    if ! mv -f -- "$_tmp" CLAUDE.md; then
        rm -f -- "$_tmp" # RM-OK:claude-md-tmp-mv-fail
        log_error "CLAUDE.md: could not replace the file"; return 1
    fi
    CLAUDE_MD_TMP=""
    CLAUDE_MD_STATE="appended"
    log_success "CLAUDE-MD-APPENDED (@AGENTS.md reference block added to CLAUDE.md)"
    return 0
}

# project_claude_hooks <src> — hooks settings (handoff section 4.4). Copies the
# template to .claude/settings.json ONLY when the target has no such path at
# all. An existing different file is kept as is (merging is a later phase).
# The creation flag is set BEFORE cp so that a half-written file is rolled back.
project_claude_hooks() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    local src="$1" _tpl="$1/.tad/templates/claude/settings.json" _s=".claude/settings.json"
    # Sticky run: read-only. Writes nothing; may only say the file is an older template.
    if [ "${CLAUDE_STICKY:-0}" = "1" ]; then claude_sticky_hooks_stale "$src"; return 0; fi
    CLAUDE_HOOKS_STATE=""
    if [ -L ".claude" ]; then
        CLAUDE_HOOKS_STATE="skipped"; CLAUDE_HOOKS_REASON=".claude is a symlink"
        log_warn "CLAUDE-HOOKS-SKIPPED .claude is a symlink (left untouched)"; return 0
    fi
    if [ -e ".claude" ] && [ ! -d ".claude" ]; then
        CLAUDE_HOOKS_STATE="skipped"; CLAUDE_HOOKS_REASON=".claude is not a directory"
        log_warn "CLAUDE-HOOKS-SKIPPED .claude exists but is not a directory (left untouched)"; return 0
    fi
    if [ -L "$_s" ]; then
        CLAUDE_HOOKS_STATE="skipped"; CLAUDE_HOOKS_REASON="settings.json is a symlink"
        log_warn "CLAUDE-HOOKS-SKIPPED (settings.json is a symlink)"; return 0
    fi
    if [ -e "$_s" ] && [ ! -f "$_s" ]; then
        CLAUDE_HOOKS_STATE="skipped"; CLAUDE_HOOKS_REASON="settings.json is not a regular file"
        log_warn "CLAUDE-HOOKS-SKIPPED (.claude/settings.json is not a regular file)"; return 0
    fi
    if [ ! -f "$_tpl" ] || [ -L "$_tpl" ]; then
        log_error "CLAUDE-HOOKS-FAILED template missing in source: .tad/templates/claude/settings.json"
        return 1
    fi
    if [ -f "$_s" ]; then
        if cmp -s "$_tpl" "$_s"; then
            CLAUDE_HOOKS_STATE="current"
            log_info "  → .claude/settings.json already matches the TAD hooks template"
        else
            CLAUDE_HOOKS_STATE="kept"; CLAUDE_HOOKS_REASON="existing settings.json differs from the template"
            log_warn "CLAUDE-HOOKS-KEPT .claude/settings.json already exists and differs from the TAD template; left unchanged"
        fi
        return 0
    fi
    # Absent (and not a symlink): create.
    if [ ! -L ".claude" ] && [ ! -e ".claude" ]; then
        CLAUDE_DIR_CREATED=1
        if ! mkdir ".claude"; then
            log_error "CLAUDE-HOOKS-FAILED could not create .claude (is the project root writable?)"; return 1
        fi
    fi
    CLAUDE_SETTINGS_CREATED=1
    if ! atomic_install_file "$_tpl" "$_s"; then
        log_error "CLAUDE-HOOKS-FAILED could not write .claude/settings.json (is the .claude directory writable?)"; return 1
    fi
    if ! cmp -s "$_tpl" "$_s"; then
        log_error "CLAUDE-HOOKS-FAILED .claude/settings.json differs from the template after copy"; return 1
    fi
    CLAUDE_HOOKS_STATE="registered"
    log_success "  → Projected .claude/settings.json (4 non-blocking lifecycle hooks)"
    return 0
}

# project_claude_agents <src> — sub-agent definition projection (Phase 4a-2). Gate:
# explicit claude-code only (CLAUDE_STICKY=1 never gets here). Creates
# .claude/agents/<f>.md for each regular definition under .tad/agents/claude/
# when the target slot is free; an existing entry of any kind (different bytes,
# symlink, directory) is kept and reported. No overwrite branch, no ledger kind.
# Writes go through the shared atomic helper (same-directory stage,
# compared with the source, then renamed into place), so a symlink that
# shows up mid-run is replaced, never followed.
project_claude_agents() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    [ "${CLAUDE_STICKY:-0}" != "1" ] || return 0
    local _sd="$1/.tad/agents/claude" _f _fn _base _t _tmp _any=0
    CLAUDE_AGENTS_STATE=""
    if [ -L "$1/.tad/agents" ] || [ ! -d "$1/.tad/agents" ]; then return 0; fi
    if [ -L "$_sd" ] || [ ! -d "$_sd" ]; then return 0; fi
    for _f in "$_sd"/*.md; do
        if [ ! -L "$_f" ] && [ -f "$_f" ]; then _any=1; break; fi
    done
    [ "$_any" = "1" ] || return 0

    if [ -L ".claude" ]; then claude_agents_skip ".claude is a symlink"; return 0; fi
    if [ ! -e ".claude" ]; then claude_agents_skip ".claude does not exist"; return 0; fi
    if [ ! -d ".claude" ]; then claude_agents_skip ".claude is not a directory"; return 0; fi
    if [ -L ".claude/agents" ]; then claude_agents_skip ".claude/agents is a symlink"; return 0; fi
    if [ -e ".claude/agents" ] && [ ! -d ".claude/agents" ]; then claude_agents_skip ".claude/agents is not a directory"; return 0; fi
    if ! claude_adopt_path_ok ".claude/agents" p; then claude_agents_skip "path check failed for .claude/agents"; return 0; fi
    if [ ! -e ".claude/agents" ]; then
        CLAUDE_AGENTS_DIR_CREATED=1
        if ! mkdir ".claude/agents"; then
            log_error "CLAUDE-AGENTS-FAILED could not create .claude/agents (is .claude writable?)"; return 1
        fi
        if ! claude_adopt_path_ok ".claude/agents" d; then
            log_error "CLAUDE-AGENTS-FAILED .claude/agents is not a plain directory after creation"; return 1
        fi
    fi

    for _f in "$_sd"/*.md; do
        if [ -L "$_f" ] || [ ! -f "$_f" ]; then continue; fi
        _fn="${_f##*/}"; _base="${_fn%.md}"
        if ! claude_skill_name_ok "$_base"; then
            log_warn "CLAUDE-AGENT-KEPT $(claude_adopt_clean "$_fn") (name not allowed)"
            CLAUDE_AGENTS_KEPT=$((CLAUDE_AGENTS_KEPT + 1)); continue
        fi
        _t=".claude/agents/$_fn"
        if [ -L "$_t" ] || { [ -e "$_t" ] && [ ! -f "$_t" ]; }; then
            log_warn "CLAUDE-AGENT-KEPT $_fn (not a regular file)"
            CLAUDE_AGENT_KEPT_NAMES="${CLAUDE_AGENT_KEPT_NAMES}${_fn} "
            CLAUDE_AGENTS_KEPT=$((CLAUDE_AGENTS_KEPT + 1)); continue
        fi
        if [ -f "$_t" ]; then
            if cmp -s "$_f" "$_t"; then
                CLAUDE_AGENTS_CURRENT=$((CLAUDE_AGENTS_CURRENT + 1))
            else
                log_warn "CLAUDE-AGENT-KEPT $_fn (differs from the TAD definition; delete it and re-run (a same-version re-run needs --force) to take the TAD version)"
                CLAUDE_AGENT_KEPT_NAMES="${CLAUDE_AGENT_KEPT_NAMES}${_fn} "
                CLAUDE_AGENTS_KEPT=$((CLAUDE_AGENTS_KEPT + 1))
            fi
            continue
        fi
        # Absent (not a symlink, nothing there): create through the shared
        # atomic idiom (stage in the same directory, byte-verify, rename —
        # HANDOFF §4.1). The hand-rolled mktemp/chmod-644 flow is retired
        # into the helper; the landed mode is the source's (cp -p, Gate 2
        # ruling Q1), not the old fixed 644. CLAUDE_AGENT_TMP names the
        # helper's stage path so the EXIT-trap cleanup still removes it
        # if the run is interrupted mid-create.
        if ! claude_adopt_path_ok "$_t" p; then claude_agents_skip "path check failed for $_t"; return 0; fi
        if ! claude_adopt_path_ok ".claude/agents" d; then
            claude_agents_skip "path check failed for .claude/agents before writing $_fn"; return 0
        fi
        CLAUDE_AGENT_TMP=".claude/agents/.${_fn}.tad-new.$$"
        # Recorded before the rename so a signal in between still rolls the file back
        # (rollback tolerates a recorded name that does not exist).
        CLAUDE_CREATED_AGENTS="${CLAUDE_CREATED_AGENTS}${_fn}"$'\n'
        if ! atomic_install_file "$_f" "$_t"; then
            rm -f -- "$CLAUDE_AGENT_TMP" # RM-OK:claude-agent-tmp-copy-fail
            CLAUDE_AGENT_TMP=""
            log_error "CLAUDE-AGENTS-FAILED could not write $_fn (copy or compare failed)"; return 1
        fi
        CLAUDE_AGENT_TMP=""
        CLAUDE_AGENTS_NEW=$((CLAUDE_AGENTS_NEW + 1))
        log_success "CLAUDE-AGENT-NEW $_fn"
    done
    CLAUDE_AGENTS_STATE="done"
    return 0
}

# claude_agents_skip <reason> — whole stage skipped, never an error.
claude_agents_skip() {
    CLAUDE_AGENTS_STATE="skipped"; CLAUDE_AGENTS_REASON="$1"
    log_warn "CLAUDE-AGENTS-SKIPPED $1 (left untouched)"
}

# claude_print_summary — closing summary (handoff section 4.5). Printed after
# the self-check passed and before the success banner. Must not fail.
claude_print_summary() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    echo ""
    if [ "${CLAUDE_STICKY:-0}" = "1" ]; then
        echo "CLAUDE-SUMMARY (Claude Code projection) (sticky: links only)"
    else
        echo "CLAUDE-SUMMARY (Claude Code projection)"
    fi
    if [ "$CLAUDE_SKILLS_SKIPPED" = "1" ]; then
        echo "  skills: projection SKIPPED as a whole (${CLAUDE_SKILLS_SKIP_REASON})"
    else
        if [ "$CLAUDE_KEPT_MOD" -gt 0 ] || [ "$CLAUDE_KEPT_NOTSEL" -gt 0 ]; then
            echo "  skills: ${CLAUDE_NEW_COUNT} new entries in .claude/skills, ${CLAUDE_KEPT_COUNT} kept (${CLAUDE_KEPT_MOD} legacy copies modified, ${CLAUDE_KEPT_NOTSEL} not selected, $((CLAUDE_KEPT_COUNT - CLAUDE_KEPT_MOD - CLAUDE_KEPT_NOTSEL)) user-owned)"
        else
            echo "  skills: ${CLAUDE_NEW_COUNT} new entries in .claude/skills, ${CLAUDE_KEPT_COUNT} kept as user-owned"
        fi
        if [ -n "$CLAUDE_KEPT_LIST" ]; then echo "  kept: ${CLAUDE_KEPT_LIST}"; fi
    fi
    if [ "${CLAUDE_STICKY:-0}" = "1" ]; then echo ""; return 0; fi
    case "$CLAUDE_AGENTS_STATE" in
        skipped) if [ "$CLAUDE_AGENTS_NEW" -gt 0 ]; then
                     echo "  agents: stopped after ${CLAUDE_AGENTS_NEW} created (${CLAUDE_AGENTS_REASON})"
                 else
                     echo "  agents: skipped"
                 fi ;;
        done)    echo "  agents: ${CLAUDE_AGENTS_NEW} new, ${CLAUDE_AGENTS_CURRENT} current, ${CLAUDE_AGENTS_KEPT} kept" ;;
    esac
    case "$CLAUDE_HOOKS_STATE" in
        registered)
            if [ "$CLAUDE_ADOPT_SETTINGS_DONE" = "1" ]; then
                echo "  hooks: legacy TAD settings.json replaced by the current template (previous file archived)."
                echo "         Hooks that only the old file registered are no longer active; where present, that includes the PreToolUse checks pre-accept-check.sh and pre-gate-check.sh. The scripts stay in .tad/hooks/."
            else
                echo "  hooks: registered (.claude/settings.json created from the template)"
            fi ;;
        current)    echo "  hooks: registered (.claude/settings.json already up to date)" ;;
        kept)       echo "  hooks: NOT registered by this run (${CLAUDE_HOOKS_REASON})" ;;
        skipped)    echo "  hooks: NOT registered by this run (${CLAUDE_HOOKS_REASON})" ;;
        *)          echo "  hooks: not processed" ;;
    esac
    case "$CLAUDE_MD_STATE" in
        appended)
            if [ "$CLAUDE_ADOPT_MD_DONE" = "1" ]; then
                echo "  CLAUDE.md: legacy TAD part replaced by the @AGENTS.md reference block (previous file archived; text below the marker kept)"
            else
                echo "  CLAUDE.md: @AGENTS.md reference block appended"
            fi ;;
        present)  echo "  CLAUDE.md: already references @AGENTS.md (unchanged)" ;;
        skipped)  echo "  CLAUDE.md: left unchanged (${CLAUDE_MD_REASON}); Claude Code may not read AGENTS.md until it references @AGENTS.md" ;;
        none)     echo "  CLAUDE.md: none in this project (not created)" ;;
        *)        echo "  CLAUDE.md: not processed" ;;
    esac
    claude_adopt_summary
    case "$CLAUDE_HOOKS_STATE" in
        kept|skipped)
            echo "  TAD hooks are NOT registered. Template: .tad/templates/claude/settings.json — you can merge it by hand; automatic merging will come in a later release." ;;
    esac
    case "$CLAUDE_HOOKS_STATE" in
        registered|current)
            echo "  .claude/settings.json is usually committed; it registers 4 scripts under .tad/hooks/ that run at session start, after file writes, before compaction and after questions." ;;
    esac
    case "$CLAUDE_HOOKS_STATE" in
        registered|current)
            echo "Registered hooks write session data inside this project:"
            echo "  .tad/active/precompact/                                   (compaction snapshots)"
            echo "  .tad/evidence/hooks/precompact-snapshot/last-stdin.json   (session id, transcript path, compact instructions)"
            echo "  .tad/evidence/decisions/<date>.jsonl                      (questions asked and the options chosen)"
            echo "If this project is a git repository, consider adding these three paths to .gitignore." ;;
    esac
    echo ""
    return 0
}

# claude_prune_stale — stale-entry cleanup (handoff section 4.7). Runs ONLY on
# the success path, after validate_generated_configs and before the rollback
# snapshot is discarded, so nothing removed here ever needs a rollback. Removes
# exactly two kinds of entry, each provably TAD-made:
#   a symlink whose target text is ../../.agents/skills/<x>, whose own name is
#     <x>, and whose canonical .agents/skills/<x> no longer exists at all
#   a pointer directory (claude_is_tad_pointer) holding only SKILL.md whose name
#     is not in the current skill set
# Everything else stays. Any failure here is only a warning.
claude_prune_stale() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    if [ "$CLAUDE_SKILLS_SKIPPED" = "1" ]; then return 0; fi
    if [ -L ".claude" ] || [ ! -d ".claude" ]; then return 0; fi
    if [ -L ".claude/skills" ] || [ ! -d ".claude/skills" ]; then return 0; fi
    local _e _name _tgt _x _set _cnt
    _set=$(claude_skill_set) || _set=""
    _set=" $(printf '%s' "$_set" | tr '\n' ' ') "
    for _e in .claude/skills/*; do
        _name="${_e##*/}"
        if [ -L "$_e" ]; then
            _tgt=$(readlink "$_e" 2>/dev/null) || continue
            case "$_tgt" in
                ../../.agents/skills/*) _x="${_tgt#../../.agents/skills/}" ;;
                *) continue ;;
            esac
            case "$_x" in ""|*/*) continue ;; esac
            if [ "$_x" != "$_name" ]; then continue; fi
            if [ -e ".agents/skills/$_x" ] || [ -L ".agents/skills/$_x" ]; then continue; fi
            if ! assert_under_root "${TARGET_ROOT:-}/.claude/skills/$_name"; then continue; fi
            if rm -f -- "$_e" 2>/dev/null; then # RM-OK:claude-stale-link
                log_info "CLAUDE-STALE-REMOVED $(claude_adopt_clean "$_name")"
            else
                log_warn "could not remove stale entry .claude/skills/$(claude_adopt_clean "$_name")"
            fi
        elif [ -d "$_e" ]; then
            if ! claude_is_tad_pointer "$_e" "$_name"; then continue; fi
            _cnt=$(ls -A "$_e" 2>/dev/null | wc -l | tr -d ' ') || _cnt=""
            if [ "$_cnt" != "1" ]; then continue; fi
            case "$_set" in *" $_name "*) continue ;; esac
            if ! assert_under_root "${TARGET_ROOT:-}/.claude/skills/$_name"; then continue; fi
            if rm -f -- "$_e/SKILL.md" 2>/dev/null; then # RM-OK:claude-stale-pointer-file
                if rmdir -- "$_e" 2>/dev/null; then # RM-OK:claude-stale-pointer-dir
                    log_info "CLAUDE-STALE-REMOVED $(claude_adopt_clean "$_name")"
                else
                    log_warn "could not remove stale pointer directory .claude/skills/$(claude_adopt_clean "$_name")"
                fi
            else
                log_warn "could not remove stale pointer file in .claude/skills/$(claude_adopt_clean "$_name")"
            fi
        fi
    done
    return 0
}

# scan_skill_entries — report (never fail on) every skill entry that does not
# resolve to a regular SKILL.md: non-dot entries of .claude/skills (when it is a
# real directory) and of .agents/skills (except _archived*). Reasons: broken
# link | not a directory | no SKILL.md. Runs after claude_prune_stale, in main.
SKILL_ENTRY_UNRESOLVED=0
scan_skill_entries() {
    local _e _why _root
    SKILL_ENTRY_UNRESOLVED=0
    SKILL_ENTRY_LINES=""
    for _root in .claude/skills .agents/skills; do
        if [ -L "$_root" ] || [ ! -d "$_root" ]; then continue; fi
        if [ "$_root" = ".claude/skills" ] && [ -L ".claude" ]; then continue; fi
        for _e in "$_root"/*; do
            if [ ! -e "$_e" ] && [ ! -L "$_e" ]; then continue; fi
            case "${_e##*/}" in _archived*) continue ;; esac
            _why=""
            if [ -L "$_e" ] && [ ! -e "$_e" ]; then _why="broken link"
            elif [ ! -d "$_e" ]; then _why="not a directory"
            elif [ ! -f "$_e/SKILL.md" ]; then _why="no SKILL.md"
            fi
            if [ -n "$_why" ]; then
                log_warn "SKILL-ENTRY-UNRESOLVED $(claude_adopt_clean "$_e") ($_why)"
                SKILL_ENTRY_LINES="${SKILL_ENTRY_LINES}$(claude_adopt_clean "$_e") ($_why)
"
                SKILL_ENTRY_UNRESOLVED=$((SKILL_ENTRY_UNRESOLVED + 1))
            fi
        done
    done
    return 0
}

# rollback_claude_projection — undo exactly what THIS run created (handoff
# section 4.8): created skill links (only if still the link we made), created
# pointer directories (their SKILL.md, then the directory), a created
# .claude/settings.json (only if still a regular file), then an empty
# .claude/skills and an empty .claude that this run created. Pre-existing
# content is never removed; .claude is deliberately NOT in ROLLBACK_PRE_TOP or
# the step-4b sweep (those clear whole directories). CLAUDE.md itself is
# restored from the snapshot by step 2; here only its permission bits are put
# back (the snapshot copy is made without -p). An existing TAD pointer file
# that this run rewrote is not restored: its content is equivalent.
rollback_claude_projection() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    local _t="${TARGET_ROOT:-}" _n _e
    if [ -z "$_t" ] || [ "$_t" = "/" ]; then return 0; fi
    while IFS= read -r _n; do
        [ -n "$_n" ] || continue
        _e="$_t/.claude/skills/$_n"
        assert_under_root "$_e" || continue
        if [ -L "$_e" ] && [ "$(readlink "$_e" 2>/dev/null || true)" = "../../.agents/skills/$_n" ]; then
            rm -f -- "$_e" || log_warn "could not remove created Claude link $_n" # RM-OK:rollback-claude-created-link
        fi
    done <<EOF
$CLAUDE_CREATED_LINKS
EOF
    while IFS= read -r _n; do
        [ -n "$_n" ] || continue
        _e="$_t/.claude/skills/$_n"
        assert_under_root "$_e" || continue
        if [ -L "$_e" ] || [ ! -d "$_e" ]; then continue; fi
        if [ -f "$_e/SKILL.md" ] && [ ! -L "$_e/SKILL.md" ]; then
            rm -f -- "$_e/SKILL.md" || true # RM-OK:rollback-claude-created-pointer-file
        fi
        rmdir -- "$_e" 2>/dev/null || true # RM-OK:rollback-claude-created-pointer-dir
    done <<EOF
$CLAUDE_CREATED_PTRS
EOF
    if [ "$CLAUDE_SETTINGS_CREATED" = "1" ]; then
        _e="$_t/.claude/settings.json"
        if assert_under_root "$_e" && [ ! -L "$_e" ] && [ -f "$_e" ]; then
            rm -f -- "$_e" || log_warn "could not remove created .claude/settings.json" # RM-OK:rollback-claude-created-settings
        fi
    fi
    # Definitions this run created: no comparison with the source (a downloaded
    # source tree is already gone when the EXIT trap gets here).
    while IFS= read -r _n; do
        [ -n "$_n" ] || continue
        _e="$_t/.claude/agents/$_n"
        if assert_under_root "$_e" && [ ! -L "$_e" ] && [ -f "$_e" ]; then
            rm -f -- "$_e" || log_warn "could not remove created Claude agent definition" # RM-OK:rollback-claude-created-agent
        fi
    done <<EOF
$CLAUDE_CREATED_AGENTS
EOF
    if [ "$CLAUDE_AGENTS_DIR_CREATED" = "1" ] && [ ! -L "$_t/.claude/agents" ]; then
        rmdir -- "$_t/.claude/agents" 2>/dev/null || true # RM-OK:rollback-claude-created-agents-dir
    fi
    if [ "$CLAUDE_SKILLS_DIR_CREATED" = "1" ] && [ ! -L "$_t/.claude/skills" ]; then
        rmdir -- "$_t/.claude/skills" 2>/dev/null || true # RM-OK:rollback-claude-created-skills-dir
    fi
    if [ "$CLAUDE_DIR_CREATED" = "1" ] && [ ! -L "$_t/.claude" ]; then
        rmdir -- "$_t/.claude" 2>/dev/null || true # RM-OK:rollback-claude-created-claude-dir
    fi
    if [ -n "$CLAUDE_MD_SNAP_MODE" ] && [ ! -L "$_t/CLAUDE.md" ] && [ -f "$_t/CLAUDE.md" ]; then
        chmod "$CLAUDE_MD_SNAP_MODE" "$_t/CLAUDE.md" 2>/dev/null || log_warn "could not restore CLAUDE.md permission bits"
    fi
    return 0
}

# ============================================
# Platform stickiness (Epic multi-harness-restore, Phase 4a-2)
# ============================================
# tad-update.sh forwards an explicit --platform codex|claude-code; without it, detection yields codex (or stops as ambiguous), so a project
# that already carries a TAD Claude Code projection would never get entries for
# new skills. When claude_projection_present holds, a run for another platform
# maintains the skill links under .claude/skills (create missing, prune dangling)
# and nothing else: no CLAUDE.md, no settings.json, no sub-agents, no adoption.
# TAD_CLAUDE_STICKY=off switches it off. The predicate reads the target project
# only (no source tree, no ledger), and every path goes through
# claude_adopt_path_ok so a symlinked parent is never walked.

# claude_sticky_entry_ok <name> — 0 when .claude/skills/<name> is a TAD-made entry:
# the standard relative link, or a TAD pointer directory.
claude_sticky_entry_ok() {
    local _n="$1" _e=".claude/skills/$1"
    claude_adopt_path_ok "$_e" p || return 1
    if [ -L "$_e" ]; then
        [ "$(readlink "$_e" 2>/dev/null || true)" = "../../.agents/skills/$_n" ]
        return $?
    fi
    if [ -d "$_e" ]; then
        claude_is_tad_pointer "$_e" "$_n"
        return $?
    fi
    return 1
}

# claude_projection_present — read-only. All of: TAD installed, canonical alex
# skill present, .claude/skills a real directory, alex entry is TAD-made, and
# either the managed CLAUDE.md block exists or at least 3 other TAD-made entries.
claude_projection_present() {
    local _e _n _c=0
    claude_adopt_path_ok ".tad/version.txt" f || return 1
    claude_adopt_path_ok ".agents/skills/alex/SKILL.md" f || return 1
    claude_adopt_path_ok ".claude/skills" d || return 1
    claude_sticky_entry_ok "alex" || return 1
    if claude_adopt_path_ok "CLAUDE.md" f \
       && grep -Fxq -e '<!-- TAD:AGENTS-REF:BEGIN (managed by tad.sh) -->' CLAUDE.md 2>/dev/null; then
        return 0
    fi
    for _e in .claude/skills/*; do
        _n="${_e##*/}"
        [ "$_n" != "alex" ] || continue
        if claude_sticky_entry_ok "$_n"; then
            _c=$((_c + 1))
            if [ "$_c" -ge 3 ]; then return 0; fi
        fi
    done
    return 1
}

# claude_sticky_eval — called from main() right before claude_adopt_preflight,
# i.e. after the "Nothing to do" gates, the prompt and the source download.
claude_sticky_eval() {
    [ "$CLAUDE_PROJECTION" != "1" ] || return 0
    [ "${TAD_CLAUDE_STICKY:-}" != "off" ] || return 0
    claude_projection_present || return 0
    CLAUDE_PROJECTION=1
    CLAUDE_STICKY=1
    CLAUDE_ADOPT_MODE="off"
    CLAUDE_MD_STATE="skipped"; CLAUDE_MD_REASON="sticky run"
    CLAUDE_HOOKS_STATE="skipped"; CLAUDE_HOOKS_REASON="sticky run"
    log_info "CLAUDE-STICKY: this project has a TAD Claude Code projection; keeping its skill links up to date (platform for this run: $PLATFORM). Legacy entries are not adopted in this run. Set TAD_CLAUDE_STICKY=off to skip."
}

# claude_sticky_hooks_stale <src> — read-only. Under a sticky run, say so when
# .claude/settings.json is a regular file that holds an older TAD hook template.
# The ledger is not loaded when the adopt mode is off, so load it here.
claude_sticky_hooks_stale() {
    local _tpl="$1/.tad/templates/claude/settings.json" _s=".claude/settings.json" _id
    if [ -L ".claude" ] || { [ -e ".claude" ] && [ ! -d ".claude" ]; }; then return 0; fi
    if [ -L "$_s" ] || [ ! -f "$_s" ]; then return 0; fi
    if [ -L "$_tpl" ] || [ ! -f "$_tpl" ]; then return 0; fi
    if cmp -s "$_tpl" "$_s"; then return 0; fi
    claude_provenance_ready "$1"
    [ -n "$CLAUDE_LEDGER" ] || return 0
    _id=$(claude_blob_id "$_s") || return 0
    if claude_adopt_in_ledger settings "$_id" "-"; then
        log_warn "CLAUDE-HOOKS-STALE .claude/settings.json holds an older TAD hook template; re-run with --platform claude-code --force to move to the current one"
    fi
    return 0
}

# ============================================
# Legacy Claude Code install adoption (Epic multi-harness-restore, Phase 4a)
# ============================================
# Old installers copied skills, settings.json and workflows into .claude/ and
# merged a TAD head into CLAUDE.md, with no marker of any kind. With
# --platform claude-code this block archives (outside the project) and vacates
# exactly the entries whose bytes are provably files TAD shipped, so that the
# unchanged Phase 2 projection (project_claude_skills / project_claude_md_ref /
# project_claude_hooks) can fill the slots. Everything else stays byte-identical.
#
# Conventions (handoff section 4.0):
#   - every claude_adopt_* worker returns at its first line unless
#     CLAUDE_PROJECTION=1; off/plan semantics live in CLAUDE_ADOPT_MODE.
#   - proof is two-valued: any read failure, missing tool or odd file type is
#     "not provable". A vacate is always preceded by a fresh proof in the same
#     function; the preflight verdict only builds the plan and the archive.
#   - claude_adopt_path_ok walks every parent component from the project root
#     (assert_under_root compares strings only and is NOT a symlink defence).
#   - names with control characters are never adopted and never printed raw;
#     directory contents are enumerated with find -print0 into a file.
#   - vacating is a rename into a same-directory tombstone; the tombstone is
#     deleted only by claude_adopt_commit, after the install self-check passed.
#   - failures that are only warnings are written errexit-safe (if/||), because
#     the script runs under set -e and the EXIT trap rolls back on NEED_ROLLBACK.

# claude_adopt_ctrl <string> — 0 when the string holds a control character
# (newline and tab included). C locale: bytes >= 0x80 are not control characters.
claude_adopt_ctrl() {
    local LC_ALL=C
    case "$1" in
        *[[:cntrl:]]*) return 0 ;;
    esac
    return 1
}

# claude_adopt_clean <string> — printable copy (control characters become "?").
claude_adopt_clean() {
    printf '%s' "$1" | LC_ALL=C tr '[:cntrl:]' '?'
}

# claude_sha1_probe — pick the first working SHA-1 tool (shasum, sha1sum,
# openssl). A tool counts only when it hashes "abc" correctly, so a broken
# shim on PATH is treated as absent.
claude_sha1_probe() {
    CLAUDE_SHA1_PROBED=1
    CLAUDE_SHA1_TOOL=""
    local _abc="a9993e364706816aba3e25717850c26c9cd0d89d" _o=""
    if command -v shasum >/dev/null 2>&1; then
        _o=$(printf abc | shasum -a 1 2>/dev/null) || _o=""
        if [ "${_o%% *}" = "$_abc" ]; then CLAUDE_SHA1_TOOL="shasum"; return 0; fi
    fi
    if command -v sha1sum >/dev/null 2>&1; then
        _o=$(printf abc | sha1sum 2>/dev/null) || _o=""
        if [ "${_o%% *}" = "$_abc" ]; then CLAUDE_SHA1_TOOL="sha1sum"; return 0; fi
    fi
    if command -v openssl >/dev/null 2>&1; then
        _o=$(printf abc | openssl sha1 2>/dev/null) || _o=""
        if [ "${_o##* }" = "$_abc" ]; then CLAUDE_SHA1_TOOL="openssl"; return 0; fi
    fi
    return 1
}

# claude_sha1 — SHA-1 of stdin, hex only. Fails when no tool is available.
claude_sha1() {
    local _o
    case "$CLAUDE_SHA1_TOOL" in
        shasum)  _o=$(shasum -a 1) || return 1; printf '%s' "${_o%% *}" ;;
        sha1sum) _o=$(sha1sum) || return 1; printf '%s' "${_o%% *}" ;;
        openssl) _o=$(openssl sha1) || return 1; printf '%s' "${_o##* }" ;;
        *) return 1 ;;
    esac
}

# claude_blob_id <file> — git blob id: sha1("blob <size>\0" + content), no git needed.
claude_blob_id() {
    local _f="$1" _sz
    if [ ! -f "$_f" ]; then return 1; fi
    _sz=$(LC_ALL=C wc -c < "$_f") || return 1
    { printf 'blob %s\0' "$((_sz))"; cat -- "$_f"; } | claude_sha1
}

# claude_adopt_md_head_n <file> — print the line number of the first line that is
# exactly the TAD marker line. Same command as the ledger generator. A
# non-numeric answer (no marker, or a binary-looking file) means "no marker".
claude_adopt_md_head_n() {
    local _n
    _n=$(LC_ALL=C grep -n -x -F -e '<!-- TAD:PROJECT-CONTENT-BELOW -->' -- "$1" 2>/dev/null | sed -n '1s/:.*//p') || _n=""
    case "$_n" in ''|*[!0-9]*) return 1 ;; esac
    printf '%s' "$_n"
}

# claude_provenance_ready <src> — validate the ledger once per run. On success
# CLAUDE_LEDGER holds its path; otherwise it stays empty and CLAUDE_LEDGER_WHY
# says why. Never fails: the callers degrade to report-only.
claude_provenance_ready() {
    local _src="$1" _l _m _want _have _hdr _rows
    if [ "$CLAUDE_LEDGER_CHECKED" = "1" ]; then return 0; fi
    CLAUDE_LEDGER_CHECKED=1
    CLAUDE_LEDGER=""
    if [ "$CLAUDE_SHA1_PROBED" != "1" ]; then claude_sha1_probe || true; fi
    if [ -z "$CLAUDE_SHA1_TOOL" ]; then CLAUDE_LEDGER_WHY="no SHA-1 tool available"; return 0; fi
    _l="$_src/.tad/provenance/claude-legacy.tsv"
    _m="$_src/.tad/provenance/MANIFEST.sha1"
    if [ -L "$_l" ] || [ ! -f "$_l" ] || [ -L "$_m" ] || [ ! -f "$_m" ]; then
        CLAUDE_LEDGER_WHY="provenance ledger missing"; return 0
    fi
    _want=$(LC_ALL=C tr -d ' \t\r\n' < "$_m" 2>/dev/null) || _want=""
    _have=$(claude_blob_id "$_l") || _have=""
    if [ -z "$_have" ] || [ "$_have" != "$_want" ]; then
        CLAUDE_LEDGER_WHY="provenance ledger does not match MANIFEST.sha1"; return 0
    fi
    _hdr=$(sed -n '1s/^# schema=1 rows=\([0-9][0-9]*\)$/\1/p' "$_l" 2>/dev/null) || _hdr=""
    _rows=$(grep -vc '^#' "$_l" 2>/dev/null || true)
    _rows=$(printf '%s' "$_rows" | tr -d ' ')
    if [ -z "$_hdr" ] || [ "$_hdr" != "$_rows" ]; then
        CLAUDE_LEDGER_WHY="provenance ledger row count mismatch"; return 0
    fi
    CLAUDE_LEDGER="$_l"
    return 0
}

# claude_adopt_in_ledger <kind> <id> <key> — whole-line exact match (no regex).
claude_adopt_in_ledger() {
    if [ -z "$CLAUDE_LEDGER" ]; then return 1; fi
    grep -F -x -q -e "$(printf '%s\t%s\t%s' "$1" "$2" "$3")" -- "$CLAUDE_LEDGER" 2>/dev/null
}

# claude_adopt_path_ok <relpath> <d|f|p> — the path guard. Every parent
# component, starting at the project root (the cwd), must be a real directory
# (no symlink); the last component is checked by the declared type, symlink
# test first: d = directory, f = regular file, p = parents only. Called at
# preflight and again immediately before every rename.
claude_adopt_path_ok() {
    local _rel="$1" _type="$2" _acc="" _part _rest="$1"
    case "$_rel" in
        ""|/*|.|..|../*|*/..|*/../*|./*|*//*|*/) return 1 ;;
    esac
    while [ -n "$_rest" ]; do
        case "$_rest" in
            */*) _part="${_rest%%/*}"; _rest="${_rest#*/}" ;;
            *)   _part="$_rest"; _rest="" ;;
        esac
        if [ -n "$_acc" ]; then _acc="$_acc/$_part"; else _acc="$_part"; fi
        if [ -n "$_rest" ]; then
            if [ -L "$_acc" ] || [ ! -d "$_acc" ]; then return 1; fi
        fi
    done
    case "$_type" in
        d) if [ ! -L "$_rel" ] && [ -d "$_rel" ]; then return 0; fi; return 1 ;;
        f) if [ ! -L "$_rel" ] && [ -f "$_rel" ]; then return 0; fi; return 1 ;;
        p) return 0 ;;
    esac
    return 1
}

# claude_adopt_unchecked — print the "nothing was compared" reason (R1): used by the
# classifiers when there is no usable ledger, so no entry is ever called
# "modified" on the strength of a lookup that could not succeed.
claude_adopt_unchecked() {
    printf 'not checked: %s' "${CLAUDE_ADOPT_REASON:-${CLAUDE_LEDGER_WHY:-provenance unavailable}}"
}

# claude_adopt_note_fail <path> — remember one path that failed the proof (the
# first five are reported, sanitised).
claude_adopt_note_fail() {
    CLAUDE_V_NFAIL=$((CLAUDE_V_NFAIL + 1))
    if [ "$CLAUDE_V_NFAIL" -le 5 ]; then
        if [ -n "$CLAUDE_V_FAILS" ]; then CLAUDE_V_FAILS="${CLAUDE_V_FAILS}|"; fi
        CLAUDE_V_FAILS="${CLAUDE_V_FAILS}$(claude_adopt_clean "$1")"
    fi
}

# claude_adopt_pack_meta_ok <file> — an installer-made .tad-pack-meta.yaml:
# header line, sync_policy upstream (never forked), only the generator's line
# shapes, at most 64 KiB. Anything else is not provable.
claude_adopt_pack_meta_ok() {
    local _f="$1" _sz _bad
    _sz=$(LC_ALL=C wc -c < "$_f") || return 1
    if [ "$((_sz))" -gt 65536 ]; then return 1; fi
    case "$(head -n 1 -- "$_f")" in
        "# Auto-generated by tad.sh"*) ;;
        *) return 1 ;;
    esac
    if [ "$(grep -c '^sync_policy: upstream$' "$_f" || true)" != "1" ]; then return 1; fi
    if [ "$(grep -c 'sync_policy: forked' "$_f" || true)" != "0" ]; then return 1; fi
    _bad=$(LC_ALL=C grep -c -v -E '^(#.*|[a-z_]+:( .*)?|  - path: .*|    sha256: .*)$' "$_f" || true)
    if [ "${_bad:-1}" != "0" ]; then return 1; fi
    return 0
}

# claude_adopt_prove_skill_dir <name> <dir> — handoff section 4.3 per-file proof.
# Returns 0 when every entry passes and at least one regular file was proven by
# the ledger (id AND path) or by cmp against the source skill. Sets
# CLAUDE_V_DETAIL (ledger|equal|mixed), CLAUDE_V_FAILS, CLAUDE_V_NFAIL.
claude_adopt_prove_skill_dir() {
    local _n="$1" _e="$2" _list _p _rel _r2 _base _id _srcf
    local _nledger=0 _nequal=0
    CLAUDE_V_FAILS=""; CLAUDE_V_NFAIL=0; CLAUDE_V_DETAIL=""
    _list="$CLAUDE_ADOPT_WORK/list.$$"
    if ! find "$_e" -mindepth 1 -print0 > "$_list" 2>/dev/null; then
        CLAUDE_V_FAILS="(cannot list the directory)"; CLAUDE_V_NFAIL=1
        return 1
    fi
    while IFS= read -r -d '' _p; do
        _rel="${_p#"$_e"/}"
        if claude_adopt_ctrl "$_rel"; then claude_adopt_note_fail "$_rel"; continue; fi
        if [ -L "$_p" ]; then claude_adopt_note_fail "$_rel"; continue; fi
        if [ -d "$_p" ]; then
            # A "local" directory directly inside the skill is project-owned content.
            if [ "$_rel" = "local" ]; then claude_adopt_note_fail "$_rel"; fi
            continue
        fi
        if [ ! -f "$_p" ]; then claude_adopt_note_fail "$_rel"; continue; fi
        _base="${_rel##*/}"
        if [ "$_base" = ".DS_Store" ]; then continue; fi
        # Self-nested duplicate (old cp -r onto an existing directory): drop the
        # repeated "<name>/" prefix before the lookup.
        _r2="$_rel"
        while :; do
            case "$_r2" in
                "$_n"/*) _r2="${_r2#"$_n"/}" ;;
                *) break ;;
            esac
        done
        if [ "$_r2" = ".tad-pack-meta.yaml" ]; then
            if claude_adopt_pack_meta_ok "$_p"; then continue; fi
            claude_adopt_note_fail "$_rel"; continue
        fi
        _srcf="$CLAUDE_ADOPT_SRC/.agents/skills/$_n/$_r2"
        if [ "$CLAUDE_ADOPT_LEDGER_ONLY" != "1" ] && [ -f "$_srcf" ] && [ ! -L "$_srcf" ] && cmp -s -- "$_p" "$_srcf"; then
            _nequal=$((_nequal + 1)); continue
        fi
        if _id=$(claude_blob_id "$_p") && claude_adopt_in_ledger skill "$_id" "$_n/$_r2"; then
            _nledger=$((_nledger + 1)); continue
        fi
        claude_adopt_note_fail "$_rel"
    done < "$_list"
    if [ "$CLAUDE_V_NFAIL" -ne 0 ]; then return 1; fi
    if [ $((_nledger + _nequal)) -lt 1 ]; then CLAUDE_V_FAILS="(no file could be proven)"; CLAUDE_V_NFAIL=1; return 1; fi
    if [ "$_nledger" -eq 0 ]; then CLAUDE_V_DETAIL="equal"
    elif [ "$_nequal" -eq 0 ]; then CLAUDE_V_DETAIL="ledger"
    else CLAUDE_V_DETAIL="mixed"; fi
    return 0
}

# Classifiers. Each sets CLAUDE_V_VERDICT (ADOPT, RETIRED, LEFT, USER, CURRENT,
# SKIP), CLAUDE_V_DETAIL and CLAUDE_V_FAILS, and always returns 0. They read the
# current state of the project, so the same function serves the preflight and
# the fresh proof right before a rename. CLAUDE_ADOPT_SET / CLAUDE_ADOPT_SRCNAMES
# (space-delimited) say which skills will be projected and which the source has.

# claude_adopt_classify_skill <name> — one entry under .claude/skills.
claude_adopt_classify_skill() {
    local _n="$1" _e=".claude/skills/$1" _id
    CLAUDE_V_VERDICT="SKIP"; CLAUDE_V_DETAIL=""; CLAUDE_V_FAILS=""; CLAUDE_V_NFAIL=0
    if [ -L "$_e" ]; then return 0; fi
    if claude_adopt_ctrl "$_n"; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="control character in the name"; return 0
    fi
    if ! claude_adopt_path_ok "$_e" p; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="path guard: not a plain path"; return 0
    fi
    if [ -d "$_e" ]; then
        if claude_is_tad_pointer "$_e" "$_n"; then return 0; fi
        if ! grep -F -x -q -e "$_n" -- "$CLAUDE_ADOPT_WORK/skillnames" 2>/dev/null \
           && ! { case "$CLAUDE_ADOPT_SRCNAMES" in *" $_n "*) true ;; *) false ;; esac; }; then
            CLAUDE_V_VERDICT="USER"; return 0
        fi
        if [ -z "$CLAUDE_LEDGER" ]; then
            CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="$(claude_adopt_unchecked)"; return 0
        fi
        if ! claude_adopt_prove_skill_dir "$_n" "$_e"; then
            CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="legacy copy, modified"; return 0
        fi
        case "$CLAUDE_ADOPT_SET" in
            *" $_n "*) CLAUDE_V_VERDICT="ADOPT" ;;
            *)
                case "$CLAUDE_ADOPT_SRCNAMES" in
                    *" $_n "*)
                        # The source twin exists. Without a regular SKILL.md it is not a
                        # skill (for example _archived): a copy whose every file is proven
                        # by the ledger itself is retired. Otherwise: not selected.
                        if [ -f "$CLAUDE_ADOPT_SRC/.agents/skills/$_n/SKILL.md" ] && [ ! -L "$CLAUDE_ADOPT_SRC/.agents/skills/$_n/SKILL.md" ]; then
                            CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="not selected for this install"; CLAUDE_V_FAILS=""
                        else
                            CLAUDE_ADOPT_LEDGER_ONLY=1
                            if claude_adopt_prove_skill_dir "$_n" "$_e"; then
                                CLAUDE_V_VERDICT="RETIRED"
                            else
                                CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="not selected for this install"; CLAUDE_V_FAILS=""
                            fi
                            CLAUDE_ADOPT_LEDGER_ONLY=0
                        fi ;;
                    *) CLAUDE_V_VERDICT="RETIRED" ;;
                esac ;;
        esac
        return 0
    fi
    if [ -f "$_e" ]; then
        if [ -z "$CLAUDE_LEDGER" ]; then
            CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="$(claude_adopt_unchecked)"; return 0
        fi
        if _id=$(claude_blob_id "$_e") && claude_adopt_in_ledger flat "$_id" "$_n"; then
            CLAUDE_V_VERDICT="RETIRED"; CLAUDE_V_DETAIL="ledger"
        else
            CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="unrecognised file"
        fi
        return 0
    fi
    CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="unrecognised entry type"
    return 0
}

# claude_adopt_classify_workflow <file name> — one file directly under .claude/workflows.
claude_adopt_classify_workflow() {
    local _f="$1" _p=".claude/workflows/$1" _id
    CLAUDE_V_VERDICT="SKIP"; CLAUDE_V_DETAIL=""; CLAUDE_V_FAILS=""; CLAUDE_V_NFAIL=0
    if claude_adopt_ctrl "$_f"; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="control character in the name"; return 0
    fi
    if [ -L "$_p" ] || [ ! -f "$_p" ]; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="not a regular file"; return 0
    fi
    if ! claude_adopt_path_ok "$_p" f; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="path guard: not a plain path"; return 0
    fi
    if [ -z "$CLAUDE_LEDGER" ]; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="$(claude_adopt_unchecked)"; return 0
    fi
    if _id=$(claude_blob_id "$_p") && claude_adopt_in_ledger workflow "$_id" "$_f"; then
        CLAUDE_V_VERDICT="ADOPT"; CLAUDE_V_DETAIL="ledger"
    else
        CLAUDE_V_VERDICT="LEFT"
        CLAUDE_V_DETAIL="modified; calling this workflow by its saved name may load this copy instead of .tad/workflows/claude/$_f"
    fi
    return 0
}

# claude_adopt_classify_settings — .claude/settings.json (section 4.4).
claude_adopt_classify_settings() {
    local _s=".claude/settings.json" _tpl="$CLAUDE_ADOPT_SRC/.tad/templates/claude/settings.json" _id _ws
    CLAUDE_V_VERDICT="SKIP"; CLAUDE_V_DETAIL=""; CLAUDE_V_FAILS=""; CLAUDE_V_NFAIL=0
    if [ -L "$_s" ] || [ ! -f "$_s" ]; then return 0; fi
    if [ -f "$_tpl" ] && [ ! -L "$_tpl" ] && cmp -s -- "$_tpl" "$_s"; then CLAUDE_V_VERDICT="CURRENT"; return 0; fi
    if [ ! -f "$_tpl" ] || [ -L "$_tpl" ]; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="no hook template in the source"; return 0
    fi
    if [ ! -s "$_s" ] || [ "$(( $(LC_ALL=C tr -d ' \t\r\n' < "$_s" 2>/dev/null | wc -c) ))" -eq 0 ]; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="empty file"; return 0
    fi
    if ! claude_adopt_path_ok "$_s" f; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="path guard: not a plain path"; return 0
    fi
    if [ -z "$CLAUDE_LEDGER" ]; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="$(claude_adopt_unchecked)"; return 0
    fi
    if _id=$(claude_blob_id "$_s") && claude_adopt_in_ledger settings "$_id" "-"; then
        CLAUDE_V_VERDICT="ADOPT"; CLAUDE_V_DETAIL="ledger"; return 0
    fi
    if _ws=$(LC_ALL=C tr -d ' \t\r\n' < "$_s" | claude_sha1) && claude_adopt_in_ledger settings-ws "$_ws" "-"; then
        CLAUDE_V_VERDICT="ADOPT"; CLAUDE_V_DETAIL="ledger, whitespace differs"; return 0
    fi
    CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="differs from every shipped settings.json"
    return 0
}

# claude_adopt_classify_md <pred|actual> — CLAUDE.md (section 4.5). Sets
# CLAUDE_V_N (marker line number) for a head adoption. In preflight a source
# AGENTS.md counts as the future target AGENTS.md; at apply time the real one
# must already be there, because project_claude_md_ref needs it.
claude_adopt_classify_md() {
    local _mode="$1" _id _n _h
    CLAUDE_V_VERDICT="SKIP"; CLAUDE_V_DETAIL=""; CLAUDE_V_FAILS=""; CLAUDE_V_NFAIL=0; CLAUDE_V_N=""
    if [ -L "CLAUDE.md" ] || [ ! -f "CLAUDE.md" ]; then return 0; fi
    if grep -Eq '^@AGENTS\.md[[:space:]]*$' CLAUDE.md 2>/dev/null; then return 0; fi
    if [ ! -w "CLAUDE.md" ]; then CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="read-only"; return 0; fi
    if [ -f "AGENTS.md" ] && [ ! -L "AGENTS.md" ]; then :
    elif [ "$_mode" = "pred" ] && [ -f "$CLAUDE_ADOPT_SRC/AGENTS.md" ] && [ ! -L "$CLAUDE_ADOPT_SRC/AGENTS.md" ]; then :
    else
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="no regular AGENTS.md"; return 0
    fi
    if ! claude_adopt_path_ok "CLAUDE.md" f; then
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="path guard: not a plain path"; return 0
    fi
    if [ -z "$CLAUDE_LEDGER" ]; then
        # Nothing can be compared. A file with the TAD marker is worth a line; any other is the user's.
        if claude_adopt_md_head_n "CLAUDE.md" >/dev/null; then
            CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="$(claude_adopt_unchecked)"
        else
            CLAUDE_V_VERDICT="USER"
        fi
        return 0
    fi
    if _id=$(claude_blob_id "CLAUDE.md") && claude_adopt_in_ledger md-whole "$_id" "-"; then
        CLAUDE_V_VERDICT="ADOPT"; CLAUDE_V_DETAIL="whole file"; return 0
    fi
    if _n=$(claude_adopt_md_head_n "CLAUDE.md"); then
        if _h=$(head -n "$_n" -- CLAUDE.md | claude_sha1) && claude_adopt_in_ledger md-head "$_h" "-"; then
            CLAUDE_V_VERDICT="ADOPT"; CLAUDE_V_DETAIL="TAD head"; CLAUDE_V_N="$_n"; return 0
        fi
        CLAUDE_V_VERDICT="LEFT"; CLAUDE_V_DETAIL="TAD head differs from every shipped version"; return 0
    fi
    CLAUDE_V_VERDICT="USER"
    return 0
}

# claude_adopt_pred_set <src> — skills the coming install will project, predicted
# from the source (same filters as the copy loop and claude_skill_set).
claude_adopt_pred_set() {
    local _src="$1" _d _n _deny=""
    if [ -f "$_src/.tad/platform-codes.yaml" ]; then
        _deny="$(platform_extra_deny_all "$_src/.tad/platform-codes.yaml")"
    fi
    for _d in "$_src"/.agents/skills/*/; do
        _d="${_d%/}"; _n="${_d##*/}"
        if [ -L "$_d" ] || [ ! -d "$_d" ]; then continue; fi
        if is_denied ".agents/skills/$_n" "$_deny"; then continue; fi
        if [ -n "$PACKS" ] && is_pack_skill "$_n" "$_src"; then
            if ! is_selected_pack "$_n"; then continue; fi
        fi
        if [ -L "$_d/SKILL.md" ] || [ ! -f "$_d/SKILL.md" ]; then continue; fi
        claude_skill_name_ok "$_n" || continue
        printf '%s\n' "$_n"
    done
}

# claude_adopt_src_names <src> — every directory name under the source .agents/skills.
claude_adopt_src_names() {
    local _src="$1" _d
    for _d in "$_src"/.agents/skills/*/; do
        _d="${_d%/}"
        if [ -L "$_d" ] || [ ! -d "$_d" ]; then continue; fi
        printf '%s\n' "${_d##*/}"
    done
}

# claude_adopt_tomb_leftover — print every leftover tombstone of an earlier
# interrupted run, one per line (looked for in .claude, .claude/skills and
# .claude/workflows). Returns 1 when there is none.
claude_adopt_tomb_leftover() {
    local _d _found=1
    for _d in .claude/.tad-adopt-tomb.* .claude/skills/.tad-adopt-tomb.* .claude/workflows/.tad-adopt-tomb.*; do
        if [ -e "$_d" ] || [ -L "$_d" ]; then printf '%s\n' "$_d"; _found=0; fi
    done
    return $_found
}

# claude_adopt_latest_archive — read-only: the newest claude-adopt archive under the
# backup root that was made for this project (origin.txt equals the project path).
# Creates nothing; prints nothing when there is none.
claude_adopt_latest_archive() {
    local _root="${TAD_BACKUP_ROOT:-$HOME/.tad-backups}" _here _a _best=""
    _here="$(pwd -P)" || return 0
    for _a in "$_root"/*/claude-adopt/*/; do
        _a="${_a%/}"
        [ -f "$_a/origin.txt" ] || continue
        if [ "$(cat "$_a/origin.txt" 2>/dev/null || true)" != "$_here" ]; then continue; fi
        _best="$_a"
    done
    printf '%s' "$_best"
}

# claude_adopt_plan_add <face> <rel> <verdict> <detail> <fails>
claude_adopt_plan_add() {
    printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" >> "$CLAUDE_ADOPT_PLAN"
}

# claude_adopt_notice — fixed two-line heads-up before the "Continue?" prompt.
# The source is not downloaded yet, so this looks at the project only: a real
# (non-pointer) skill directory under .claude/skills.
claude_adopt_notice() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    [ "$CLAUDE_ADOPT_MODE" = "apply" ] || return 0
    if [ -L ".claude" ] || [ ! -d ".claude" ]; then
        # No .claude: only a legacy CLAUDE.md head can be adopted.
        if claude_adopt_notice_md; then claude_adopt_notice_print 0; fi
        return 0
    fi
    local _e _hit=0 _settings=0
    if [ ! -L ".claude/skills" ] && [ -d ".claude/skills" ]; then
        for _e in .claude/skills/*/; do
            _e="${_e%/}"
            if [ -L "$_e" ] || [ ! -d "$_e" ]; then continue; fi
            if [ -L "$_e/SKILL.md" ] || [ ! -f "$_e/SKILL.md" ]; then continue; fi
            if claude_is_tad_pointer "$_e" "${_e##*/}"; then continue; fi
            _hit=1; break
        done
    fi
    # An old settings.json is recognisable by its blocking PreToolUse hooks (or the v1
    # schema); the current template has neither, so a re-run stays quiet.
    if [ ! -L ".claude/settings.json" ] && [ -f ".claude/settings.json" ] \
       && grep -q -e '"PreToolUse"' -e '"autoload"' ".claude/settings.json" 2>/dev/null; then
        _hit=1; _settings=1
    fi
    if [ "$_hit" = "0" ] && [ ! -L ".claude/workflows" ] && [ -d ".claude/workflows" ]; then
        for _e in .claude/workflows/*; do
            if [ -f "$_e" ] && [ ! -L "$_e" ]; then _hit=1; break; fi
        done
    fi
    if [ "$_hit" = "0" ] && claude_adopt_notice_md; then _hit=1; fi
    if [ "$_hit" = "1" ]; then claude_adopt_notice_print "$_settings"; fi
    return 0
}

# claude_adopt_notice_md — 0 when CLAUDE.md still carries the legacy TAD marker line and no @AGENTS.md reference.
claude_adopt_notice_md() {
    if [ -L "CLAUDE.md" ] || [ ! -f "CLAUDE.md" ]; then return 1; fi
    if grep -Eq '^@AGENTS\.md[[:space:]]*$' CLAUDE.md 2>/dev/null; then return 1; fi
    claude_adopt_md_head_n "CLAUDE.md" >/dev/null
}

# claude_adopt_notice_print <settings 0|1>
claude_adopt_notice_print() {
    echo "Possible legacy Claude Code install. Only entries under .claude/ and the TAD part of CLAUDE.md that are byte-identical to files TAD shipped are archived outside the project and replaced by the current version; anything that differs is left as it is."
    if [ "$1" = "1" ]; then
        echo "If .claude/settings.json is exactly a file TAD shipped (whitespace aside) it is archived and replaced by the current template, so the hooks only the old file registered stop running; a file you wrote or edited is kept."
    fi
    echo "Preview without changing anything: add --claude-adopt=plan"
    echo ""
}

# claude_adopt_preflight <src> — read-only classification (handoff section 4.2).
# Builds the plan in a private work directory. In plan mode it prints the plan
# and exits 0 with the project and the backup root untouched.
claude_adopt_preflight() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    [ "$CLAUDE_ADOPT_MODE" != "off" ] || return 0
    local _src="$1" _e _n _f _structural="" _left_tomb _lt _cand _a _r _l _u
    CLAUDE_ADOPT_SRC="$_src"
    CLAUDE_ADOPT_REASON=""
    if ! CLAUDE_ADOPT_WORK=$(mktemp -d "$(resolve_tmpdir)/tad-claude-adopt.XXXXXX"); then
        CLAUDE_ADOPT_WORK=""
        log_warn "CLAUDE-ADOPT-DEGRADED cannot create a work directory"
        CLAUDE_ADOPT_MODE="report"
        return 0
    fi
    chmod 700 "$CLAUDE_ADOPT_WORK" 2>/dev/null || true
    CLAUDE_ADOPT_PLAN="$CLAUDE_ADOPT_WORK/plan.tsv"
    : > "$CLAUDE_ADOPT_PLAN"
    : > "$CLAUDE_ADOPT_WORK/skillnames"

    claude_provenance_ready "$_src"
    if [ -n "$CLAUDE_LEDGER" ]; then
        awk -F'\t' '$1 == "skill" { i = index($3, "/"); if (i > 1) print substr($3, 1, i - 1) }' "$CLAUDE_LEDGER" \
            | LC_ALL=C sort -u > "$CLAUDE_ADOPT_WORK/skillnames" || true
    else
        CLAUDE_ADOPT_REASON="$CLAUDE_LEDGER_WHY"
    fi
    CLAUDE_ADOPT_SET=" $(claude_adopt_pred_set "$_src" | tr '\n' ' ') "
    CLAUDE_ADOPT_SRCNAMES=" $(claude_adopt_src_names "$_src" | tr '\n' ' ') "

    if [ -L ".claude" ] || { [ -e ".claude" ] && [ ! -d ".claude" ]; }; then
        # No surface is adopted behind a symlinked or non-directory .claude, CLAUDE.md included.
        _structural=".claude is not a plain directory"
        log_warn "CLAUDE-ADOPT-DEGRADED $_structural"
        CLAUDE_ADOPT_REASON="$_structural"
    else
        if _left_tomb=$(claude_adopt_tomb_leftover); then
            _structural="leftover $(claude_adopt_clean "$(printf '%s' "$_left_tomb" | sed -n 1p)")"
            log_warn "CLAUDE-ADOPT-DEGRADED $_structural"
            echo "  A previous adoption run was interrupted. Tombstones found:"
            printf '%s\n' "$_left_tomb" | while IFS= read -r _lt; do echo "    $(claude_adopt_clean "$_lt")"; done
            _lt="$(claude_adopt_latest_archive)"
            if [ -n "$_lt" ]; then echo "  Most recent archive for this project: $(claude_adopt_clean "$_lt")"; fi
            echo "  Compare each tombstone with the archive copy (tree/<path> in that archive) BEFORE moving anything back: after an interrupted commit a tombstone can be partial, the archive copy is the complete one. Then either move the entry back (if a link sits there now, remove the link first) or delete the tombstone, and re-run."
            CLAUDE_ADOPT_REASON="$_structural"
        fi
        if [ -d ".claude" ]; then
            # skills face
            if [ -L ".claude/skills" ] || { [ -e ".claude/skills" ] && [ ! -d ".claude/skills" ]; }; then
                if [ -e ".claude/skills" ] || [ -L ".claude/skills" ]; then
                    claude_adopt_plan_add skill ".claude/skills" LEFT "is a symlink or not a directory" ""
                fi
            elif [ -d ".claude/skills" ]; then
                for _e in .claude/skills/*; do
                    if [ ! -e "$_e" ] && [ ! -L "$_e" ]; then continue; fi
                    _n="${_e##*/}"
                    claude_adopt_classify_skill "$_n"
                    case "$CLAUDE_V_VERDICT" in
                        SKIP|CURRENT) ;;
                        *)
                            if [ "$CLAUDE_V_VERDICT" = "LEFT" ] && claude_adopt_ctrl "$_n"; then
                                claude_adopt_plan_add skill ".claude/skills/$(claude_adopt_clean "$_n")" LEFT "$CLAUDE_V_DETAIL" "$CLAUDE_V_FAILS"
                            else
                                claude_adopt_plan_add skill "$_e" "$CLAUDE_V_VERDICT" "$CLAUDE_V_DETAIL" "$CLAUDE_V_FAILS"
                            fi ;;
                    esac
                done
            fi
            # workflows face
            if [ -L ".claude/workflows" ] || { [ -e ".claude/workflows" ] && [ ! -d ".claude/workflows" ]; }; then
                claude_adopt_plan_add workflow ".claude/workflows" LEFT "is a symlink or not a directory" ""
            elif [ -d ".claude/workflows" ]; then
                for _e in .claude/workflows/*; do
                    if [ ! -e "$_e" ] && [ ! -L "$_e" ]; then continue; fi
                    _f="${_e##*/}"
                    claude_adopt_classify_workflow "$_f"
                    if claude_adopt_ctrl "$_f"; then
                        claude_adopt_plan_add workflow ".claude/workflows/$(claude_adopt_clean "$_f")" "$CLAUDE_V_VERDICT" "$CLAUDE_V_DETAIL" ""
                    else
                        claude_adopt_plan_add workflow "$_e" "$CLAUDE_V_VERDICT" "$CLAUDE_V_DETAIL" ""
                    fi
                done
            fi
            # settings face
            claude_adopt_classify_settings
            case "$CLAUDE_V_VERDICT" in
                ADOPT|LEFT) claude_adopt_plan_add settings ".claude/settings.json" "$CLAUDE_V_VERDICT" "$CLAUDE_V_DETAIL" "" ;;
            esac
        fi
        # CLAUDE.md face (also when .claude does not exist yet)
        claude_adopt_classify_md pred
        case "$CLAUDE_V_VERDICT" in
            ADOPT|LEFT|USER) claude_adopt_plan_add md "CLAUDE.md" "$CLAUDE_V_VERDICT" "$CLAUDE_V_DETAIL" "$CLAUDE_V_N" ;;
        esac
    fi

    _cand=$(awk -F'\t' '$3 == "ADOPT" || $3 == "RETIRED" || $3 == "LEFT" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_PLAN")
    # Tool/ledger problems are only worth a line when something legacy is there to talk about.
    if [ -n "$CLAUDE_ADOPT_REASON" ] && [ -z "$_structural" ] && [ "$_cand" -gt 0 ]; then
        log_warn "CLAUDE-ADOPT-DEGRADED $CLAUDE_ADOPT_REASON"
    fi
    if [ -n "$CLAUDE_ADOPT_REASON" ] && [ "$CLAUDE_ADOPT_MODE" = "apply" ]; then CLAUDE_ADOPT_MODE="report"; fi

    if [ "$CLAUDE_ADOPT_MODE" = "plan" ]; then
        _a=$(awk -F'\t' '$3 == "ADOPT" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_PLAN")
        _r=$(awk -F'\t' '$3 == "RETIRED" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_PLAN")
        _l=$(awk -F'\t' '$3 == "LEFT" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_PLAN")
        _u=$(awk -F'\t' '$3 == "USER" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_PLAN")
        echo "CLAUDE-ADOPT-PLAN adopt=$_a retire=$_r left=$_l user=$_u"
        awk -F'\t' '$3 == "ADOPT" || $3 == "RETIRED" || $3 == "LEFT" { printf "CLAUDE-ADOPT-PLAN-ENTRY %s %s (%s)\n", $3, $2, $4 }' "$CLAUDE_ADOPT_PLAN"
        echo "Plan only (--claude-adopt=plan): nothing was changed."
        exit 0
    fi
    return 0
}

# claude_adopt_result <status> <rel> <detail> <fails> — remember the outcome of one
# entry for the report and the summary (ADOPTED, RETIRED, LEFT, USER).
claude_adopt_result() {
    printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$CLAUDE_ADOPT_WORK/result.tsv"
}

# claude_adopt_archive_open — create the archive directory (section 4.7):
# <backup root>/<group>/claude-adopt/<YYYYMMDD_HHMMSS>[.n]/, mkdir without -p so
# two concurrent installers never share one. The backup root/group are resolved
# here when backup_existing did not (target without .tad/). Returns 1 when no
# archive can be made; nothing in the project has been touched at that point.
claude_adopt_archive_open() {
    local _base _ts _d _k=1
    if [ -z "${TAD_BACKUP_ROOT_ABS:-}" ] || [ -z "${BACKUP_GROUP:-}" ]; then
        resolve_backup_root || return 1
        repo_group_key "$(pwd -P)" || return 1
    fi
    if [ -z "${TAD_BACKUP_ROOT_ABS:-}" ] || [ -z "${BACKUP_GROUP:-}" ]; then return 1; fi
    _base="$TAD_BACKUP_ROOT_ABS/$BACKUP_GROUP/claude-adopt"
    if [ -L "$_base" ]; then return 1; fi
    mkdir -p "$_base" 2>/dev/null || return 1
    if [ -L "$_base" ] || [ ! -d "$_base" ]; then return 1; fi
    chmod 700 "$_base" 2>/dev/null || true
    _ts=$(date +%Y%m%d_%H%M%S)
    _d="$_base/$_ts"
    until mkdir "$_d" 2>/dev/null; do
        if [ ! -e "$_d" ] && [ ! -L "$_d" ]; then return 1; fi
        _d="$_base/$_ts.$_k"; _k=$((_k + 1))
        if [ "$_k" -gt 1000 ]; then return 1; fi
    done
    chmod 700 "$_d" 2>/dev/null || true
    mkdir "$_d/tree" || return 1
    : > "$_d/done.tsv" || return 1
    pwd -P > "$_d/origin.txt" || return 1
    CLAUDE_ADOPT_DIR="$_d"
    if command -v git >/dev/null 2>&1 && [ "$(git -C "$_d" rev-parse --is-inside-work-tree 2>/dev/null || true)" = "true" ]; then
        log_warn "CLAUDE-ADOPT-NOTE the backup root is inside a git work tree; the archive (it holds your complete CLAUDE.md) could be committed or synced from there"
    fi
    return 0
}

# claude_adopt_archive_drop — remove the archive directory THIS run created and
# could not complete (never one that has a manifest.txt).
claude_adopt_archive_drop() {
    local _d="$CLAUDE_ADOPT_DIR"
    CLAUDE_ADOPT_DIR=""
    if [ -z "$_d" ] || [ -L "$_d" ] || [ ! -d "$_d" ] || [ -e "$_d/manifest.txt" ]; then return 0; fi
    case "$_d" in
        "$TAD_BACKUP_ROOT_ABS"/*/claude-adopt/*)
            find "$_d" -type d -exec chmod u+w {} + 2>/dev/null || true
            rm -rf -- "$_d" || log_warn "could not remove the incomplete archive $_d" # RM-OK:claude-adopt-archive-residue
            ;;
    esac
    return 0
}

# claude_adopt_same <path> <archive copy> — 0 when the (directory or file) copy equals the original.
claude_adopt_same() {
    if [ -d "$2" ] && [ ! -L "$2" ]; then
        if [ -d "$1" ] && [ ! -L "$1" ]; then diff -r -- "$1" "$2" >/dev/null 2>&1; return $?; fi
        return 1
    fi
    if [ -f "$2" ] && [ ! -L "$2" ] && [ -f "$1" ] && [ ! -L "$1" ]; then cmp -s -- "$1" "$2"; return $?; fi
    return 1
}

# claude_adopt_move_back <rel> <tomb> — the one move-back rule (also used by the
# rollback). Moves only when the original slot is free (neither entry nor
# link) and the parent chain is plain directories; afterwards the original must
# be the same kind of entry and the tombstone slot empty. An occupied slot is
# never overwritten (mv onto a directory nests, onto a link goes through it):
# both paths are reported and the entry stays in the tombstone.
# Returns 0 moved, 1 left in the tombstone, 2 nothing to move back.
claude_adopt_move_back() {
    local _rel="$1" _tomb="$2" _was_dir=0
    if [ ! -e "$_tomb" ] && [ ! -L "$_tomb" ]; then return 2; fi
    if [ -d "$_tomb" ] && [ ! -L "$_tomb" ]; then _was_dir=1; fi
    if [ -e "$_rel" ] || [ -L "$_rel" ] || ! claude_adopt_path_ok "$_rel" p || ! claude_adopt_path_ok "$_tomb" p; then
        log_error "CLAUDE-ADOPT-MANUAL cannot move back: the original slot $_rel is occupied or not a plain path; the original stays at $_tomb"
        return 1
    fi
    if ! mv -- "$_tomb" "$_rel" 2>/dev/null; then
        log_error "CLAUDE-ADOPT-MANUAL cannot move back $_tomb to $_rel; the original stays at $_tomb"
        return 1
    fi
    if [ -e "$_tomb" ] || [ -L "$_tomb" ]; then
        log_error "CLAUDE-ADOPT-MANUAL unexpected content left at $_tomb after moving back to $_rel"
        return 1
    fi
    if [ "$_was_dir" = "1" ]; then
        if [ -L "$_rel" ] || [ ! -d "$_rel" ]; then log_error "CLAUDE-ADOPT-MANUAL $_rel is not the directory that was moved back"; return 1; fi
    elif [ -L "$_rel" ] || [ ! -f "$_rel" ]; then
        log_error "CLAUDE-ADOPT-MANUAL $_rel is not the file that was moved back"; return 1
    fi
    return 0
}

# claude_adopt_tomb_dir <skills|workflows> — create (once) the tombstone
# directory of a surface and leave its path in CLAUDE_TOMB_OUT (a global: this
# must not run in a command substitution). mkdir without -p: an existing
# directory of that name is a leftover and the surface is not vacated.
claude_adopt_tomb_dir() {
    local _parent=".claude/$1" _t
    _t="$_parent/.tad-adopt-tomb.$$"
    CLAUDE_TOMB_OUT=""
    case "$1" in
        skills) if [ -n "$CLAUDE_TOMB_SK" ]; then CLAUDE_TOMB_OUT="$CLAUDE_TOMB_SK"; return 0; fi ;;
        workflows) if [ -n "$CLAUDE_TOMB_WF" ]; then CLAUDE_TOMB_OUT="$CLAUDE_TOMB_WF"; return 0; fi ;;
        *) return 1 ;;
    esac
    if ! claude_adopt_path_ok "$_parent" d; then return 1; fi
    if ! mkdir "$_t" 2>/dev/null; then return 1; fi
    case "$1" in
        skills) CLAUDE_TOMB_SK="$_t" ;;
        workflows) CLAUDE_TOMB_WF="$_t" ;;
    esac
    CLAUDE_TOMB_OUT="$_t"
    return 0
}

# claude_adopt_vacate <face> <rel> <kind d|f> <tomb> <detail> <fatal 0|1> — the
# per-entry sequence of section 4.8 after the caller's fresh proof: guard,
# journal line, rename into the tombstone, compare tombstone with the archive
# copy. Returns 0 (adopted, or downgraded to LEFT with a line saying why) or 1
# (fatal: the install must fail and roll back).
claude_adopt_vacate() {
    local _face="$1" _rel="$2" _kind="$3" _tomb="$4" _detail="$5" _fatal="$6" _copy
    _copy="$CLAUDE_ADOPT_DIR/tree/$_rel"
    CLAUDE_VAC_OK=0
    if ! claude_adopt_path_ok "$_rel" "$_kind" || ! claude_adopt_path_ok "$_tomb" p; then
        log_warn "CLAUDE-ADOPT-LEFT $_rel (path guard: not a plain path)"
        claude_adopt_result LEFT "$_rel" "path guard: not a plain path" ""
        return 0
    fi
    if [ -e "$_tomb" ] || [ -L "$_tomb" ]; then
        log_warn "CLAUDE-ADOPT-LEFT $_rel (tombstone slot already taken)"
        claude_adopt_result LEFT "$_rel" "tombstone slot already taken" ""
        return 0
    fi
    if ! printf '%s\t%s\n' "$_rel" "$_tomb" >> "$CLAUDE_ADOPT_DIR/done.tsv"; then
        log_error "CLAUDE-ADOPT-FAILED $_rel (cannot write the journal)"
        return 1
    fi
    if ! mv -- "$_rel" "$_tomb" 2>/dev/null; then
        printf 'REVERTED\t%s\n' "$_rel" >> "$CLAUDE_ADOPT_DIR/done.tsv" || true
        if [ "$_fatal" = "1" ]; then
            log_error "CLAUDE-ADOPT-FAILED $_rel"
            return 1
        fi
        log_warn "CLAUDE-ADOPT-LEFT $_rel (cannot be moved)"
        claude_adopt_result LEFT "$_rel" "cannot be moved" ""
        return 0
    fi
    if ! claude_adopt_same "$_tomb" "$_copy"; then
        # Something changed between the archive copy and the rename: put it back.
        claude_adopt_move_back "$_rel" "$_tomb" || true
        printf 'REVERTED\t%s\n' "$_rel" >> "$CLAUDE_ADOPT_DIR/done.tsv" || true
        log_warn "CLAUDE-ADOPT-LEFT $_rel (changed during adoption)"
        claude_adopt_result LEFT "$_rel" "changed during adoption" ""
        return 0
    fi
    CLAUDE_VAC_OK=1
    return 0
}

# claude_adopt_apply <src> — archive then vacate (handoff section 4.8). Runs
# inside copy_framework_files, right before project_claude_skills. A non-zero
# return fails the install (the EXIT trap then rolls everything back).
claude_adopt_apply() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    case "$CLAUDE_ADOPT_MODE" in apply|report) ;; *) return 0 ;; esac
    if [ -z "$CLAUDE_ADOPT_PLAN" ] || [ ! -f "$CLAUDE_ADOPT_PLAN" ]; then return 0; fi
    local _src="$1" _face _rel _verdict _detail _fails _n _f _k _td _cand=0 _lines _r
    CLAUDE_ADOPT_SRC="$_src"
    : > "$CLAUDE_ADOPT_WORK/result.tsv"

    # Report-only run (degraded): everything is classified, nothing is vacated.
    if [ "$CLAUDE_ADOPT_MODE" = "report" ]; then
        while IFS=$'\t' read -r _face _rel _verdict _detail _fails; do
            case "$_verdict" in
                ADOPT|RETIRED)
                    log_warn "CLAUDE-ADOPT-LEFT $_rel (adoption is report-only: $CLAUDE_ADOPT_REASON)"
                    claude_adopt_result LEFT "$_rel" "adoption is report-only: $CLAUDE_ADOPT_REASON" "" ;;
                LEFT)
                    log_warn "CLAUDE-ADOPT-LEFT $_rel ($_detail)"
                    claude_adopt_result LEFT "$_rel" "$_detail" "$_fails" ;;
                USER) claude_adopt_result USER "$_rel" "" "" ;;
            esac
        done < "$CLAUDE_ADOPT_PLAN"
        return 0
    fi

    # Entries that stay as they are: report them now.
    while IFS=$'\t' read -r _face _rel _verdict _detail _fails; do
        case "$_verdict" in
            LEFT) log_warn "CLAUDE-ADOPT-LEFT $_rel ($_detail)"; claude_adopt_result LEFT "$_rel" "$_detail" "$_fails" ;;
            USER) claude_adopt_result USER "$_rel" "" "" ;;
            ADOPT|RETIRED) _cand=$((_cand + 1)) ;;
        esac
    done < "$CLAUDE_ADOPT_PLAN"
    if [ "$_cand" -eq 0 ]; then return 0; fi

    # The target now has its final .agents/skills: recompute the projected set from it.
    CLAUDE_ADOPT_SET=" $(claude_skill_set | tr '\n' ' ') "

    # Archive first. The archive needs a backup root; without one adoption degrades.
    if ! claude_adopt_archive_open; then
        CLAUDE_ADOPT_DIR=""
        log_warn "CLAUDE-ADOPT-DEGRADED backup root unavailable (nothing was vacated)"
        while IFS=$'\t' read -r _face _rel _verdict _detail _fails; do
            case "$_verdict" in
                ADOPT|RETIRED)
                    log_warn "CLAUDE-ADOPT-LEFT $_rel (adoption is report-only: backup root unavailable)"
                    claude_adopt_result LEFT "$_rel" "adoption is report-only: backup root unavailable" "" ;;
            esac
        done < "$CLAUDE_ADOPT_PLAN"
        return 0
    fi
    while IFS=$'\t' read -r _face _rel _verdict _detail _fails; do
        case "$_verdict" in ADOPT|RETIRED) ;; *) continue ;; esac
        if ! claude_adopt_path_ok "$_rel" p; then continue; fi
        if { [ -L "$_rel" ] || [ ! -e "$_rel" ]; }; then continue; fi
        if ! mkdir -p "$CLAUDE_ADOPT_DIR/tree/$(dirname "$_rel")" \
           || ! cp -R -p "$_rel" "$CLAUDE_ADOPT_DIR/tree/$_rel" 2>/dev/null \
           || ! claude_adopt_same "$_rel" "$CLAUDE_ADOPT_DIR/tree/$_rel"; then
            log_error "CLAUDE-ADOPT-FAILED archive"
            claude_adopt_archive_drop
            return 1
        fi
        printf '%s\n' "$_rel" >> "$CLAUDE_ADOPT_DIR/manifest.tmp" || { log_error "CLAUDE-ADOPT-FAILED archive"; claude_adopt_archive_drop; return 1; }
    done < "$CLAUDE_ADOPT_PLAN"
    # plan.tsv in the archive: paths and verdicts only; the names of the user's own
    # entries (USER rows) are not written outside the project.
    if ! awk -F'\t' '$3 != "USER"' "$CLAUDE_ADOPT_PLAN" > "$CLAUDE_ADOPT_DIR/plan.tsv" 2>/dev/null \
       || ! { if [ -f "$CLAUDE_ADOPT_DIR/manifest.tmp" ]; then mv -- "$CLAUDE_ADOPT_DIR/manifest.tmp" "$CLAUDE_ADOPT_DIR/manifest.txt"; else : > "$CLAUDE_ADOPT_DIR/manifest.txt"; fi; }; then
        log_error "CLAUDE-ADOPT-FAILED archive"
        claude_adopt_archive_drop
        return 1
    fi

    # Vacate: skills, workflows, CLAUDE.md, settings.json (in that order).
    _lines="$CLAUDE_ADOPT_WORK/cand.tsv"
    awk -F'\t' '$3 == "ADOPT" || $3 == "RETIRED"' "$CLAUDE_ADOPT_PLAN" > "$_lines"
    while IFS=$'\t' read -r _face _rel _verdict _detail _fails; do
        if [ "$_face" != "skill" ]; then continue; fi
        _n="${_rel##*/}"
        if [ -L "$_rel" ] || { [ ! -d "$_rel" ] && [ ! -f "$_rel" ]; }; then continue; fi
        claude_adopt_classify_skill "$_n"
        case "$CLAUDE_V_VERDICT" in
            ADOPT|RETIRED) ;;
            *)
                log_warn "CLAUDE-ADOPT-LEFT $_rel (changed since preflight)"
                claude_adopt_result LEFT "$_rel" "changed since preflight" ""
                continue ;;
        esac
        _k="d"; if [ -f "$_rel" ] && [ ! -d "$_rel" ]; then _k="f"; fi
        if ! claude_adopt_tomb_dir skills; then
            log_warn "CLAUDE-ADOPT-LEFT $_rel (tombstone directory unavailable)"
            claude_adopt_result LEFT "$_rel" "tombstone directory unavailable" ""
            continue
        fi
        _td="$CLAUDE_TOMB_OUT"
        _r="$CLAUDE_V_VERDICT"; _detail="$CLAUDE_V_DETAIL"
        claude_adopt_vacate skill "$_rel" "$_k" "$_td/$_n" "$_detail" 0 || return 1
        if [ "$CLAUDE_VAC_OK" = "1" ]; then
            log_success "CLAUDE-ADOPTED $_rel ($_detail)"
            claude_adopt_result "$(if [ "$_r" = "RETIRED" ]; then echo RETIRED; else echo ADOPTED; fi)" "$_rel" "$_detail" ""
        fi
    done < "$_lines"
    while IFS=$'\t' read -r _face _rel _verdict _detail _fails; do
        if [ "$_face" != "workflow" ]; then continue; fi
        _f="${_rel##*/}"
        if [ -L "$_rel" ] || [ ! -f "$_rel" ]; then continue; fi
        claude_adopt_classify_workflow "$_f"
        if [ "$CLAUDE_V_VERDICT" != "ADOPT" ]; then
            log_warn "CLAUDE-ADOPT-LEFT $_rel (changed since preflight)"
            claude_adopt_result LEFT "$_rel" "changed since preflight" ""
            continue
        fi
        if ! claude_adopt_tomb_dir workflows; then
            log_warn "CLAUDE-ADOPT-LEFT $_rel (tombstone directory unavailable)"
            claude_adopt_result LEFT "$_rel" "tombstone directory unavailable" ""
            continue
        fi
        _td="$CLAUDE_TOMB_OUT"
        _detail="$CLAUDE_V_DETAIL"
        claude_adopt_vacate workflow "$_rel" f "$_td/$_f" "$_detail" 0 || return 1
        if [ "$CLAUDE_VAC_OK" = "1" ]; then
            CLAUDE_ADOPT_WF_DONE=1
            log_success "CLAUDE-ADOPTED $_rel ($_detail)"
            claude_adopt_result ADOPTED "$_rel" "$_detail" ""
        fi
    done < "$_lines"
    if awk -F'\t' '$1 == "md" { f = 1 } END { exit !f }' "$_lines"; then
        claude_adopt_vacate_md || return 1
    fi
    if awk -F'\t' '$1 == "settings" { f = 1 } END { exit !f }' "$_lines"; then
        claude_adopt_classify_settings
        if [ "$CLAUDE_V_VERDICT" != "ADOPT" ]; then
            log_warn "CLAUDE-ADOPT-LEFT .claude/settings.json (changed since preflight)"
            claude_adopt_result LEFT ".claude/settings.json" "changed since preflight" ""
        else
            _detail="$CLAUDE_V_DETAIL"
            claude_adopt_vacate settings ".claude/settings.json" f ".claude/.tad-adopt-tomb.$$.settings.json" "$_detail" 1 || return 1
            if [ "$CLAUDE_VAC_OK" = "1" ]; then
                CLAUDE_ADOPT_SETTINGS_DONE=1
                log_success "CLAUDE-ADOPTED .claude/settings.json ($_detail)"
                claude_adopt_result ADOPTED ".claude/settings.json" "$_detail" ""
            fi
        fi
    fi
    return 0
}

# claude_adopt_vacate_md — CLAUDE.md: remove the proven TAD body, keep every
# later byte. Same-directory temp file, permission bits kept, mv. The original
# is in the archive (the whole file) and in the rollback snapshot.
claude_adopt_vacate_md() {
    local _mode _tmp _n _copy="$CLAUDE_ADOPT_DIR/tree/CLAUDE.md" _detail
    claude_adopt_classify_md actual
    if [ "$CLAUDE_V_VERDICT" != "ADOPT" ]; then
        log_warn "CLAUDE-ADOPT-LEFT CLAUDE.md (changed since preflight)"
        claude_adopt_result LEFT "CLAUDE.md" "changed since preflight" ""
        return 0
    fi
    _detail="$CLAUDE_V_DETAIL"; _n="$CLAUDE_V_N"
    if ! claude_adopt_path_ok "CLAUDE.md" f || ! claude_adopt_same "CLAUDE.md" "$_copy"; then
        log_warn "CLAUDE-ADOPT-LEFT CLAUDE.md (changed since it was archived)"
        claude_adopt_result LEFT "CLAUDE.md" "changed since it was archived" ""
        return 0
    fi
    if ! _mode=$(claude_file_mode CLAUDE.md); then
        log_warn "CLAUDE-ADOPT-LEFT CLAUDE.md (cannot read permission bits)"
        claude_adopt_result LEFT "CLAUDE.md" "cannot read permission bits" ""
        return 0
    fi
    if ! _tmp=$(mktemp "./.tad-claude-md.XXXXXX"); then
        log_error "CLAUDE-ADOPT-FAILED CLAUDE.md (cannot create a temp file in the project root)"
        return 1
    fi
    CLAUDE_MD_TMP="$_tmp"
    if [ "$_detail" = "whole file" ]; then
        : > "$_tmp" || { log_error "CLAUDE-ADOPT-FAILED CLAUDE.md"; return 1; }
    else
        if ! tail -n "+$((_n + 1))" -- CLAUDE.md > "$_tmp"; then log_error "CLAUDE-ADOPT-FAILED CLAUDE.md"; return 1; fi
    fi
    if ! chmod "$_mode" "$_tmp" || ! mv -f -- "$_tmp" CLAUDE.md; then
        log_error "CLAUDE-ADOPT-FAILED CLAUDE.md (could not replace the file)"
        return 1
    fi
    CLAUDE_MD_TMP=""
    CLAUDE_ADOPT_MD_DONE=1
    log_success "CLAUDE-ADOPTED CLAUDE.md ($_detail)"
    claude_adopt_result ADOPTED "CLAUDE.md" "$_detail" ""
    return 0
}

# rollback_claude_adoption — move every tombstoned original back (reverse order
# of the journal, entries already REVERTED or never moved are skipped), then
# remove the empty tombstone directories. The archive stays. CLAUDE.md comes
# back from the rollback snapshot. Called after rollback_claude_projection.
rollback_claude_adoption() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    local _j="${CLAUDE_ADOPT_DIR:-}/done.tsv" _t="${TARGET_ROOT:-}" _rev _rel _tomb _rc _d
    if [ -z "${CLAUDE_ADOPT_DIR:-}" ] || [ ! -f "$_j" ] || [ -z "$_t" ] || [ "$_t" = "/" ]; then return 0; fi
    cd "$_t" 2>/dev/null || return 0
    _rev="$(mktemp "$(resolve_tmpdir)/tad-claude-rev.XXXXXX")" || return 0
    sed '1!G;h;$!d' "$_j" > "$_rev" 2>/dev/null || true
    while IFS=$'\t' read -r _rel _tomb; do
        [ -n "$_rel" ] || continue
        if [ "$_rel" = "REVERTED" ]; then continue; fi
        if grep -F -x -q -e "$(printf 'REVERTED\t%s' "$_rel")" -- "$_j" 2>/dev/null; then continue; fi
        _rc=0
        claude_adopt_move_back "$_rel" "$_tomb" || _rc=$?
        if [ "$_rc" -eq 0 ]; then log_info "Restored $_rel from its tombstone"; fi
    done < "$_rev"
    rm -f -- "$_rev" # RM-OK:rollback-claude-adopt-rev-tmp
    for _d in "${CLAUDE_TOMB_SK:-}" "${CLAUDE_TOMB_WF:-}"; do
        [ -n "$_d" ] || continue
        if [ -d "$_d" ] && [ ! -L "$_d" ]; then
            rmdir -- "$_d" 2>/dev/null || log_warn "tombstone directory $_d is not empty; left in place" # RM-OK:rollback-claude-adopt-tomb-dir
        fi
    done
    return 0
}

# claude_adopt_commit — success path only, after NEED_ROLLBACK=0 (handoff 4.8):
# compare each tombstone with its archive copy once more and delete it only when
# identical; keep (and report) any that differ. This is the one irreversible
# step of the whole flow. Nothing here may fail the install.
claude_adopt_commit() {
    [ "$CLAUDE_PROJECTION" = "1" ] || return 0
    if [ -z "${CLAUDE_ADOPT_DIR:-}" ] || [ ! -f "$CLAUDE_ADOPT_DIR/done.tsv" ] || [ ! -f "$CLAUDE_ADOPT_DIR/manifest.txt" ]; then
        claude_adopt_write_report || true
        return 0
    fi
    local _j="$CLAUDE_ADOPT_DIR/done.tsv" _rel _tomb _copy _d
    local _t="${TARGET_ROOT:-}"
    if [ -z "$_t" ] || [ "$_t" = "/" ]; then claude_adopt_write_report || true; return 0; fi
    while IFS=$'\t' read -r _rel _tomb; do
        [ -n "$_rel" ] || continue
        if [ "$_rel" = "REVERTED" ]; then continue; fi
        if grep -F -x -q -e "$(printf 'REVERTED\t%s' "$_rel")" -- "$_j" 2>/dev/null; then continue; fi
        if [ ! -e "$_tomb" ] && [ ! -L "$_tomb" ]; then continue; fi
        _copy="$CLAUDE_ADOPT_DIR/tree/$_rel"
        if ! claude_adopt_path_ok "$_tomb" p || ! assert_under_root "$_t/$_tomb" \
           || ! claude_adopt_same "$_tomb" "$_copy"; then
            CLAUDE_ADOPT_KEPT_TOMBS="${CLAUDE_ADOPT_KEPT_TOMBS}${_tomb} (differs from the archive copy or not a plain path)
"
            log_warn "CLAUDE-ADOPT-TOMBSTONE-KEPT $_tomb (differs from the archive copy or not a plain path)"
            continue
        fi
        case "$_tomb" in
            .claude/skills/.tad-adopt-tomb.*/*)
                # Directories only: a recursive chmod would also change the mode of files
                # that are hardlinked to something outside the project.
                find "$_tomb" -type d -exec chmod u+w {} + 2>/dev/null || true
                if ! rm -rf -- "$_tomb" 2>/dev/null; then # RM-OK:claude-adopt-skill
                    CLAUDE_ADOPT_KEPT_TOMBS="${CLAUDE_ADOPT_KEPT_TOMBS}${_tomb} (could not be deleted)
"
                fi ;;
            .claude/workflows/.tad-adopt-tomb.*/*)
                if ! rm -f -- "$_tomb" 2>/dev/null; then # RM-OK:claude-adopt-workflow
                    CLAUDE_ADOPT_KEPT_TOMBS="${CLAUDE_ADOPT_KEPT_TOMBS}${_tomb} (could not be deleted)
"
                fi ;;
            .claude/.tad-adopt-tomb.*.settings.json)
                if ! rm -f -- "$_tomb" 2>/dev/null; then # RM-OK:claude-adopt-settings
                    CLAUDE_ADOPT_KEPT_TOMBS="${CLAUDE_ADOPT_KEPT_TOMBS}${_tomb} (could not be deleted)
"
                fi ;;
            *)
                CLAUDE_ADOPT_KEPT_TOMBS="${CLAUDE_ADOPT_KEPT_TOMBS}${_tomb} (unexpected tombstone name)
" ;;
        esac
    done < "$_j"
    for _d in "${CLAUDE_TOMB_SK:-}" "${CLAUDE_TOMB_WF:-}"; do
        [ -n "$_d" ] || continue
        if [ -d "$_d" ] && [ ! -L "$_d" ] && claude_adopt_path_ok "$_d" d && assert_under_root "$_t/$_d"; then
            if ! rmdir -- "$_d" 2>/dev/null; then # RM-OK:claude-adopt-tomb-dir
                CLAUDE_ADOPT_KEPT_TOMBS="${CLAUDE_ADOPT_KEPT_TOMBS}${_d} (not empty)
"
            fi
        fi
    done
    # The workflows directory goes only when this run emptied it.
    if [ "${CLAUDE_ADOPT_WF_DONE:-0}" = "1" ] && [ -d ".claude/workflows" ] && [ ! -L ".claude/workflows" ] \
       && claude_adopt_path_ok ".claude/workflows" d && assert_under_root "$_t/.claude/workflows"; then
        if ! rmdir -- ".claude/workflows" 2>/dev/null; then # RM-OK:claude-adopt-workflows-dir
            log_info "  → .claude/workflows still holds files of yours; the directory stays"
        fi
    fi
    claude_adopt_write_report || true
    return 0
}

# claude_adopt_write_report — report.md in the archive (section 4.9). Plain
# text; lists paths and verdicts only, never file contents.
claude_adopt_write_report() {
    local _r="${CLAUDE_ADOPT_DIR:-}/report.md" _s _rel _detail _fails _u _n
    if [ -z "${CLAUDE_ADOPT_DIR:-}" ] || [ ! -d "$CLAUDE_ADOPT_DIR" ] || [ ! -f "$CLAUDE_ADOPT_WORK/result.tsv" ]; then return 0; fi
    {
        echo "# TAD legacy Claude Code adoption report"
        echo ""
        echo "Project: $(pwd -P)"
        echo "Archive: $CLAUDE_ADOPT_DIR"
        echo ""
        echo "## Adopted"
        echo ""
        awk -F'\t' '$1 == "ADOPTED" || $1 == "RETIRED" { printf "- %s (%s%s)\n", $2, $3, ($1 == "RETIRED" ? "; no longer shipped, removed without a replacement" : "") }' "$CLAUDE_ADOPT_WORK/result.tsv"
        echo ""
        echo "## Left for you"
        echo ""
        while IFS=$'\t' read -r _s _rel _detail _fails; do
            [ "$_s" = "LEFT" ] || continue
            echo "- $_rel: $_detail"
            if [ -n "$_fails" ]; then echo "  first files that did not match: $(printf '%s' "$_fails" | sed 's/|/, /g')"; fi
            case "$_rel" in
                .claude/skills/*)
                    _n="${_rel##*/}"
                    if ! claude_adopt_ctrl "$_n" && [ -d ".agents/skills/$_n" ]; then
                        echo "  compare: diff -r .claude/skills/$_n .agents/skills/$_n"
                    fi ;;
            esac
        done < "$CLAUDE_ADOPT_WORK/result.tsv"
        echo ""
        echo "## Yours"
        echo ""
        _u=$(awk -F'\t' '$1 == "USER" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_WORK/result.tsv")
        echo "$_u entries are not files TAD shipped (your own skills or files). They were not touched and are not copied into the archive."
        echo ""
        echo "## Not examined"
        echo ""
        for _s in commands agents rules; do
            if [ -d ".claude/$_s" ] && [ ! -L ".claude/$_s" ]; then
                _n=$(find ".claude/$_s" -type f 2>/dev/null | wc -l | tr -d ' ')
                echo "- .claude/$_s: $_n file(s), left as they are"
            fi
        done
        echo ""
        echo "## Notes"
        echo ""
        echo "1. Restoring one entry by hand: copy it from tree/<path> in this archive back to <path> in the project. If the original place now holds a link (skills are links to .agents/skills now), delete the link first and do not move over it."
        echo "2. If you keep .claude/ in git, the adoption shows as deletions plus new links; commit them yourself."
        echo "3. This archive is never cleaned up automatically. It holds your complete CLAUDE.md as it was before the run; delete the archive once you have checked the result."
        echo "4a. Empty subdirectories, file modes and hardlink relationships are not part of the proof; they are preserved only in the archive copy."
        echo "4. The judgement is bytes only. If you stayed on an old version of a skill on purpose and it equals a released version, it was replaced by the current one."
        echo "5. The old CLAUDE.md head contained @.tad/project-knowledge/... import lines; they left with the head and AGENTS.md takes over."
        if [ -n "${CLAUDE_ADOPT_KEPT_TOMBS:-}" ]; then
            echo ""
            echo "## Tombstones that were kept"
            echo ""
            printf '%s' "$CLAUDE_ADOPT_KEPT_TOMBS" | sed 's/^/- /'
        fi
    } > "$_r" 2>/dev/null || log_warn "could not write the adoption report"
    return 0
}

# claude_adopt_kept_label <name> — wording for a directory project_claude_skills
# keeps: the adoption verdict says whether it is a modified legacy copy, a
# pristine copy of a skill this install did not select, or the user's own.
claude_adopt_kept_label() {
    local _d=""
    if [ -n "${CLAUDE_ADOPT_PLAN:-}" ] && [ -f "$CLAUDE_ADOPT_PLAN" ]; then
        _d=$(awk -F'\t' -v r=".claude/skills/$1" '$2 == r && $3 == "LEFT" { print $4; exit }' "$CLAUDE_ADOPT_PLAN" 2>/dev/null) || _d=""
    fi
    case "$_d" in
        "legacy copy, modified") printf '%s' "legacy copy, modified" ;;
        "not selected for this install") printf '%s' "not selected" ;;
        "not checked: "*) printf '%s' "legacy copy, not checked" ;;
        *) printf '%s' "user-owned" ;;
    esac
}

# claude_adopt_cleanup_work — EXIT-trap removal of the private work directory.
claude_adopt_cleanup_work() {
    local _w="${CLAUDE_ADOPT_WORK:-}"
    if [ -n "$_w" ] && [ -d "$_w" ] && [ ! -L "$_w" ]; then
        case "${_w##*/}" in
            tad-claude-adopt.*) rm -rf -- "$_w" || true ;; # RM-OK:claude-adopt-work-dir
        esac
    fi
    return 0
}

# claude_adopt_summary — adoption lines for the closing summary.
claude_adopt_summary() {
    local _a _r _l _u
    if [ -z "${CLAUDE_ADOPT_WORK:-}" ] || [ ! -f "$CLAUDE_ADOPT_WORK/result.tsv" ]; then return 0; fi
    _a=$(awk -F'\t' '$1 == "ADOPTED" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_WORK/result.tsv")
    _r=$(awk -F'\t' '$1 == "RETIRED" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_WORK/result.tsv")
    _l=$(awk -F'\t' '$1 == "LEFT" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_WORK/result.tsv")
    _u=$(awk -F'\t' '$1 == "USER" { n++ } END { print n + 0 }' "$CLAUDE_ADOPT_WORK/result.tsv")
    if [ $((_a + _r + _l + _u)) -eq 0 ]; then return 0; fi
    echo "  CLAUDE-ADOPT-DONE adopted=$_a retired=$_r left=$_l user=$_u"
    if [ -n "${CLAUDE_ADOPT_DIR:-}" ] && [ -f "$CLAUDE_ADOPT_DIR/manifest.txt" ]; then
        echo "  CLAUDE-ADOPT-ARCHIVE $CLAUDE_ADOPT_DIR"
    fi
    if [ -n "${CLAUDE_ADOPT_KEPT_TOMBS:-}" ]; then
        echo "  Tombstones kept (not deleted, see the archive report):"
        printf '%s' "$CLAUDE_ADOPT_KEPT_TOMBS" | sed 's/^/    /'
    fi
    return 0
}

# claude_cmd_keep_reason <src> <target> — FR10: for a deprecated
# .claude/commands/<file> on a NON-claude platform. Prints why the file must be
# kept; prints nothing (and returns 0) when the ledger proves TAD shipped it.
claude_cmd_keep_reason() {
    local _src="$1" _t="$2" _f _id
    _f="${_t#.claude/commands/}"
    if [ -L "$_t" ] || [ ! -f "$_t" ]; then printf '%s' "not a regular file"; return 0; fi
    case "$_f" in ""|*/*) printf '%s' "not a file TAD shipped"; return 0 ;; esac
    if claude_adopt_ctrl "$_f"; then printf '%s' "not a file TAD shipped"; return 0; fi
    claude_provenance_ready "$_src"
    if [ -z "$CLAUDE_LEDGER" ]; then printf '%s' "provenance unavailable"; return 0; fi
    if _id=$(claude_blob_id "$_t") && claude_adopt_in_ledger cmd "$_id" "$_f"; then return 0; fi
    printf '%s' "not a file TAD shipped"
    return 0
}

# claude_legacy_detected_note <src> — non-claude platforms: one line when the
# project has a legacy Claude Code install. Read-only; no hashing.
claude_legacy_detected_note() {
    [ "$CLAUDE_PROJECTION" != "1" ] || return 0
    local _src="$1" _e
    if [ -L ".claude" ] || [ ! -d ".claude" ] || [ -L ".claude/skills" ] || [ ! -d ".claude/skills" ]; then return 0; fi
    for _e in .claude/skills/*/; do
        _e="${_e%/}"
        if [ -L "$_e" ] || [ ! -d "$_e" ]; then continue; fi
        if [ -d "$_src/.agents/skills/${_e##*/}" ] && [ ! -L "$_src/.agents/skills/${_e##*/}" ]; then
            echo "CLAUDE-LEGACY-DETECTED: this project has a legacy Claude Code install; run with --platform claude-code --force to adopt it (dry run: add --claude-adopt=plan)."
            return 0
        fi
    done
    return 0
}


main() {
    echo ""
    echo -e "${CYAN}=====================================${NC}"
    echo -e "${CYAN}   TAD Framework v${TARGET_VERSION}${NC}"
    echo -e "${CYAN}   Codex-first Integration${NC}"
    echo -e "${CYAN}=====================================${NC}"
    echo ""

    validate_environment

    # Resolve platform (from --platform flag or auto-detect)
    resolve_platform

    # Set platform-aware skill directory (used by copy, verify, and main)
    # v3.0.0: codex is the only target; skills live in .agents/skills.
    TARGET_SKILL_DIR=".agents/skills"

    # Codex CLI version detection (non-blocking)
    if platform_has codex; then
        if command -v codex >/dev/null 2>&1; then
            local codex_version
            codex_version=$(codex --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || echo "unknown")
            codex_version="${codex_version:-unknown}"
            log_info "Codex CLI detected: $codex_version"
            if ! codex --help 2>/dev/null </dev/null | grep -q 'skills\|\.agents'; then
                log_warn "Codex CLI may not support skills system. TAD skills will be installed but may not auto-load. Consider upgrading Codex CLI."
            fi
        else
            log_warn "Codex CLI not found. Installing TAD files for Codex layout, but codex command unavailable."
        fi
    fi

    echo ""

    if [ "$SOURCE_MODE" = "1" ]; then
        # FR-1 offline: the target was already derived from the trusted tree at
        # arg-parse time — the probe is bypassed (same as the pinned branch) and
        # the network is never touched.
        :
    elif [ "$PINNED_MODE" != "1" ]; then
        probe_remote_version
    else
        # Pinned mode: the target comes from the validated immutable tag archive,
        # never from a mutable-main probe (FR-2). TARGET_VERSION was already set
        # from the pinned expected version.
        TARGET_VERSION="$EXPECTED_VERSION"
    fi
    STATE=$(detect_state)
    CURRENT_VERSION="none"
    if [ -f ".tad/version.txt" ]; then
        CURRENT_VERSION=$(cat .tad/version.txt)
        CURRENT_VERSION="${CURRENT_VERSION//[$'\r\n ']/}"   # CRLF/whitespace trim (align with detect_state L1349)
    fi

    # Display current state
    echo -e "${BLUE}📍 Installation Status:${NC}"
    echo ""

    case $STATE in
        "fresh")
            echo -e "   Status: ${GREEN}Fresh install${NC}"
            echo "   No existing TAD installation found"
            ACTION="install"
            ;;
        "current")
            echo -e "   Status: ${GREEN}Already v${TARGET_VERSION}${NC}"
            echo "   You're on the latest version!"
            ACTION="none"
            ;;
        "upgrade")
            echo -e "   Status: ${YELLOW}Upgrade available${NC}"
            echo "   Current: v${CURRENT_VERSION} → Target: v${TARGET_VERSION}"
            echo "   (Framework upgrade)"
            ACTION="upgrade"
            ;;
        "v1.8")
            echo -e "   Status: ${YELLOW}Upgrade available${NC}"
            echo "   Current: v${CURRENT_VERSION} → Target: v${TARGET_VERSION}"
            ACTION="upgrade"
            ;;
        "v1.6")
            echo -e "   Status: ${YELLOW}Upgrade available${NC}"
            echo "   Current: v${CURRENT_VERSION} → Target: v${TARGET_VERSION}"
            ACTION="upgrade"
            ;;
        "v1.4"|"old")
            echo -e "   Status: ${YELLOW}Migration + Upgrade needed${NC}"
            echo "   Current: v${CURRENT_VERSION} → Target: v${TARGET_VERSION}"
            ACTION="migrate"
            ;;
        "partial")
            echo -e "   Status: ${YELLOW}Partial installation${NC}"
            echo "   Will complete installation"
            ACTION="install"
            ;;
    esac

    echo ""

    # If already current, check --force
    if [ "$ACTION" == "none" ]; then
        if [ "$PINNED_MODE" = "1" ]; then
            # Pinned mode target is exact by construction (tag archive verified
            # against expected version); current == expected is a true no-op.
            # Same-version gate is unchanged; only a hint for claude-code is added before the exit.
            claude_hint_if_incomplete
            echo -e "${GREEN}✅ Nothing to do. TAD v${TARGET_VERSION} is already installed.${NC}"
            echo ""
            exit 0
        elif [ "$FORCE" = "1" ]; then
            local cmp_result
            cmp_result="$(_tad_ver_cmp "$CURRENT_VERSION" "$TARGET_VERSION")"
            if [ "$cmp_result" = "0" ]; then
                log_info "Force reinstall requested (same version: $CURRENT_VERSION)"
                ACTION="upgrade"
            else
                log_warn "Installed v${CURRENT_VERSION} is NEWER than target v${TARGET_VERSION}. --force does not downgrade."
                exit 0
            fi
        elif [ "$PROBE_OK" != "1" ]; then
            # 目标版本未经证实（探测失败）——绝不基于猜测宣称已是最新。
            # 继续走下去，由 M7 的权威复判定夺；最坏结果是一次多余的重装，
            # 而不是一次静默的不升级。
            ACTION="upgrade"
        else
            # Same-version gate is unchanged; only a hint for claude-code is added before the exit.
            claude_hint_if_incomplete
            echo -e "${GREEN}✅ Nothing to do. TAD v${TARGET_VERSION} is already installed.${NC}"
            echo ""
            echo "Available commands:"
            if [ "${PLATFORM_LIST:-}" = "codex" ]; then
                echo '  $cora, $alex, $blake, $gate - Default (Cora: entry point and Epic conductor)'
                echo '  $alex-lite, $blake-lite  - Frozen experiment (still usable if invoked explicitly)'
            elif platform_has codex; then
                echo '  Codex: $cora, $alex, $blake, $gate (default) · $alex-lite, $blake-lite (frozen)'
                echo "  Other platforms: /cora, /alex, /blake, /gate - Default (Cora: entry point and Epic conductor)"
                echo "  /alex-lite, /blake-lite  - Frozen experiment (still usable if invoked explicitly)"
            else
                echo "  /cora, /alex, /blake, /gate - Default (Cora: entry point and Epic conductor)"
                echo "  /alex-lite, /blake-lite  - Frozen experiment (still usable if invoked explicitly)"
            fi
            echo ""
            exit 0
        fi
    fi

    # Show what will happen
    echo -e "${BLUE}📋 What will happen:${NC}"
    echo ""

    case $ACTION in
        "install")
            echo "  1. Create .tad/ directory structure"
            echo "  2. Create .tad/skills/ with 8 P0 skills (NEW)"
            echo "  3. Create $TARGET_SKILL_DIR/ with TAD skill files"
            ;;
        "upgrade")
            echo "  1. Update $TARGET_SKILL_DIR/"
            echo "  2. Install .tad/skills/ (8 P0 skills) (NEW)"
            echo "  3. Update .tad/config.yaml and templates/"
            echo ""
            echo -e "  ${GREEN}✓ Preserved:${NC} handoffs, evidence, project-knowledge"
            ;;
        "migrate")
            echo "  1. Backup existing .tad/ to a unique .tad-migrate-backup.*/ directory"
            echo "  2. Create new v2.1 directory structure"
            echo "  3. Migrate your handoffs and evidence"
            echo "  4. Install skills"
            echo ""
            echo -e "  ${GREEN}✓ Preserved:${NC} All your work data will be migrated"
            ;;
    esac

    claude_adopt_notice
    echo ""
    if [ "$AUTO_YES" = "1" ]; then
        REPLY="y"
        echo "Continue? (y/n): y  [--yes]"
    else
        # EOF guard: a non-TTY run WITHOUT --yes degrades to clean "Cancelled."
        # instead of a set -e opaque abort when /dev/tty is unavailable.
        read -p "Continue? (y/n): " -n 1 -r < /dev/tty || REPLY=""
        echo ""
    fi

    # ${REPLY:-} is set -u-safe on BOTH paths regardless of branch assignment.
    if [[ ! ${REPLY:-} =~ ^[Yy]$ ]]; then
        echo "Cancelled."
        exit 0
    fi

    echo ""
    log_info "Downloading TAD Framework v${TARGET_VERSION}..."

    if [ "$SOURCE_MODE" = "1" ]; then
        # FR-1 offline: skip curl/tar entirely. TAD_SRC is the validated
        # user-supplied tree (TAD_SRC_DOWNLOADED=0) — cleanup stays inert
        # for it via the single cleanup_source_tree chokepoint (FR-1b).
        log_info "  → Offline source: $TAD_SRC (no download; probe bypassed)"
        log_info "  → Source version: v${TARGET_VERSION}"
    elif [ "$PINNED_MODE" = "1" ]; then
        download_pinned_source "$RELEASE_REF" "$EXPECTED_VERSION"
    else
        # Unpinned mutable-main path: temp-dir extraction (F-07), never cwd.
        download_unpinned_source
    fi

    # ROOT FIX：「已是最新」的判定，要么在状态闸用探测到的实时版本完成（探测成功，
    # 多数情况），要么推迟到这里用已下载源树的版本确认（探测失败）。两条路径都不再
    # 依赖 L22 的字面量，因此字面量陈旧不可能再产生静默 no-op。本块是后一条路径。
    if [ "$FORCE" != "1" ] && [ "$CURRENT_VERSION" != "none" ] \
       && [ "$(_tad_ver_cmp "$CURRENT_VERSION" "$TARGET_VERSION")" != "-1" ]; then
        # FR-1b: 只清理本次下载产生的临时目录。--source <dir> 传入的用户
        # 路径（TAD_SRC_DOWNLOADED=0）绝不能删 —— 经由单一 cleanup_source_tree
        # 收口（AC 断言：没有别的 rm 引用 TAD_SRC）。
        cleanup_source_tree
        echo ""
        # Same-version gate is unchanged; only a hint for claude-code is added before the exit.
        claude_hint_if_incomplete
        echo -e "${GREEN}✅ Nothing to do. TAD v${TARGET_VERSION} is already installed.${NC}"
        exit 0
    fi

    # OpenCode collision preflight — AFTER immutable version validation, BEFORE
    # any project mutation. A divergent existing .opencode/commands/tad-update.md
    # fails here with zero changes across every managed surface and prints the
    # deterministic rename/remove recovery instruction.
    opencode_preflight "$TAD_SRC"
    opencode_hooks_preflight "$TAD_SRC"
    cursor_hooks_preflight "$TAD_SRC"
    # Platform stickiness: decided here, after the gates, the prompt and the download.
    claude_sticky_eval
    # Legacy Claude Code adoption: read-only classification (plan mode prints and exits here).
    claude_adopt_preflight "$TAD_SRC"
    # Read-only: name the 0-byte pack metas before the first project write (never stops the run).
    pack_meta_empty_precheck "$TAD_SRC"

    # FR-1: the normal project backup occurs immediately before the first
    # project mutation — AFTER download, immutable-version validation, platform
    # resolution, OpenCode collision preflight, and human confirmation. A failed
    # backup aborts (set -e → EXIT trap → rollback) before any copy/migration.
    # D5: fingerprint the process locations (zero-touch dirs, NEXT.md, PROJECT_CONTEXT.md)
    # just before the backup; compared after the run. A fresh install has nothing to compare.
    if [ -d ".tad" ]; then
        PROC_PRE="$(mktemp "${TMPDIR:-/tmp}/tad-procfp-pre.XXXXXX")" || PROC_PRE=""
        if [ -n "$PROC_PRE" ] && ! project_fingerprint > "$PROC_PRE" 2>/dev/null; then
            rm -f -- "$PROC_PRE" # RM-OK:process-fingerprint-pre-fail
            PROC_PRE=""
        fi
    fi
    INSTALL_STEP="backup"
    backup_existing
    # Pre-run snapshot of the write surface, kept in the backup dir; the change
    # list (changes.tsv) is the diff against it after a successful run.
    if [ -n "${BACKUP_PATH:-}" ]; then
        surface_snapshot > "$BACKUP_PATH/pre-surface.tsv" || log_warn "pre-run surface snapshot not written (no change list this run)"
    fi
    # From here on, any non-success exit restores the project from the backup.
    # D17: the flag is cleared as the LAST statement of take_rollback_snapshot;
    # while it is set nothing in the project has been written, and the rollback
    # restores and removes nothing (a half-made snapshot cannot say what existed).
    ROLLBACK_SNAP_PENDING=1
    NEED_ROLLBACK=1
    INSTALL_STEP="snapshot"
    # F-06: absolutize target + backup and snapshot every mutable surface
    # (AGENTS.md, skills trees, root files, hooks.json)
    # BEFORE the first project mutation below.
    take_rollback_snapshot

    # Execute based on action
    case $ACTION in
        "install")
            log_info "Installing TAD Framework..."

            # Create project-specific directories (not in source repo)
            mkdir -p .tad/active/handoffs
            mkdir -p .tad/active/designs
            mkdir -p .tad/active/epics
            mkdir -p .tad/active/playground
            mkdir -p .tad/archive/handoffs
            mkdir -p .tad/archive/epics
            mkdir -p .tad/archive/playground
            mkdir -p .tad/evidence/reviews
            mkdir -p .tad/evidence/completions
            mkdir -p .tad/evidence/ralph-loops
            mkdir -p .tad/evidence/reviews/_iterations
            mkdir -p .tad/evidence/pair-tests
            mkdir -p .tad/evidence/acceptance-tests
            mkdir -p .tad/project-knowledge
            # Option A pure isolation (knowledge-seam): new installs receive
            # ONLY the clean README.md seed. Empty patterns/ + incidents/
            # subdirs are created; upstream principles/patterns/incidents are
            # NEVER copied (copy_framework_files already skips the deny-listed
            # project-knowledge dir).
            mkdir -p .tad/project-knowledge/patterns .tad/project-knowledge/incidents
            mkdir -p .tad/pair-testing
            mkdir -p .tad/reports
            mkdir -p "$TARGET_SKILL_DIR"

            # Copy ALL framework files (comprehensive sync)
            copy_framework_files "$TAD_SRC"

            # brain-index.md is deny-listed from the copy set; generate the
            # target-side index now so the installed read route is real.
            generate_target_brain_index

            # Copy project-knowledge README seed (Option A: README only) —
            # create-only, like the upgrade/migrate branches: the README is
            # project-owned once present (AGENTS.md File Ownership), so an
            # existing one is never overwritten (S0 ruling R1, W11).
            if [ ! -f .tad/project-knowledge/README.md ]; then
                # A source without the seed (e.g. a pruned tree) skips
                # silently, as the old suppressed copy did; a seed that
                # IS present must land atomically or fail the run.
                if [ -f "$TAD_SRC/.tad/project-knowledge/README.md" ]; then
                    atomic_install_file "$TAD_SRC/.tad/project-knowledge/README.md" .tad/project-knowledge/README.md
                fi
            fi

            # Copy root files
            # v3.0.0: no CLAUDE.md merge — a pre-existing downstream CLAUDE.md
            # is user-owned and left byte-identical (never written, never deleted).

            # Create user files if not exist
            if [ ! -f "PROJECT_CONTEXT.md" ]; then
                cat > PROJECT_CONTEXT.md << 'CTXEOF'
# Project Context

## Project Name
[Your Project Name]

## Description
[Brief project description]

## Tech Stack
- [Technology 1]
- [Technology 2]

## Key Decisions
(Alex will update this during development)

---
*Last Updated: [Date]*
CTXEOF
                note_created_top "PROJECT_CONTEXT.md"
            fi

            if [ ! -f "NEXT.md" ]; then
                cat > NEXT.md << 'NEXTEOF'
# Next Steps

## Today

- [ ] [Your first task]

## This Week

- [ ] [Upcoming tasks]

## Completed

(Move completed items here)

---
*Managed by TAD Framework*
NEXTEOF
                note_created_top "NEXT.md"
            fi

            # Hint: codebase-memory-mcp for code intelligence (opt-in, user installs manually)
            if ! command -v codebase-memory-mcp >/dev/null 2>&1; then
                printf "  [TIP] Optional: install codebase-memory-mcp for code graph intelligence:\n"
                printf "     curl -fsSL https://raw.githubusercontent.com/DeusData/codebase-memory-mcp/v0.7.0/install.sh | bash\n"
                printf "     (see .tad/guides/codebase-memory-integration.md for details)\n"
            fi

            # Set version (stamp last — HANDOFF §4.4), then anchor this
            # fresh installation for the migration engine. Only the
            # install action is a genesis path; upgrade/migrate retain
            # their pre-existing version history.
            atomic_stamp_version "$TAD_SRC"
            write_genesis_manifest
            ;;

        "upgrade")
            log_info "Upgrading to v${TARGET_VERSION}..."

            # Ensure project-specific directories exist
            mkdir -p .tad/active/handoffs
            mkdir -p .tad/active/designs
            mkdir -p .tad/active/epics
            mkdir -p .tad/active/playground
            mkdir -p .tad/archive/handoffs
            mkdir -p .tad/archive/epics
            mkdir -p .tad/archive/playground
            mkdir -p .tad/evidence/reviews
            mkdir -p .tad/evidence/completions
            mkdir -p .tad/evidence/ralph-loops
            mkdir -p .tad/evidence/reviews/_iterations
            mkdir -p .tad/evidence/pair-tests
            mkdir -p .tad/evidence/acceptance-tests
            mkdir -p .tad/project-knowledge
            mkdir -p .tad/pair-testing
            mkdir -p .tad/reports

            # Archive legacy top-level skill files (F-08: unique timestamped
            # dir per run via the shared increment loop — never skip-if-exists).
            archive_old_skill_mds ".agents/skills"

            # Copy ALL framework files (comprehensive sync)
            copy_framework_files "$TAD_SRC"

            # brain-index.md is deny-listed from the copy set; generate the
            # target-side index now so the installed read route is real.
            generate_target_brain_index

            # Run migration engine (after copy makes engine available; before version.txt update)
            call_migration_engine "$TAD_SRC" "$CURRENT_VERSION" "$TARGET_VERSION"

            # v3.0.0: no CLAUDE.md merge (user-owned file left untouched).

            # Update project-knowledge README seed — preserve a downstream-
            # customized README (knowledge-seam isolation): only install the
            # seed when the target has none.
            if [ ! -f .tad/project-knowledge/README.md ]; then
                if [ -f "$TAD_SRC/.tad/project-knowledge/README.md" ]; then
                    atomic_install_file "$TAD_SRC/.tad/project-knowledge/README.md" .tad/project-knowledge/README.md
                fi
            fi

            # Hint: codebase-memory-mcp for code intelligence (opt-in, user installs manually)
            if ! command -v codebase-memory-mcp >/dev/null 2>&1; then
                printf "  [TIP] Optional: install codebase-memory-mcp for code graph intelligence:\n"
                printf "     curl -fsSL https://raw.githubusercontent.com/DeusData/codebase-memory-mcp/v0.7.0/install.sh | bash\n"
                printf "     (see .tad/guides/codebase-memory-integration.md for details)\n"
            fi

            # Set version (stamp last, after the migration engine — HANDOFF §4.4)
            atomic_stamp_version "$TAD_SRC"
            ;;

        "migrate")
            log_info "Migrating and upgrading to v${TARGET_VERSION}..."

            # Structural backup for v1.x→v2.x migration (separate from engine's .tad-backup/)
            # FR-1: unique destination captured ONCE; never delete or overwrite a
            # pre-existing recovery copy; every later migration read and the final
            # report use the same captured variable.
            log_info "  → Creating migration backup..."
            local mb_base=".tad-migrate-backup.$(date +%Y%m%d_%H%M%S)"
            MIGRATE_BACKUP_DIR="$mb_base"
            local mb_n=1
            while [ -e "$MIGRATE_BACKUP_DIR" ]; do
                MIGRATE_BACKUP_DIR="${mb_base}.$mb_n"
                mb_n=$((mb_n + 1))
            done
            cp -R .tad "$MIGRATE_BACKUP_DIR"

            # Create project-specific directories
            mkdir -p .tad/active/handoffs
            mkdir -p .tad/active/designs
            mkdir -p .tad/active/epics
            mkdir -p .tad/active/playground
            mkdir -p .tad/archive/handoffs
            mkdir -p .tad/archive/epics
            mkdir -p .tad/archive/playground
            mkdir -p .tad/evidence/reviews
            mkdir -p .tad/evidence/completions
            mkdir -p .tad/evidence/ralph-loops
            mkdir -p .tad/evidence/reviews/_iterations
            mkdir -p .tad/evidence/pair-tests
            mkdir -p .tad/evidence/acceptance-tests
            mkdir -p .tad/project-knowledge
            mkdir -p .tad/pair-testing
            mkdir -p .tad/reports

            # Migrate user data from backup (old directory layouts)
            # cp -R (not -r): the backup may contain user-owned dangling
            # symlinks; lowercase -r would dereference and fail, dropping the
            # migration for that subtree (same class as FR-1).
            log_info "  → Migrating user data..."
            if [ -d "$MIGRATE_BACKUP_DIR/handoffs" ]; then
                cp -R "$MIGRATE_BACKUP_DIR/handoffs/"* .tad/active/handoffs/ 2>/dev/null || true
            fi
            if [ -d "$MIGRATE_BACKUP_DIR/active/handoffs" ]; then
                cp -R "$MIGRATE_BACKUP_DIR/active/handoffs/"* .tad/active/handoffs/ 2>/dev/null || true
            fi
            if [ -d "$MIGRATE_BACKUP_DIR/working" ]; then
                cp -R "$MIGRATE_BACKUP_DIR/working/"* .tad/active/ 2>/dev/null || true
            fi
            if [ -d "$MIGRATE_BACKUP_DIR/context" ]; then
                cp -R "$MIGRATE_BACKUP_DIR/context/"* .tad/active/ 2>/dev/null || true
            fi

            # Archive legacy top-level skill files (F-08: same unique
            # timestamped-dir rule as the upgrade branch).
            archive_old_skill_mds ".agents/skills"

            # Copy ALL framework files (comprehensive sync)
            copy_framework_files "$TAD_SRC"

            # Run migration engine (after copy makes engine available; before version.txt update)
            call_migration_engine "$TAD_SRC" "$CURRENT_VERSION" "$TARGET_VERSION"

            # v3.0.0: no CLAUDE.md merge (user-owned file left untouched).

            # Copy project-knowledge README seed — preserve a downstream-
            # customized README (knowledge-seam isolation): only install the
            # seed when the target has none.
            if [ ! -f .tad/project-knowledge/README.md ]; then
                if [ -f "$TAD_SRC/.tad/project-knowledge/README.md" ]; then
                    atomic_install_file "$TAD_SRC/.tad/project-knowledge/README.md" .tad/project-knowledge/README.md
                fi
            fi

            # Create user files if not exist
            if [ ! -f "PROJECT_CONTEXT.md" ]; then
                cat > PROJECT_CONTEXT.md << 'CTXEOF'
# Project Context

## Project Name
[Your Project Name]

## Description
[Brief project description]

## Tech Stack
- [Technology 1]
- [Technology 2]

## Key Decisions
(Alex will update this during development)

---
*Last Updated: [Date]*
CTXEOF
                note_created_top "PROJECT_CONTEXT.md"
            fi

            if [ ! -f "NEXT.md" ]; then
                cat > NEXT.md << 'NEXTEOF'
# Next Steps

## Today

- [ ] [Your first task]

## This Week

- [ ] [Upcoming tasks]

## Completed

(Move completed items here)

---
*Managed by TAD Framework*
NEXTEOF
                note_created_top "NEXT.md"
            fi

            # Hint: codebase-memory-mcp for code intelligence (opt-in, user installs manually)
            if ! command -v codebase-memory-mcp >/dev/null 2>&1; then
                printf "  [TIP] Optional: install codebase-memory-mcp for code graph intelligence:\n"
                printf "     curl -fsSL https://raw.githubusercontent.com/DeusData/codebase-memory-mcp/v0.7.0/install.sh | bash\n"
                printf "     (see .tad/guides/codebase-memory-integration.md for details)\n"
            fi

            # Set version (stamp last, after the migration engine — HANDOFF §4.4)
            atomic_stamp_version "$TAD_SRC"

            echo ""
            log_success "Backup saved to $MIGRATE_BACKUP_DIR/"
            ;;
    esac

    # Validate everything
    validate_generated_configs
    # Claude projection: stale-entry cleanup runs only here, once the install is
    # known good, so a removal never has to be undone by a rollback. It cannot
    # fail the install (every failure inside is a warning).
    claude_prune_stale
    # Report every skill entry that does not resolve (non-fatal, after the
    # stale-link prune so links removed a moment ago are not reported).
    scan_skill_entries
    # Success path: snapshot consumed (recovery copy no longer needed), then
    # disarm rollback so the EXIT trap leaves the tree in place.
    discard_rollback_snap
    NEED_ROLLBACK=0
    # The one irreversible adoption step (tombstones are deleted), only now that
    # the install is verified and rollback is disarmed. It cannot fail the install.
    claude_adopt_commit
    write_changes_tsv || log_warn "change list not written"
    capture_release_notes || WHATCHANGED_LINES=""
    capture_framework_ledger || FRAMEWORK_LEDGER_DIR=""
    CLAUDE_LEGACY_NOTE="$(claude_legacy_detected_note "$TAD_SRC")"

    # Cleanup
    # FR-1b: 只清理本次下载产生的临时目录。--source <dir> 传入的用户路径绝不能删
    # —— 经由单一 cleanup_source_tree 收口（AC 断言：没有别的 rm 引用 TAD_SRC）。
    # 下载产生的 temp root 由 EXIT trap 经 cleanup_installer_temp 清理。
    cleanup_source_tree

    # Claude projection summary (after the self-check passed, before the banner).
    claude_print_summary
    log_info "SKILL-ENTRY-UNRESOLVED count: $SKILL_ENTRY_UNRESOLVED"
    if [ -n "${CLAUDE_LEGACY_NOTE:-}" ]; then echo "$CLAUDE_LEGACY_NOTE"; fi

    echo ""
    echo -e "${GREEN}=====================================${NC}"
    echo -e "${GREEN}   ✅ TAD v${TARGET_VERSION} Ready!${NC}"
    echo -e "${GREEN}=====================================${NC}"
    echo ""
    echo "Directory structure:"
    echo "  .tad/"
    echo "  ├── active/handoffs/     # Current work"
    echo "  ├── agents/              # Agent definitions"
    echo "  ├── archive/handoffs/    # Completed work"
    echo "  ├── evidence/            # Gate & test evidence"
    echo "  ├── pair-testing/        # Pair test sessions"
    echo "  ├── project-knowledge/   # Project-specific knowledge"
    echo "  ├── ralph-config/        # Ralph Loop configuration"
    echo "  ├── skills/              # Platform-agnostic skills"
    echo "  ├── sub-agents/          # Sub-agent definitions"
    echo "  └── templates/           # Handoff & output templates"
    echo ""
    echo "Quick start:"
    echo "  1. Restart your terminal (or open a new one)"
    if [ "${PLATFORM_LIST:-}" = "codex" ]; then
        echo -e "  2. ${CYAN}\$cora${NC}, ${CYAN}\$alex${NC}, ${CYAN}\$blake${NC}, ${CYAN}\$gate${NC} (default) · ${CYAN}\$alex-lite${NC}, ${CYAN}\$blake-lite${NC} (frozen)"
    elif platform_has codex; then
        echo -e "  2. Codex: ${CYAN}\$cora${NC}, ${CYAN}\$alex${NC}, ${CYAN}\$blake${NC}, ${CYAN}\$gate${NC} (default) · ${CYAN}\$alex-lite${NC}, ${CYAN}\$blake-lite${NC} (frozen)"
        echo -e "     Other platforms: ${CYAN}/cora${NC}, ${CYAN}/alex${NC}, ${CYAN}/blake${NC}, ${CYAN}/gate${NC} (default) · ${CYAN}/alex-lite${NC}, ${CYAN}/blake-lite${NC} (frozen)"
    else
        echo -e "  2. ${CYAN}/cora${NC}, ${CYAN}/alex${NC}, ${CYAN}/blake${NC}, ${CYAN}/gate${NC} (default) · ${CYAN}/alex-lite${NC}, ${CYAN}/blake-lite${NC} (frozen)"
    fi

    echo ""
    echo -e "Learn more: ${BLUE}${REPO_URL}${NC}"
    echo ""
    # The report is the last block of the run: version, platforms, process files, backup.
    finalize_update
}

# Run main function
main
