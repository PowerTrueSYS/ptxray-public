#!/bin/ksh
# Generated standalone PTxray check support. READ-ONLY: captures only; no
# remediation, service control, network access, or durable target-host writes.
set -u

# This literal is stamped by the assembler. Runtime environment cannot change
# whether private fixture hooks are active.
PTXRAY_PRIVATE_TEST_BUILD=0
if [ "$PTXRAY_PRIVATE_TEST_BUILD" -ne 1 ]; then
  unset AIXRAY_FIXTURES AIXRAY_CAPTURE_DIR AIXRAY_TODAY AIXRAY_NO_MENU AIXRAY_NO_BUNDLED_FLRTVC AIXRAY_PROBE_LOG
fi

# Match the monolith's guarded AIX command search path and parsing locale.
PATH=/usr/bin:/bin:/etc:/usr/sbin:/usr/ucb:/usr/bin/X11:/sbin:/usr/ios/cli
export PATH
LC_ALL=C
export LC_ALL

# Composed-path product version. Dispatch, standalone_emit, and assembled
# doors read this assignment. It is not derived from the monolith.
AIXRAY_STANDALONE_VERSION="1.9.0"

# aix_capture_dir_ok — true when AIXRAY_CAPTURE_DIR is set, exists, and is
# writable. Never mkdir. On first unusable directory, print one stderr line
# naming it and set AIXRAY_CAPTURE_DIR_WARNED so later probes (including
# those inside $(aix) subshells, which inherit the flag from the parent)
# do not repeat the line. Call from the parent shell before the first
# substitution so the door names the directory once.
function aix_capture_dir_ok {
  if [ -z "${AIXRAY_CAPTURE_DIR:-}" ]; then
    return 1
  fi
  if [ -d "$AIXRAY_CAPTURE_DIR" ] && [ -w "$AIXRAY_CAPTURE_DIR" ]; then
    return 0
  fi
  if [ -z "${AIXRAY_CAPTURE_DIR_WARNED:-}" ]; then
    echo "AIXRAY_CAPTURE_DIR is not a writable directory: $AIXRAY_CAPTURE_DIR" >&2
    AIXRAY_CAPTURE_DIR_WARNED=1
  fi
  return 1
}

# aix <key> <command> [args...] — fixture-aware, read-only capture boundary.
function aix {
  typeset key rc
  key=$1
  shift
  if [ "$PTXRAY_PRIVATE_TEST_BUILD" -eq 1 ] \
      && [ -n "${AIXRAY_PROBE_LOG:-}" ]; then
    printf '%s\n' "$key" >> "$AIXRAY_PROBE_LOG" || return 126
  fi
  if [ -n "${AIXRAY_FIXTURES:-}" ]; then
    if [ -r "$AIXRAY_FIXTURES/$key.out" ]; then
      cat "$AIXRAY_FIXTURES/$key.out"
      rc=0
      [ -r "$AIXRAY_FIXTURES/$key.rc" ] && read rc < "$AIXRAY_FIXTURES/$key.rc"
      return $rc
    fi
    return 127
  fi
  # Capture mode: record what each probe actually returned on a live box, so a
  # fixture set is a genuine capture rather than a hand-maintained transcription.
  # Off unless AIXRAY_CAPTURE_DIR is set. Writes ONLY into that directory and
  # never alters the system under inspection. Never mkdir: a missing or
  # unwritable directory falls back to the live branch and names the path once.
  if [ -n "${AIXRAY_CAPTURE_DIR:-}" ]; then
    if aix_capture_dir_ok; then
      "$@" > "$AIXRAY_CAPTURE_DIR/$key.out" 2>/dev/null
      rc=$?
      if [ "$rc" -ne 0 ]; then
        echo "$rc" > "$AIXRAY_CAPTURE_DIR/$key.rc"
      else
        rm -f "$AIXRAY_CAPTURE_DIR/$key.rc"
      fi
      cat "$AIXRAY_CAPTURE_DIR/$key.out"
      return $rc
    fi
  fi
  "$@" 2>/dev/null
}

# aixv preserves stderr as evidence, for read-only commands that write their
# version banner or diagnostics there rather than to stdout. (Deliberately no
# example command name here: this comment is copied into every standalone tool,
# and tools/ci/egress-lint.sh reads a banned network command name in a
# comment as a violation just as it would in a command position.)
function aixv {
  typeset key rc
  key=$1
  shift
  if [ -n "${AIXRAY_FIXTURES:-}" ]; then
    if [ -r "$AIXRAY_FIXTURES/$key.out" ] || [ -r "$AIXRAY_FIXTURES/$key.err" ]; then
      [ -r "$AIXRAY_FIXTURES/$key.out" ] && cat "$AIXRAY_FIXTURES/$key.out"
      [ -r "$AIXRAY_FIXTURES/$key.err" ] && cat "$AIXRAY_FIXTURES/$key.err"
      rc=0
      [ -r "$AIXRAY_FIXTURES/$key.rc" ] && read rc < "$AIXRAY_FIXTURES/$key.rc"
      return $rc
    fi
    return 127
  fi
  # Capture mode — MUST exist here, not only in aix(). Without it a live
  # capture simply never records an aixv() key, and replay then hits the
  # "both files absent" branch above and returns 127. The two channels are
  # recorded SEPARATELY so the fixture keeps the distinction this wrapper
  # exists for, then emitted out-then-err to match replay ordering. Never
  # mkdir: a missing or unwritable directory falls back to the live branch
  # and names the path once.
  if [ -n "${AIXRAY_CAPTURE_DIR:-}" ]; then
    if aix_capture_dir_ok; then
      "$@" > "$AIXRAY_CAPTURE_DIR/$key.out" 2> "$AIXRAY_CAPTURE_DIR/$key.err"
      rc=$?
      if [ "$rc" -ne 0 ]; then
        echo "$rc" > "$AIXRAY_CAPTURE_DIR/$key.rc"
      else
        rm -f "$AIXRAY_CAPTURE_DIR/$key.rc"
      fi
      cat "$AIXRAY_CAPTURE_DIR/$key.out"
      cat "$AIXRAY_CAPTURE_DIR/$key.err"
      return $rc
    fi
  fi
  "$@" 2>&1
}

# vios <capture_key> <ioscli-args...>
# Live: /usr/ios/cli/ioscli. Fixture, capture, and rc behavior are aix()'s.
# The absolute path is the probe. Do not prepend /usr/ios/cli onto PATH.
function vios {
  typeset key
  key=$1
  shift
  aix "$key" /usr/ios/cli/ioscli "$@"
}

# aix_capture_missing <key> — fixture-replay helper: true (rc=0) iff no capture
# exists for <key> at all, i.e. the rc a probe just received was the "no
# capture" default and not a genuine command status. aix()/aixv() return 127 for
# BOTH a missing capture and a genuinely absent command, so a module that wants
# to claim "the command is not installed" must first rule out "nobody captured
# it". Live mode returns false (rc=1): a real box has no concept of a missing
# fixture, and rc=127 there genuinely means the command was not found. Must be
# called in the PARENT shell after the probe, not inside the $(aix ...)
# substitution. Byte-for-byte the monolith's semantics (src/ptxray-aix.sh.in);
# without it here, an undefined-command rc of 127 makes the guard read false and
# the caller launders a missing capture into NOT_APPLICABLE.
function aix_capture_missing {
  if [ -n "${AIXRAY_FIXTURES:-}" ]; then
    if [ -r "$AIXRAY_FIXTURES/$1.out" ] || [ -r "$AIXRAY_FIXTURES/$1.err" ]; then
      return 1
    fi
    return 0
  fi
  return 1
}

# count_nonempty_lines <command> [args...] — stream a potentially large command
# through awk and emit only its small decimal count. The producer appends its rc
# as a completion marker so awk, whose status is the pipeline status on ksh88,
# can propagate a failed/incomplete producer instead of laundering it through a
# successful count. Keep this byte-for-byte aligned with the monolith helper.
function count_nonempty_lines {
  {
    "$@" 2>&1
    printf '__AIXRAY_COUNT_RC__=%s\n' "$?"
  } | awk '
    /^__AIXRAY_COUNT_RC__=[0-9][0-9]*$/ {
      markers++
      capture_rc=$0
      sub(/^__AIXRAY_COUNT_RC__=/,"",capture_rc)
      next
    }
    NF { count++ }
    END {
      if (markers != 1) exit 125
      if (capture_rc+0 != 0) exit capture_rc+0
      print count+0
    }'
}

function jesc {
  awk 'BEGIN{ORS=""} {
    gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); gsub(/\t/,"\\t"); gsub(/\r/,"\\r")
    gsub(/[\001-\010\013\014\016-\037]/,"")
    if (NR>1) printf "\\n"
    print
  }'
}

function valid_json_number {
  printf '%s\n' "$1" | awk '
    NR==1 && $0 ~ /^-?(0|[1-9][0-9]*)([.][0-9]+)?([eE][+-]?[0-9]+)?$/ {ok=1}
    END{exit ok?0:1}'
}

# The standalone finding accumulator intentionally carries only fields in the
# section-1.2 envelope. A failure here is internal (exit 1), never a partial
# JSON document.
set -A F_CAT
set -A F_ID
set -A F_ST
set -A F_SEV
set -A F_OBS
set -A F_MEAN
set -A F_FIX
set -A F_STATUS_BEFORE
set -A F_NA_REASON
NFIND=0

function add {
  case "$1" in
    lifecycle|patch|storage|performance|errors|resilience|security|config|monitoring) ;;
    *) echo "$AIXRAY_TOOL: internal error: unknown category '$1'" >&2; exit 1;;
  esac
  case "$4" in
    # NOT_APPLICABLE is a verdict, not a refusal: the control constrains a
    # property of a thing that need not exist. It is already a first-class
    # status in the monolith (vios_level on a plain AIX LPAR) and in the
    # contract schema (STATUSES, pipeline/contract_v2/schema.py), but was
    # missing here, so any standalone tool reaching that branch aborted with
    # an internal error instead of emitting its envelope.
    PASS|WARN|FAIL|NOT_ASSESSED|NOT_APPLICABLE) ;;
    *) echo "$AIXRAY_TOOL: internal error: unknown status '$4'" >&2; exit 1;;
  esac
  F_CAT[$NFIND]=$1
  F_ID[$NFIND]=$2
  F_ST[$NFIND]=$4
  F_SEV[$NFIND]=$5
  F_OBS[$NFIND]=$6
  F_MEAN[$NFIND]=$7
  F_FIX[$NFIND]=$8
  NFIND=$((NFIND + 1))
}

MYUID=""
TODAY=""
TODAY_J=0
C7=""
C30=""
NOW=""

# Date math is pure integer arithmetic because AIX does not provide GNU date.
# Validate the full calendar date before any of its fields can reach an
# arithmetic context: ksh recursively evaluates arithmetic expressions stored
# in variables, and the Julian formula also normalizes impossible dates.
function is_leap_year {
  typeset y=$1
  y=${y#0}; y=${y#0}; y=${y#0}
  if [ $((y % 400)) -eq 0 ]; then echo 1
  elif [ $((y % 100)) -eq 0 ]; then echo 0
  elif [ $((y % 4)) -eq 0 ]; then echo 1
  else echo 0; fi
}

function valid_ymd {
  typeset ymd=$1 y m d rest dim
  case "$ymd" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
    *) echo 0; return;;
  esac
  y=${ymd%%-*}; rest=${ymd#*-}; m=${rest%%-*}; d=${rest#*-}
  m=${m#0}; d=${d#0}
  [ -z "$m" ] && m=0; [ -z "$d" ] && d=0
  if [ "$m" -lt 1 ] || [ "$m" -gt 12 ]; then echo 0; return; fi
  case "$m" in
    1|3|5|7|8|10|12) dim=31;;
    4|6|9|11) dim=30;;
    2) if [ "$(is_leap_year "$y")" -eq 1 ]; then dim=29; else dim=28; fi;;
    *) echo 0; return;;
  esac
  if [ "$d" -lt 1 ] || [ "$d" -gt "$dim" ]; then echo 0; else echo 1; fi
}

function d2j {
  typeset ymd y m d a
  ymd=$1
  if [ "$(valid_ymd "$ymd")" != 1 ]; then
    echo "${AIXRAY_TOOL:-standalone}: internal error: d2j requires a real calendar date in YYYY-MM-DD format" >&2
    return 1
  fi
  y=${ymd%%-*}
  m=${ymd#*-}; m=${m%%-*}
  d=${ymd##*-}
  m=${m#0}; d=${d#0}
  a=$(( (14 - m) / 12 ))
  y=$(( y + 4800 - a ))
  m=$(( m + 12*a - 3 ))
  echo $(( d + (153*m + 2)/5 + 365*y + y/4 - y/100 + y/400 - 32045 ))
}

function j2d {
  typeset a b c d e m
  a=$(( $1 + 32044 ))
  b=$(( (4*a + 3) / 146097 ))
  c=$(( a - 146097*b/4 ))
  d=$(( (4*c + 3) / 1461 ))
  e=$(( c - 1461*d/4 ))
  m=$(( (5*e + 2) / 153 ))
  echo "$(( 100*b + d - 4800 + m/10 )) $(( m + 3 - 12*(m/10) )) $(( e - (153*m + 2)/5 + 1 ))"
}

function errpt_cutoff {
  j2d $(( TODAY_J - $1 )) | awk '{printf "%02d%02d0000%02d", $2, $3, $1 % 100}'
}

# ---- canonical source currency -------------------------------------------------------
# A standalone door reads its source-registry rows from the CR_* arrays the
# assembler embeds (the same emit_currency_registry output the monolith gets
# from #@@embed-currency-registry).  CU_* is the evaluated copy for this run.
# currency_source_status is the read-only accessor: it prints one row's status
# and reason exactly as the monolith's currency_evaluate would, so a check
# fragment can refuse honestly when its reference row is not CURRENT.
set -A CU_ID; set -A CU_LABEL; set -A CU_CLASS; set -A CU_REQUIRED
set -A CU_LOADED; set -A CU_VERSION; set -A CU_VERSION_BASIS
set -A CU_ASOF; set -A CU_ASOF_BASIS; set -A CU_SHA256; set -A CU_LOCATOR
set -A CU_THRESHOLD; set -A CU_INTEGRITY; set -A CU_PROVENANCE
set -A CU_AGE; set -A CU_STATUS; set -A CU_REASON; set -A CU_OVERRIDE
CURRENCY_STATUS=UNVERIFIED
CURRENCY_INTERNAL_ERROR=""

function currency_normalize_metadata {
  typeset value
  value=$1
  case "$value" in
    ""|unknown) printf '%s' unknown; return 0;;
  esac
  if printf '%s\n' "$value" \
      | awk '$0 ~ /^[ \t]*$/ {blank=1} END{exit blank?0:1}'; then
    printf '%s' unknown
  else
    printf '%s' "$value"
  fi
}

# currency_source_index <source-id> — echoes the CU_ row index for a source id,
# rc 0 when found, rc 1 when absent.  Byte-for-byte the monolith's helper.
function currency_source_index {
  typeset wanted ci
  wanted=$1; ci=0
  while [ "$ci" -lt "$CURRENCY_SOURCE_COUNT" ]; do
    if [ "${CU_ID[$ci]}" = "$wanted" ]; then echo "$ci"; return 0; fi
    ci=$((ci+1))
  done
  return 1
}

# currency_copy_registry — evaluate a copy of the embedded CR_* rows, leaving
# the CR_* arrays themselves untouched.
function currency_copy_registry {
  typeset ci
  ci=0
  while [ "$ci" -lt "$CURRENCY_SOURCE_COUNT" ]; do
    CU_ID[$ci]=${CR_ID[$ci]}
    CU_LABEL[$ci]=${CR_LABEL[$ci]}
    CU_CLASS[$ci]=${CR_CLASS[$ci]}
    CU_REQUIRED[$ci]=${CR_REQUIRED[$ci]}
    CU_LOADED[$ci]=${CR_LOADED[$ci]}
    CU_VERSION[$ci]=${CR_VERSION[$ci]}
    CU_VERSION_BASIS[$ci]=${CR_VERSION_BASIS[$ci]}
    CU_ASOF[$ci]=${CR_AS_OF[$ci]}
    CU_ASOF_BASIS[$ci]=${CR_AS_OF_BASIS[$ci]}
    CU_SHA256[$ci]=${CR_SHA256[$ci]}
    CU_LOCATOR[$ci]=${CR_LOCATOR[$ci]}
    CU_THRESHOLD[$ci]=${CR_THRESHOLD[$ci]}
    CU_INTEGRITY[$ci]=${CR_INTEGRITY[$ci]}
    CU_PROVENANCE[$ci]=${CR_PROVENANCE[$ci]}
    CU_OVERRIDE[$ci]=0
    ci=$((ci+1))
  done
}

# currency_load_fixture_records <file> — replace the CU_ metadata rows from a
# fixture TSV in the shape of tests/fixtures/currency/<state>/source-records.tsv
# (id, loaded, version, version_basis, as_of, as_of_basis, content_sha256,
# record_locator, integrity, provenance).  Applied AFTER currency_copy_registry,
# so identity and threshold come from the embedded registry while the fixture
# drives the evaluated fields.  Same malformed and out-of-order rejection as the
# monolith: exact row count, rows in CR_ID order, loaded true/false, no extra
# columns.  On rejection CURRENCY_INTERNAL_ERROR is set and rc 1 is returned.
function currency_load_fixture_records {
  typeset fixture_file tab ci rid rloaded rversion rvbasis rasof rabasis
  typeset rsha rlocator rintegrity rprovenance extra
  fixture_file=$1
  tab=$(printf '\t')
  ci=0
  while IFS="$tab" read rid rloaded rversion rvbasis rasof rabasis rsha rlocator rintegrity rprovenance extra; do
    case "$rid" in ""|\#*) continue;; esac
    if [ "$ci" -ge "$CURRENCY_SOURCE_COUNT" ] \
        || [ "$rid" != "${CR_ID[$ci]}" ] || [ -n "${extra:-}" ]; then
      CURRENCY_INTERNAL_ERROR="malformed or out-of-order currency fixture record at row $((ci+1))"
      return 1
    fi
    case "$rloaded" in true) CU_LOADED[$ci]=1;; false) CU_LOADED[$ci]=0;;
      *) CURRENCY_INTERNAL_ERROR="invalid loaded value in currency fixture for $rid"; return 1;;
    esac
    CU_VERSION[$ci]=$rversion
    CU_VERSION_BASIS[$ci]=$rvbasis
    CU_ASOF[$ci]=$rasof
    CU_ASOF_BASIS[$ci]=$rabasis
    CU_SHA256[$ci]=$rsha
    CU_LOCATOR[$ci]=$rlocator
    CU_INTEGRITY[$ci]=$rintegrity
    CU_PROVENANCE[$ci]=$rprovenance
    ci=$((ci+1))
  done < "$fixture_file"
  if [ "$ci" -ne "$CURRENCY_SOURCE_COUNT" ]; then
    CURRENCY_INTERNAL_ERROR="currency fixture has $ci rows; expected $CURRENCY_SOURCE_COUNT"
    return 1
  fi
  return 0
}

# currency_evaluate_row <ci> <today_j> — evaluate one CU_ row with the
# monolith's currency_evaluate semantics and print "<STATUS>\t<reason>".
function currency_evaluate_row {
  typeset ci today_j asof age unknowns digest_ok stale
  ci=$1
  today_j=$2
  CU_AGE[$ci]=""
  CU_STATUS[$ci]=UNKNOWN
  CU_REASON[$ci]="source identity or provenance is unknown"
  CU_VERSION[$ci]=$(currency_normalize_metadata "${CU_VERSION[$ci]}")
  CU_VERSION_BASIS[$ci]=$(currency_normalize_metadata "${CU_VERSION_BASIS[$ci]}")
  CU_ASOF[$ci]=$(currency_normalize_metadata "${CU_ASOF[$ci]}")
  CU_ASOF_BASIS[$ci]=$(currency_normalize_metadata "${CU_ASOF_BASIS[$ci]}")
  CU_SHA256[$ci]=$(currency_normalize_metadata "${CU_SHA256[$ci]}")
  CU_LOCATOR[$ci]=$(currency_normalize_metadata "${CU_LOCATOR[$ci]}")
  asof=${CU_ASOF[$ci]}
  if [ "${CU_LOADED[$ci]}" -ne 1 ] \
      && { [ "${CU_INTEGRITY[$ci]}" = invalid ] \
        || [ "${CU_PROVENANCE[$ci]}" = invalid ]; }; then
    CU_STATUS[$ci]=INVALID
    case "${CU_LOCATOR[$ci]}" in
      operator-supplied*)
        CU_REASON[$ci]="operator-supplied source could not be read"
        ;;
      *)
        CU_REASON[$ci]="source was not loaded and its proof state is invalid"
        ;;
    esac
  elif [ "${CU_LOADED[$ci]}" -ne 1 ]; then
    CU_REASON[$ci]="source was not loaded"
  elif [ "${CU_INTEGRITY[$ci]}" != verified ] \
      && [ "${CU_INTEGRITY[$ci]}" != unknown ] \
      && [ "${CU_INTEGRITY[$ci]}" != invalid ]; then
    CU_STATUS[$ci]=INVALID
    CU_REASON[$ci]="integrity proof state is malformed"
  elif [ "${CU_PROVENANCE[$ci]}" != verified ] \
      && [ "${CU_PROVENANCE[$ci]}" != unknown ] \
      && [ "${CU_PROVENANCE[$ci]}" != invalid ]; then
    CU_STATUS[$ci]=INVALID
    CU_REASON[$ci]="provenance proof state is malformed"
  elif [ "${CU_INTEGRITY[$ci]}" = invalid ]; then
    CU_STATUS[$ci]=INVALID
    CU_REASON[$ci]="loaded bytes failed integrity validation"
  elif [ "${CU_PROVENANCE[$ci]}" = invalid ]; then
    CU_STATUS[$ci]=INVALID
    CU_REASON[$ci]="source provenance is invalid or internally conflicting"
  else
    digest_ok=1
    if [ "${CU_SHA256[$ci]}" != unknown ]; then
      if [ "${#CU_SHA256[$ci]}" -ne 71 ] \
          || ! printf '%s\n' "${CU_SHA256[$ci]}" \
            | awk '$0 ~ /^sha256:[0-9a-f]+$/ {ok=1} END{exit ok?0:1}'; then
        digest_ok=0
        CU_STATUS[$ci]=INVALID
        CU_REASON[$ci]="content SHA-256 is malformed"
      fi
    fi
    if [ "$digest_ok" -eq 1 ] && [ "$asof" != unknown ]; then
      if [ "$(valid_ymd "$asof")" -eq 1 ]; then
        age=$(( today_j - $(d2j "$asof") ))
        CU_AGE[$ci]=$age
      else
        CU_ASOF[$ci]=unknown
        asof=unknown
        CU_REASON[$ci]="as-of date is unknown"
      fi
    fi
  fi
  if [ "${CU_LOADED[$ci]}" -eq 1 ] \
      && [ "${CU_STATUS[$ci]}" != INVALID ]; then
    unknowns=""
    [ -n "${CU_VERSION[$ci]}" ] && [ "${CU_VERSION[$ci]}" != unknown ] \
      || unknowns="version"
    if [ -z "${CU_VERSION_BASIS[$ci]}" ] || [ "${CU_VERSION_BASIS[$ci]}" = unknown ]; then
      unknowns="$unknowns${unknowns:+, }version basis"
    fi
    if [ -z "${CU_ASOF[$ci]}" ] || [ "${CU_ASOF[$ci]}" = unknown ]; then
      unknowns="$unknowns${unknowns:+, }as-of date"
    fi
    if [ -z "${CU_ASOF_BASIS[$ci]}" ] || [ "${CU_ASOF_BASIS[$ci]}" = unknown ]; then
      unknowns="$unknowns${unknowns:+, }as-of basis"
    fi
    if [ -z "${CU_SHA256[$ci]}" ] || [ "${CU_SHA256[$ci]}" = unknown ]; then
      unknowns="$unknowns${unknowns:+, }content digest"
    fi
    if [ -z "${CU_LOCATOR[$ci]}" ] || [ "${CU_LOCATOR[$ci]}" = unknown ]; then
      unknowns="$unknowns${unknowns:+, }record locator"
    fi
    if [ "${CU_INTEGRITY[$ci]}" != verified ]; then
      unknowns="$unknowns${unknowns:+, }integrity proof"
    fi
    if [ "${CU_PROVENANCE[$ci]}" != verified ]; then
      unknowns="$unknowns${unknowns:+, }provenance proof"
    fi
    if [ -n "$unknowns" ]; then
      CU_STATUS[$ci]=UNKNOWN
      CU_REASON[$ci]="$unknowns is unknown"
    elif [ -z "${CU_AGE[$ci]}" ]; then
      CU_STATUS[$ci]=UNKNOWN
      CU_REASON[$ci]="as-of date is unknown"
    elif [ "${CU_AGE[$ci]}" -lt 0 ]; then
      CU_STATUS[$ci]=FUTURE
      CU_REASON[$ci]="as-of date is $((0-CU_AGE[$ci])) day(s) after the evaluation date"
    else
      stale=$(awk -v age="${CU_AGE[$ci]}" -v limit="${CU_THRESHOLD[$ci]}" \
        'BEGIN{print (age+0 > limit+0) ? 1 : 0}')
      if [ "$stale" -eq 1 ]; then
        CU_STATUS[$ci]=STALE
        CU_REASON[$ci]="source is ${CU_AGE[$ci]} days old; configured limit ${CU_THRESHOLD[$ci]} days"
      else
        CU_STATUS[$ci]=CURRENT
        CU_REASON[$ci]="identified, integrity-verified, and within the configured limit"
      fi
    fi
  fi
  printf '%s\t%s\n' "${CU_STATUS[$ci]}" "${CU_REASON[$ci]}"
}

# currency_source_status <source-id> [<fixture-file>] — the read-only accessor.
# Prints "<STATUS>\t<reason>" for one source row, with semantics identical to
# the monolith's currency_evaluate.  A fixture TSV (the shape the monolith reads
# from $AIXRAY_FIXTURES/source-records.tsv) overrides the embedded metadata for
# the evaluated row; identity and threshold always come from the embedded
# registry.  Missing/malformed registry, an unreadable or malformed or
# out-of-order fixture, an absent source id, and an unavailable evaluation date
# all refuse with INVALID and a non-empty reason — never CURRENT on absent data,
# never a silent success.  age_days is computed from AIXRAY_TODAY (via the
# prelude's d2j), never a live clock.
function currency_source_status {
  typeset wanted fixture_file count ci today_j
  wanted=${1:-}
  fixture_file=${2:-}
  count=${CURRENCY_SOURCE_COUNT:-0}
  # Fail-closed on every call: an unreadable fixture must refuse with the same
  # deterministic reason regardless of what an earlier call left in the shared
  # internal-error slot.
  CURRENCY_INTERNAL_ERROR=""
  if [ "$count" -lt 1 ]; then
    printf 'INVALID\tcurrency registry is not embedded in this tool\n'
    return 0
  fi
  if [ -z "$fixture_file" ] && [ -n "${AIXRAY_FIXTURES:-}" ] \
      && [ -r "$AIXRAY_FIXTURES/source-records.tsv" ]; then
    fixture_file="$AIXRAY_FIXTURES/source-records.tsv"
  fi
  currency_copy_registry
  if [ -n "$fixture_file" ]; then
    # The monolith only calls currency_load_fixture_records behind a [ -r ]
    # guard; a fixture the accessor cannot open must refuse here,
    # deterministically, instead of letting the loader's failed redirection
    # produce a misleading row count or a stale reason.
    if [ ! -f "$fixture_file" ] || [ ! -r "$fixture_file" ]; then
      printf 'INVALID\tcurrency fixture %s could not be read\n' "$fixture_file"
      return 0
    fi
    if ! currency_load_fixture_records "$fixture_file"; then
      printf 'INVALID\t%s\n' "$CURRENCY_INTERNAL_ERROR"
      return 0
    fi
  fi
  if ! ci=$(currency_source_index "$wanted"); then
    printf 'INVALID\tno registry row for source id %s\n' "$wanted"
    return 0
  fi
  today_j=${TODAY_J:-0}
  if [ "$today_j" -eq 0 ]; then
    if [ -n "${AIXRAY_TODAY:-}" ]; then
      today_j=$(d2j "$AIXRAY_TODAY") 2>/dev/null || today_j=0
    elif [ -n "${TODAY:-}" ]; then
      today_j=$(d2j "$TODAY") 2>/dev/null || today_j=0
    fi
  fi
  if [ "$today_j" -eq 0 ]; then
    printf 'INVALID\tevaluation date is unavailable (set AIXRAY_TODAY)\n'
    return 0
  fi
  currency_evaluate_row "$ci" "$today_j"
  return 0
}

function nr_warn {
  typeset nr_status nr_severity
  nr_status=${7:-WARN}
  nr_severity=${8:-med}
  if [ "${MYUID:-1}" != "0" ]; then
    add "$1" "$2" "$3" "$nr_status" "$nr_severity" "n/a" "Could not read $4 (needs root)." \
      "re-run $AIXRAY_TOOL as root, or inspect '$5' manually."
  else
    add "$1" "$2" "$3" "$nr_status" "$nr_severity" "n/a" "Could not read $4 (unexpected as root)." \
      "inspect '$5' manually."
  fi
}

# Constants and accumulator values read by the already-extracted literal cuts.
STOR_PP_PER_PV_HI=3048
STOR_HUGE_PP_MB=512
STOR_SMALL_VG_PPS=64
STOR_SLACK_PCT=10
STOR_SLACK_MB=512
STOR_FACT_MAX_FS_MB=4294967296
STOR_FACT_MAX_USED_PCT=101
ERR_CRIT_RECUR=3
ERRDEMON_LOG_MIN=1048576
LIFECYCLE_VINTAGE=""

CRIT_ERRIDS="
SC_DISK_ERR1|disk operation error (adapter or drive) — investigate the drive and its path
SC_DISK_ERR2|permanent disk hardware error (drive or SAN path) — PERM means replace or repair
SC_DISK_ERR3|disk command/adapter error — I/O to the drive is failing
SC_DISK_ERR4|disk media / bad-block error — sectors going bad; recurring means replace the disk
DISK_ERR1|disk heavily worn — plan a replacement
DISK_ERR2|disk error (often loss of electrical power) — investigate
DISK_ERR3|disk error (often loss of electrical power) — investigate
DISK_ERR4|bad blocks on disk — more than one in a week means replace the disk
SCSI_ERR1|SCSI adapter hardware error
SCSI_ERR10|SCSI adapter/bus error — cabling, termination, or the adapter itself
SCSI_ARRAY_ERR6|RAID array error — a member disk or the array itself degraded
SCSI_ARRAY_ERR7|RAID array error — a member disk or the array itself degraded
FCS_ERR10|Fibre Channel adapter error — SAN link or path degrading
LVM_SA_QUORCLOSE|volume group lost quorum and was forced offline — an LVM disk dropped
LVM_SA_STALEPP|a mirror copy went stale — the mirror is out of sync
LVM_SA_PVMISS|a physical volume in a volume group went missing
LVM_IO_FAIL|LVM detected an I/O failure to a disk
EPOW_SUS|environmental/power event (EPOW) — power, thermal, or fan; call IBM service
EPOW_RES_CHRP|environmental/power event on the platform — check power and cooling
SCAN_ERROR_CHRP|processor/memory scan error (often correctable ECC over threshold) — a DIMM or CPU is degrading
FIRMWARE_EVENT|platform firmware logged a service event — check the service processor
DMPCHK_SMALL|the configured dump device is too small for a full dump — a panic will truncate it
FWDMP_IFAIL|firmware-assisted dump initialization failed — a panic may not capture a usable dump
"

FACT_PAGING_SPACES=""
FACT_PAGING_MAX=""
FACT_PAGING_ROOT=""
FACT_PAGING_DUP=""
FACT_PAGING_READ=0
FACT_STORAGE_FS_ROWS=""
FACT_STORAGE_WORST_FS_PCT=""
FACT_STORAGE_WORST_FS_MOUNT=""
FACT_STORAGE_WORST_VG_PCT=""
FACT_STORAGE_WORST_VG=""
FACT_STORAGE_MAX_INODE=""
FACT_STORAGE_FS_USED_UNREAD=0
FACT_STORAGE_FS_IUSED_UNREAD=0
FACT_STORAGE_DF_READ=0
FACT_STORAGE_VG_READ=0

function standalone_initialize {
  typeset today_overridden
  # Prime the capture-dir warning in this shell so $(aix)/$(aixv) subshells
  # inherit AIXRAY_CAPTURE_DIR_WARNED and the directory is named once.
  if [ -n "${AIXRAY_CAPTURE_DIR:-}" ]; then
    aix_capture_dir_ok || :
  fi
  today_overridden=0
  if [ "${AIXRAY_TODAY+x}" = x ]; then
    TODAY=$AIXRAY_TODAY
    today_overridden=1
  else
    TODAY=$(date +%Y-%m-%d)
  fi
  if [ "$(valid_ymd "$TODAY")" != 1 ]; then
    if [ "$today_overridden" -eq 1 ]; then
      echo "$AIXRAY_TOOL: AIXRAY_TODAY must be a real calendar date in YYYY-MM-DD format" >&2
    else
      echo "$AIXRAY_TOOL: system date must be a real calendar date in YYYY-MM-DD format" >&2
    fi
    return 2
  fi
  TODAY_J=$(d2j "$TODAY") || return 1
  C7=$(errpt_cutoff 7) || return 1
  C30=$(errpt_cutoff 30) || return 1
  if [ "$today_overridden" -eq 1 ]; then
    NOW=$TODAY
  else
    NOW=$(date '+%Y-%m-%d %H:%M %Z')
  fi
}

# vios_role_classify — one marker read, the monolith rule.
# rc 0 and exactly one matching row → vios; rc 2 and empty output → aix;
# anything else → unknown. Sets ROLE, IS_VIOS, UC_IOSL on aix, and VIOS_MARKER_*.
function vios_role_classify {
  typeset marker rc rows match nonempty
  marker=$(aix ls_ioscli ls /usr/ios/cli/ioscli)
  rc=$?
  rows=$(printf '%s\n' "$marker" | awk '
    $0=="/usr/ios/cli/ioscli"{n++} NF{all++} END{print n+0 ":" all+0}')
  match=${rows%%:*}
  nonempty=${rows#*:}
  VIOS_MARKER=$marker
  VIOS_MARKER_RC=$rc
  VIOS_MARKER_ROWS=$rows
  VIOS_MARKER_MATCH=$match
  VIOS_MARKER_NONEMPTY=$nonempty
  if [ "$rc" -eq 0 ] && [ "$match" -eq 1 ] && [ "$nonempty" -eq 1 ]; then
    IS_VIOS=1
    ROLE=vios
  elif [ "$rc" -eq 2 ] && [ "$nonempty" -eq 0 ]; then
    IS_VIOS=0
    ROLE=aix
    UC_IOSL=NOT_APPLICABLE
  else
    IS_VIOS=0
    ROLE=unknown
  fi
}

# vios_cluster_classify <key> <rc> <stdout> — print one word.
# Order is fixed: rc 127 and aix_capture_missing → unreadable; rc 0 and a
# Cluster Name: line → present; empty stdout, or "does not exist" /
# "not configured" / "no cluster", with no Cluster Name: line → absent;
# otherwise unreadable. The substring Cluster is not presence. Call after
# the probe. ksh88: typeset only, no local, no arrays.
function vios_cluster_classify {
  typeset key rc text
  key=$1
  rc=$2
  text=$3
  if [ "$rc" -eq 127 ] && aix_capture_missing "$key"; then
    printf '%s\n' unreadable
    return 0
  fi
  if [ "$rc" -eq 0 ] && printf '%s\n' "$text" | grep -qi 'Cluster Name:'; then
    printf '%s\n' present
    return 0
  fi
  if [ -z "$text" ] \
      || printf '%s\n' "$text" | grep -qi 'does not exist' \
      || printf '%s\n' "$text" | grep -qi 'not configured' \
      || printf '%s\n' "$text" | grep -qi 'no cluster'; then
    if printf '%s\n' "$text" | grep -qi 'Cluster Name:'; then
      printf '%s\n' unreadable
      return 0
    fi
    printf '%s\n' absent
    return 0
  fi
  printf '%s\n' unreadable
  return 0
}

function standalone_emit {
  typeset i sep extras live_verified branch_esc before_esc reason_esc
  printf '{\n'
  printf '  "generated": "%s",\n' "$(printf '%s' "$NOW" | jesc)"
  printf '  "version": "%s",\n' "$AIXRAY_STANDALONE_VERSION"
  printf '  "tool": "%s",\n' "$AIXRAY_TOOL"
  printf '  "findings": ['
  if [ "$NFIND" -gt 0 ]; then
    printf '\n'
  fi
  i=0
  while [ "$i" -lt "$NFIND" ]; do
    sep=','
    [ "$i" -eq $((NFIND - 1)) ] && sep=''
    # Extras stay off the id line unless the check set them. An unset
    # LIVE_BRANCH omits live_branch and live_verified, so AIX findings
    # that never set it stay the eight-field object.
    extras=""
    if [ -n "${LIVE_BRANCH:-}" ]; then
      if [ -z "${AIXRAY_FIXTURES:-}" ]; then
        live_verified=true
      else
        live_verified=false
      fi
      branch_esc=$(printf '%s' "$LIVE_BRANCH" | jesc)
      extras=$(printf ', "live_branch": "%s", "live_verified": %s' \
        "$branch_esc" "$live_verified")
    fi
    # status_before and na_reason are appended only when a deviation row
    # rewrote this finding. F_OBS is not edited. Empty registry: no keys.
    if [ -n "${F_NA_REASON[$i]}" ]; then
      before_esc=$(printf '%s' "${F_STATUS_BEFORE[$i]}" | jesc)
      reason_esc=$(printf '%s' "${F_NA_REASON[$i]}" | jesc)
      extras="${extras}$(printf ', "status_before": "%s", "na_reason": "%s"' \
        "$before_esc" "$reason_esc")"
    fi
    printf '    { "id": "%s", "category": "%s", "status": "%s", "severity": "%s", "observed": "%s", "meaning": "%s", "fix": "%s"%s }%s\n' \
      "$(printf '%s' "${F_ID[$i]}" | jesc)" \
      "$(printf '%s' "${F_CAT[$i]}" | jesc)" \
      "${F_ST[$i]}" \
      "$(printf '%s' "${F_SEV[$i]}" | jesc)" \
      "$(printf '%s' "${F_OBS[$i]}" | jesc)" \
      "$(printf '%s' "${F_MEAN[$i]}" | jesc)" \
      "$(printf '%s' "${F_FIX[$i]}" | jesc)" \
      "$extras" \
      "$sep"
    i=$((i + 1))
  done
  printf '  ]\n}\n'
}

VIOS_DEVIATION_COUNT=0
# vios_deviation_apply — after add(), before standalone_emit.
# ROLE=vios (or the scan export AIXRAY_ROLE) rewrites a matching finding to
# the registry status. F_OBS is not edited. ROLE=aix does not rewrite.
# An empty registry is a no-op. The check body does not grow an IS_VIOS test.
function vios_deviation_apply {
  typeset role i j
  i=0
  while [ "$i" -lt "$NFIND" ]; do
    F_STATUS_BEFORE[$i]=""
    F_NA_REASON[$i]=""
    i=$((i + 1))
  done
  role=${ROLE:-}
  if [ -z "$role" ]; then
    role=${AIXRAY_ROLE:-}
  fi
  if [ "$role" != vios ]; then
    return 0
  fi
  if [ "${VIOS_DEVIATION_COUNT:-0}" -eq 0 ]; then
    return 0
  fi
  i=0
  while [ "$i" -lt "$NFIND" ]; do
    j=0
    while [ "$j" -lt "$VIOS_DEVIATION_COUNT" ]; do
      if [ "${F_ID[$i]}" = "${VD_FINDING_ID[$j]}" ] \
          && [ "${VD_APPLIES_WHEN[$j]}" = always ]; then
        F_STATUS_BEFORE[$i]=${F_ST[$i]}
        F_NA_REASON[$i]=${VD_REASON[$j]}
        F_ST[$i]=${VD_STATUS[$j]}
        break
      fi
      j=$((j + 1))
    done
    i=$((i + 1))
  done
  return 0
}

function standalone_main {
  typeset i assessed initialize_rc run_rc uid_rc
  if [ "$#" -ne 1 ] || [ "$1" != "--json" ]; then
    echo "usage: $0 --json" >&2
    return 2
  fi
  if [ -z "${AIXRAY_FIXTURES:-}" ] \
      && [ "$(/usr/bin/uname -s 2>/dev/null)" != "AIX" ]; then
    echo "$AIXRAY_TOOL: this standalone check runs on AIX" >&2
    return 2
  fi
  MYUID=$(aix id_u /usr/bin/id -u)
  uid_rc=$?
  if [ "$uid_rc" -ne 0 ] || [ "$MYUID" != 0 ]; then
    echo "$AIXRAY_TOOL: root is required; re-run this standalone check as root. No assessment was run." >&2
    return 2
  fi
  standalone_initialize
  initialize_rc=$?
  [ "$initialize_rc" -eq 0 ] || return "$initialize_rc"
  standalone_run
  run_rc=$?
  [ "$run_rc" -eq 0 ] || return 1
  vios_deviation_apply || return 1
  standalone_emit || return 1
  assessed=0
  i=0
  while [ "$i" -lt "$NFIND" ]; do
    [ "${F_ST[$i]}" != "NOT_ASSESSED" ] && assessed=1
    i=$((i + 1))
  done
  [ "$assessed" -eq 1 ] && return 0
  return 3
}
CURRENCY_REGISTRY_SCHEMA='ptxray-source-registry/1'
CURRENCY_SOURCE_COUNT=9
set -A CR_ID 'ibm-aix-lifecycle' 'ibm-security-advisories' 'cisa-kev' 'ibm-apar-csv' 'ibmi-psp-group-levels' 'ibm-flrtvc' 'ibm-flrt-firmware' 'cis-ibm-aix' 'disa-stig-ibm-aix-7'
set -A CR_LABEL 'IBM AIX lifecycle reference data' 'IBM security advisory seed' 'CISA Known Exploited Vulnerabilities catalog' 'IBM FLRT apar.csv' 'IBM i PSP group PTF levels' 'IBM FLRTVC engine' 'IBM FLRT firmware lifecycle response' 'CIS IBM AIX benchmark' 'DISA STIG for IBM AIX 7.x'
set -A CR_CLASS 'advisory' 'advisory' 'cve' 'apar' 'advisory' 'flrt' 'flrt' 'benchmark' 'benchmark'
set -A CR_REQUIRED '1' '1' '1' '1' '1' '1' '1' '1' '1'
set -A CR_LOADED '1' '1' '0' '0' '0' '0' '0' '1' '1'
set -A CR_VERSION 'sha256:66fcac3f58dd3fab703b73d8a660efaa28b97e17c700a238079368d880142daa' 'sha256:ab3c95ca7fdc47ad68978930afcfd70d42eed0ea9580926ab44a0a775b30caed' 'unknown' 'unknown' 'unknown' 'unknown' 'unknown' 'v1.2.0' 'V3R3'
set -A CR_VERSION_BASIS 'content-sha256' 'content-sha256' 'unknown' 'unknown' 'unknown' 'unknown' 'unknown' 'publisher-version' 'publisher-version'
set -A CR_AS_OF '2026-10-24' '2026-10-24' 'unknown' 'unknown' 'unknown' 'unknown' 'unknown' '2026-08-18' '2026-06-15'
set -A CR_AS_OF_BASIS 'curator-verified' 'curator-review' 'unknown' 'unknown' 'unknown' 'unknown' 'unknown' 'curator-verified' 'publisher-benchmark-date'
set -A CR_SHA256 'sha256:66fcac3f58dd3fab703b73d8a660efaa28b97e17c700a238079368d880142daa' 'sha256:ab3c95ca7fdc47ad68978930afcfd70d42eed0ea9580926ab44a0a775b30caed' 'unknown' 'unknown' 'unknown' 'unknown' 'unknown' 'sha256:3645a841eb8f05078a8c0a043f62ed200bd7483a578c615ea652c7f15f68bd3b' 'sha256:18c5220f95a0476c4e946c541a2a746a38beedaf0f10f2764a4308381b20e38c'
set -A CR_LOCATOR 'https://www.ibm.com/support/pages/aix-support-lifecycle-information; https://www.ibm.com/support/pages/aix-standard-edition720 (re-verified 2026-10-24, unchanged: 7300-04 latest TL, TL0-TL4 EoFS dates as tabled, 7.2 EOS unannounced, TL5 TBD; SUPPORTED is curator inference); all 16 hardware lifecycle nodes cited in tools.d/checks/ck-hw-gen/run.ksh re-verified 2026-10-24, unchanged' 'https://esupport.ibm.com/customercare/flrt/doc?page=aparCSV (0.8.14, 2026.10.24; curator re-checked all 11 seed APAR/TL/CVE or HIPER mappings, unchanged; feed sha256 4167db06143d3c5c32f9c9bb7670cd881350730a1a5f7e34918c4425a1c55e00)' 'operator-supplied local CISA KEV JSON' 'operator-supplied local apar.csv or provenanced FLRTVC report' 'https://public.dhe.ibm.com/services/us/igsc/PSP/xmldoc.xml' 'operator-supplied pinned flrtvc.ksh or provenanced report' 'https://esupport.ibm.com/customercare/flrt/report?format=json&plat=power&ucode=ptxray' 'embedded numeric-only CIS L1 crosswalk' 'embedded R_FILEPERM/R_SECATTR/R_NETTUNE/R_SVCOFF tables'
set -A CR_THRESHOLD '30' '30' '30' '30' '30' '30' '30' '180' '180'
set -A CR_INTEGRITY 'verified' 'verified' 'unknown' 'unknown' 'unknown' 'unknown' 'unknown' 'verified' 'verified'
set -A CR_PROVENANCE 'verified' 'verified' 'unknown' 'unknown' 'unknown' 'unknown' 'unknown' 'verified' 'verified'

AIXRAY_TOOL=ck-nfs-exports


function standalone_check {
_AIXRAY_SESSION_KEYS=""
  # nfs_exports — unsafe root/anonymous mappings and unrestricted writable exports.
  # All reads are fixture-routed and side-effect free. In particular, exportfs is
  # deliberately invoked without arguments: that form only lists /etc/xtab.
  typeset NFS_CONFIG_EXISTS_OUT NFS_CONFIG_EXISTS_RC
  typeset NFS_CONFIG NFS_CONFIG_RC NFS_LIVE NFS_LIVE_RC
  typeset NFS_CONFIG_LINES NFS_LIVE_LINES NFS_CONFIG_COUNT NFS_LIVE_COUNT
  typeset NFS_LINES NFS_ASSESS NFS_HIGH_COUNT NFS_MED_COUNT NFS_RO_COUNT
  typeset NFS_RO_UNRESTRICTED_COUNT NFS_GAP_COUNT
  typeset NFS_TOTAL_COUNT NFS_EVIDENCE NFS_GAP_EVIDENCE
  typeset NFS_CONFIGURED_ONLY NFS_LIVE_NO_EXPORTS NFS_LIVE_COMMENT_ONLY
  typeset NFS_LIVE_UNASSESSED NFS_CONFIG_ABSENT NFS_CONFIG_UNREADABLE
  typeset NFS_LIVE_GAP_REASON NFS_OBS NFS_PARTIAL_NOTE

  # test -e also returns 1 for some stat failures (for example an inaccessible
  # parent or dangling symlink); the exact live exportfs sentinel below is the
  # independent backstop that prevents active exports from being called clean.
  NFS_CONFIG_EXISTS_OUT=$(aix etc_exports_exists test -e /etc/exports)
  NFS_CONFIG_EXISTS_RC=$?
  NFS_CONFIG=$(aix etc_exports cat /etc/exports); NFS_CONFIG_RC=$?
  NFS_LIVE=$(aix exportfs exportfs); NFS_LIVE_RC=$?
  NFS_CONFIG_ABSENT=0
  NFS_CONFIG_UNREADABLE=0
  if [ "$NFS_CONFIG_RC" -ne 0 ]; then
    if [ "$NFS_CONFIG_EXISTS_RC" -eq 1 ]; then
      NFS_CONFIG_ABSENT=1
    elif [ "$NFS_CONFIG_EXISTS_RC" -eq 0 ]; then
      NFS_CONFIG_UNREADABLE=1
    fi
  fi
  NFS_LIVE_NO_EXPORTS=0
  if [ "$NFS_LIVE_RC" -eq 0 ] &&
      [ "$NFS_LIVE" = "exportfs: nothing exported" ]; then
    NFS_LIVE_NO_EXPORTS=1
  fi

  NFS_CONFIG_LINES=""
  if [ "$NFS_CONFIG_RC" -eq 0 ]; then
    NFS_CONFIG_LINES=$(printf '%s\n' "$NFS_CONFIG" | awk '
      {
        raw=$0
        parsed=$0
        sub(/[ \t]*#.*/, "", parsed)
        if (parsed !~ /^[ \t]*$/) print raw
      }
    ')
  fi
  NFS_LIVE_LINES=""
  if [ "$NFS_LIVE_RC" -eq 0 ] && [ "$NFS_LIVE_NO_EXPORTS" -ne 1 ]; then
    NFS_LIVE_LINES=$(printf '%s\n' "$NFS_LIVE" | awk '
      {
        raw=$0
        parsed=$0
        sub(/[ \t]*#.*/, "", parsed)
        if (parsed !~ /^[ \t]*$/) print raw
      }
    ')
  fi

  NFS_CONFIG_COUNT=$(printf '%s\n' "$NFS_CONFIG_LINES" \
    | awk 'NF {n++} END {print n+0}')
  NFS_LIVE_COUNT=$(printf '%s\n' "$NFS_LIVE_LINES" \
    | awk 'NF {n++} END {print n+0}')
  NFS_LIVE_COMMENT_ONLY=0
  if [ "$NFS_LIVE_RC" -eq 0 ] && [ "$NFS_LIVE_NO_EXPORTS" -ne 1 ] &&
      [ "$NFS_LIVE_COUNT" -eq 0 ]; then
    NFS_LIVE_COMMENT_ONLY=$(printf '%s\n' "$NFS_LIVE" | awk '
      {
        text=$0
        sub(/^[ \t]*/, "", text)
        if (text == "") next
        nonblank=1
        if (text !~ /^#/) noncomment=1
      }
      END {print (nonblank && !noncomment) ? 1 : 0}
    ')
  fi
  NFS_LIVE_UNASSESSED=0
  NFS_LIVE_GAP_REASON=""
  if [ "$NFS_LIVE_RC" -eq 0 ] && [ "$NFS_LIVE_NO_EXPORTS" -ne 1 ] &&
      [ "$NFS_LIVE_COMMENT_ONLY" -ne 1 ] && [ "$NFS_LIVE_COUNT" -eq 0 ]; then
    NFS_LIVE_UNASSESSED=1
    if [ -z "$NFS_LIVE" ]; then
      NFS_LIVE_GAP_REASON="not assessed — current exportfs listing was empty (rc=0)"
    else
      NFS_LIVE_GAP_REASON="not assessed — current exportfs listing contained no classifiable export rows (rc=0)"
    fi
  fi
  NFS_LINES=$(printf '%s\n%s\n' "$NFS_CONFIG_LINES" "$NFS_LIVE_LINES" \
    | awk 'NF && !seen[$0]++ {print}')

  NFS_ASSESS=$(printf '%s\n' "$NFS_LINES" | awk '
    function valid_ipv4(value, octet, count, i) {
      count=split(value, octet, ".")
      if (count != 4) return 0
      for (i=1; i<=4; i++) {
        if (octet[i] !~ /^[0-9][0-9]*$/) return 0
        if ((octet[i] + 0) < 0 || (octet[i] + 0) > 255) return 0
      }
      return 1
    }
    function unsafe_root_list(value, client, count, i) {
      if (value == "") return 1
      count=split(value, client, ":")
      for (i=1; i<=count; i++) {
        if (client[i] == "") return 1
        # AIX subnet designators begin with @ and include a mask. Prefix-@
        # netgroup forms are likewise not a specific, locally-proven host.
        if (client[i] ~ /^@/ || client[i] ~ /\//) return 1
        if (client[i] ~ /[*?]/) return 1
        if (client[i] ~ /^[0-9.]+$/) {
          if (!valid_ipv4(client[i])) return 1
        } else if (client[i] !~ /^[a-z0-9][a-z0-9_.-]*$/) {
          return 1
        }
      }
      return 0
    }
    {
      row++
      raw[row]=$0
      text=$0
      sub(/[ \t]*#.*/, "", text)
      if (text ~ /^[ \t]*$/) next
      sub(/^[ \t]+/, "", text)
      sub(/[ \t]+$/, "", text)
      gsub(/[ \t]*=[ \t]*/, "=", text)
      normalized[row]=text
      if (text !~ /^\/[^ \t]*([ \t]+-[^ \t].*)?$/) {
        grade[row]="U"
        next
      }

      count=split(text, field, /[ \t]+/)
      path[row]=field[1]
      if (definition[path[row]] != "" &&
          definition[path[row]] != normalized[row]) {
        conflict[path[row]]=1
      } else {
        definition[path[row]]=normalized[row]
      }

      option_text=tolower(text)
      count=split(option_text, option, /[[:space:],]+/)
      has_ro=0
      has_rw=0
      has_access=0
      unsafe_root=0
      unsafe_anon=0
      malformed=0
      for (i=1; i<=count; i++) {
        item=option[i]
        sub(/^-+/, "", item)
        if (item == "ro" || item ~ /^ro=/) has_ro=1
        if (item == "rw" || item ~ /^rw=/) has_rw=1
        if (item ~ /^access=/) {
          if (substr(item, 8) == "") malformed=1
          else has_access=1
        }
        if (item == "anon=0") unsafe_anon=1
        if (item ~ /^root=/ && unsafe_root_list(substr(item, 6))) {
          unsafe_root=1
        }
      }
      if (malformed || (has_ro && has_rw)) grade[row]="U"
      else if (unsafe_root || unsafe_anon) grade[row]="H"
      else if (has_ro && !has_access) grade[row]="O"
      else if ((has_rw || !has_ro) && !has_access) grade[row]="M"
      else if (has_ro) grade[row]="R"
      else grade[row]="W"
    }
    END {
      for (i=1; i<=row; i++) {
        if (path[i] != "" && conflict[path[i]]) grade[i]="C"
        if (grade[i] != "") print grade[i] "\t" raw[i]
      }
    }
  ')

  NFS_HIGH_COUNT=$(printf '%s\n' "$NFS_ASSESS" \
    | awk -F '\t' '$1=="H" {n++} END {print n+0}')
  NFS_MED_COUNT=$(printf '%s\n' "$NFS_ASSESS" \
    | awk -F '\t' '$1=="M" {n++} END {print n+0}')
  NFS_RO_COUNT=$(printf '%s\n' "$NFS_ASSESS" \
    | awk -F '\t' '$1=="R" {n++} END {print n+0}')
  NFS_RO_UNRESTRICTED_COUNT=$(printf '%s\n' "$NFS_ASSESS" \
    | awk -F '\t' '$1=="O" {n++} END {print n+0}')
  NFS_GAP_COUNT=$(printf '%s\n' "$NFS_ASSESS" \
    | awk -F '\t' '$1=="U" || $1=="C" {n++} END {print n+0}')
  NFS_TOTAL_COUNT=$(printf '%s\n' "$NFS_ASSESS" \
    | awk -F '\t' '$1=="H" || $1=="M" || $1=="O" ||
        $1=="R" || $1=="W" {n++} END {print n+0}')
  NFS_EVIDENCE=$(printf '%s\n' "$NFS_ASSESS" | awk -F '\t' '
    $1=="H" || $1=="M" || $1=="O" {
      total++
      if (shown < 20) {
        print substr($0, 3)
        shown++
      }
    }
    END {
      if (total > 20) {
        printf "%d additional offending line(s) omitted (cap 20)", total-20
      }
    }
  ')
  NFS_GAP_EVIDENCE=$(printf '%s\n' "$NFS_ASSESS" | awk -F '\t' '
    $1=="C" {
      raw=substr($0, 3)
      split(raw, field, /[ \t]+/)
      if (!conflict_seen[field[1]]++) {
        print "conflicting NFS export definitions for " field[1]
      }
      print raw
      next
    }
    $1=="U" {
      print "unclassified NFS export line: " substr($0, 3)
    }
  ')

  NFS_CONFIGURED_ONLY=0
  if [ "$NFS_CONFIG_RC" -eq 0 ] && [ "$NFS_LIVE_RC" -eq 0 ] \
      && [ "$NFS_CONFIG_COUNT" -gt 0 ] &&
      { [ "$NFS_LIVE_NO_EXPORTS" -eq 1 ] ||
        [ "$NFS_LIVE_COMMENT_ONLY" -eq 1 ]; }; then
    NFS_CONFIGURED_ONLY=1
  fi

  NFS_PARTIAL_NOTE=""
  if [ "$NFS_CONFIG_ABSENT" -eq 1 ] && [ "$NFS_LIVE_RC" -eq 0 ]; then
    NFS_PARTIAL_NOTE="partially assessed — /etc/exports is absent; live exportfs evidence follows"
  elif [ "$NFS_CONFIG_UNREADABLE" -eq 1 ] && [ "$NFS_LIVE_RC" -eq 0 ]; then
    NFS_PARTIAL_NOTE="partially assessed — /etc/exports read failed; live exportfs evidence follows"
  elif [ "$NFS_CONFIG_RC" -ne 0 ] && [ "$NFS_LIVE_RC" -eq 0 ]; then
    NFS_PARTIAL_NOTE="partially assessed — /etc/exports existence and read state could not be established; live exportfs evidence follows"
  elif [ "$NFS_CONFIG_RC" -eq 0 ] && [ "$NFS_LIVE_RC" -ne 0 ]; then
    NFS_PARTIAL_NOTE="partially assessed — current exportfs listing failed; configured /etc/exports evidence follows"
  elif [ "$NFS_CONFIG_RC" -eq 0 ] && [ "$NFS_LIVE_UNASSESSED" -eq 1 ]; then
    NFS_PARTIAL_NOTE="partially assessed — current exportfs listing had no classifiable evidence (rc=0); configured /etc/exports evidence follows"
  fi

  if [ "$NFS_GAP_COUNT" -gt 0 ]; then
    NFS_OBS="not assessed — NFS export evidence was conflicting or unparseable (etc_exports rc=$NFS_CONFIG_RC; exportfs rc=$NFS_LIVE_RC)"
    NFS_OBS="${NFS_OBS}:
${NFS_GAP_EVIDENCE}"
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "$NFS_OBS" \
        "At least one non-comment evidence line was not exactly a /path [-options] export definition, or the same path had conflicting definitions, so PTxray cannot claim the export set was safely assessed." \
        "inspect /etc/exports and the no-argument exportfs listing, resolve conflicting definitions or diagnostics, then rerun PTxray." "cis-l1"
  elif [ "$NFS_HIGH_COUNT" -gt 0 ]; then
    NFS_OBS=$NFS_EVIDENCE
    if [ -n "$NFS_PARTIAL_NOTE" ]; then
      NFS_OBS="${NFS_PARTIAL_NOTE}
${NFS_OBS}"
    fi
    if [ "$NFS_CONFIGURED_ONLY" -eq 1 ]; then
      NFS_OBS="${NFS_OBS}
configured-but-not-live: $NFS_CONFIG_COUNT uncommented /etc/exports line(s); exportfs listed no current exports"
    fi
    add security nfs_exports "NFS exports" FAIL high "$NFS_OBS" \
        "One or more NFS export definitions map anonymous requests to UID 0 or grant root privileges beyond a specific host or IP address." \
        "remove anon=0 and restrict every root= list to explicit trusted hostnames or IP addresses; then re-export the corrected definitions during an approved change." "cis-l1"
  elif [ "$NFS_MED_COUNT" -gt 0 ] ||
      [ "$NFS_RO_UNRESTRICTED_COUNT" -gt 0 ]; then
    NFS_OBS=$NFS_EVIDENCE
    if [ -n "$NFS_PARTIAL_NOTE" ]; then
      NFS_OBS="${NFS_PARTIAL_NOTE}
${NFS_OBS}"
    fi
    if [ "$NFS_CONFIGURED_ONLY" -eq 1 ]; then
      NFS_OBS="${NFS_OBS}
configured-but-not-live: $NFS_CONFIG_COUNT uncommented /etc/exports line(s); exportfs listed no current exports"
    fi
    add security nfs_exports "NFS exports" WARN med "$NFS_OBS" \
        "One or more exports have no access= client restriction. Writable or default-mode exports expose writes, while read-only exports remain mountable by any client that can reach the NFS service." \
        "add an explicit access= host list and use ro unless the clients genuinely require writes; re-export only through the normal approved change process." "cis-l1"
  elif [ "$NFS_CONFIG_ABSENT" -eq 1 ] &&
      [ "$NFS_LIVE_RC" -eq 0 ] && [ "$NFS_LIVE_NO_EXPORTS" -eq 1 ]; then
    add security nfs_exports "NFS exports" PASS high \
        "this host exports no filesystems" \
        "No /etc/exports definition file exists and the current exportfs listing confirms that nothing is exported." \
        "n/a" "cis-l1"
  elif [ "$NFS_CONFIG_UNREADABLE" -eq 1 ] &&
      [ "$NFS_LIVE_RC" -ne 0 ]; then
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "not assessed — both NFS evidence reads failed (/etc/exports exit=$NFS_CONFIG_RC; exportfs exit=$NFS_LIVE_RC)" \
        "Neither configured nor current NFS export evidence was readable, so absence of exports and safe export options cannot be established." \
        "restore read access to /etc/exports and the no-argument exportfs listing, then re-run PTxray." "cis-l1"
  elif [ "$NFS_CONFIG_ABSENT" -eq 1 ] && [ "$NFS_LIVE_RC" -ne 0 ]; then
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "not assessed — /etc/exports is absent and the current exportfs listing failed (exit=$NFS_LIVE_RC)" \
        "Neither dormant export definitions nor the active export set could be established." \
        "determine whether this host should have an /etc/exports definition file, restore access to the no-argument exportfs listing, and re-run PTxray." "cis-l1"
  elif [ "$NFS_CONFIG_RC" -ne 0 ] && [ "$NFS_LIVE_RC" -ne 0 ]; then
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "not assessed — /etc/exports existence and read state could not be established (existence exit=$NFS_CONFIG_EXISTS_RC; read exit=$NFS_CONFIG_RC), and exportfs failed (exit=$NFS_LIVE_RC)" \
        "The definition-file state and current NFS export set are both unknown." \
        "verify whether /etc/exports exists, establish the no-argument exportfs listing, and re-run PTxray." "cis-l1"
  elif [ "$NFS_CONFIG_ABSENT" -eq 1 ] && [ "$NFS_LIVE_COUNT" -gt 0 ]; then
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "not assessed — /etc/exports is absent while the current exportfs listing contains $NFS_LIVE_COUNT active export line(s)" \
        "Active exports were observed, but without the definition file PTxray cannot establish whether dormant exports exist or whether definitions are managed elsewhere." \
        "determine how this host's active NFS exports are managed; restore or recreate /etc/exports if appropriate, then re-run PTxray." "cis-l1"
  elif [ "$NFS_CONFIG_ABSENT" -eq 1 ]; then
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "not assessed — /etc/exports is absent; the current exportfs evidence did not establish the exact no-export state" \
        "The definition file is missing and the live evidence was not sufficient to prove that this host exports no filesystems." \
        "determine whether this host should have an /etc/exports definition file, verify the complete no-argument exportfs output, and re-run PTxray." "cis-l1"
  elif [ "$NFS_CONFIG_UNREADABLE" -eq 1 ]; then
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "not assessed — /etc/exports read failed (exit=$NFS_CONFIG_RC); no unsafe option was established from the current exportfs listing" \
        "The live listing alone did not establish an unsafe export, but unreadable configuration can contain dormant definitions that later become active." \
        "restore read access to /etc/exports and re-run PTxray." "cis-l1"
  elif [ "$NFS_CONFIG_RC" -ne 0 ]; then
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "not assessed — /etc/exports existence and read state could not be established (existence exit=$NFS_CONFIG_EXISTS_RC; read exit=$NFS_CONFIG_RC)" \
        "The live listing alone did not establish an unsafe export, and the configured export state remains unknown." \
        "verify whether /etc/exports exists and can be captured, then re-run PTxray." "cis-l1"
  elif [ "$NFS_LIVE_RC" -ne 0 ]; then
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "not assessed — current exportfs listing failed (exit=$NFS_LIVE_RC); no unsafe option was established from /etc/exports" \
        "The configuration alone did not establish an unsafe export, but the unreadable live listing can contain currently exported state not represented by that file." \
        "restore access to the no-argument exportfs listing and re-run PTxray." "cis-l1"
  elif [ "$NFS_LIVE_UNASSESSED" -eq 1 ]; then
    add security nfs_exports "NFS exports" NOT_ASSESSED high \
        "$NFS_LIVE_GAP_REASON; no unsafe option was established from /etc/exports" \
        "A successful live-listing capture must contain export rows or the exact AIX no-export sentinel before absence of current exports can be established." \
        "rerun the no-argument exportfs listing, verify its complete stdout and return code, then re-run PTxray." "cis-l1"
  elif [ "$NFS_CONFIGURED_ONLY" -eq 1 ]; then
    add security nfs_exports "NFS exports" WARN low \
        "configured-but-not-live: $NFS_CONFIG_COUNT uncommented /etc/exports line(s); exportfs listed no current exports" \
        "NFS exports are configured but were not present in the current exportfs listing; the configuration can become live when NFS is started or exports are refreshed." \
        "confirm whether these exports are intentionally dormant; remove stale definitions or activate only the intended host-restricted exports during an approved change." "cis-l1"
  elif [ "$NFS_TOTAL_COUNT" -eq 0 ] &&
      { [ "$NFS_LIVE_NO_EXPORTS" -eq 1 ] ||
        [ "$NFS_LIVE_COMMENT_ONLY" -eq 1 ]; }; then
    add security nfs_exports "NFS exports" PASS high \
        "NFS server not exporting" \
        "No uncommented configured export and no current exportfs entry was observed." \
        "n/a" "cis-l1"
  elif [ "$NFS_RO_COUNT" -eq "$NFS_TOTAL_COUNT" ]; then
    add security nfs_exports "NFS exports" PASS high \
        "$NFS_TOTAL_COUNT export line(s) assessed; read-only and host-restricted by parsed access= lists" \
        "Every observed export is read-only, client-restricted, and has no unsafe root or anonymous UID 0 mapping." \
        "n/a" "cis-l1"
  else
    add security nfs_exports "NFS exports" PASS high \
        "$NFS_TOTAL_COUNT export line(s) assessed; host-restricted by parsed access= lists; $NFS_RO_COUNT read-only" \
        "Every observed export has a non-empty access= client list, and no export grants root broadly or maps anonymous requests to UID 0." \
        "n/a" "cis-l1"
  fi
}

function standalone_run {
  standalone_check
}

standalone_main "$@"
exit $?
