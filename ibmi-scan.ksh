#!/bin/ksh
# Operator one-shot: compose IBM i doors and exec dest render doors.
# Do not inline their bodies. ksh88 / PASE. ksh and POSIX awk only.
set -u
PATH=/QOpenSys/usr/bin:/usr/bin:/bin:/usr/sbin:/sbin:/QOpenSys/pkgs/bin
export PATH
unset ENV BASH_ENV CDPATH
unset OPENSSL_CONF OPENSSL_CONF_INCLUDE OPENSSL_MODULES OPENSSL_ENGINES
unset OPENSSL_TRACE OPENSSL_MALLOC_FD OPENSSL_MALLOC_FAILURES
unset OPENSSL_MALLOC_SEED CTLOG_FILE RANDFILE
unset LIBPATH LD_LIBRARY_PATH LD_PRELOAD LD_AUDIT SHLIB_PATH
unset LDR_PRELOAD LDR_PRELOAD64
unset DYLD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH DYLD_INSERT_LIBRARIES
unset DYLD_FRAMEWORK_PATH DYLD_FALLBACK_FRAMEWORK_PATH
LC_ALL=C
export LC_ALL

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd) || exit 1

# USAGE --compliance alts come from the one VOCAB in resolve-groups.
# Never hand-list group names. Layouts match resolve_door:
#   emit   resolve-groups.ksh beside this runner
#   dist   ../compose/resolve-groups.ksh
#   source ../../compose/resolve-groups/run.ksh
RESOLVE=
if [ -f "$HERE/resolve-groups.ksh" ]; then
  RESOLVE=$HERE/resolve-groups.ksh
elif [ -f "$HERE/../compose/resolve-groups.ksh" ]; then
  RESOLVE=$HERE/../compose/resolve-groups.ksh
elif [ -f "$HERE/../../compose/resolve-groups/run.ksh" ]; then
  RESOLVE=$HERE/../../compose/resolve-groups/run.ksh
fi
USAGE_GROUPS=
if [ -n "$RESOLVE" ]; then
  USAGE_GROUPS=$(ksh "$RESOLVE" --print-usage ibmi-scan) || exit $?
  if [ -z "$USAGE_GROUPS" ]; then
    echo "ibmi-scan: cannot read group vocabulary" >&2
    exit 2
  fi
fi
# No resolver → no fabricated group list. Omit --compliance alts from
# fallback usage; a supplied value is still rejected at parse (fail closed).
if [ -n "$USAGE_GROUPS" ]; then
  COMPLIANCE_USAGE=' [--compliance '"$USAGE_GROUPS"']'
else
  COMPLIANCE_USAGE=
fi
USAGE='usage: ibmi-scan [--html] [--json] [--all]'"$COMPLIANCE_USAGE"' --out DIR [--offline]
  --all                        complete IBM i catalog (default); includes Level 1, Level 2, and operations
  --out DIR                    writes report.html, report.json, scan.ptx, ptxray-ibmi.json, facts, producers.tsv
  --offline                    cache-only air-gapped run (PTXRAY_OFFLINE=1 does the same)
PTXRAY_IBMI_FIRMWARE_CHECK=off forces ck-cur-firmware to NOT ASSESSED (firmware currency not assessed: disabled). Default is on when the IBM FLRT firmware list is usable.
PTxray downloads the latest definitions by default. Opt out with --offline (cache only). A source that cannot be fetched is NOT ASSESSED for the checks that need it; the scan continues.'

PTXRAY_RUNNER_VERSION="1.9.0"

WANT_HTML=0
WANT_JSON=0
COMPLIANCE=
OUT_DIR=
DEFS_OFFLINE=0
DEFS_OFFLINE_SEEN=0
BUNDLE=
DEFS_SOURCE=
DEFS_WARN_FORWARDED=0
PTXRAY_DEFS_EXPORT=0
MENU_MODE=0
if [ "${PTXRAY_OFFLINE:-0}" = 1 ]; then
  DEFS_OFFLINE=1
fi

if [ $# -eq 0 ]; then
  if [ -t 0 ] && [ -t 1 ]; then
    MENU_MODE=1
  else
    echo "ibmi-scan: $USAGE" >&2
    exit 2
  fi
fi

while [ $# -gt 0 ]; do
  case "$1" in
    --all)
      if [ -n "$COMPLIANCE" ]; then
        echo "ibmi-scan: choose either --all or --compliance" >&2
        exit 2
      fi
      COMPLIANCE=all
      shift
      ;;
    --html)
      if [ "$WANT_HTML" -eq 1 ]; then
        echo "ibmi-scan: $USAGE" >&2
        exit 2
      fi
      WANT_HTML=1
      shift
      ;;
    --json)
      if [ "$WANT_JSON" -eq 1 ]; then
        echo "ibmi-scan: $USAGE" >&2
        exit 2
      fi
      WANT_JSON=1
      shift
      ;;
    --compliance)
      shift
      case "${1:-}" in
        ""|--*) echo "ibmi-scan: $USAGE" >&2; exit 2 ;;
      esac
      case "|$USAGE_GROUPS|" in
        *"|$1|"*) ;;
        *) echo "ibmi-scan: $USAGE" >&2; exit 2 ;;
      esac
      if [ -n "$COMPLIANCE" ]; then
        echo "ibmi-scan: $USAGE" >&2
        exit 2
      fi
      COMPLIANCE=$1
      shift
      ;;
    --out)
      shift
      case "${1:-}" in
        ""|--*) echo "ibmi-scan: $USAGE" >&2; exit 2 ;;
      esac
      if [ -n "$OUT_DIR" ]; then
        echo "ibmi-scan: $USAGE" >&2
        exit 2
      fi
      OUT_DIR=$1
      shift
      ;;
    --offline)
      if [ "$DEFS_OFFLINE_SEEN" -eq 1 ]; then
        echo 'ibmi-scan: duplicate --offline' >&2
        exit 2
      fi
      DEFS_OFFLINE_SEEN=1
      DEFS_OFFLINE=1
      shift
      ;;
    *)
      echo "ibmi-scan: $USAGE" >&2
      exit 2
      ;;
  esac
done

if [ "$MENU_MODE" -eq 1 ]; then
  printf '%s\n' \
    'PTxray downloads the latest definitions by default. Opt out with --offline (cache only).' \
    '  1. Update definitions now (default)' \
    '  2. Use the last cached copy' >&2
  printf 'Definitions [1]: ' >&2
  IFS= read -r MENU_ANSWER || exit 2
  case "${MENU_ANSWER:-1}" in
    1) ;;
    2) DEFS_OFFLINE=1 ;;
    *) echo 'ibmi-scan: choose 1 or 2' >&2; exit 2 ;;
  esac
  printf 'Assessment standard (%s) [all]: ' "$USAGE_GROUPS" >&2
  IFS= read -r COMPLIANCE || exit 2
  [ -n "$COMPLIANCE" ] || COMPLIANCE=all
  case "|$USAGE_GROUPS|" in
    *"|$COMPLIANCE|"*) ;;
    *) echo 'ibmi-scan: unknown assessment standard' >&2; exit 2 ;;
  esac
  DEFAULT_OUT=./ptxray-ibmi-report-$(date +%Y%m%d-%H%M%S)-$$
  printf 'Report directory [%s]: ' "$DEFAULT_OUT" >&2
  IFS= read -r OUT_DIR || exit 2
  [ -n "$OUT_DIR" ] || OUT_DIR=$DEFAULT_OUT
  case "$OUT_DIR" in -*) OUT_DIR=./$OUT_DIR ;; esac
  umask 077
  mkdir -p "$OUT_DIR" || exit 2
  WANT_HTML=1
  WANT_JSON=1
fi

[ -n "$COMPLIANCE" ] || COMPLIANCE=all
if [ -z "$OUT_DIR" ]; then
  echo "ibmi-scan: $USAGE" >&2
  exit 2
fi

if [ "$WANT_HTML" -eq 0 ] && [ "$WANT_JSON" -eq 0 ]; then
  WANT_HTML=1
fi

function resolve_door {
  # resolve_door EMIT_NAME SOURCE_PATH [DIST_PATH]
  #
  # Probe each door by its own name, the way tools.d/runner/aixray/run.ksh
  # does, instead of inferring one layout from a single sentinel. Three
  # layouts have to resolve:
  #
  #   emit / test   every door sits beside this runner as EMIT_NAME
  #   dist          the same, except the compose front door: build/emit-dest.sh
  #                 writes this runner to dist/tools/ while
  #                 build/emit-compose.sh writes compose to
  #                 dist/compose/ibmi.ksh, so compose passes that relative
  #                 path as DIST_PATH
  #   source        tools.d, where the door is SOURCE_PATH under $HERE
  #
  # The old form keyed every door off a co-located compose.ksh, which no build
  # target ever writes; in dist/tools/ that meant every door resolved to a
  # repo-root path that does not exist there and the shipped runner could
  # resolve nothing at all.
  if [ -f "$HERE/$1" ]; then
    printf '%s\n' "$HERE/$1"
  elif [ -n "${3:-}" ] && [ -f "$HERE/$3" ]; then
    printf '%s\n' "$HERE/$3"
  else
    printf '%s\n' "$HERE/$2"
  fi
}

function resolve_data {
  # resolve_data DIST_PATH SOURCE_PATH -> shipped data file for this layout
  #
  # dist/data/manifests.tsv is generated by build/emit-dest.sh from
  # tools.d/checks, because rpt-manifest-tsv reads a source tree that does not
  # exist on a scanned box. In the dist layout it sits beside dist/tools; in
  # the source tree the build writes it to the repo's own dist/data.
  if [ -f "$HERE/$1" ]; then
    printf '%s\n' "$HERE/$1"
  else
    printf '%s\n' "$HERE/$2"
  fi
}

function require_door {
  # require_door PATH
  if [ ! -f "$1" ]; then
    echo "ibmi-scan: missing $1" >&2
    exit 2
  fi
}

function require_render_door {
  # require_render_door PATH SOURCE_DIR
  # Typed refusal for the 1.4 render chain. The 1.3 renderer is retired: when
  # the chain is absent the HTML step refuses, it never falls back silently.
  if [ ! -f "$1" ]; then
    echo "render: 1.4 chain not present ($2)" >&2
    exit 4
  fi
}

function refuse {
  echo "ibmi-scan: $1" >&2
  exit 4
}

function resolve_ptxray_defs {
  # Only the source checkout or extracted same-release bundle supplies code.
  typeset runtime pin candidate
  case "$HERE" in
    */tools.d/ibmi/scan)
      runtime=$HERE/../../lib/flrtvc-runtime.ksh
      pin=$HERE/../../../dist/data/definitions-downloader.sha256
      candidate=$HERE/../../../ptxray-defs.sh
      ;;
    *)
      runtime=$HERE/../lib/flrtvc-runtime.ksh
      pin=$HERE/../data/definitions-downloader.sha256
      candidate=$HERE/../../ptxray-defs.sh
      ;;
  esac
  [ -f "$runtime" ] && [ ! -L "$runtime" ] || return 1
  . "$runtime" || return 1
  fv_stage_downloader "$candidate" "$pin" "$WORKDIR" || {
    echo 'ibmi-scan: same-release definitions downloader or digest pin is unsafe; helper not executed' >&2
    return 1
  }
}

function take_bundle {
  # take_bundle PATH SOURCE  -- copy into WORKDIR and record provenance.
  typeset src dest
  src=$1
  DEFS_SOURCE=$2
  if [ ! -f "$src" ] || [ ! -r "$src" ]; then
    echo "ibmi-scan: cannot read $src" >&2
    exit 2
  fi
  dest=$WORKDIR/definitions.bundle
  if ! cp "$src" "$dest"; then
    echo "ibmi-scan: cannot write work dir" >&2
    exit 1
  fi
  BUNDLE=$dest
}

function defs_status_protocol_valid {
  # PTXRAY-DEFS|2|ok|... or PTXRAY-DEFS|2|none|...
  # Any registry-ordered subset of source ids. No length() — ksh88 lint.
  printf '%s\n' "$1" | awk -F'|' '
    function digits(s){return s~/^(0|[1-9][0-9]*)$/}
    function positive(s){return s~/^[1-9][0-9]*$/&&substr(s,19,1)==""}
    function hex64(s, i,c){if(s!~/^[0-9a-f]*$/)return 0;i=0;while(i<64){c=substr(s,i+1,1);if(c=="")return 0;i++};return substr(s,65,1)==""}
    function generation(s, a,n){n=split(s,a,"-");return n==3&&a[1]=="g"&&positive(a[2])&&hex64(a[3])}
    function known(id){return id=="cisa-kev"||id=="ibm-apar-csv"||id=="ibmi-psp-group-levels"||id=="ibm-flrt-firmware"}
    function sources_ok(s, n,i,a,last,pos,id){
      if(s=="") return 0
      n=split(s,a,",")
      last=0
      for(i=1;i<=n;i++){
        id=a[i]
        if(!known(id)) return 0
        pos=0
        if(id=="cisa-kev") pos=1
        else if(id=="ibm-apar-csv") pos=2
        else if(id=="ibmi-psp-group-levels") pos=3
        else if(id=="ibm-flrt-firmware") pos=4
        if(pos<=last) return 0
        last=pos
      }
      return 1
    }
    NR!=1{bad=1}
    NR==1{
      if($1!="PTXRAY-DEFS"||$2!="2") bad=1
      if($3=="ok"){
        if(NF!=9) bad=1
        if($4!="update"&&$4!="cache") bad=1
        if($5!~/^checked_at=/||!digits(substr($5,12))) bad=1
        if($6!~/^age_days=/||!digits(substr($6,10))) bad=1
        if($7!="freshness=current"&&$7!="freshness=stale") bad=1
        if($8!~/^generation=/||!generation(substr($8,12))) bad=1
        if($9!~/^sources=/||!sources_ok(substr($9,9))) bad=1
      } else if($3=="none"){
        if(NF!=6) bad=1
        if($4!="update"&&$4!="cache") bad=1
        if($5!~/^checked_at=/||!digits(substr($5,12))) bad=1
        if($6!="sources=") bad=1
      } else bad=1
    }
    END{exit bad||NR!=1?1:0}'
}

function defs_status_line {
  # Exactly one PTXRAY-DEFS|2|ok or |none status line.
  awk -F'|' '
    $1=="PTXRAY-DEFS" && $2=="2" && ($3=="ok" || $3=="none") {
      if (seen) extra=1
      seen=1
      line=$0
    }
    END { if (!seen || extra) exit 1; print line }
  ' "$1"
}

function invoke_ptxray_defs {
  # invoke_ptxray_defs DEFS_SH OUT ERR [args...]
  typeset defs_sh out_file err_file
  defs_sh=$1
  out_file=$2
  err_file=$3
  shift
  shift
  shift
  if [ -x "$defs_sh" ]; then
    "$defs_sh" "$@" >"$out_file" 2>"$err_file" </dev/null
  else
    ksh "$defs_sh" "$@" >"$out_file" 2>"$err_file" </dev/null
  fi
}

function defs_snapshot_bundle {
  # defs_snapshot_bundle DEFS_SH GENERATION -> path of private snapshot bundle.
  # Success is the envelope plus defs-sources.tsv. A missing payload is
  # that source's door, not a failed snapshot.
  typeset defs_sh gen snapdir rc
  defs_sh=$1
  gen=$2
  snapdir=$WORKDIR/defs-snap
  rm -rf "$snapdir"
  mkdir "$snapdir" || return 1
  invoke_ptxray_defs "$defs_sh" "$WORKDIR/defs-snap.out" "$WORKDIR/defs-snap.err" \
    --snapshot "$gen" "$snapdir"
  rc=$?
  if [ "$rc" -eq 0 ] && [ -f "$snapdir/bundle.ptxray-defs" ] && [ -r "$snapdir/bundle.ptxray-defs" ] \
      && [ -s "$snapdir/defs-sources.tsv" ]; then
    printf '%s\n' "$snapdir/bundle.ptxray-defs"
    return 0
  fi
  return 1
}

function write_ibmi_unavailable_tsv {
  awk 'BEGIN {
    printf "ibmi-psp-group-levels\tunavailable\tnone\t\t\t\t\t\t\t\t\n"
    printf "ibm-flrt-firmware\tunavailable\tnone\t\t\t\t\t\t\t\t\n"
  }' > "$WORKDIR/defs-sources.tsv"
}

function forward_ptxray_lines {
  DEFS_WARN_FORWARDED=0
  [ -f "$1" ] || return 0
  awk '/^ptxray:/ { print }' "$1" >&2
  if grep -q 'Using the copy' "$1" 2>/dev/null; then
    DEFS_WARN_FORWARDED=1
  fi
}

function announce_defs_sources {
  [ -s "$WORKDIR/defs-sources.tsv" ] || write_ibmi_unavailable_tsv
  awk -F '\t' -v forwarded="${DEFS_WARN_FORWARDED:-0}" '
    function label(id) {
      if (id=="cisa-kev") return "CISA KEV list"
      if (id=="ibm-apar-csv") return "IBM APAR feed"
      if (id=="ibmi-psp-group-levels") return "IBM i PSP group levels"
      if (id=="ibm-flrt-firmware") return "IBM FLRT firmware list"
      return id
    }
    function noun(id) { return label(id) }
    function host(id) {
      if (id=="cisa-kev") return "www.cisa.gov"
      if (id=="ibmi-psp-group-levels") return "public.dhe.ibm.com"
      return "esupport.ibm.com"
    }
    function dataword(id) {
      if (id=="cisa-kev") return "CISA data"
      return "IBM data"
    }
    $1=="" || $1 ~ /^#/ { next }
    {
      lab = label($1)
      if ($3=="direct" || $3=="cache") {
        when = $6
        if (when=="") when = $7
        if (when=="") when = "unknown"
        age = $5
        if (age=="") age = "0"
        printf "ptxray: data: %s %s, %s, age %sd\n", lab, when, $3, age
        if ($3=="cache" && $11!="" && forwarded==0) {
          ymd = substr($4, 1, 10)
          if (ymd !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) ymd = "unknown"
          asof = $6
          if (asof=="") asof = "unknown"
          printf "ptxray: WARNING: could not download %s from %s (%s).\n", noun($1), host($1), $11
          printf "ptxray: Using the copy this host downloaded on %s (%s days old; %s dated %s).\n", ymd, age, dataword($1), asof
        }
      } else {
        printf "ptxray: data: %s NOT AVAILABLE - checks that need it will be NOT ASSESSED\n", lab
      }
    }
  ' "$WORKDIR/defs-sources.tsv" >&2
}

function hide_unusable_payloads {
  # A source that is not ok|cache from direct|cache must not stay on disk.
  # The door's missing-file branch is the NOT_ASSESSED for that check only.
  typeset ids id file
  [ -s "$WORKDIR/defs-sources.tsv" ] || return 0
  [ -d "$WORKDIR/defs-snap" ] || return 0
  ids=$(awk -F '\t' '
    $1=="" || $1 ~ /^#/ { next }
    {
      if (($2=="ok" || $2=="cache") && ($3=="direct" || $3=="cache")) next
      print $1
    }
  ' "$WORKDIR/defs-sources.tsv") || return 0
  for id in $ids; do
    case "$id" in
      ibmi-psp-group-levels) file=ibmi-psp-group-levels.tsv ;;
      ibm-flrt-firmware) file=ibm-flrt-firmware.tsv ;;
      cisa-kev) file=cisa-kev.csv ;;
      ibm-apar-csv) file=ibm-apar-csv.csv ;;
      *) file= ;;
    esac
    if [ -n "$file" ]; then
      rm -f "$WORKDIR/defs-snap/$file"
    fi
    if [ "$id" = "cisa-kev" ]; then
      rm -f "$WORKDIR/defs-snap/cisa-kev.json" "$WORKDIR/defs-snap/cisa-kev-cves.txt"
    fi
  done
}

function defs_no_data {
  PTXRAY_DEFS_EXPORT=0
  write_ibmi_unavailable_tsv
  announce_defs_sources
}

function acquire_definitions {
  # --update, or --cache when --offline / PTXRAY_OFFLINE=1. A no-space
  # downloader exit is 5. Every other failure continues with sources
  # unavailable. The scan does not stop for missing definitions.
  typeset defs_sh rc mode line kind gen cand origin
  PTXRAY_DEFS_EXPORT=0
  DEFS_WARN_FORWARDED=0
  if ! defs_sh=$(resolve_ptxray_defs); then
    defs_no_data
    return 0
  fi
  mode=--update
  if [ "$DEFS_OFFLINE" -eq 1 ]; then
    mode=--cache
  fi
  invoke_ptxray_defs "$defs_sh" "$WORKDIR/defs-status.out" "$WORKDIR/defs-status.err" "$mode"
  rc=$?
  forward_ptxray_lines "$WORKDIR/defs-status.err"
  if [ "$rc" -eq 5 ]; then
    echo "ibmi-scan: no space for definitions" >&2
    exit 5
  fi
  line=$(defs_status_line "$WORKDIR/defs-status.out" 2>/dev/null) || line=
  if [ -z "$line" ] || ! defs_status_protocol_valid "$line"; then
    defs_no_data
    return 0
  fi
  kind=$(printf '%s\n' "$line" | awk -F'|' '{print $3}')
  if [ "$kind" = "none" ] || [ "$rc" -ne 0 ]; then
    invoke_ptxray_defs "$defs_sh" "$WORKDIR/defs-sources.tsv" "$WORKDIR/defs-sources.err" --sources
    if [ "$?" -ne 0 ] || [ ! -s "$WORKDIR/defs-sources.tsv" ]; then
      defs_no_data
      return 0
    fi
    announce_defs_sources
    return 0
  fi
  gen=$(printf '%s\n' "$line" | awk -F'|' '{g=$8; sub(/^generation=/,"",g); print g}')
  cand=$(defs_snapshot_bundle "$defs_sh" "$gen") || cand=
  if [ -z "$cand" ] || [ ! -s "$WORKDIR/defs-snap/defs-sources.tsv" ]; then
    defs_no_data
    return 0
  fi
  if ! cp "$WORKDIR/defs-snap/defs-sources.tsv" "$WORKDIR/defs-sources.tsv"; then
    defs_no_data
    return 0
  fi
  hide_unusable_payloads
  origin=$(printf '%s\n' "$line" | awk -F'|' '{print $4}')
  case "$origin" in
    update) origin=direct ;;
    cache) origin=cache ;;
    *) origin=none ;;
  esac
  take_bundle "$cand" "$origin"
  PTXRAY_DEFS_EXPORT=1
  announce_defs_sources
  return 0
}

function write_unavailable_defs {
  typeset created day
  created=$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null) || created=
  case "$created" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T*) ;;
    *) created=1970-01-01T00:00:00Z ;;
  esac
  day=${created%%T*}
  cat > "$WORKDIR/status.json" <<EOF
{
  "schema": "aixray-definitions-evaluate/1",
  "evaluated_at": "$day",
  "overall": "UNVERIFIED",
  "mode": "live",
  "origin": "none",
  "fetch": "none",
  "created_at": "$created",
  "bundle_sha256": "0000000000000000000000000000000000000000000000000000000000000000",
  "firmware_covered": false,
  "source_count": 2,
  "sources": [
    { "id": "ibmi-psp-group-levels", "loaded": false, "version": "unknown", "version_basis": "unknown", "as_of": "unknown", "as_of_basis": "unknown", "payload_sha256": "unknown", "age_days": null, "threshold_days": 7, "status": "UNKNOWN", "reason": "not supplied" },
    { "id": "ibm-flrt-firmware", "loaded": false, "version": "unknown", "version_basis": "unknown", "as_of": "unknown", "as_of_basis": "unknown", "payload_sha256": "unknown", "age_days": null, "threshold_days": 7, "status": "UNKNOWN", "reason": "not supplied" }
  ]
}
EOF
}

function merge_defs_tsv {
  [ -s "$WORKDIR/status.json" ] || return 0
  [ -s "$WORKDIR/defs-sources.tsv" ] || return 0
  awk -F '\t' '
    function label(id) {
      if (id=="cisa-kev") return "CISA KEV list"
      if (id=="ibm-apar-csv") return "IBM APAR feed"
      if (id=="ibmi-psp-group-levels") return "IBM i PSP group levels"
      if (id=="ibm-flrt-firmware") return "IBM FLRT firmware list"
      return id
    }
    function jesc(s) {
      gsub(/\\/, "\\\\", s)
      gsub(/"/, "\\\"", s)
      return s
    }
    NR==FNR {
      if ($1=="" || $1 ~ /^#/) next
      st[$1]=$2
      og[$1]=$3
      ag[$1]=$5
      ao[$1]=$6
      ver[$1]=$7
      have[$1]=1
      next
    }
    {
      line=$0
      if (index(line, "\"mode\": \"bundle\"")) sub(/"mode": "bundle"/, "\"mode\": \"live\"", line)
      if (index(line, "\"id\"") && index(line, "\"as_of\"")) {
        id=""
        if (match(line, /"id": "[^"]*"/)) id=substr(line, RSTART+7, RLENGTH-8)
        if (have[id]==1) {
          if (ao[id] ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/)
            sub(/"as_of": "[^"]*"/, "\"as_of\": \"" ao[id] "\"", line)
          extra=", \"fetch_state\": \"" jesc(st[id]) "\", \"data_origin\": \"" jesc(og[id]) "\", \"data_age_days\": \"" jesc(ag[id]) "\", \"data_label\": \"" jesc(label(id)) "\", \"data_version\": \"" jesc(ver[id]) "\""
          if (sub(/}[[:space:]]*,[[:space:]]*$/, extra " },", line) == 0)
            sub(/}[[:space:]]*$/, extra " }", line)
        }
      }
      print line
    }
  ' "$WORKDIR/defs-sources.tsv" "$WORKDIR/status.json" > "$WORKDIR/status-fetch.json" || return 0
  mv "$WORKDIR/status-fetch.json" "$WORKDIR/status.json"
}

function export_defs_dir {
  # Doors read only the payloads that survived hide_unusable_payloads.
  # No snapshot means PTXRAY_DEFS_DIR stays unset and each door refuses.
  if [ "${PTXRAY_DEFS_EXPORT:-0}" -eq 1 ] && [ -d "$WORKDIR/defs-snap" ]; then
    PTXRAY_DEFS_DIR=$WORKDIR/defs-snap
    export PTXRAY_DEFS_DIR
  fi
  return 0
}

# --- resolve every selected mode's doors before any exec ---
COMPOSE=$(resolve_door render-compose-ibmi.ksh ../../compose/ibmi/run.ksh ../compose/ibmi.ksh)
require_door "$COMPOSE"
RENDER_EMITTER=$(resolve_door render-emitter.ksh ../../render/emitter/run.ksh ../render/emitter/run.ksh)
RENDER_SCORE_FORMULAS=$(resolve_door render-score-formulas.ksh ../../render/score-formulas/run.ksh ../render/score-formulas/run.ksh)
RENDER_APPLY_SCORES=$(resolve_door render-apply-scores.ksh ../../render/apply-scores/run.ksh ../render/apply-scores/run.ksh)
require_render_door "$RENDER_EMITTER" tools.d/render/emitter
require_render_door "$RENDER_SCORE_FORMULAS" tools.d/render/score-formulas
require_render_door "$RENDER_APPLY_SCORES" tools.d/render/apply-scores
if [ "$WANT_HTML" -eq 1 ]; then
  RENDER_COMPOSE=$(resolve_door render-compose.ksh ../../render/compose/run.ksh ../render/compose/run.ksh)
  require_render_door "$RENDER_COMPOSE" tools.d/render/compose
fi
MANIFESTS=$(resolve_data ../data/manifests.tsv ../../../dist/data/manifests.tsv)
if [ ! -f "$MANIFESTS" ]; then
  echo "render: shipped check manifests missing ($MANIFESTS)" >&2
  exit 4
fi
IBMI_GROUP_REG=$(resolve_data ../compose/ibmi-group-registry.tsv ../../../dist/compose/ibmi-group-registry.tsv)
if [ ! -f "$IBMI_GROUP_REG" ]; then
  echo "ibmi-scan: cannot read IBM i group registry $IBMI_GROUP_REG" >&2
  exit 4
fi
DEF_EVAL=$(resolve_door definitions-evaluate.ksh ../../definitions/evaluate/run.ksh)
require_door "$DEF_EVAL"
RENDER_CONTRACT=$(resolve_door render-contract.ksh ../../render/contract/validate ../render/contract/validate)
REPORT_JSON=$(resolve_door report-json.ksh ../../report/json/run.ksh)
require_door "$REPORT_JSON"

if [ ! -d "$OUT_DIR" ]; then
  echo "ibmi-scan: cannot write $OUT_DIR" >&2
  exit 2
fi

WORKDIR=${TMPDIR:-/tmp}/ibmi-scan.$$
umask 077
mkdir "$WORKDIR" || { echo "ibmi-scan: cannot write work dir" >&2; exit 1; }
trap 'rm -rf "$WORKDIR"' 0 1 2 3 15

# Default: download. --offline / PTXRAY_OFFLINE=1: cache only.
# A missing source is NOT ASSESSED for the doors that read it.
acquire_definitions
export_defs_dir

# Findings come from the IBM i compose front door, not an assembled script.
# Map the requested standard to compose groups: Level 2 includes Level 1;
# ops always accompanies so every IBM i pillar is assessed, except when
# the selected token is already ops or all (all expands to whole VOCAB).
# ptxray-ibmi.json compliance stays $COMPLIANCE; controls still come from
# registry row tags.
case "$COMPLIANCE" in
  cis-l1)
    ksh "$COMPOSE" --group cis-l1 --group ops --json </dev/null \
      >"$WORKDIR/envelope.json" 2>"$WORKDIR/compose.err"
    ;;
  cis-l2)
    ksh "$COMPOSE" --group cis-l1 --group cis-l2 --group ops --json </dev/null \
      >"$WORKDIR/envelope.json" 2>"$WORKDIR/compose.err"
    ;;
  ops|all)
    ksh "$COMPOSE" --group "$COMPLIANCE" --json </dev/null \
      >"$WORKDIR/envelope.json" 2>"$WORKDIR/compose.err"
    ;;
  *)
    ksh "$COMPOSE" --group "$COMPLIANCE" --group ops --json </dev/null \
      >"$WORKDIR/envelope.json" 2>"$WORKDIR/compose.err"
    ;;
esac
rc=$?
if [ "$rc" -ne 0 ]; then
  cat "$WORKDIR/compose.err" >&2
  refuse "compose failed (rc=$rc)"
fi
if [ ! -s "$WORKDIR/envelope.json" ]; then
  cat "$WORKDIR/compose.err" >&2
  refuse "compose JSON missing"
fi

GENERATED=$(date -u '+%Y-%m-%d %H:%M UTC') || refuse "cannot determine UTC generated time"

# Stamp scan time onto the envelope the emitter reads. Compose may carry a
# fixture date or a hardcoded stub generated; the document generated_utc is
# now, and the contract forbids a document generated before the scan finished.
awk -v gen="$GENERATED" '
  /"generated":/ && !done {
    sub(/"generated":[ \t]*"[^"]*"/, "\"generated\": \"" gen "\"")
    done=1
  }
  { print }
' "$WORKDIR/envelope.json" > "$WORKDIR/envelope.stamped.json" || refuse "cannot stamp envelope generated"
if [ ! -s "$WORKDIR/envelope.stamped.json" ]; then
  refuse "cannot stamp envelope generated"
fi
mv "$WORKDIR/envelope.stamped.json" "$WORKDIR/envelope.json"

# --- identity / os facts (own probes) ---
HOST=$(hostname 2>/dev/null) || HOST=
if [ -z "$HOST" ]; then
  refuse "cannot determine hostname"
fi
SERIAL=
MODEL=
RELEASE=
if [ -x /QOpenSys/usr/bin/qsh ]; then
  SYSVAL_OUT=$(/QOpenSys/usr/bin/qsh -c "db2 \"SELECT VARCHAR(SYSTEM_VALUE_NAME,10) CONCAT '|' CONCAT VARCHAR(COALESCE(TRIM(CURRENT_CHARACTER_VALUE),''),32) FROM QSYS2.SYSTEM_VALUE_INFO WHERE SYSTEM_VALUE_NAME IN ('QSRLNBR','QMODEL')\"" 2>/dev/null </dev/null) || SYSVAL_OUT=
  SERIAL=$(printf '%s\n' "$SYSVAL_OUT" | awk -F'|' '
    {
      n=$1; v=$2
      gsub(/^[ \t]+|[ \t]+$/, "", n)
      gsub(/^[ \t]+|[ \t]+$/, "", v)
      if (n == "QSRLNBR") { print v; exit }
    }')
  MODEL=$(printf '%s\n' "$SYSVAL_OUT" | awk -F'|' '
    {
      n=$1; v=$2
      gsub(/^[ \t]+|[ \t]+$/, "", n)
      gsub(/^[ \t]+|[ \t]+$/, "", v)
      if (n == "QMODEL") { print v; exit }
    }')
  OS_OUT=$(/QOpenSys/usr/bin/qsh -c "db2 \"SELECT 'OS' CONCAT '|' CONCAT VARCHAR(TRIM(COALESCE(OS_VERSION,'-')),10) CONCAT '|' CONCAT VARCHAR(TRIM(COALESCE(OS_RELEASE,'-')),10) FROM SYSIBMADM.ENV_SYS_INFO\"" 2>/dev/null </dev/null) || OS_OUT=
  RELEASE=$(printf '%s\n' "$OS_OUT" | awk -F'|' '
    $1 == "OS" {
      v=$2; r=$3
      gsub(/^[ \t]+|[ \t]+$/, "", v)
      gsub(/^[ \t]+|[ \t]+$/, "", r)
      if (v ~ /^[0-9]$/ && r ~ /^[0-9]$/) { print v "." r; exit }
    }')
fi
if [ -z "$RELEASE" ]; then
  RELEASE=$(awk '
function json_get(s, key,    pat, p, rest, out, esc, i, c) {
  pat = "\"" key "\""
  p = index(s, pat)
  if (!p) return ""
  rest = substr(s, p + length("" pat))
  if (!sub(/^[ \t]*:[ \t]*"/, "", rest)) return ""
  out = ""
  esc = 0
  for (i = 1; i <= length("" rest); i++) {
    c = substr(rest, i, 1)
    if (esc) {
      if (c == "n") out = out "\n"
      else if (c == "t") out = out "\t"
      else out = out c
      esc = 0
      continue
    }
    if (c == "\\") { esc = 1; continue }
    if (c == "\"") break
    out = out c
  }
  return out
}
{ doc = doc $0 "\n" }
END { printf "%s", json_get(doc, "release") }
  ' "$WORKDIR/envelope.json")
fi
if [ -z "$RELEASE" ]; then
  refuse "cannot determine IBM i release"
fi

awk -v host="$HOST" -v serial="$SERIAL" -v model="$MODEL" '
function jesc(s) {
  gsub(/\\/, "\\\\", s)
  gsub(/"/, "\\\"", s)
  gsub(/\n/, "\\n", s)
  gsub(/\t/, "\\t", s)
  return s
}
BEGIN {
  printf "{\n  \"partition_name\": \"%s\",\n  \"frame_serial\": \"%s\",\n  \"machine_type\": \"%s\",\n  \"platform\": \"ibmi\"\n}\n", \
    jesc(host), jesc(serial), jesc(model) # network-lint: allow -- awk host variable, not a DNS client invocation
}
' > "$OUT_DIR/fact-identity.json" || refuse "cannot write $OUT_DIR/fact-identity.json"

awk -v rel="$RELEASE" '
function jesc(s) {
  gsub(/\\/, "\\\\", s)
  gsub(/"/, "\\\"", s)
  return s
}
BEGIN {
  printf "{\n  \"oslevel_s\": \"%s\",\n  \"platform\": \"ibmi\"\n}\n", jesc(rel)
}
' > "$OUT_DIR/fact-os.json" || refuse "cannot write $OUT_DIR/fact-os.json"

# --- defs status JSON. Missing data continues; it is not a refusal. ---
if [ -z "$BUNDLE" ] || [ ! -f "$BUNDLE" ] || [ ! -r "$BUNDLE" ]; then
  write_unavailable_defs
else
  ksh "$DEF_EVAL" --bundle "$BUNDLE" --out "$WORKDIR/status.json"
  rc=$?
  if [ "$rc" -ne 0 ] || [ ! -s "$WORKDIR/status.json" ]; then
    write_unavailable_defs
  fi
fi
merge_defs_tsv
if [ ! -s "$WORKDIR/status.json" ]; then
  write_unavailable_defs
fi

: > "$WORKDIR/state.tsv"

# --- emitter -> score-formulas -> apply-scores ---
ksh "$RENDER_EMITTER" \
  --envelope "$WORKDIR/envelope.json" \
  --facts "$OUT_DIR" \
  --currency "$WORKDIR/state.tsv" \
  --defs "$WORKDIR/status.json" \
  --manifests "$MANIFESTS" \
  --scanner-version "$PTXRAY_RUNNER_VERSION" >"$WORKDIR/document.ptxs"
rc=$?
if [ "$rc" -ne 0 ]; then
  exit "$rc"
fi

ksh "$RENDER_SCORE_FORMULAS" --in "$WORKDIR/document.ptxs" > "$WORKDIR/scores.tsv"
rc=$?
if [ "$rc" -ne 0 ]; then
  exit "$rc"
fi

ksh "$RENDER_APPLY_SCORES" --in "$WORKDIR/document.ptxs" --scores "$WORKDIR/scores.tsv" \
  > "$WORKDIR/scored.ptxs"
rc=$?
if [ "$rc" -ne 0 ]; then
  exit "$rc"
fi

KEEP_PTX=0
if [ -f "$RENDER_CONTRACT" ]; then
  ksh "$RENDER_CONTRACT" --in "$WORKDIR/scored.ptxs" \
    >"$WORKDIR/scan-validate.out" 2>"$WORKDIR/scan-validate.err"
  vrc=$?
  if [ "$vrc" -eq 0 ]; then
    KEEP_PTX=1
  else
    cat "$WORKDIR/scan-validate.err" >&2
    refuse "scored document failed contract validation"
  fi
else
  refuse "render contract validator missing"
fi
if [ "$KEEP_PTX" -eq 1 ]; then
  if ! cp "$WORKDIR/scored.ptxs" "$OUT_DIR/scan.ptx"; then
    echo "ibmi-scan: cannot write $OUT_DIR/scan.ptx" >&2
    exit 2
  fi
  chmod 0600 "$OUT_DIR/scan.ptx"
  printf 'Report ready: %s\n' "$OUT_DIR/scan.ptx"
fi

# Blueprint input synthesised from the compose envelope and the scored
# document. Controls from the IBM i group registry row that owns each
# finding id. Registry order. Numbers come from scan.ptx, never recomputed.
JSON_PROG=$WORKDIR/ibmi-json.awk
cat > "$JSON_PROG" <<'IBMI_JSON_SHAPE'
function refuse_c(s) { print "ibmi-scan: " s > errfile; failed=1; exit 1 }
function json_get(s, key,    pat, p, rest, out, esc, i, c) {
  pat = "\"" key "\""
  p = index(s, pat)
  if (!p) return ""
  rest = substr(s, p + length("" pat))
  if (!sub(/^[ \t]*:[ \t]*"/, "", rest)) return ""
  out = ""
  esc = 0
  for (i = 1; i <= length("" rest); i++) {
    c = substr(rest, i, 1)
    if (esc) {
      if (c == "n") out = out "\n"
      else if (c == "t") out = out "\t"
      else out = out c
      esc = 0
      continue
    }
    if (c == "\\") { esc = 1; continue }
    if (c == "\"") break
    out = out c
  }
  return out
}
function jesc(s) {
  gsub(/\\/, "\\\\", s)
  gsub(/"/, "\\\"", s)
  gsub(/\n/, "\\n", s)
  gsub(/\t/, "\\t", s)
  gsub(/\r/, "\\r", s)
  return s
}
function emit_controls(tags,    n, i, tok, first, out) {
  if (tags == "" || tags == "-") return "[]"
  n = split(tags, t, ",")
  first = 1
  out = "["
  for (i = 1; i <= n; i++) {
    tok = t[i]
    gsub(/^[ \t]+|[ \t]+$/, "", tok)
    if (tok == "" || tok == "-") continue
    if (first) first = 0
    else out = out ", "
    out = out "\"" jesc(tok) "\""
  }
  out = out "]"
  return out
}
function load_ptx(    line, n, f, rec, pid, cid, p_pass, p_n, p_m, p_state, p_score, p_band, c_name, c_pillar, ptx_rc) {
  rec = ""
  ptx_rc = 0
  while ((ptx_rc = (getline line < ptxfile)) > 0) {
    gsub(/\r/, "", line)
    if (line == "" || substr(line, 1, 1) == "#") continue
    n = split(line, f, "\t")
    if (n < 1) continue
    if (f[1] == "BEGIN") {
      rec = (n >= 2) ? f[2] : ""
      pid = ""; cid = ""; p_pass = ""; p_n = ""; p_m = ""; p_state = ""; p_score = ""; p_band = ""; c_name = ""; c_pillar = ""
      continue
    }
    if (f[1] == "END") {
      if (rec == "PILLAR" && pid != "") {
        npil++
        Pil[npil] = pid
        Ppass[pid] = p_pass + 0
        Pn[pid] = p_n + 0
        Pm[pid] = p_m + 0
        Pstate[pid] = p_state
        Pscore[pid] = p_score
        Pband[pid] = p_band
      }
      if (rec == "CONTROL" && cid != "") {
        if (c_name != "") Cname[cid] = c_name
        if (c_pillar != "") Cpillar[cid] = c_pillar
      }
      rec = ""
      continue
    }
    if (n < 2) continue
    if (rec == "PILLAR") {
      if (f[1] == "pillar.id") pid = f[2]
      else if (f[1] == "pillar.count_pass") p_pass = f[2]
      else if (f[1] == "pillar.assessed_n") p_n = f[2]
      else if (f[1] == "pillar.assessed_m") p_m = f[2]
      else if (f[1] == "pillar.state") p_state = f[2]
      else if (f[1] == "pillar.score") p_score = f[2]
      else if (f[1] == "pillar.band") p_band = f[2]
    } else if (rec == "OVERALL") {
      if (f[1] == "overall.score") { oscore = f[2]; have_oscore = 1 }
    } else if (rec == "CONTROL") {
      if (f[1] == "control.id") cid = f[2]
      else if (f[1] == "control.name") c_name = f[2]
      else if (f[1] == "control.pillar") c_pillar = f[2]
    }
  }
  close(ptxfile)
  if (ptx_rc < 0) refuse_c("cannot read scan.ptx")
}
BEGIN {
  while ((getline line < mapfile) > 0) {
    if (line == "" || substr(line, 1, 1) == "#") continue
    n = split(line, f, "\t")
    if (n < 1) continue
    if (f[1] == "id" || f[1] == "ck-id") continue
    ck = f[1]
    fids = (n >= 2) ? f[2] : ""
    tags = (n >= 3) ? f[3] : ""
    if (ck == "") continue
    nf = split(fids, ids, ",")
    for (i = 1; i <= nf; i++) {
      fid = ids[i]
      gsub(/^[ \t]+|[ \t]+$/, "", fid)
      if (fid == "") continue
      if (fid in owner && owner[fid] != ck) refuse_c("ambiguous owner for " fid)
      owner[fid] = ck
      Ftags[fid] = tags
      nord++
      Ord[nord] = fid
    }
  }
  close(mapfile)
  if (nord < 1) refuse_c("cannot read IBM i group registry")
  if (ptxfile == "") refuse_c("cannot read scan.ptx")
  npil = 0
  have_oscore = 0
  oscore = 0
  load_ptx()
}
{
  doc = doc $0 "\n"
}
END {
  if (failed) exit 1
  rest = doc
  pfind = index(rest, "\"findings\"")
  if (!pfind) refuse_c("compose JSON missing findings")
  rest = substr(rest, pfind)
  if (!match(rest, /\[/)) refuse_c("compose JSON missing findings")
  rest = substr(rest, RSTART + 1)
  depth = 0
  in_str = 0
  esc = 0
  obj = ""
  in_obj = 0
  nlen = length("" rest)
  for (i = 1; i <= nlen; i++) {
    c = substr(rest, i, 1)
    if (in_str) {
      obj = obj c
      if (esc) { esc = 0; continue }
      if (c == "\\") { esc = 1; continue }
      if (c == "\"") in_str = 0
      continue
    }
    if (c == "\"") {
      if (in_obj) obj = obj c
      in_str = 1
      continue
    }
    if (c == "{") {
      if (depth == 0) { in_obj = 1; obj = "{" }
      else obj = obj c
      depth++
      continue
    }
    if (c == "}") {
      depth--
      obj = obj c
      if (depth == 0 && in_obj) {
        fid = json_get(obj, "id")
        if (fid == "") refuse_c("malformed finding (missing id)")
        if (!(fid in owner)) refuse_c("no owning row for " fid)
        if (fid in seen_fid) refuse_c("duplicate finding " fid)
        seen_fid[fid] = 1
        Fid[fid] = fid
        Fst[fid] = json_get(obj, "status")
        Fobs[fid] = json_get(obj, "observed")
        Fmean[fid] = json_get(obj, "meaning")
        Ffix[fid] = json_get(obj, "fix")
        Fcat[fid] = json_get(obj, "category")
        Fsev[fid] = json_get(obj, "severity")
        Flab[fid] = json_get(obj, "label")
        if (Fst[fid] == "" || Fcat[fid] == "" || Fsev[fid] == "" || Fmean[fid] == "") {
          refuse_c("malformed finding " fid)
        }
        nfind++
        in_obj = 0
        obj = ""
      }
      continue
    }
    if (c == "]" && depth == 0) break
    if (in_obj) obj = obj c
  }
  if (nfind < 1) refuse_c("compose JSON has no findings")
  print "{"
  printf "  \"compliance\": \"%s\",\n", jesc(std)
  printf "  \"release\": \"%s\",\n", jesc(rel)
  printf "  \"product\": \"%s\",\n", jesc(product)
  printf "  \"edition\": \"%s\",\n", jesc(edition)
  printf "  \"version\": \"%s\",\n", jesc(version)
  print "  \"pillars\": {"
  for (i = 1; i <= npil; i++) {
    pid = Pil[i]
    if (Pstate[pid] == "SCORED") {
      printf "    \"%s\": { \"pass\": %d, \"assessed\": %d, \"total\": %d, \"state\": \"%s\", \"score\": %d, \"band\": \"%s\" }", \
        jesc(pid), Ppass[pid], Pn[pid], Pm[pid], jesc(Pstate[pid]), Pscore[pid] + 0, jesc(Pband[pid])
    } else {
      printf "    \"%s\": { \"pass\": %d, \"assessed\": %d, \"total\": %d, \"state\": \"%s\" }", \
        jesc(pid), Ppass[pid], Pn[pid], Pm[pid], jesc(Pstate[pid])
    }
    if (i < npil) print ","
    else print ""
  }
  print "  },"
  print "  \"summary\": {"
  printf "    \"score_pct\": %d\n", oscore + 0
  print "  },"
  print "  \"findings\": ["
  first = 1
  for (i = 1; i <= nord; i++) {
    fid = Ord[i]
    if (!(fid in seen_fid)) continue
    if (first) first = 0
    else print ","
    lab = Flab[fid]
    if (lab == "") lab = Cname[fid]
    if (lab == "") lab = Fmean[fid]
    if (lab == "") lab = Fid[fid]
    cat = Cpillar[fid]
    if (cat == "") cat = Fcat[fid]
    printf "    { \"id\": \"%s\", \"status\": \"%s\", \"observed\": \"%s\", \"meaning\": \"%s\", \"fix\": \"%s\", \"category\": \"%s\", \"severity\": \"%s\", \"controls\": %s, \"label\": \"%s\" }", \
      jesc(Fid[fid]), jesc(Fst[fid]), jesc(Fobs[fid]), jesc(Fmean[fid]), \
      jesc(Ffix[fid]), jesc(cat), jesc(Fsev[fid]), emit_controls(Ftags[fid]), \
      jesc(lab)
  }
  print ""
  print "  ]"
  print "}"
}
IBMI_JSON_SHAPE
awk -v mapfile="$IBMI_GROUP_REG" -v std="$COMPLIANCE" -v rel="$RELEASE" \
    -v ptxfile="$OUT_DIR/scan.ptx" \
    -v product="PTxray" -v edition="ibmi" -v version="$PTXRAY_RUNNER_VERSION" \
    -v errfile="$WORKDIR/blueprint.err" \
    -f "$JSON_PROG" "$WORKDIR/envelope.json" > "$OUT_DIR/ptxray-ibmi.json"
rc=$?
if [ "$rc" -ne 0 ]; then
  if [ -s "$WORKDIR/blueprint.err" ]; then
    cat "$WORKDIR/blueprint.err" >&2
    exit 4
  fi
  cat "$WORKDIR/blueprint.err" >&2 2>/dev/null
  refuse "cannot write $OUT_DIR/ptxray-ibmi.json"
fi
if [ -s "$WORKDIR/blueprint.err" ]; then
  cat "$WORKDIR/blueprint.err" >&2
  exit 4
fi
if [ ! -s "$OUT_DIR/ptxray-ibmi.json" ]; then
  refuse "ptxray-ibmi.json missing or empty"
fi
printf '%s\n' 'ptxray-ibmi.json' > "$OUT_DIR/producers.tsv" || refuse "cannot write $OUT_DIR/producers.tsv"

if [ "$WANT_HTML" -eq 1 ]; then
  ksh "$RENDER_COMPOSE" --in "$WORKDIR/scored.ptxs" --out "$OUT_DIR"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi
  printf 'Report ready: %s\n' "$OUT_DIR/report.html"
fi

if [ "$WANT_JSON" -eq 1 ]; then
  awk '
    /"surface":/ && !done {
      sub(/"surface":[ \t]*"[^"]*"/, "\"surface\": \"compose\"")
      done=1
    }
    { print }
  ' "$WORKDIR/envelope.json" > "$WORKDIR/envelope-compose.json"
  ksh "$REPORT_JSON" --in "$WORKDIR/envelope-compose.json" --out "$OUT_DIR/report.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi
fi

exit 0
