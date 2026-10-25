#!/bin/ksh
# Operator one-shot: exec dest doors. Do not inline their bodies.
set -u
PATH=/usr/bin:/bin:/etc:/usr/sbin:/sbin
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
  USAGE_GROUPS=$(ksh "$RESOLVE" --print-usage runner-scan) || exit $?
  if [ -z "$USAGE_GROUPS" ]; then
    echo "aixray-scan: cannot read group vocabulary" >&2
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
# network-lint: allow-next=8 -- usage text documents dependencies of separate connected acquisition
USAGE='usage: aixray-scan [--html] [--pdf] [--tty] [--json]'"$COMPLIANCE_USAGE"' [--out DIR] [--no-menu] [--flrtvc-report FILE] [--offline] [--currency-status] [--flrt-export DIR]
  --out DIR                   writes reports and scan.ptx
  --flrtvc-report FILE         uses a completed compact report instead of running IBM FLRTVC
  --offline                   cache-only air-gapped run (PTXRAY_OFFLINE=1 does the same)
Assessment collects fileset and interim-fix inventory and runs IBM FLRTVC offline when the IBM APAR feed is available.
The adjacent downloader acquires definitions and the pinned IBM engine before assessment.
If that engine cannot be staged, exposure is NOT ASSESSED and the scan still writes the report.
IBM FLRTVC requires native ksh93 and trusted OpenSSL. Connected acquisition uses openssl s_client direct TLS (CA /var/ssl/certs). If s_client cannot verify hostnames, fixed-path curl, then perl or python3 TLS, may be used. A ZIP reader (perl, python3, jar, or unzip) extracts the pinned engine.
Every run assesses the operational pillars (OS/firmware currency, known vulnerabilities, resilience) in addition to the selected standard.
PTxray downloads the latest definitions by default. Opt out with --offline (cache only).'

PTXRAY_RUNNER_VERSION="1.9.0"

WANT_HTML=0
WANT_PDF=0
WANT_TTY=0
WANT_JSON=0
WANT_CURRENCY=0
NO_MENU=0
COMPLIANCE=
OUT_DIR=
FLRTVC=
FLRTVC_CLEAN=0
FLRTVC_ENGINE_REASON=
BUNDLE=
FLRT_DIR=
DEFINITIONS_OFFLINE=0
DEFINITIONS_OFFLINE_SEEN=0
APAR_USABLE=0
DEFS_WARN_FORWARDED=0
DEFS_SOURCE=
if [ "${PTXRAY_OFFLINE:-0}" = 1 ]; then
  DEFINITIONS_OFFLINE=1
fi

if [ $# -eq 0 ]; then
  # Zero-arg: menu only when stdin and stdout are TTYs; otherwise dest-gate usage.
  if [ -t 0 ] && [ -t 1 ]; then
    MENU_MODE=1
  else
    echo "aixray-scan: $USAGE" >&2
    exit 2
  fi
else
  MENU_MODE=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --html)
        if [ "$WANT_HTML" -eq 1 ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        WANT_HTML=1
        shift
        ;;
      --pdf)
        if [ "$WANT_PDF" -eq 1 ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        WANT_PDF=1
        shift
        ;;
      --tty)
        if [ "$WANT_TTY" -eq 1 ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        WANT_TTY=1
        shift
        ;;
      --json)
        if [ "$WANT_JSON" -eq 1 ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        WANT_JSON=1
        shift
        ;;
      --compliance)
        shift
        case "${1:-}" in
          ""|--*) echo "aixray-scan: $USAGE" >&2; exit 2 ;;
        esac
        case "|$USAGE_GROUPS|" in
          *"|$1|"*) ;;
          *) echo "aixray-scan: $USAGE" >&2; exit 2 ;;
        esac
        if [ -n "$COMPLIANCE" ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        COMPLIANCE=$1
        shift
        ;;
      --out)
        shift
        case "${1:-}" in
          ""|--*) echo "aixray-scan: $USAGE" >&2; exit 2 ;;
        esac
        if [ -n "$OUT_DIR" ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        OUT_DIR=$1
        shift
        ;;
      --no-menu)
        if [ "$NO_MENU" -eq 1 ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        NO_MENU=1
        shift
        ;;
      --flrtvc-report)
        shift
        case "${1:-}" in
          ""|--*) echo "aixray-scan: $USAGE" >&2; exit 2 ;;
        esac
        if [ -n "$FLRTVC" ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        FLRTVC=$1
        shift
        ;;
      --offline)
        if [ "$DEFINITIONS_OFFLINE_SEEN" -eq 1 ]; then
          echo "aixray-scan: $USAGE" >&2
          echo "ptxray: duplicate --offline" >&2
          exit 2
        fi
        DEFINITIONS_OFFLINE_SEEN=1
        DEFINITIONS_OFFLINE=1
        shift
        ;;
      --currency-status)
        if [ "$WANT_CURRENCY" -eq 1 ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        WANT_CURRENCY=1
        shift
        ;;
      --flrt-export)
        shift
        case "${1:-}" in
          ""|--*) echo "aixray-scan: $USAGE" >&2; exit 2 ;;
        esac
        if [ -n "$FLRT_DIR" ]; then
          echo "aixray-scan: $USAGE" >&2
          exit 2
        fi
        FLRT_DIR=$1
        shift
        ;;
      *)
        echo "aixray-scan: $USAGE" >&2
        exit 2
        ;;
    esac
  done
fi

# --- selected modes ---
WANT_ASSESS=0
if [ "$WANT_HTML" -eq 1 ] || [ "$WANT_JSON" -eq 1 ] || [ -n "$COMPLIANCE" ]; then
  WANT_ASSESS=1
fi
WANT_CVE=0
if [ -n "$FLRTVC" ]; then
  WANT_CVE=1
fi
WANT_DEFS=0
if [ -n "$BUNDLE" ]; then
  WANT_DEFS=1
fi
WANT_FLRT=0
if [ -n "$FLRT_DIR" ]; then
  WANT_FLRT=1
fi

# A flag-only invocation with no mode selected is usage.
if [ "$MENU_MODE" -eq 0 ] && [ "$WANT_ASSESS" -eq 0 ] && [ "$WANT_CVE" -eq 0 ] && [ "$WANT_CURRENCY" -eq 0 ] && [ "$WANT_DEFS" -eq 0 ] && [ "$WANT_FLRT" -eq 0 ]; then
  echo "aixray-scan: $USAGE" >&2
  exit 2
fi

# Assessment requires --compliance (no invented default group).
if [ "$WANT_ASSESS" -eq 1 ] && [ -z "$COMPLIANCE" ]; then
  echo "aixray-scan: $USAGE" >&2
  exit 2
fi

# HTML default: --compliance alone, with neither --html nor --json, is HTML.
if [ -n "$COMPLIANCE" ] && [ "$WANT_HTML" -eq 0 ] && [ "$WANT_JSON" -eq 0 ]; then
  WANT_HTML=1
fi

# --html writes a report to a directory, so it requires --out. rpt-compose
# requires --out unconditionally -- its usage string advertises [--tty] as
# though it were an alternative and it is not -- so a no---out HTML run could
# only ever die inside compose. Refuse here, by name, instead.
if [ "$WANT_HTML" -eq 1 ] && [ -z "$OUT_DIR" ]; then
  echo "aixray-scan: --html requires --out DIR" >&2
  exit 2
fi

# --pdf (print form beside the report) and --tty (ASCII snapshot on stderr)
# are modifiers on the report, never modes of their own.
if [ "$WANT_PDF" -eq 1 ] && [ "$WANT_HTML" -eq 0 ]; then
  echo "aixray-scan: $USAGE" >&2
  exit 2
fi
if [ "$WANT_TTY" -eq 1 ] && [ "$WANT_HTML" -eq 0 ]; then
  echo "aixray-scan: $USAGE" >&2
  exit 2
fi

# More than one stdout-publishing product without --out is usage.
N_STDOUT=0
if [ "$WANT_ASSESS" -eq 1 ] && [ "$WANT_JSON" -eq 1 ] && [ -z "$OUT_DIR" ]; then
  N_STDOUT=$((N_STDOUT + 1))
fi
if [ "$WANT_CVE" -eq 1 ] && [ -z "$OUT_DIR" ]; then
  N_STDOUT=$((N_STDOUT + 1))
fi
if [ "$WANT_CURRENCY" -eq 1 ] && [ -z "$OUT_DIR" ]; then
  N_STDOUT=$((N_STDOUT + 1))
fi
# With --html the bundle is an input to the report, not a product of its own:
# its status is rendered into the provenance stamp and the standalone
# acquisition block is not produced. Only the no-report path publishes it.
if [ "$WANT_DEFS" -eq 1 ] && [ "$WANT_ASSESS" -eq 0 ] && [ -z "$OUT_DIR" ]; then
  N_STDOUT=$((N_STDOUT + 1))
fi
if [ "$N_STDOUT" -gt 1 ]; then
  echo "aixray-scan: $USAGE" >&2
  exit 2
fi

# Scored PTXDOC (Blueprint feed) when --out is set on an assessment that
# has a definitions bundle. HTML already produces it; --json --out must too.
WANT_PTXDOC=0
if [ -n "$OUT_DIR" ] && [ "$WANT_ASSESS" -eq 1 ]; then
  WANT_PTXDOC=1
fi

# The capture/assess spine door under tools.d/assess/dispatch is deliberately
# NOT wired here. It execs eighteen role atoms that exist in no layout -- not
# under tools.d/assess/, not in dist/tools/ -- so it refuses with
# "missing .../<role>/run.ksh" on every box, and always has. It landed at
# 148e78d7f verified only on its no-args usage leg, never on a real run. Its
# purpose was the probe captures, which the fact-probe door now produces, and
# nothing downstream ever read the assess directory it was handed. Wiring it
# back in means building those eighteen atoms AND pinning the capture filenames
# inside its --out DIR, which no document specifies today.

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
  #                 dist/compose/aixray.ksh, so compose passes that relative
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
    echo "aixray-scan: missing $1" >&2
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

function resolve_ptxray_defs {
  # Only the source checkout or extracted same-release bundle supplies code.
  typeset runtime pin candidate
  case "$HERE" in
    */tools.d/runner/scan)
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
    echo 'aixray-scan: same-release definitions downloader or digest pin is unsafe; helper not executed' >&2
    return 1
  }
}

function take_bundle {
  # take_bundle PATH SOURCE  -- copy into WORKDIR and record provenance.
  typeset src dest
  src=$1
  DEFS_SOURCE=$2
  if [ ! -f "$src" ] || [ ! -r "$src" ]; then
    echo "aixray-scan: cannot read $src" >&2
    exit 2
  fi
  dest=$WORKDIR/definitions.bundle
  if ! cp "$src" "$dest"; then
    echo "aixray-scan: cannot write work dir" >&2
    exit 1
  fi
  BUNDLE=$dest
  WANT_DEFS=1
  if [ -n "$OUT_DIR" ] && [ "$WANT_ASSESS" -eq 1 ]; then
    WANT_PTXDOC=1
  fi
}

function defs_status_protocol_valid {
  # PTXRAY-DEFS|2|ok|... or PTXRAY-DEFS|2|none|...
  printf '%s\n' "$1" | awk -F'|' '
    function digits(s){return s~/^(0|[1-9][0-9]*)$/}
    function positive(s){return s~/^[1-9][0-9]*$/&&length(s)<=18}
    function hex64(s, i,c){if(length(s)!=64)return 0;for(i=1;i<=64;i++){c=substr(s,i,1);if(c!~/[0-9a-f]/)return 0}return 1}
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

function defs_noncache_path {
  # First absolute readable file on downloader stdout that is not the
  # protected cache. Never reopen /var/ptxray/definitions.
  typeset line
  while IFS= read -r line || [ -n "$line" ]; do
    [ -n "$line" ] || continue
    case "$line" in
      /var/ptxray/definitions|/var/ptxray/definitions/*) continue ;;
      /*)
        if [ -f "$line" ] && [ -r "$line" ]; then
          printf '%s\n' "$line"
          return 0
        fi
        ;;
    esac
  done < "$1"
  return 1
}

function defs_snapshot_bundle {
  # defs_snapshot_bundle DEFS_SH GENERATION -> path of private snapshot bundle
  typeset defs_sh gen snapdir rc
  defs_sh=$1
  gen=$2
  snapdir=$WORKDIR/defs-snap
  rm -rf "$snapdir"
  mkdir "$snapdir" || return 1
  invoke_ptxray_defs "$defs_sh" "$WORKDIR/defs-snap.out" "$WORKDIR/defs-snap.err" \
    --snapshot "$gen" "$snapdir"
  rc=$?
  if [ "$rc" -eq 0 ] && [ -f "$snapdir/bundle.ptxray-defs" ] && [ -r "$snapdir/bundle.ptxray-defs" ]; then
    printf '%s\n' "$snapdir/bundle.ptxray-defs"
    return 0
  fi
  return 1
}

function write_aix_unavailable_tsv {
  awk 'BEGIN {
    printf "cisa-kev\tunavailable\tnone\t\t\t\t\t\t\t\t\n"
    printf "ibm-apar-csv\tunavailable\tnone\t\t\t\t\t\t\t\t\n"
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
  [ -s "$WORKDIR/defs-sources.tsv" ] || write_aix_unavailable_tsv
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
      if ($1=="ibm-flrtvc" && $2=="ok" && $3=="pinned" && $7!="")
        lab = "IBM FLRTVC engine " $7 " (pinned SHA-256)"
      if ($3=="direct" || $3=="cache" || ($1=="ibm-flrtvc" && $2=="ok" && $3=="pinned")) {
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

function set_apar_usable {
  typeset origin
  APAR_USABLE=0
  [ -s "$WORKDIR/defs-sources.tsv" ] || return 0
  origin=$(awk -F '\t' '$1=="ibm-apar-csv" { print $3; exit }' "$WORKDIR/defs-sources.tsv")
  case "$origin" in
    direct|cache)
      if [ -s "$WORKDIR/defs-snap/ibm-apar-csv.csv" ]; then
        APAR_USABLE=1
      fi
      ;;
  esac
}

function defs_no_data {
  APAR_USABLE=0
  write_aix_unavailable_tsv
  announce_defs_sources
}

function acquire_definitions {
  # --update, or --cache when --offline / PTXRAY_OFFLINE=1. A no-space
  # downloader exit is 5. Every other failure continues with sources
  # unavailable. The scan does not stop for missing definitions.
  typeset defs_sh rc mode line kind gen cand origin
  APAR_USABLE=0
  DEFS_WARN_FORWARDED=0
  if ! defs_sh=$(resolve_ptxray_defs); then
    defs_no_data
    return 0
  fi
  mode=--update
  if [ "$DEFINITIONS_OFFLINE" -eq 1 ]; then
    mode=--cache
  fi
  invoke_ptxray_defs "$defs_sh" "$WORKDIR/defs-status.out" "$WORKDIR/defs-status.err" "$mode"
  rc=$?
  forward_ptxray_lines "$WORKDIR/defs-status.err"
  if [ "$rc" -eq 5 ]; then
    echo "aixray-scan: no space for definitions" >&2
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
    set_apar_usable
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
  origin=$(printf '%s\n' "$line" | awk -F'|' '{print $4}')
  case "$origin" in
    update) origin=direct ;;
    cache) origin=cache ;;
    *) origin=none ;;
  esac
  take_bundle "$cand" "$origin"
  set_apar_usable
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
    { "id": "cisa-kev", "loaded": false, "version": "unknown", "version_basis": "unknown", "as_of": "unknown", "as_of_basis": "unknown", "payload_sha256": "unknown", "age_days": null, "threshold_days": 7, "status": "UNKNOWN", "reason": "not supplied" },
    { "id": "ibm-apar-csv", "loaded": false, "version": "unknown", "version_basis": "unknown", "as_of": "unknown", "as_of_basis": "unknown", "payload_sha256": "unknown", "age_days": null, "threshold_days": 7, "status": "UNKNOWN", "reason": "not supplied" }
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
      if (id=="ibm-flrtvc") return "IBM FLRTVC engine"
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
      why[$1]=$11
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
          lab = label(id)
          if (id == "ibm-flrtvc" && why[id] != "")
            lab = "IBM FLRTVC engine not available: " why[id]
          else if (id == "ibm-flrtvc" && st[id] == "ok" && og[id] == "pinned" && ver[id] != "")
            lab = "IBM FLRTVC engine " ver[id] " (pinned SHA-256)"
          extra=", \"fetch_state\": \"" jesc(st[id]) "\", \"data_origin\": \"" jesc(og[id]) "\", \"data_age_days\": \"" jesc(ag[id]) "\", \"data_label\": \"" jesc(lab) "\", \"data_version\": \"" jesc(ver[id]) "\""
          if (sub(/}[[:space:]]*,[[:space:]]*$/, extra " },", line) == 0)
            sub(/}[[:space:]]*$/, extra " }", line)
        }
      }
      print line
    }
  ' "$WORKDIR/defs-sources.tsv" "$WORKDIR/status.json" > "$WORKDIR/status-fetch.json" || return 0
  mv "$WORKDIR/status-fetch.json" "$WORKDIR/status.json"
}

function definitions_selector_menu {
  # Default = disclosed connected update. Choice 2 is the offline cache.
  typeset answer
  printf '%s\n' \
    'PTxray downloads the latest definitions by default. Opt out with --offline (cache only).' \
    'PTxray definitions' \
    '  Cache age: verified after selection' \
    '  1. Update definitions now (default)' \
    '  2. Use the last cached copy'
  printf '%s' 'Selection [1] (30 seconds): '
  answer=
  IFS= read -r answer || answer=
  [ -n "$answer" ] || answer=1
  case "$answer" in
    1) ;;
    2) DEFINITIONS_OFFLINE=1 ;;
    *)
      echo "aixray-scan: choose 1 or 2" >&2
      exit 2
      ;;
  esac
}

# Interactive scans enter the same complete assessment pipeline as CLI scans.
if [ "$MENU_MODE" -eq 1 ]; then
  definitions_selector_menu
  printf 'Assessment standard (%s) [all]: ' "$USAGE_GROUPS" >&2
  IFS= read -r COMPLIANCE || exit 2
  [ -n "$COMPLIANCE" ] || COMPLIANCE=all
  case "|$USAGE_GROUPS|" in
    *"|$COMPLIANCE|"*) ;;
    *) echo "aixray-scan: unknown assessment standard" >&2; exit 2 ;;
  esac
  DEFAULT_OUT=./ptxray-report-$(date +%Y%m%d-%H%M%S)-$$
  printf 'Report directory [%s]: ' "$DEFAULT_OUT" >&2
  IFS= read -r OUT_DIR || exit 2
  [ -n "$OUT_DIR" ] || OUT_DIR=$DEFAULT_OUT
  case "$OUT_DIR" in -*) OUT_DIR=./$OUT_DIR ;; esac
  umask 077
  mkdir -p "$OUT_DIR" || exit 2
  WANT_ASSESS=1
  WANT_HTML=1
  WANT_PDF=1
  WANT_JSON=1
  WANT_PTXDOC=1
fi

# vios_scan_classify — monolith rule, once, before dispatch.
# Fixture: readable ls_ioscli.out plus ls_ioscli.rc (default rc 0).
# Otherwise a live /usr/bin/ls. rc 0 and one matching row → vios;
# rc 2 and empty output → aix; anything else → unknown.
function vios_scan_classify {
  typeset marker rc rows match nonempty out rcfile
  marker=""
  rc=0
  if [ -n "${AIXRAY_FIXTURES:-}" ] && [ -r "${AIXRAY_FIXTURES%/}/ls_ioscli.out" ]; then
    out=${AIXRAY_FIXTURES%/}/ls_ioscli.out
    rcfile=${AIXRAY_FIXTURES%/}/ls_ioscli.rc
    marker=$(cat "$out")
    rc=0
    if [ -r "$rcfile" ]; then
      read rc < "$rcfile" || :
    fi
  else
    marker=$(/usr/bin/ls /usr/ios/cli/ioscli 2>/dev/null)
    rc=$?
  fi
  rows=$(printf '%s\n' "$marker" | awk '
    $0=="/usr/ios/cli/ioscli"{n++} NF{all++} END{print n+0 ":" all+0}')
  match=${rows%%:*}
  nonempty=${rows#*:}
  if [ "$rc" -eq 0 ] && [ "$match" -eq 1 ] && [ "$nonempty" -eq 1 ]; then
    echo vios
  elif [ "$rc" -eq 2 ] && [ "$nonempty" -eq 0 ]; then
    echo aix
  else
    echo unknown
  fi
}

function flrtvc_one_line {
  # First non-empty line, prefix stripped, no tabs. Empty if the file is empty.
  awk '
    NF {
      s = $0
      sub(/^ptxray-defs: /, "", s)
      sub(/^ptxray: /, "", s)
      sub(/^flrtvc-run: /, "", s)
      sub(/^aixray-scan: /, "", s)
      gsub(/\t/, " ")
      gsub(/\r/, "")
      print substr(s, 1, 180)
      exit
    }
  ' "$1"
}

function note_flrtvc_staged {
  # The pinned engine was staged and ran. The downloader snapshot does not
  # carry ibm-flrtvc (its verifier only knows the four fetched feeds), so
  # record the row here. fetch_state is what keeps the emitter off the
  # legacy live-origin refusal.
  typeset version sha asof checked label when
  version=
  sha=
  asof=
  if [ -s "$WORKDIR/engine-status.out" ]; then
    version=$(awk -F'|' '
      $1=="PTXRAY-FLRTVC" && $2=="1" {
        n = split($0, f, "|")
        for (i = 1; i <= n; i++) {
          if (f[i] ~ /^version=/) {
            sub(/^version=/, "", f[i])
            if (index(f[i], "\t") == 0 && f[i] != "") ver = f[i]
          }
        }
      }
      END { if (ver != "") print ver }
    ' "$WORKDIR/engine-status.out") || version=
    sha=$(awk -F'|' '
      $1=="PTXRAY-FLRTVC" && $2=="1" {
        n = split($0, f, "|")
        for (i = 1; i <= n; i++) {
          if (f[i] ~ /^sha256=/) {
            sub(/^sha256=/, "", f[i])
            if (f[i] ~ /^[0-9a-f][0-9a-f]*$/ && length(f[i]) == 64) dig = f[i]
          }
        }
      }
      END { if (dig != "") print dig }
    ' "$WORKDIR/engine-status.out") || sha=
  fi
  if [ -s "$WORKDIR/flrtvc-producer.tsv" ]; then
    asof=$(awk -F '\t' '
      $1=="ibm-flrtvc" && $5 ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ {
        print $5
        exit
      }
    ' "$WORKDIR/flrtvc-producer.tsv") || asof=
  fi
  checked=$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null) || checked=
  if [ -n "$version" ]; then
    label="IBM FLRTVC engine $version (pinned SHA-256)"
  else
    label="IBM FLRTVC engine (pinned SHA-256)"
  fi
  printf 'ibm-flrtvc\tok\tpinned\t%s\t0\t%s\t%s\t%s\t\t\t\n' \
    "$checked" "$asof" "$version" "$sha" >> "$WORKDIR/defs-sources.tsv"
  when=$asof
  [ -n "$when" ] || when=$version
  [ -n "$when" ] || when=unknown
  echo "ptxray: data: $label $when, pinned, age 0d" >&2
}

function note_flrtvc_unavailable {
  # Record one engine-availability refusal. The scan keeps going.
  typeset reason
  reason=$(printf '%s\n' "$1" | awk '
    NF {
      s = $0
      gsub(/\t/, " ")
      gsub(/\r/, "")
      print substr(s, 1, 180)
      exit
    }
  ')
  [ -n "$reason" ] || reason="pinned FLRTVC acquisition failed; no engine staged successfully"
  FLRTVC_ENGINE_REASON=$reason
  printf 'ibm-flrtvc\tunavailable\tnone\t\t\t\t\t\t\t\t%s\n' "$reason" >> "$WORKDIR/defs-sources.tsv"
  echo "ptxray: data: IBM FLRTVC engine NOT AVAILABLE - checks that need it will be NOT ASSESSED" >&2
  echo "ptxray: IBM FLRTVC engine not available: $reason" >&2
}

function flrtvc_ksh93_present {
  # Same path list as flrtvc-run. A shell counts only when its version contains 93.
  typeset shell
  for shell in /usr/bin/ksh93 /bin/ksh93 /bin/ksh /usr/bin/ksh; do
    [ -x "$shell" ] || continue
    if env -i PATH="$PATH" LC_ALL=C "$shell" -c 'case ${.sh.version} in *93*) exit 0;; *) exit 1;; esac' >/dev/null 2>&1; then
      return 0
    fi
  done
  return 1
}

function flrtvc_run_unavailable_reason {
  # Print a reason when the adapter refused before the engine could run.
  # Empty output means this is an incomplete run, which still stops the report.
  awk '
    {
      s = $0
      if (s ~ /ksh93 is required/) { print "ksh93 is required for IBM FLRTVC"; found = 1; exit }
      if (s ~ /SHA256 does not match pin/) { print "engine SHA256 does not match pin"; found = 1; exit }
      if (s ~ /OpenSSL is required/) { print "trusted fixed-path OpenSSL is required"; found = 1; exit }
      if (s ~ /ZIP extractor/ || s ~ /unzip is available/ || s ~ /no ZIP reader/) {
        gsub(/\t/, " ", s)
        sub(/^flrtvc-run: /, "", s)
        print s
        found = 1
        exit
      }
    }
    END { exit found ? 0 : 1 }
  ' "$1"
}

function stamp_flrtvc_engine_defs {
  # One DEFS row the existing data-sources renderer already prints as NOT AVAILABLE.
  typeset label
  [ -n "$FLRTVC_ENGINE_REASON" ] || return 0
  [ -s "$WORKDIR/status.json" ] || return 0
  if grep -q -F '"id": "ibm-flrtvc"' "$WORKDIR/status.json" 2>/dev/null; then
    return 0
  fi
  label="IBM FLRTVC engine not available: $FLRTVC_ENGINE_REASON"
  awk -v reason="$FLRTVC_ENGINE_REASON" -v label="$label" '
    function jesc(s) {
      gsub(/\\/, "\\\\", s)
      gsub(/"/, "\\\"", s)
      return s
    }
    { line[NR] = $0 }
    END {
      insert = 0
      for (i = 1; i <= NR; i++) {
        if (insert == 0 && line[i] ~ /^[ \t]*\][ \t]*$/) insert = i
      }
      if (insert < 2) {
        for (i = 1; i <= NR; i++) print line[i]
        exit
      }
      for (i = 1; i < insert; i++) {
        row = line[i]
        if (i == insert - 1 && row ~ /}[ \t]*$/ && row !~ /,[ \t]*$/)
          sub(/}[ \t]*$/, "},", row)
        print row
      }
      printf "    { \"id\": \"ibm-flrtvc\", \"loaded\": false, \"version\": \"unknown\", \"version_basis\": \"unknown\", \"as_of\": \"unknown\", \"as_of_basis\": \"unknown\", \"payload_sha256\": \"unknown\", \"age_days\": null, \"threshold_days\": 30, \"status\": \"UNKNOWN\", \"reason\": \"%s\", \"fetch_state\": \"unavailable\", \"data_origin\": \"none\", \"data_age_days\": \"\", \"data_label\": \"%s\", \"data_version\": \"unknown\" }\n", jesc(reason), jesc(label)
      for (i = insert; i <= NR; i++) print line[i]
    }
  ' "$WORKDIR/status.json" > "$WORKDIR/status-flrtvc.json" || return 0
  mv "$WORKDIR/status-flrtvc.json" "$WORKDIR/status.json" || return 0
}

function acquire_flrtvc {
  # 0 staged, 2 engine unavailable (caller continues), other codes abort.
  typeset defs_sh mode rc reason
  [ -z "$FLRTVC" ] || return 0
  defs_sh=$(resolve_ptxray_defs) || {
    note_flrtvc_unavailable "definitions downloader unavailable"
    return 2
  }
  mode=--flrtvc-update
  if [ "$DEFINITIONS_OFFLINE" -eq 1 ]; then
    mode=--flrtvc-cache
  fi
  mkdir "$WORKDIR/engine" || return 1
  invoke_ptxray_defs "$defs_sh" "$WORKDIR/engine-status.out" "$WORKDIR/engine-status.err" "$mode" "$WORKDIR/engine"
  rc=$?
  if [ "$rc" -eq 5 ]; then
    cat "$WORKDIR/engine-status.err" >&2
    echo "aixray-scan: no space for the IBM FLRTVC engine" >&2
    exit 5
  fi
  if [ "$rc" -ne 0 ] || [ ! -s "$WORKDIR/engine/flrtvc.ksh" ]; then
    cat "$WORKDIR/engine-status.err" >&2
    reason=$(flrtvc_one_line "$WORKDIR/engine-status.err")
    [ -n "$reason" ] || reason="pinned FLRTVC acquisition failed; no engine staged successfully"
    note_flrtvc_unavailable "$reason"
    return 2
  fi
  return 0
}

function run_flrtvc {
  typeset capture lslpp emgr rc reason
  if [ -n "$FLRTVC" ]; then
    cp "$FLRTVC" "$WORKDIR/flrtvc-report.txt" || return 1
    FLRTVC=$WORKDIR/flrtvc-report.txt
    ksh "$FLRTVC_RUN" --validate-report "$FLRTVC" || return 4
    return 0
  fi
  capture=$WORKDIR/flrt-input
  mkdir "$capture" || return 1
  ksh "$FLRT" --out "$capture" >"$WORKDIR/flrt-export.out" || return 4
  set -- "$capture"/*.lslpp.txt
  [ "$#" -eq 1 ] && [ -f "$1" ] || return 4
  lslpp=$1
  set -- "$capture"/*.emgr.txt
  [ "$#" -eq 1 ] && [ -f "$1" ] || return 4
  emgr=$1
  ksh "$FLRTVC_RUN" --engine "$WORKDIR/engine/flrtvc.ksh" \
    --apar-csv "$WORKDIR/defs-snap/ibm-apar-csv.csv" \
    --lslpp "$lslpp" --emgr "$emgr" --provenance-out "$WORKDIR/flrtvc-producer.tsv" >"$WORKDIR/flrtvc-report.txt" 2>"$WORKDIR/flrtvc-run.err"
  rc=$?
  if [ "$rc" -ne 0 ] || [ ! -s "$WORKDIR/flrtvc-report.txt" ]; then
    reason=$(flrtvc_run_unavailable_reason "$WORKDIR/flrtvc-run.err") || reason=
    if [ -n "$reason" ]; then
      cat "$WORKDIR/flrtvc-run.err" >&2
      note_flrtvc_unavailable "$reason"
      return 2
    fi
    cat "$WORKDIR/flrtvc-run.err" >&2
    echo "aixray-scan: IBM FLRTVC did not complete; report not produced" >&2
    return 4
  fi
  FLRTVC=$WORKDIR/flrtvc-report.txt
}

# --- resolve every selected mode's doors before any exec ---
if [ "$WANT_ASSESS" -eq 1 ]; then
  FLRTVC_RUN=$(resolve_door flrtvc-run.ksh ../../flrtvc-run/run.ksh)
  FLRT=$(resolve_door flrt-export.ksh ../../flrt-export/run.ksh)
  CVE_TABLE_PARSE=$(resolve_door cve-table-parse.ksh ../../cve-table/parse/run.ksh)
  require_door "$FLRTVC_RUN"
  require_door "$FLRT"
  require_door "$CVE_TABLE_PARSE"
  CUR_PRODUCER=$(resolve_door currency-producer.ksh ../../currency/producer/run.ksh)
  CUR_EVAL=$(resolve_door currency-evaluate.ksh ../../currency/evaluate/run.ksh)
  require_door "$CUR_PRODUCER"
  require_door "$CUR_EVAL"
  COMPOSE=$(resolve_door compose.ksh ../../compose/aixray/run.ksh ../compose/aixray.ksh)
  FACT_PROBE=$(resolve_door fact-probe.ksh ../../probe/facts/run.ksh)
  FACT_IDENTITY=$(resolve_door fact-identity.ksh ../../facts/identity/run.ksh)
  FACT_OS=$(resolve_door fact-os.ksh ../../facts/os/run.ksh)
  FACT_FIRMWARE=$(resolve_door fact-firmware.ksh ../../facts/firmware/run.ksh)
  FACT_CPU=$(resolve_door fact-cpu.ksh ../../facts/cpu/run.ksh)
  FACT_MEMORY=$(resolve_door fact-memory.ksh ../../facts/memory/run.ksh)
  FACT_PAGING=$(resolve_door fact-paging.ksh ../../facts/paging/run.ksh)
  FACT_STORAGE=$(resolve_door fact-storage.ksh ../../facts/storage/run.ksh)
  FACT_RECOVERY=$(resolve_door fact-recovery.ksh ../../facts/recovery/run.ksh)
  FACT_FILESYSTEMS=$(resolve_door fact-filesystems.ksh ../../facts/filesystems/run.ksh)
  require_door "$COMPOSE"
  require_door "$FACT_PROBE"
  require_door "$FACT_IDENTITY"
  require_door "$FACT_OS"
  require_door "$FACT_FIRMWARE"
  require_door "$FACT_CPU"
  require_door "$FACT_MEMORY"
  require_door "$FACT_PAGING"
  require_door "$FACT_STORAGE"
  require_door "$FACT_RECOVERY"
  require_door "$FACT_FILESYSTEMS"
  # VERIFIED against the landed render family. rpt-emitter takes five named
  # inputs and writes the PTXDOC to stdout -- it has no --out:
  #   --envelope F --facts DIR --currency F --defs F --manifests F.tsv
  # --manifests is shipped build-time data, never generated on the box.
  #
  # VERIFIED against the landed tools.d/render/score-formulas and
  # tools.d/render/apply-scores: score-formulas computes a scores sidecar to
  # stdout from --in FILE (it renders nothing); apply-scores reads --in FILE
  # and --scores FILE and writes the scored document to stdout (it has no
  # --out). This runner always runs score-formulas itself and passes the
  # sidecar to apply-scores via --scores, rather than letting apply-scores
  # invoke score-formulas implicitly, so the sidecar this runner used is an
  # explicit, inspectable file on disk.
  if [ "$WANT_HTML" -eq 1 ] || [ "$WANT_PTXDOC" -eq 1 ]; then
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
    # rpt-emitter requires a readable --defs document. The default is
    # ptxray-defs.sh --update; --offline and PTXRAY_OFFLINE=1 use --cache.
    # A downloader failure still produces a not-loaded defs document.
    DEF_EVAL_FOR_HTML=$(resolve_door definitions-evaluate.ksh ../../definitions/evaluate/run.ksh)
    require_door "$DEF_EVAL_FOR_HTML"
    DEF_MERGE_CURRENCY=$(resolve_door definitions-merge-currency.ksh ../../definitions/merge-currency/run.ksh)
    require_door "$DEF_MERGE_CURRENCY"
    # The report renders currency controls, so the producer + evaluate pair is
    # resolved for this lane too; the pair itself runs once, below, whether or
    # not the standalone --currency-status lane is selected.
    CUR_PRODUCER=$(resolve_door currency-producer.ksh ../../currency/producer/run.ksh)
    CUR_EVAL=$(resolve_door currency-evaluate.ksh ../../currency/evaluate/run.ksh)
    require_door "$CUR_PRODUCER"
    require_door "$CUR_EVAL"
    if [ -n "$FLRTVC" ]; then
      # A live FLRTVC report feeds the emitter's cve pillar as --exposure.
      CVE_TABLE_PARSE=$(resolve_door cve-table-parse.ksh ../../cve-table/parse/run.ksh)
      require_door "$CVE_TABLE_PARSE"
    fi
    RENDER_CONTRACT=$(resolve_door render-contract.ksh ../../render/contract/validate ../render/contract/validate)
  fi
  if [ "$WANT_JSON" -eq 1 ]; then
    REPORT_JSON=$(resolve_door report-json.ksh ../../report/json/run.ksh)
    require_door "$REPORT_JSON"
  fi
fi
if [ "$WANT_CVE" -eq 1 ]; then
  CVE_TABLE=$(resolve_door cve-table.ksh ../../cve-table/cve-table/run.ksh)
  require_door "$CVE_TABLE"
fi
if [ "$WANT_CURRENCY" -eq 1 ]; then
  CUR_PRODUCER=$(resolve_door currency-producer.ksh ../../currency/producer/run.ksh)
  CUR_EVAL=$(resolve_door currency-evaluate.ksh ../../currency/evaluate/run.ksh)
  CUR_JSON=$(resolve_door currency-json.ksh ../../currency/json/run.ksh)
  CUR_TEXT=$(resolve_door currency-text.ksh ../../currency/text/run.ksh)
  CUR_HTML=$(resolve_door currency-html.ksh ../../currency/html/run.ksh)
  require_door "$CUR_PRODUCER"
  require_door "$CUR_EVAL"
  require_door "$CUR_JSON"
  require_door "$CUR_TEXT"
  require_door "$CUR_HTML"
fi
if [ "$WANT_DEFS" -eq 1 ] && [ "$WANT_ASSESS" -eq 0 ]; then
  DEF_PARSE=$(resolve_door definitions-parse.ksh ../../definitions/parse/run.ksh)
  DEF_EVAL=$(resolve_door definitions-evaluate.ksh ../../definitions/evaluate/run.ksh)
  DEF_HTML=$(resolve_door definitions-acquisition-html.ksh ../../definitions/acquisition-html/run.ksh)
  require_door "$DEF_PARSE"
  require_door "$DEF_EVAL"
  require_door "$DEF_HTML"
fi
if [ "$WANT_FLRT" -eq 1 ]; then
  FLRT=$(resolve_door flrt-export.ksh ../../flrt-export/run.ksh)
  require_door "$FLRT"
fi

# --- --out DIR must be an existing directory ---
if [ -n "$OUT_DIR" ]; then
  if [ ! -d "$OUT_DIR" ]; then
    echo "aixray-scan: cannot write $OUT_DIR" >&2
    exit 2
  fi
fi

# --- unreadable required files ---
if [ -n "$FLRTVC" ]; then
  if [ ! -f "$FLRTVC" ] || [ ! -r "$FLRTVC" ]; then
    echo "aixray-scan: cannot read $FLRTVC" >&2
    exit 2
  fi
fi
if [ -n "$BUNDLE" ]; then
  if [ ! -f "$BUNDLE" ] || [ ! -r "$BUNDLE" ]; then
    echo "aixray-scan: cannot read $BUNDLE" >&2
    exit 2
  fi
fi

# --- work TMP for assessment / currency / definitions ---
WORKDIR=
if [ "$WANT_ASSESS" -eq 1 ] || [ "$WANT_CURRENCY" -eq 1 ] || [ "$WANT_DEFS" -eq 1 ]; then
  WORKDIR=${TMPDIR:-/tmp}/aixray-scan.$$
  umask 077
  mkdir "$WORKDIR" || { echo "aixray-scan: cannot write work dir" >&2; exit 1; }
  trap 'rm -rf "$WORKDIR"' 0 1 2 3 15
fi

if [ -n "$OUT_DIR" ]; then
  DEST=$OUT_DIR
else
  DEST=$WORKDIR
fi

# HTML (and scored PTXDOC) record definition provenance. Default: download.
# --offline / PTXRAY_OFFLINE=1: cache only. Missing data does not stop the scan.
# FLRTVC runs only when the IBM APAR feed is usable. A staging failure
# (download, pin, cache, ksh93, ZIP reader) omits exposure and continues.
# An incomplete engine run, a failed inventory, and --validate-clean still stop.
if [ "$WANT_ASSESS" -eq 1 ]; then
  acquire_definitions
  if [ "$APAR_USABLE" -eq 1 ]; then
    flrtvc_rc=0
    if [ -z "$FLRTVC" ]; then
      acquire_flrtvc
      flrtvc_rc=$?
      if [ "$flrtvc_rc" -eq 0 ] && ! flrtvc_ksh93_present; then
        note_flrtvc_unavailable "ksh93 is required for IBM FLRTVC"
        flrtvc_rc=2
      fi
    fi
    if [ "$flrtvc_rc" -eq 0 ]; then
      run_flrtvc
      flrtvc_rc=$?
    fi
    # Operator-supplied --flrtvc-report skips acquire and leaves no engine file.
    if [ "$flrtvc_rc" -eq 0 ] && [ -s "$WORKDIR/engine/flrtvc.ksh" ]; then
      note_flrtvc_staged
    fi
    if [ "$flrtvc_rc" -eq 0 ]; then
      ksh "$CVE_TABLE_PARSE" --highest-cvss --flrtvc-report "$FLRTVC" >"$WORKDIR/exposure.tsv" || exit $?
      if [ ! -s "$WORKDIR/exposure.tsv" ]; then
        FLRTVC_CLEAN=1
        echo '# clean FLRTVC report: no exposure rows' >"$WORKDIR/exposure.tsv"
      fi
      if [ -n "$OUT_DIR" ]; then
        cp "$FLRTVC" "$OUT_DIR/flrtvc-report.txt" || exit 1
      fi
    elif [ "$flrtvc_rc" -ne 2 ]; then
      exit "$flrtvc_rc"
    fi
  fi
elif [ "$DEFINITIONS_OFFLINE" -eq 1 ] && [ "$WANT_CURRENCY" -eq 1 ]; then
  acquire_definitions
fi

# --- currency state: one producer + evaluate run per scan, not per lane ---
# The report (--html) and the standalone --currency-status lane both render
# evaluated currency state, so it is produced exactly once and shared. A
# failing producer is a scan failure named on stderr, never a silent empty
# file handed to the emitter.
if [ "$WANT_ASSESS" -eq 1 ] || [ "$WANT_CURRENCY" -eq 1 ]; then
  REGISTRY=$(resolve_data ../data/source-registry.json ../../../data/source-registry.json)
  if [ -n "$BUNDLE" ]; then
    ksh "$CUR_PRODUCER" --registry "$REGISTRY" --definitions-bundle "$BUNDLE" --out "$WORKDIR/producers.tsv"
  else
    ksh "$CUR_PRODUCER" --registry "$REGISTRY" --out "$WORKDIR/producers.tsv"
  fi
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  if [ -s "$WORKDIR/flrtvc-producer.tsv" ]; then
    awk -F '\t' -v sidecar="$WORKDIR/flrtvc-producer.tsv" '
      BEGIN {
        if ((getline row < sidecar) != 1 || split(row, f, "\t") != 10 ||
            f[1] != "ibm-flrtvc" || f[2] != "true" ||
            f[9] != "verified" || f[10] != "verified") exit 1
        if ((getline extra < sidecar) != 0) exit 1
        close(sidecar)
      }
      $1 == "ibm-flrtvc" { print row; found++; next }
      { print }
      END { if (found != 1) exit 1 }
    ' "$WORKDIR/producers.tsv" >"$WORKDIR/producers-merged.tsv" || exit 4
    mv "$WORKDIR/producers-merged.tsv" "$WORKDIR/producers.tsv" || exit 1
  fi

  ksh "$CUR_EVAL" --in "$WORKDIR/producers.tsv" --out "$WORKDIR/state.tsv"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi
fi

# A zero-row report can establish absence only for current advisory data.
# Compare its own vintage as well: a new bundle cannot freshen an old import.
if [ "$FLRTVC_CLEAN" -eq 1 ]; then
  if ! ksh "$FLRTVC_RUN" --validate-clean "$FLRTVC" --currency-state "$WORKDIR/state.tsv"; then
    echo "aixray-scan: current matching APAR data is required for a clean conclusion; report not produced" >&2
    exit 4
  fi
fi

# --- exec order: currency state, flrt-export, fact-probe, facts, compose,
#     render chain (emitter, score-formulas, apply-scores, compose),
#     report-json, cve-table, currency, definitions. Exit the first non-zero. ---

if [ "$WANT_FLRT" -eq 1 ]; then
  ksh "$FLRT" --out "$FLRT_DIR"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi
fi

if [ "$WANT_ASSESS" -eq 1 ]; then
  AIXRAY_ROLE=$(vios_scan_classify)
  export AIXRAY_ROLE
  unset AIXRAY_VIOS_ACCEPTANCE
  unset AIXRAY_VIOS_EDITION
  if [ "$AIXRAY_ROLE" = vios ]; then
    AIXRAY_VIOS_EDITION=catalog-ready
    export AIXRAY_VIOS_EDITION
  fi

  # The fact tools are pure transformers: they read a capture on --in and
  # never probe. fact-probe is the door that runs the read-only probes on this
  # box and writes one capture per fact. A probe the box cannot answer leaves
  # its capture empty and the fact emits its typed null.
  ksh "$FACT_PROBE" --out "$WORKDIR/probe"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$FACT_IDENTITY" --in "$WORKDIR/probe/identity" --out "$DEST/fact-identity.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$FACT_OS" --in "$WORKDIR/probe/os" --out "$DEST/fact-os.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$FACT_FIRMWARE" --in "$WORKDIR/probe/firmware" --out "$DEST/fact-firmware.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$FACT_CPU" --in "$WORKDIR/probe/cpu" --out "$DEST/fact-cpu.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$FACT_MEMORY" --in "$WORKDIR/probe/memory" --out "$DEST/fact-memory.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$FACT_PAGING" --in "$WORKDIR/probe/paging" --out "$DEST/fact-paging.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$FACT_STORAGE" --in "$WORKDIR/probe/storage" --out "$DEST/fact-storage.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$FACT_RECOVERY" --in "$WORKDIR/probe/recovery" --out "$DEST/fact-recovery.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$FACT_FILESYSTEMS" --in "$WORKDIR/probe/filesystems" --out "$DEST/fact-filesystems.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  COMPOSE_OPS=
  if [ "$COMPLIANCE" != all ] && [ "$COMPLIANCE" != ops ]; then
    COMPOSE_OPS=ops
  fi
  if [ -n "$COMPOSE_OPS" ]; then
    ksh "$COMPOSE" --json --no-menu --group "$COMPLIANCE" --group ops >"$WORKDIR/envelope.json"
  else
    ksh "$COMPOSE" --json --no-menu --group "$COMPLIANCE" >"$WORKDIR/envelope.json"
  fi
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  # This run only. Four live_branch values, nothing else. Dispatch already
  # wrote vios_edition. Patch envelope.json before the date-only emit copy
  # so report.json and the emitter see the same key. Does not read
  # AIXRAY_FIXTURES and does not set live_verified.
  if [ "$AIXRAY_ROLE" = vios ]; then
    awk '
#VAWK-START
function jget(line, key,    p, rest, i, c, esc, out) {
  p = index(line, "\"" key "\"")
  if (p == 0) return ""
  rest = substr(line, p + length(key) + 2)
  if (sub(/^[ \t]*:[ \t]*"/, "", rest) != 1) return ""
  out = ""
  esc = 0
  for (i = 1; i <= length(rest); i++) {
    c = substr(rest, i, 1)
    if (esc) {
      out = out c
      esc = 0
      continue
    }
    if (c == "\\") {
      esc = 1
      continue
    }
    if (c == "\"") return out
    out = out c
  }
  return ""
}
function kind(b) {
  if (b == "subject_absent") return "absent"
  if (index(b, "configured_") == 1) return "conf"
  return "other"
}
function take(id, br) {
  if (id == "sea_failover") {
    if (seen_sea) dup = 1
    seen_sea = 1
    b_sea = br
  } else if (id == "npiv_maps") {
    if (seen_npiv) dup = 1
    seen_npiv = 1
    b_npiv = br
  } else if (id == "vscsi_maps") {
    if (seen_vscsi) dup = 1
    seen_vscsi = 1
    b_vscsi = br
  } else if (id == "ssp_cluster") {
    if (seen_ssp) dup = 1
    seen_ssp = 1
    b_ssp = br
  }
}
{
  line[NR] = $0
  if (inf == 0 && index($0, "\"role\"") > 0 && index($0, "\"tool\"") == 0)
    role = jget($0, "role")
  if (index($0, "\"findings\"") > 0) inf = 1
  if (inf == 0) next
  id = jget($0, "id")
  if (id == "") next
  take(id, jget($0, "live_branch"))
}
END {
  if (role != "vios") {
    for (i = 1; i <= NR; i++) print line[i]
    exit
  }
  acc = "subjects-ungraded"
  if (!dup && seen_sea && seen_npiv && seen_vscsi && seen_ssp) {
    k1 = kind(b_sea)
    k2 = kind(b_npiv)
    k3 = kind(b_vscsi)
    k4 = kind(b_ssp)
    if (k1 == "other" || k2 == "other" || k3 == "other" || k4 == "other")
      acc = "subjects-ungraded"
    else if (k1 == "absent" && k2 == "absent" && k3 == "absent" && k4 == "absent")
      acc = "absence-only"
    else if (k1 == "conf" && k2 == "conf" && k3 == "conf" && k4 == "conf")
      acc = "subjects-present"
    else
      acc = "subjects-mixed"
  }
  wrote = 0
  for (i = 1; i <= NR; i++) {
    s = line[i]
    if (wrote == 0 && index(s, "\"vios_acceptance\"") > 0 && index(s, "\"tool\"") == 0) {
      sub(/"vios_acceptance"[ \t]*:[ \t]*"[^"]*"/, "\"vios_acceptance\": \"" acc "\"", s)
      wrote = 1
    } else if (wrote == 0 && index(s, "\"findings\"") > 0) {
      print "  \"vios_acceptance\": \"" acc "\","
      wrote = 1
    }
    print s
  }
}
#VAWK-END
' "$WORKDIR/envelope.json" > "$WORKDIR/envelope-accept.json" || exit 1
    if [ ! -s "$WORKDIR/envelope-accept.json" ]; then
      echo "aixray-scan: cannot write vios acceptance" >&2
      exit 1
    fi
    mv "$WORKDIR/envelope-accept.json" "$WORKDIR/envelope.json" || exit 1
  fi

  if [ "$WANT_PTXDOC" -eq 1 ]; then
    # Definition status for the report's provenance stamp. Evaluated here, not
    # in the definitions lane below, so it is ready before the emitter and runs
    # exactly once whichever lanes are selected.
    if [ -n "$BUNDLE" ] && [ -f "$BUNDLE" ]; then
      ksh "$DEF_EVAL_FOR_HTML" --bundle "$BUNDLE" --out "$WORKDIR/status.json"
      rc=$?
      if [ "$rc" -ne 0 ]; then
        write_unavailable_defs
      fi
    else
      write_unavailable_defs
    fi
    if [ -s "$WORKDIR/flrtvc-producer.tsv" ]; then
      ksh "$DEF_MERGE_CURRENCY" --defs "$WORKDIR/status.json" --state "$WORKDIR/state.tsv" \
        >"$WORKDIR/status-merged.json" || exit $?
      mv "$WORKDIR/status-merged.json" "$WORKDIR/status.json" || exit 1
    fi
    merge_defs_tsv
    stamp_flrtvc_engine_defs

    # Currency state came from the single producer+evaluate run above; it is
    # never truncated here.

    # Emitter scan-time converter requires "YYYY-MM-DD HH:MM TZ". Compose
    # writes AIXRAY_TODAY verbatim, and fixture runs pin a date-only value.
    # Pad that date to noon UTC for the emitter only; envelope.json (JSON
    # report) is unchanged.
    EMIT_ENVELOPE=$WORKDIR/envelope.json
    GEN=$(sed -n 's/^[[:space:]]*"generated":[[:space:]]*"\([^"]*\)".*/\1/p' "$WORKDIR/envelope.json" | sed -n '1p')
    case "$GEN" in
      [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])
        awk -v g="$GEN 12:00 UTC" '
          /"generated":/ && !done {
            sub(/"generated":[ \t]*"[^"]*"/, "\"generated\": \"" g "\"")
            done=1
          }
          { print }
        ' "$WORKDIR/envelope.json" > "$WORKDIR/envelope-emit.json"
        EMIT_ENVELOPE=$WORKDIR/envelope-emit.json
        ;;
    esac

    if [ "$APAR_USABLE" -eq 1 ] && [ -n "$FLRTVC" ]; then
      # A live FLRTVC report feeds the emitter's cve pillar as --exposure.
      # Without one the emitter emits its typed NOT_ASSESSED; no empty
      # exposure file is ever created.
      ksh "$RENDER_EMITTER" \
        --envelope "$EMIT_ENVELOPE" \
        --facts "$DEST" \
        --currency "$WORKDIR/state.tsv" \
        --defs "$WORKDIR/status.json" \
        --manifests "$MANIFESTS" \
        --scanner-version "$PTXRAY_RUNNER_VERSION" \
        --exposure "$WORKDIR/exposure.tsv" >"$WORKDIR/document.ptxs"
    else
      ksh "$RENDER_EMITTER" \
        --envelope "$EMIT_ENVELOPE" \
        --facts "$DEST" \
        --currency "$WORKDIR/state.tsv" \
        --defs "$WORKDIR/status.json" \
        --manifests "$MANIFESTS" \
        --scanner-version "$PTXRAY_RUNNER_VERSION" >"$WORKDIR/document.ptxs"
    fi
    rc=$?
    if [ "$rc" -ne 0 ]; then
      exit "$rc"
    fi

    ksh "$RENDER_SCORE_FORMULAS" --in "$WORKDIR/document.ptxs" > "$WORKDIR/scores.tsv"
    rc=$?
    if [ "$rc" -ne 0 ]; then
      exit "$rc"
    fi

    ksh "$RENDER_APPLY_SCORES" --in "$WORKDIR/document.ptxs" --scores "$WORKDIR/scores.tsv" > "$WORKDIR/scored.ptxs"
    rc=$?
    if [ "$rc" -ne 0 ]; then
      exit "$rc"
    fi

    # Currency state is not the PTXDOC; copy it even if the validator refuses.
    if ! cp "$WORKDIR/producers.tsv" "$OUT_DIR/producers.tsv"; then
      echo "aixray-scan: cannot write $OUT_DIR/producers.tsv" >&2
      exit 2
    fi

    # Never ship an invalid Blueprint feed. Missing validator: do not write.
    KEEP_PTX=0
    if [ -f "$RENDER_CONTRACT" ]; then
      ksh "$RENDER_CONTRACT" --in "$WORKDIR/scored.ptxs" \
        >"$WORKDIR/scan-validate.out" 2>"$WORKDIR/scan-validate.err"
      vrc=$?
      if [ "$vrc" -eq 0 ]; then
        KEEP_PTX=1
      else
        cat "$WORKDIR/scan-validate.err" >&2
        # AIX still writes HTML and JSON with KEEP_PTX left at 0.
        # A VIOS document that does not validate is not a report.
        if [ "$AIXRAY_ROLE" = vios ]; then
          exit "$vrc"
        fi
      fi
    fi
    if [ "$KEEP_PTX" -eq 1 ]; then
      if ! cp "$WORKDIR/scored.ptxs" "$OUT_DIR/scan.ptx"; then
        echo "aixray-scan: cannot write $OUT_DIR/scan.ptx" >&2
        exit 2
      fi
      chmod 0600 "$OUT_DIR/scan.ptx"
      printf 'Report ready: %s\n' "$OUT_DIR/scan.ptx"
    fi
  fi

  if [ "$WANT_HTML" -eq 1 ]; then
    # --out is always present here: --html requires it. --tty adds the ASCII
    # snapshot on stderr; it is a modifier beside --out, never a substitute.
    set -- --in "$WORKDIR/scored.ptxs" --out "$OUT_DIR"
    if [ "$WANT_PDF" -eq 1 ]; then
      set -- "$@" --pdf
    fi
    if [ "$WANT_TTY" -eq 1 ]; then
      set -- "$@" --tty
    fi
    ksh "$RENDER_COMPOSE" "$@"
    rc=$?
    if [ "$rc" -ne 0 ]; then
      exit "$rc"
    fi
  fi

  if [ "$WANT_JSON" -eq 1 ]; then
    set -- --in "$WORKDIR/envelope.json"
    if [ "$APAR_USABLE" -eq 1 ] && [ -s "$WORKDIR/exposure.tsv" ]; then
      set -- "$@" --exposure "$WORKDIR/exposure.tsv"
    fi
    if [ -n "$OUT_DIR" ]; then
      set -- "$@" --out "$OUT_DIR/report.json"
    fi
    ksh "$REPORT_JSON" "$@"
    rc=$?
    if [ "$rc" -ne 0 ]; then
      exit "$rc"
    fi
  fi
fi

if [ "$WANT_CVE" -eq 1 ]; then
  set -- --flrtvc-report "$FLRTVC"
  if [ "$WANT_ASSESS" -eq 1 ]; then
    set -- "$@" --highest-cvss
  fi
  if [ -n "$OUT_DIR" ]; then
    set -- "$@" --out "$OUT_DIR/cve-table.html"
  fi
  ksh "$CVE_TABLE" "$@"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi
fi

if [ "$WANT_CURRENCY" -eq 1 ]; then
  # state.tsv came from the single producer+evaluate run above. currency.json
  # is produced first so the text and html renderers consume JSON, never TSV.
  if [ -n "$OUT_DIR" ]; then
    CURRENCY_JSON=$OUT_DIR/currency.json
  else
    CURRENCY_JSON=$WORKDIR/currency.json
  fi

  ksh "$CUR_JSON" --in "$WORKDIR/state.tsv" --out "$CURRENCY_JSON"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi
  # Without --out, --currency-status publishes the JSON on stdout -- the one
  # stdout-publishing product this mode advertises (the sibling runner keeps
  # the same contract). The JSON lives in the work dir, which is removed at
  # exit, so copy it out now rather than leaving the mode silent.
  if [ -z "$OUT_DIR" ]; then
    cat "$CURRENCY_JSON"
    rc=$?
    if [ "$rc" -ne 0 ]; then
      echo "aixray-scan: cannot write currency.json to stdout" >&2
      exit "$rc"
    fi
  fi

  if [ -n "$OUT_DIR" ]; then
    ksh "$CUR_TEXT" --in "$CURRENCY_JSON" --out "$OUT_DIR/currency.txt"
  else
    ksh "$CUR_TEXT" --in "$CURRENCY_JSON" --out "$WORKDIR/currency.txt"
  fi
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  if [ -n "$OUT_DIR" ]; then
    ksh "$CUR_HTML" --in "$CURRENCY_JSON" --out "$OUT_DIR/currency.html"
  else
    ksh "$CUR_HTML" --in "$CURRENCY_JSON" --out "$WORKDIR/currency.html"
  fi
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi
fi

if [ "$WANT_DEFS" -eq 1 ] && [ "$WANT_ASSESS" -eq 0 ]; then
  ksh "$DEF_PARSE" --bundle "$BUNDLE" --out "$WORKDIR/parsed.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  ksh "$DEF_EVAL" --bundle "$BUNDLE" --out "$WORKDIR/status.json"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi

  if [ -n "$OUT_DIR" ]; then
    ksh "$DEF_HTML" --in "$WORKDIR/status.json" --out "$OUT_DIR/acquisition.html"
  else
    ksh "$DEF_HTML" --in "$WORKDIR/status.json"
  fi
  rc=$?
  if [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi
fi

exit 0
