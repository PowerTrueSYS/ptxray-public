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

AIXRAY_TOOL=ck-software-inventory

# Shared software-inventory capture for its standalone fact and finding slices.
function capture_cap_lslpp_qcl {
  typeset CIS_PACKAGE_PROFILE
  LSLPPQ=$(aix lslpp_qcL lslpp -qcL); LSLPPQ_RC=$?

  CIS_PACKAGE_PREPARED=1
  CIS_PACKAGE_READY=0
  CIS_PACKAGE_CLEAN=0
  CIS_PACKAGE_ROWS=""
  CIS_PACKAGE_REASON=""
  case "${LSLPPQ_RC:-}" in
    0)
      if [ -z "${LSLPPQ:-}" ]; then
        CIS_PACKAGE_REASON="capture returned empty output"
      else
        CIS_PACKAGE_PROFILE=$(printf '%s\n' "$LSLPPQ" | awk -F: '
          function usable(value) { return value != "" && value !~ /[[:cntrl:]]/ }
          /^[ \t\r]*$/ { next }
          {
            nonblank++
            if ($0 !~ /^[ \t]*#/ && NF >= 6 && usable($1) && usable($2) &&
                usable($3) && $6 ~ /^(A|B|C|E|O|[?])$/) {
              valid_count++
              if ($2 ~ /^bos[.]rte([.]|$)/ && !bos[$2]++) bos_family_count++
            } else invalid_count++
          }
          END {
            printf "%d:%d:%d:%d\n", nonblank+0, valid_count+0,
              bos_family_count+0, invalid_count+0
          }
        ')
        CIS_PACKAGE_NONBLANK=$(printf '%s\n' "$CIS_PACKAGE_PROFILE" | awk -F: '{print $1+0}')
        CIS_PACKAGE_VALID=$(printf '%s\n' "$CIS_PACKAGE_PROFILE" | awk -F: '{print $2+0}')
        CIS_PACKAGE_BOS=$(printf '%s\n' "$CIS_PACKAGE_PROFILE" | awk -F: '{print $3+0}')
        CIS_PACKAGE_INVALID=$(printf '%s\n' "$CIS_PACKAGE_PROFILE" | awk -F: '{print $4+0}')
        if [ "$CIS_PACKAGE_VALID" -eq 0 ]; then
          CIS_PACKAGE_REASON="capture had no structurally valid rows"
        elif [ "$CIS_PACKAGE_VALID" -lt 50 ] || [ "$CIS_PACKAGE_BOS" -lt 3 ]; then
          CIS_PACKAGE_REASON="capture was implausibly small ($CIS_PACKAGE_VALID structurally valid rows; minimum 50, $CIS_PACKAGE_BOS distinct bos.rte filesets)"
        else
          CIS_PACKAGE_ROWS=$(printf '%s\n' "$LSLPPQ" | awk -F: '
            function usable(value) { return value != "" && value !~ /[[:cntrl:]]/ }
            $0 !~ /^[ \t]*#/ && NF >= 6 && usable($1) && usable($2) &&
              usable($3) && $6 ~ /^(A|B|C|E|O|[?])$/ { print $2 }
          ')
          CIS_PACKAGE_READY=1
          if [ "$CIS_PACKAGE_INVALID" -eq 0 ]; then
            CIS_PACKAGE_CLEAN=1
          else
            CIS_PACKAGE_REASON="capture contained $CIS_PACKAGE_INVALID malformed row(s)"
          fi
        fi
      fi
      ;;
    '') CIS_PACKAGE_REASON="return code was not confirmed" ;;
    *) CIS_PACKAGE_REASON="capture failed (rc=${LSLPPQ_RC})" ;;
  esac
}

_AIXRAY_SESSION_KEYS=""
# Emit one JSON member named "software" from the lslpp -qcL capture already
# held by the patch checks. This module also contributes the corresponding
# assessment finding; the integration build owns both spine calls.
function software_inventory_emit_gap {
  typeset SI_FATAL_REASON
  SI_FATAL_REASON=$1

  printf '%s\n' "$SI_FATAL_REASON" | awk '
    BEGIN {
      classification_gap = "ISV/workload classification uses explicit IBM Java, Python, and Perl lpp_source/name-pair heuristics; every other fileset remains UNCLASSIFIED."
      unmanaged_gap = "Software not registered with lslpp -Lc is not assessed."
      business_gap = "Business criticality, active use, and workload coupling are not established by lslpp -Lc and remain NOT_ASSESSED."
      workload_gap = "Only package-managed IBM Java, Python, and Perl runtimes matched by explicit lpp_source/name-pair heuristics are normalized; package publisher/provenance remains NOT_ASSESSED, and absence does not prove that no other ISV or workload software exists."
    }

    function json_escape(value, result, character) {
      result = ""
      while (value != "") {
        character = substr(value, 1, 1)
        value = substr(value, 2)
        if (character == "\\") {
          result = result "\\\\"
        } else if (character == "\"") {
          result = result "\\\""
        } else if (character == "\t") {
          result = result "\\t"
        } else if (character == "\r") {
          result = result "\\r"
        } else {
          result = result character
        }
      }
      return result
    }

    {
      if (NR > 1) reason = reason "\\n"
      reason = reason $0
    }

    END {
      printf "\"software\":{"
      printf "\"status\":\"NOT_ASSESSED\",\"platform\":\"AIX\","
      printf "\"reason\":\"%s\",", json_escape(reason)
      printf "\"source\":{\"capture\":\"lslpp_qcL\",\"command\":\"lslpp -qcL\","
      printf "\"format\":\"lslpp -Lc colon-delimited (headings suppressed)\",\"rc\":null},"

      printf "\"filesets\":{"
      printf "\"status\":\"NOT_ASSESSED\",\"reason\":\"%s\",", json_escape(reason)
      printf "\"captured_count\":null,\"emitted_count\":null,"
      printf "\"invalid_row_count\":null,\"invalid_row_marker\":null,"
      printf "\"omitted_count\":null,\"truncated\":null,"
      printf "\"truncation_marker\":null,\"items\":null},"

      printf "\"isv_workloads\":{"
      printf "\"status\":\"NOT_ASSESSED\",\"reason\":\"%s\",", json_escape(reason)
      printf "\"basis\":null,\"detected_count\":null,"
      printf "\"emitted_count\":null,\"omitted_count\":null,"
      printf "\"truncated\":null,\"truncation_marker\":null,\"items\":null,"
      printf "\"gap\":\"%s\"},", json_escape(workload_gap)
      printf "\"gaps\":[\"%s\",\"%s\",\"%s\"]}", \
        json_escape(classification_gap), json_escape(unmanaged_gap), \
        json_escape(business_gap)
    }
  '
}

function emit_fact_software {
  typeset SI_FILESET_LIMIT SI_WORKLOAD_LIMIT SI_EVIDENCE_LIMIT
  typeset SI_RC SI_CONFIRMED SI_AWK_RC SI_JSON SI_AWK_STATUS SI_JSON_OK

  SI_FILESET_LIMIT=${1:-1000}
  case "$SI_FILESET_LIMIT" in
    [1-9]|[1-9][0-9]|[1-9][0-9][0-9]|1000) ;;
    *) SI_FILESET_LIMIT=1000 ;;
  esac

  SI_WORKLOAD_LIMIT=${2:-100}
  case "$SI_WORKLOAD_LIMIT" in
    [1-9]|[1-9][0-9]|100) ;;
    *) SI_WORKLOAD_LIMIT=100 ;;
  esac

  SI_EVIDENCE_LIMIT=${3:-25}
  case "$SI_EVIDENCE_LIMIT" in
    [1-9]|1[0-9]|2[0-5]) ;;
    *) SI_EVIDENCE_LIMIT=25 ;;
  esac

  SI_RC=${LSLPPQ_RC:-}
  case "$SI_RC" in
    [0-9]|[0-9][0-9]|[0-9][0-9][0-9])
      SI_CONFIRMED=1
      SI_AWK_RC=$SI_RC
      ;;
    *)
      SI_CONFIRMED=0
      SI_AWK_RC=0
      ;;
  esac

  SI_JSON=$(printf '%s\n' "${LSLPPQ:-}" | awk -F: \
    -v confirmed="$SI_CONFIRMED" -v capture_rc="$SI_AWK_RC" \
    -v max_rows="$SI_FILESET_LIMIT" \
    -v max_workloads="$SI_WORKLOAD_LIMIT" \
    -v max_evidence="$SI_EVIDENCE_LIMIT" '
    BEGIN {
      state_name["A"] = "APPLIED"
      state_name["B"] = "BROKEN"
      state_name["C"] = "COMMITTED"
      state_name["E"] = "EFIX_LOCKED"
      state_name["O"] = "OBSOLETE"
      state_name["?"] = "INCONSISTENT"

      classification_gap = "ISV/workload classification uses explicit IBM Java, Python, and Perl lpp_source/name-pair heuristics; every other fileset remains UNCLASSIFIED."
      unmanaged_gap = "Software not registered with lslpp -Lc is not assessed."
      business_gap = "Business criticality, active use, and workload coupling are not established by lslpp -Lc and remain NOT_ASSESSED."
      workload_gap = "Only package-managed IBM Java, Python, and Perl runtimes matched by explicit lpp_source/name-pair heuristics are normalized; package publisher/provenance remains NOT_ASSESSED, and absence does not prove that no other ISV or workload software exists."
    }

    function usable_field(value) {
      return value != "" && value !~ /[[:cntrl:]]/
    }

    function json_escape(value, result, character) {
      result = ""
      while (value != "") {
        character = substr(value, 1, 1)
        value = substr(value, 2)
        if (character == "\\") {
          result = result "\\\\"
        } else if (character == "\"") {
          result = result "\\\""
        } else {
          result = result character
        }
      }
      return result
    }

    function remember_workload(product_id, product_name, category,
                               version, fileset, key, evidence_key, number) {
      key = product_id SUBSEP version
      if (!(key in workload_seen)) {
        workload_seen[key] = 1
        workload_order[++workload_count] = key
        workload_id[key] = product_id
        workload_name[key] = product_name
        workload_category[key] = category
        workload_version[key] = version
      }

      evidence_key = key SUBSEP fileset
      if (!(evidence_key in evidence_seen)) {
        evidence_seen[evidence_key] = 1
        number = ++workload_evidence_count[key]
        workload_evidence[key SUBSEP number] = fileset
      }
    }

    function classify(row, lpp_source, fileset, version, product_id) {
      product_id = ""
      if (lpp_source ~ /^Java[0-9_]+\.(jre|sdk)$/ &&
          fileset == lpp_source) {
        product_id = "ibm-java"
        remember_workload(product_id, "IBM Java", "runtime", version, fileset)
      } else if ((lpp_source ~ /^python[0-9]+$/ ||
                  lpp_source ~ /^python[0-9]+\.[0-9]+$/ ||
                  lpp_source ~ /^python[0-9]+\.[0-9]+\.base$/) &&
                 (fileset == lpp_source ||
                  index(fileset, lpp_source "-") == 1)) {
        product_id = "python"
        remember_workload(product_id, "Python", "runtime", version, fileset)
      } else if (lpp_source == "perl.rte" && fileset == lpp_source) {
        product_id = "perl"
        remember_workload(product_id, "Perl", "runtime", version, fileset)
      }

      if (product_id == "") {
        row_class[row] = "UNCLASSIFIED"
        row_product[row] = ""
      } else {
        row_class[row] = "WORKLOAD_RUNTIME"
        row_product[row] = product_id
      }
    }

    function emit_gaps() {
      printf "\"gaps\":[\"%s\",\"%s\",\"%s\"]", classification_gap, unmanaged_gap, business_gap
    }

    function emit_not_assessed(reason, rc_json) {
      printf "\"software\":{"
      printf "\"status\":\"NOT_ASSESSED\",\"platform\":\"AIX\","
      printf "\"reason\":\"%s\",", reason
      printf "\"source\":{\"capture\":\"lslpp_qcL\",\"command\":\"lslpp -qcL\","
      printf "\"format\":\"lslpp -Lc colon-delimited (headings suppressed)\",\"rc\":%s},", rc_json

      printf "\"filesets\":{"
      printf "\"status\":\"NOT_ASSESSED\",\"reason\":\"%s\",", reason
      printf "\"captured_count\":null,\"emitted_count\":null,"
      printf "\"invalid_row_count\":null,\"invalid_row_marker\":null,"
      printf "\"omitted_count\":null,\"truncated\":null,"
      printf "\"truncation_marker\":null,\"items\":null},"

      printf "\"isv_workloads\":{"
      printf "\"status\":\"NOT_ASSESSED\",\"reason\":\"%s\",", reason
      printf "\"basis\":null,\"detected_count\":null,"
      printf "\"emitted_count\":null,\"omitted_count\":null,"
      printf "\"truncated\":null,\"truncation_marker\":null,\"items\":null,"
      printf "\"gap\":\"%s\"},", workload_gap
      emit_gaps()
      printf "}"
    }

    /^[ \t\r]*$/ { next }

    {
      saw_nonblank++
      if ($0 !~ /^[ \t]*#/ && NF >= 6 && usable_field($1) && usable_field($2) &&
          usable_field($3) && ($6 in state_name)) {
        row = ++valid_count
        row_lpp[row] = $1
        row_name[row] = $2
        row_version[row] = $3
        row_state_code[row] = $6
        row_state[row] = state_name[$6]
        if ($2 ~ /^bos\.rte(\.|$)/ && !($2 in bos_family_seen)) {
          bos_family_seen[$2] = 1
          bos_family_count++
        }
        classify(row, $1, $2, $3)
      } else {
        invalid_count++
      }
    }

    END {
      if (!confirmed) {
        emit_not_assessed("lslpp -qcL capture return code was not confirmed",
                          "null")
        exit
      }
      if ((capture_rc + 0) != 0) {
        reason = "lslpp -qcL capture failed (rc=" (capture_rc + 0) ")"
        emit_not_assessed(reason, capture_rc + 0)
        exit
      }
      if (valid_count == 0) {
        if (saw_nonblank == 0) {
          reason = "lslpp -qcL capture was empty"
        } else {
          reason = "lslpp -qcL capture had no structurally valid rows (" invalid_count " malformed)"
        }
        emit_not_assessed(reason, "0")
        exit
      }
      if (valid_count < 50 || bos_family_count < 3) {
        reason = "lslpp -qcL capture was implausibly small (" valid_count " structurally valid rows; minimum 50, " (bos_family_count + 0) " distinct bos.rte filesets)"
        emit_not_assessed(reason, "0")
        exit
      }

      emitted_count = valid_count
      if (emitted_count > max_rows) emitted_count = max_rows
      omitted_count = valid_count - emitted_count
      fileset_status = "COMPLETE"
      if (invalid_count > 0 || omitted_count > 0) fileset_status = "PARTIAL"

      fileset_reason = "null"
      if (invalid_count > 0 && omitted_count > 0) {
        fileset_reason = "\"capture contained " invalid_count " malformed rows and output omitted " omitted_count " valid rows\""
      } else if (invalid_count > 0) {
        fileset_reason = "\"capture contained " invalid_count " malformed rows\""
      } else if (omitted_count > 0) {
        fileset_reason = "\"output bounded at " emitted_count " of " valid_count " valid rows\""
      }

      printf "\"software\":{"
      printf "\"status\":\"PARTIAL\",\"platform\":\"AIX\",\"reason\":null,"
      printf "\"source\":{\"capture\":\"lslpp_qcL\",\"command\":\"lslpp -qcL\","
      printf "\"format\":\"lslpp -Lc colon-delimited (headings suppressed)\",\"rc\":0},"

      printf "\"filesets\":{"
      printf "\"status\":\"%s\",\"reason\":%s,", fileset_status, fileset_reason
      printf "\"captured_count\":%d,\"emitted_count\":%d,", valid_count, emitted_count
      printf "\"invalid_row_count\":%d,", invalid_count
      if (invalid_count > 0) {
        if (invalid_count == 1) {
          printf "\"invalid_row_marker\":\"1 malformed row not emitted\","
        } else {
          printf "\"invalid_row_marker\":\"%d malformed rows not emitted\",", invalid_count
        }
      } else {
        printf "\"invalid_row_marker\":null,"
      }
      printf "\"omitted_count\":%d,", omitted_count
      if (omitted_count > 0) {
        printf "\"truncated\":true,"
        if (omitted_count == 1) {
          printf "\"truncation_marker\":\"1 more fileset not emitted (limit %d)\",", max_rows
        } else {
          printf "\"truncation_marker\":\"%d more filesets not emitted (limit %d)\",", omitted_count, max_rows
        }
      } else {
        printf "\"truncated\":false,\"truncation_marker\":null,"
      }

      printf "\"items\":["
      for (row = 1; row <= emitted_count; row++) {
        if (row > 1) printf ","
        printf "{\"lpp_source\":\"%s\",\"name\":\"%s\",", json_escape(row_lpp[row]), json_escape(row_name[row])
        printf "\"version\":\"%s\",\"state_code\":\"%s\",", json_escape(row_version[row]), row_state_code[row]
        printf "\"state\":\"%s\",\"classification\":\"%s\",", row_state[row], row_class[row]
        if (row_product[row] == "") {
          printf "\"normalized_product_id\":null}"
        } else {
          printf "\"normalized_product_id\":\"%s\"}", row_product[row]
        }
      }
      printf "]},"

      printf "\"isv_workloads\":{"
      printf "\"status\":\"PARTIAL\",\"reason\":null,"
      printf "\"basis\":\"package_name_pair_heuristics\","
      workload_emitted = workload_count
      if (workload_emitted > max_workloads) workload_emitted = max_workloads
      workload_omitted = workload_count - workload_emitted
      printf "\"detected_count\":%d,\"emitted_count\":%d,", workload_count, workload_emitted
      printf "\"omitted_count\":%d,", workload_omitted
      if (workload_omitted > 0) {
        printf "\"truncated\":true,"
        if (workload_omitted == 1) {
          printf "\"truncation_marker\":\"1 more workload product not emitted (limit %d)\",", max_workloads
        } else {
          printf "\"truncation_marker\":\"%d more workload products not emitted (limit %d)\",", workload_omitted, max_workloads
        }
      } else {
        printf "\"truncated\":false,\"truncation_marker\":null,"
      }
      printf "\"items\":["
      for (workload = 1; workload <= workload_emitted; workload++) {
        key = workload_order[workload]
        if (workload > 1) printf ","
        printf "{\"product_id\":\"%s\",\"name\":\"%s\",", workload_id[key], workload_name[key]
        printf "\"vendor\":null,\"category\":\"%s\",", workload_category[key]
        evidence_count = workload_evidence_count[key]
        evidence_emitted = evidence_count
        if (evidence_emitted > max_evidence) evidence_emitted = max_evidence
        evidence_omitted = evidence_count - evidence_emitted
        printf "\"version\":\"%s\",", json_escape(workload_version[key])
        printf "\"evidence_count\":%d,\"evidence_emitted_count\":%d,", evidence_count, evidence_emitted
        printf "\"evidence_omitted_count\":%d,", evidence_omitted
        if (evidence_omitted > 0) {
          printf "\"evidence_truncated\":true,"
          if (evidence_omitted == 1) {
            printf "\"evidence_truncation_marker\":\"1 more evidence fileset not emitted (limit %d)\",", max_evidence
          } else {
            printf "\"evidence_truncation_marker\":\"%d more evidence filesets not emitted (limit %d)\",", evidence_omitted, max_evidence
          }
        } else {
          printf "\"evidence_truncated\":false,\"evidence_truncation_marker\":null,"
        }
        printf "\"evidence_filesets\":["
        for (evidence = 1; evidence <= evidence_emitted; evidence++) {
          if (evidence > 1) printf ","
          printf "\"%s\"", json_escape(workload_evidence[key SUBSEP evidence])
        }
        printf "]}"
      }
      printf "],\"gap\":\"%s\"},", workload_gap
      emit_gaps()
      printf "}"
    }
  '); SI_AWK_STATUS=$?
  SI_JSON_OK=0
  case "$SI_JSON" in
    '"software":{'*'}') SI_JSON_OK=1 ;;
  esac
  if [ "$SI_AWK_STATUS" -ne 0 ] || [ -z "$SI_JSON" ] ||
     [ "$SI_JSON_OK" -ne 1 ]; then
    software_inventory_emit_gap \
      "lslpp -qcL software fact emitter failed (rc=$SI_AWK_STATUS)"
  else
    printf '%s' "$SI_JSON"
  fi
}

# The fact emitter deliberately preserves partial inventory. This finding
# separately discloses that inventory is not a currency/use/support assessment.
function check_software_inventory {
  typeset SI_CHECK_RC SI_CHECK_CONFIRMED SI_CHECK_PROFILE
  typeset SI_CHECK_VALID SI_CHECK_BOS SI_CHECK_OBS
  typeset SI_CHECK_MEAN SI_CHECK_FIX

  SI_CHECK_RC=${LSLPPQ_RC:-}
  case "$SI_CHECK_RC" in
    [0-9]|[0-9][0-9]|[0-9][0-9][0-9]) SI_CHECK_CONFIRMED=1 ;;
    *) SI_CHECK_CONFIRMED=0 ;;
  esac

  if [ "$SI_CHECK_CONFIRMED" -ne 1 ]; then
    SI_CHECK_OBS="not assessed — lslpp -qcL capture return code was not confirmed"
    SI_CHECK_MEAN="Without a confirmed inventory-source result, installed software cannot be assessed for completeness, support, active use, or business criticality."
    SI_CHECK_FIX="capture 'lslpp -qcL' with its return code and rerun PTxray."
  elif [ "$SI_CHECK_RC" -ne 0 ]; then
    SI_CHECK_OBS="not assessed — lslpp -qcL capture failed (rc=$SI_CHECK_RC)"
    SI_CHECK_MEAN="The installed-fileset inventory source failed, so software currency and workload coverage could not be assessed."
    SI_CHECK_FIX="restore access to 'lslpp -qcL' and rerun PTxray."
  else
    SI_CHECK_PROFILE=$(printf '%s\n' "${LSLPPQ:-}" | awk -F: '
      function usable(value) {
        return value != "" && value !~ /[[:cntrl:]]/
      }
      /^[ \t\r]*$/ { next }
      {
        nonblank++
        if ($0 !~ /^[ \t]*#/ && NF >= 6 && usable($1) && usable($2) &&
            usable($3) && $6 ~ /^(A|B|C|E|O|[?])$/) {
          valid++
          if ($2 ~ /^bos[.]rte([.]|$)/ && !bos[$2]++) bos_count++
        }
      }
      END { printf "%d:%d:%d\n", nonblank+0, valid+0, bos_count+0 }
    ')
    SI_CHECK_VALID=$(printf '%s\n' "$SI_CHECK_PROFILE" |
      awk -F: '{print $2+0}')
    SI_CHECK_BOS=$(printf '%s\n' "$SI_CHECK_PROFILE" |
      awk -F: '{print $3+0}')
    if [ "$SI_CHECK_VALID" -eq 0 ]; then
      if [ "${SI_CHECK_PROFILE%%:*}" -eq 0 ]; then
        SI_CHECK_OBS="not assessed — lslpp -qcL capture was empty"
      else
        SI_CHECK_OBS="not assessed — lslpp -qcL capture had no structurally valid rows"
      fi
      SI_CHECK_MEAN="No trustworthy installed-fileset inventory was available, so software currency and workload coverage could not be assessed."
      SI_CHECK_FIX="capture the complete colon-delimited output of 'lslpp -qcL' and rerun PTxray."
    elif [ "$SI_CHECK_VALID" -lt 50 ] || [ "$SI_CHECK_BOS" -lt 3 ]; then
      SI_CHECK_OBS="not assessed — lslpp -qcL capture was implausibly small ($SI_CHECK_VALID structurally valid rows; minimum 50, $SI_CHECK_BOS distinct bos.rte filesets)"
      SI_CHECK_MEAN="The capture is too small to represent a normal AIX installed-fileset inventory, so absence of software or workload components cannot be trusted."
      SI_CHECK_FIX="supply a complete 'lslpp -qcL' capture and rerun PTxray."
    else
      SI_CHECK_OBS="not assessed — $SI_CHECK_VALID installed filesets were inventoried, but unmanaged software, active use, support entitlement, and business criticality were not established"
      SI_CHECK_MEAN="A package inventory does not identify software installed outside lslpp, prove which workloads are active, or establish their support and business requirements."
      SI_CHECK_FIX="supplement lslpp inventory with the approved software catalog, runtime/process evidence, support data, and workload ownership records."
    fi
  fi

  add patch software_inventory "Software inventory coverage" \
    NOT_ASSESSED high "$SI_CHECK_OBS" "$SI_CHECK_MEAN" "$SI_CHECK_FIX"
}

function standalone_run {
  capture_cap_lslpp_qcl || :
  check_software_inventory
}

standalone_main "$@"
exit $?
