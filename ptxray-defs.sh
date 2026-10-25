#!/bin/sh
# PTxray definitions downloader. This adjacent program is the only PTxray
# assessment component that can make a network request. It fetches IBM and
# CISA sources, caches them, and writes a local unsigned envelope. It also
# fetches a separately pinned IBM engine. It never executes, sources,
# evaluates, or remediates anything.
set -u
PATH=/usr/bin:/bin
export PATH
LC_ALL=C
export LC_ALL
unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY all_proxy no_proxy NO_PROXY
unset CURL_HOME CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR SSLKEYLOGFILE
unset OPENSSL_CONF OPENSSL_CONF_INCLUDE OPENSSL_MODULES OPENSSL_ENGINES
unset OPENSSL_TRACE OPENSSL_MALLOC_FD OPENSSL_MALLOC_FAILURES
unset OPENSSL_MALLOC_SEED CTLOG_FILE RANDFILE
unset LIBPATH LD_LIBRARY_PATH LD_PRELOAD LD_AUDIT SHLIB_PATH
unset LDR_PRELOAD LDR_PRELOAD64
unset DYLD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH DYLD_INSERT_LIBRARIES
unset DYLD_FRAMEWORK_PATH DYLD_FALLBACK_FRAMEWORK_PATH
unset ENV BASH_ENV KSH_ENV ZDOTDIR
unset CLICOLOR LSCOLORS LS_COLORS
unset UNZIP UNZIPOPT ZIPINFO ZIPINFOOPT
unset PERL5LIB PERLLIB PERL5OPT PERL5DB PERL_UNICODE PERL_HASH_SEED_DEBUG
unset PYTHONPATH PYTHONHOME PYTHONSTARTUP PYTHONUSERBASE PYTHONINSPECT
unset PYTHONHTTPSVERIFY PYTHONSAFEPATH PYTHONWARNINGS
unset CLASSPATH JAVA_TOOL_OPTIONS _JAVA_OPTIONS JDK_JAVA_OPTIONS JAVA_OPTIONS
unset IBM_JAVA_OPTIONS JAVA_HOME JRE_HOME PERLIO PERL5SHELL
umask 077

PTXRAY_DEFS_VERSION="1.9.0"

PTXRAY_DEFS_TEST_BUILD=0
PTXRAY_DEFS_CACHE='/var/ptxray/data'
PTXRAY_DEFS_SOURCE_COUNT=4
PTXRAY_DEFS_SOURCE_IDS='cisa-kev ibm-apar-csv ibmi-psp-group-levels ibm-flrt-firmware'
PTXRAY_DEFS_SOURCE_EXTS='json csv tsv tsv'
PTXRAY_DEFS_SOURCE_FILES='cisa-kev.json ibm-apar-csv.csv ibmi-psp-group-levels.tsv ibm-flrt-firmware.tsv'
PTXRAY_FLRTVC_VERSION='0.8.14'
PTXRAY_FLRTVC_SHA256='b5c97af32f576c7c653f59b6df30f23dddd8339b6c13800247d9ef16e03e15de'
PTXRAY_DEFS_FLRT_MTM_LIST='9009-22A	VL950_045
9009-41A	VL950_045
9009-42A	VL950_045
9105-22A	ML1030_030
9105-41B	ML1030_030
9105-42A	ML1030_030
9105-22B	ML1030_030
9080-HEX	MH1030_075
9080-M9S	VH950_045
9043-MRX	MM1030_030
9028-21B	ML1030_030'

# One source URL table. FLRT is this host plus ptxray_defs_flrt_request_path.
PTXRAY_DEFS_URL_APAR='https://esupport.ibm.com/customercare/flrt/doc?page=aparCSV'
PTXRAY_DEFS_URL_KEV='https://www.cisa.gov/sites/default/files/csv/known_exploited_vulnerabilities.csv'
PTXRAY_DEFS_URL_PSP='https://public.dhe.ibm.com/services/us/igsc/PSP/xmldoc.xml'
PTXRAY_DEFS_URL_FLRT='https://esupport.ibm.com'
PTXRAY_DEFS_USER_AGENT="PTxray/$PTXRAY_DEFS_VERSION"
PTXRAY_DEFS_MAX_BUNDLE=52428800
PTXRAY_DEFS_MAX_PAYLOAD=33554432
PTXRAY_DEFS_MAX_ENCODED=44739244
PTXRAY_DEFS_CAP_APAR=8388608
PTXRAY_DEFS_CAP_KEV=8388608
PTXRAY_DEFS_CAP_PSP=1048576
PTXRAY_DEFS_CAP_FLRT=262144
# Zero-install HTTPS fallbacks (perl, python3) verify against this fixed AIX
# OpenSSL trust directory (OPENSSLDIR /var/ssl, hashed links), plus the
# bundle file only when it exists. They never use library or env defaults.
PTXRAY_DEFS_CA_DIR=/var/ssl/certs
PTXRAY_DEFS_CA_FILE=/var/ssl/cert.pem
# Exact hostnames, implicit port 443. No other host is fetched.
PTXRAY_DEFS_ALLOWED_HOSTS='esupport.ibm.com public.dhe.ibm.com www.cisa.gov'
PTXRAY_DEFS_FETCHER=
PTXRAY_DEFS_FETCH_TOOL=
PTXRAY_DEFS_SCLIENT_BIN=
PTXRAY_DEFS_SCLIENT_SKIP=
PTXRAY_DEFS_SCLIENT_CA=
PTXRAY_DEFS_SCLIENT_CA_MODE=
PTXRAY_DEFS_SCLIENT_TLS=
PTXRAY_DEFS_SCLIENT_FLAGS=
PTXRAY_DEFS_SCLIENT_IDLE=30
PTXRAY_DEFS_SCLIENT_TOTAL=120
PTXRAY_DEFS_FETCH_REASON=
PTXRAY_DEFS_FETCH_STATUS=
PTXRAY_DEFS_FETCH_CONTENT_LENGTH=
PTXRAY_DEFS_FETCH_LAST_MODIFIED=
PTXRAY_DEFS_FETCH_CONTENT_TYPE=
PTXRAY_DEFS_FETCH_HTML=
# Free-space preflight before a definition download. 64 MB covers the source
# caps plus the local envelope and the pinned FLRTVC engine. Exit code 5.
PTXRAY_DEFS_MIN_FREE_MB=64
PTXRAY_DEFS_EXIT_NOSPACE=5
PTXRAY_DEFS_FETCH_CA_FILE=
PTXRAY_FLRTVC_STAGE=
PTXRAY_FLRTVC_STAGE_ID=
PTXRAY_DEFS_WORK=
PTXRAY_DEFS_FAILURE=malformed
PTXRAY_DEFS_SNAPSHOT_DIR=
PTXRAY_DEFS_SNAPSHOT_DIR_ID=
PTXRAY_DEFS_SNAPSHOT_ACTIVE=0

ptxray_defs_fail() {
  case "$1" in
    signature|rollback|malformed|unsafe-cache|lock-contention)
      PTXRAY_DEFS_FAILURE=$1
      ;;
    *)
      PTXRAY_DEFS_FAILURE=malformed
      ;;
  esac
  return 1
}

ptxray_defs_cleanup() {
  if [ -n "$PTXRAY_FLRTVC_STAGE" ] && [ -n "$PTXRAY_FLRTVC_STAGE_ID" ] \
      && [ "$PTXRAY_FLRTVC_STAGE_ID" = "$(ptxray_defs_cache_file_identity "$PTXRAY_FLRTVC_STAGE" 2>/dev/null)" ]; then
    rm -f "$PTXRAY_FLRTVC_STAGE" 2>/dev/null || :
  fi
  if [ "$PTXRAY_DEFS_SNAPSHOT_ACTIVE" -eq 1 ] \
      && [ -n "$PTXRAY_DEFS_SNAPSHOT_DIR" ] \
      && [ "$PTXRAY_DEFS_SNAPSHOT_DIR_ID" = "$(ptxray_defs_cache_dir_identity \
        "$PTXRAY_DEFS_SNAPSHOT_DIR" 2>/dev/null)" ]; then
    for PTXRAY_DEFS_SNAPSHOT_NAME in cisa-kev.csv ibm-apar-csv.csv \
        ibmi-psp-group-levels.tsv ibm-flrt-firmware.tsv \
        cisa-kev-cves.txt defs-sources.tsv bundle.ptxray-defs; do
      PTXRAY_DEFS_SNAPSHOT_PATH=$PTXRAY_DEFS_SNAPSHOT_DIR/$PTXRAY_DEFS_SNAPSHOT_NAME
      ptxray_defs_cache_file_identity "$PTXRAY_DEFS_SNAPSHOT_PATH" \
        >/dev/null 2>&1 \
        && rm -f "$PTXRAY_DEFS_SNAPSHOT_PATH" 2>/dev/null || :
    done
  fi
  PTXRAY_DEFS_SNAPSHOT_DIR=
  PTXRAY_DEFS_SNAPSHOT_DIR_ID=
  PTXRAY_DEFS_SNAPSHOT_ACTIVE=0
  case "$PTXRAY_DEFS_WORK" in
    "$PTXRAY_DEFS_CACHE"/.work.*)
      [ -d "$PTXRAY_DEFS_WORK" ] && [ ! -L "$PTXRAY_DEFS_WORK" ] \
        && rm -rf "$PTXRAY_DEFS_WORK"
      ;;
  esac
  PTXRAY_DEFS_WORK=
}
trap 'ptxray_defs_cleanup' 0
trap 'ptxray_defs_cleanup; trap - 0 1 2 3 15; exit 1' 1 2 3 15

ptxray_defs_error() {
  echo "ptxray-defs: $1" >&2
  return 1
}

ptxray_defs_select_openssl() {
  PTXRAY_DEFS_OPENSSL_TRIED=
  for PTXRAY_DEFS_OPENSSL in \
      /usr/bin/openssl \
      /opt/freeware/bin/openssl \
      /QOpenSys/pkgs/bin/openssl \
      /QOpenSys/QIBM/ProdData/SC1/OpenSSL/bin/openssl
  do
    PTXRAY_DEFS_OPENSSL_TRIED="$PTXRAY_DEFS_OPENSSL_TRIED$PTXRAY_DEFS_OPENSSL
"
    PTXRAY_DEFS_OPENSSL=$(ptxray_defs_trusted_tool "$PTXRAY_DEFS_OPENSSL") \
      && { printf '%s\n' "$PTXRAY_DEFS_OPENSSL"; return 0; }
  done
  ptxray_defs_error 'a supported fixed-path OpenSSL verifier is unavailable' \
    || :
  printf '%s' "$PTXRAY_DEFS_OPENSSL_TRIED" >&2
  return 1
}

ptxray_defs_select_curl() {
  for PTXRAY_DEFS_CURL in \
      /usr/bin/curl \
      /opt/freeware/bin/curl \
      /opt/freeware/bin/curl_64 \
      /QOpenSys/pkgs/bin/curl
  do
    PTXRAY_DEFS_CURL=$(ptxray_defs_trusted_tool "$PTXRAY_DEFS_CURL") \
      && { printf '%s\n' "$PTXRAY_DEFS_CURL"; return 0; }
  done
  return 1
}

# IBM ships /usr/bin/perl and /usr/opt/python3/bin/python3 as root-owned
# ABSOLUTE symlinks, which ptxray_defs_trusted_tool deliberately refuses. For
# interpreter candidates only, resolve exactly one absolute hop whose link is
# owned by a trusted owner inside a trusted directory, then apply the full
# trusted_tool rule to the target. Anything else falls through to trusted_tool.
ptxray_defs_trusted_interpreter() {
  PTXRAY_DEFS_INTERP=$1
  if [ -L "$PTXRAY_DEFS_INTERP" ]; then
    PTXRAY_DEFS_INTERP_LS=$(LC_ALL=C ls -l "$PTXRAY_DEFS_INTERP" 2>/dev/null) || return 1
    PTXRAY_DEFS_INTERP_OWNER=$(printf '%s\n' "$PTXRAY_DEFS_INTERP_LS" | awk '{print $3}')
    ptxray_defs_owner_trusted "$PTXRAY_DEFS_INTERP_OWNER" || return 1
    PTXRAY_DEFS_INTERP_TARGET=$(printf '%s\n' "$PTXRAY_DEFS_INTERP_LS" | awk '{
      for (i = 1; i <= NF; i++) if ($i == "->") { print $(i+1); exit }
    }')
    case "$PTXRAY_DEFS_INTERP_TARGET" in
      /*/*)
        case "$PTXRAY_DEFS_INTERP_TARGET" in
          */../*|*/./*|*/..|*/.|*' '*) return 1;;
        esac
        # Every ancestor of the LINK must pass the same directory rule that
        # trusted_tool applies to the target's ancestors.
        PTXRAY_DEFS_INTERP_DIR=$(CDPATH= cd -- "$(dirname "$PTXRAY_DEFS_INTERP")" \
          2>/dev/null && (pwd -P 2>/dev/null || pwd)) || return 1
        while :; do
          ptxray_defs_safe_dir "$PTXRAY_DEFS_INTERP_DIR" || return 1
          [ "$PTXRAY_DEFS_INTERP_DIR" != / ] || break
          PTXRAY_DEFS_INTERP_PARENT=${PTXRAY_DEFS_INTERP_DIR%/*}
          [ -n "$PTXRAY_DEFS_INTERP_PARENT" ] || PTXRAY_DEFS_INTERP_PARENT=/
          [ "$PTXRAY_DEFS_INTERP_PARENT" != "$PTXRAY_DEFS_INTERP_DIR" ] || return 1
          PTXRAY_DEFS_INTERP_DIR=$PTXRAY_DEFS_INTERP_PARENT
        done
        ptxray_defs_trusted_tool "$PTXRAY_DEFS_INTERP_TARGET"
        return $?
        ;;
    esac
  fi
  ptxray_defs_trusted_tool "$PTXRAY_DEFS_INTERP"
}

# The perl fallback: HTTP::Tiny + IO::Socket::SSL, verify_SSL on, explicit CA
# directory (and file only if present), TLS >= 1.2, no proxies, no redirects
# (max_redirect 0, matching curl --max-redirs 0), and the requested and final
# URL must both be https on an allowed host (port 443 unless an allowlist
# entry names host:port; production entries name none). Any TLS, hostname, status, size
# or write failure exits non-zero. No single quotes may appear in this text.
PTXRAY_DEFS_PERL_FETCH='use strict; use warnings;
use HTTP::Tiny; use IO::Socket::SSL;
my ($url, $out, $limit, $ua, $cadir, $cafile, $allow) = @ARGV;
my %ok = map { lc($_) => 1 } split /\s+/, $allow;
sub allowed { my $u = shift; return 0 unless defined $u;
  return 0 unless $u =~ m{\Ahttps://([A-Za-z0-9.-]+)(?::([0-9]{1,5}))?(/[!-~]*)\z};
  my $key = (!defined $2 || $2 eq "443") ? lc $1 : lc "$1:$2";
  return $ok{$key} ? 1 : 0; }
allowed($url) or do { print STDERR "perl HTTP::Tiny: refused non-allowlisted URL\n"; exit 1 };
# Trust is ONLY the explicit CA directory (and file when given): disable
# HTTP::Tiny default bundle discovery (Mozilla::CA, SSL_CERT_FILE, distro paths).
{ no warnings "redefine"; *HTTP::Tiny::_find_CA_file = sub { return undef }; }
delete @ENV{qw(SSL_CERT_FILE SSL_CERT_DIR PERL_LWP_SSL_CA_FILE PERL_LWP_SSL_CA_PATH HTTPS_CA_FILE HTTPS_CA_DIR)};
my %ssl = (SSL_ca_path => $cadir, SSL_ca_file => (length $cafile ? $cafile : undef),
  SSL_version => "SSLv23:!SSLv2:!SSLv3:!TLSv1:!TLSv1_1");
my $h = HTTP::Tiny->new(agent => $ua, verify_SSL => 1, SSL_options => \%ssl,
  max_redirect => 0, timeout => 60, keep_alive => 0,
  proxy => undef, http_proxy => undef, https_proxy => undef);
open(my $fh, ">", $out) or do { print STDERR "perl HTTP::Tiny: cannot open output\n"; exit 1 };
binmode $fh; my $n = 0;
my $r = $h->request("GET", $url, { data_callback => sub {
  $n += length $_[0]; die "response exceeds size limit\n" if $n > $limit;
  print {$fh} $_[0] or die "write failed\n"; } });
close($fh) or do { print STDERR "perl HTTP::Tiny: write failed\n"; exit 1 };
if ($r->{status} == 200 && allowed($r->{url}) && !$r->{redirects}) { exit 0 }
my $why = $r->{status} == 599 ? (split /\n/, ($r->{content} // ""))[0] // "" : "";
print STDERR "perl HTTP::Tiny: HTTP $r->{status} $r->{reason} $why\n";
exit 1;'

# The python3 fallback: urllib with a PROTOCOL_TLS_CLIENT context (certificate
# and hostname required), explicit CA directory/file, TLS >= 1.2, proxies
# disabled, redirects refused, allowlisted https host, bounded body. Runs with
# -I (isolated: no PYTHON* env, no user site). No single quotes in this text.
PTXRAY_DEFS_PYTHON_FETCH='import sys, ssl, urllib.request, urllib.parse
url, out, limit, ua, cadir, cafile, allow = sys.argv[1:8]
limit = int(limit); allow = set(h.lower() for h in allow.split())
def allowed(u):
    try:
        p = urllib.parse.urlsplit(u or "")
        key = p.hostname or ""
        if p.port not in (None, 443): key += ":%d" % p.port
    except ValueError:
        return False
    return (p.scheme == "https" and key in allow
            and p.username is None and p.password is None)
def die(msg):
    sys.stderr.write("python3 urllib: " + msg + "\n"); sys.exit(1)
if not allowed(url): die("refused non-allowlisted URL")
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k): return None
try:
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    ctx.verify_mode = ssl.CERT_REQUIRED; ctx.check_hostname = True
    ctx.load_verify_locations(cafile=cafile or None, capath=cadir)
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}),
        urllib.request.HTTPSHandler(context=ctx), NoRedirect())
    req = urllib.request.Request(url, headers={"User-Agent": ua})
    n = 0
    with opener.open(req, timeout=60) as r, open(out, "wb") as f:
        if r.status != 200 or not allowed(r.geturl()): die("HTTP %s from %s" % (r.status, r.geturl()))
        while True:
            b = r.read(65536)
            if not b: break
            n += len(b)
            if n > limit: die("response exceeds size limit")
            f.write(b)
except SystemExit: raise
except Exception as e:
    die(type(e).__name__ + ": " + str(e)[:200])'

ptxray_defs_fetch_ca_ready() {
  [ -d "$PTXRAY_DEFS_CA_DIR" ] && [ ! -L "$PTXRAY_DEFS_CA_DIR" ] || return 1
  ptxray_defs_safe_dir "$PTXRAY_DEFS_CA_DIR" || return 1
  PTXRAY_DEFS_FETCH_CA_FILE=
  if [ -f "$PTXRAY_DEFS_CA_FILE" ] && [ ! -L "$PTXRAY_DEFS_CA_FILE" ] \
      && [ -r "$PTXRAY_DEFS_CA_FILE" ]; then
    PTXRAY_DEFS_FETCH_CA_FILE=$PTXRAY_DEFS_CA_FILE
  fi
  return 0
}

# Ordered transport selection. openssl s_client is first when that openssl
# can verify hostnames and a usable CA store was found. Otherwise the
# existing order is unchanged: fixed-path curl, then perl, then python3.
# Sets PTXRAY_DEFS_FETCHER (sclient|curl|perl|python3) and PTXRAY_DEFS_FETCH_TOOL.
# PTXRAY_DEFS_SCLIENT_SKIP says why s_client was not selected.
ptxray_defs_select_fetcher() {
  PTXRAY_DEFS_FETCHER=
  PTXRAY_DEFS_FETCH_TOOL=
  PTXRAY_DEFS_SCLIENT_SKIP=
  if ptxray_defs_sclient_prepare; then
    PTXRAY_DEFS_FETCHER=sclient
    PTXRAY_DEFS_FETCH_TOOL=$PTXRAY_DEFS_SCLIENT_BIN
    return 0
  fi
  if PTXRAY_DEFS_CURL=$(ptxray_defs_select_curl); then
    # curl trusts the same CA store as s_client, never its own bundle.
    if ptxray_defs_curl_find_ca; then
      PTXRAY_DEFS_FETCHER=curl
      PTXRAY_DEFS_FETCH_TOOL=$PTXRAY_DEFS_CURL
      return 0
    fi
  fi
  ptxray_defs_fetch_ca_ready || return 1
  for PTXRAY_DEFS_CAND in /usr/bin/perl /opt/freeware/bin/perl; do
    PTXRAY_DEFS_CAND=$(ptxray_defs_trusted_interpreter "$PTXRAY_DEFS_CAND") || continue
    "$PTXRAY_DEFS_CAND" -e 'use HTTP::Tiny 0.056; use IO::Socket::SSL 1.968; use Net::SSLeay 1.49; exit 0' \
      </dev/null >/dev/null 2>&1 || continue
    PTXRAY_DEFS_FETCHER=perl
    PTXRAY_DEFS_FETCH_TOOL=$PTXRAY_DEFS_CAND
    return 0
  done
  for PTXRAY_DEFS_CAND in /usr/opt/python3/bin/python3 /usr/bin/python3 /opt/freeware/bin/python3; do
    PTXRAY_DEFS_CAND=$(ptxray_defs_trusted_interpreter "$PTXRAY_DEFS_CAND") || continue
    "$PTXRAY_DEFS_CAND" -I -c 'import ssl, urllib.request; ssl.TLSVersion.TLSv1_2; ssl.PROTOCOL_TLS_CLIENT' \
      </dev/null >/dev/null 2>&1 || continue
    PTXRAY_DEFS_FETCHER=python3
    PTXRAY_DEFS_FETCH_TOOL=$PTXRAY_DEFS_CAND
    return 0
  done
  return 1
}

ptxray_defs_fetcher_label() {
  case "$PTXRAY_DEFS_FETCHER" in
    sclient) printf 'openssl s_client (%s; CA %s)' "$PTXRAY_DEFS_FETCH_TOOL" \
      "$PTXRAY_DEFS_SCLIENT_CA";;
    curl) printf 'curl (%s; CA %s)' "$PTXRAY_DEFS_FETCH_TOOL" "$PTXRAY_DEFS_SCLIENT_CA";;
    perl) printf 'perl HTTP::Tiny + IO::Socket::SSL (%s; CA %s%s)' "$PTXRAY_DEFS_FETCH_TOOL" \
      "$PTXRAY_DEFS_CA_DIR" "${PTXRAY_DEFS_FETCH_CA_FILE:+ + $PTXRAY_DEFS_FETCH_CA_FILE}";;
    python3) printf 'python3 urllib + ssl (%s; CA %s%s)' "$PTXRAY_DEFS_FETCH_TOOL" \
      "$PTXRAY_DEFS_CA_DIR" "${PTXRAY_DEFS_FETCH_CA_FILE:+ + $PTXRAY_DEFS_FETCH_CA_FILE}";;
    *) printf 'none';;
  esac
}

ptxray_defs_no_fetcher() {
  if [ -n "$PTXRAY_DEFS_SCLIENT_SKIP" ]; then
    ptxray_defs_error "openssl s_client not selected: $PTXRAY_DEFS_SCLIENT_SKIP" || :
  fi
  ptxray_defs_error 'no supported HTTPS transport: a supported fixed-path curl is unavailable (/usr/bin/curl, /opt/freeware/bin/curl, /opt/freeware/bin/curl_64, /QOpenSys/pkgs/bin/curl), and no verified fallback loaded (perl HTTP::Tiny + IO::Socket::SSL, python3 ssl) with trust directory /var/ssl/certs. Install curl at /opt/freeware/bin/curl (AIX Toolbox).'
}

# Print "FREE_KB MOUNT" for the filesystem holding $1, walking up to the
# nearest existing parent. Tries POSIX `df -Pk` (Available = field 4), then
# AIX `df -k` (Free = field 3 when the header carries Iused). Returns 1 when
# no df output can be parsed.
ptxray_defs_free_kb() {
  PTXRAY_DEFS_DF_PATH=$1
  while [ ! -e "$PTXRAY_DEFS_DF_PATH" ]; do
    case "$PTXRAY_DEFS_DF_PATH" in
      /|'') break;;
    esac
    PTXRAY_DEFS_DF_PATH=$(dirname "$PTXRAY_DEFS_DF_PATH")
  done
  [ -e "$PTXRAY_DEFS_DF_PATH" ] || return 1
  PTXRAY_DEFS_DF_OUT=$(LC_ALL=C df -Pk "$PTXRAY_DEFS_DF_PATH" 2>/dev/null) \
    && PTXRAY_DEFS_DF_LINE=$(printf '%s\n' "$PTXRAY_DEFS_DF_OUT" | awk '
      NR == 1 { next }
      NF >= 6 && $4 ~ /^[0-9]+$/ { line = $4 " " $NF }
      END { if (line == "") exit 1; print line }') \
    && { printf '%s\n' "$PTXRAY_DEFS_DF_LINE"; return 0; }
  PTXRAY_DEFS_DF_OUT=$(LC_ALL=C df -k "$PTXRAY_DEFS_DF_PATH" 2>/dev/null) || return 1
  printf '%s\n' "$PTXRAY_DEFS_DF_OUT" | awk '
    NR == 1 { aix = ($0 ~ /Iused/); next }
    { f = aix ? $3 : $4 }
    NF >= 6 && f ~ /^[0-9]+$/ { line = f " " $NF }
    END { if (line == "") exit 1; print line }'
}

# Fail fast when the filesystem of any argument path has less than
# PTXRAY_DEFS_MIN_FREE_MB free. Unparseable df output warns and continues;
# post-transfer size checks and write failures remain the second boundary.
ptxray_defs_space_preflight() {
  for PTXRAY_DEFS_SPACE_PATH in "$@"; do
    PTXRAY_DEFS_SPACE=$(ptxray_defs_free_kb "$PTXRAY_DEFS_SPACE_PATH") || {
      echo "ptxray-defs: WARNING: could not read free space for $PTXRAY_DEFS_SPACE_PATH; continuing" >&2
      continue
    }
    PTXRAY_DEFS_SPACE_KB=${PTXRAY_DEFS_SPACE%% *}
    PTXRAY_DEFS_SPACE_FS=${PTXRAY_DEFS_SPACE#* }
    PTXRAY_DEFS_SPACE_MB=$((PTXRAY_DEFS_SPACE_KB / 1024))
    if [ "$PTXRAY_DEFS_SPACE_MB" -lt "$PTXRAY_DEFS_MIN_FREE_MB" ]; then
      echo "ptxray: need $PTXRAY_DEFS_MIN_FREE_MB MB free in $PTXRAY_DEFS_SPACE_FS (have $PTXRAY_DEFS_SPACE_MB MB) for $PTXRAY_DEFS_SPACE_PATH; free space or grow $PTXRAY_DEFS_SPACE_FS (chfs -a size=+512M $PTXRAY_DEFS_SPACE_FS)" >&2
      return 1
    fi
  done
  return 0
}

ptxray_defs_require_identity() {
  [ "$PTXRAY_DEFS_TEST_BUILD" -eq 0 ] || return 0
  PTXRAY_DEFS_PLATFORM=$(uname -s 2>/dev/null) || return 1
  case "$PTXRAY_DEFS_PLATFORM" in
    AIX)
      [ "$(id -u 2>/dev/null)" = 0 ] || return 1
      ;;
    OS400)
      [ -x /QOpenSys/usr/bin/qsh ] || return 1
      PTXRAY_DEFS_IDENTITY=$(/QOpenSys/usr/bin/qsh -c \
        '/usr/bin/db2 "SELECT VARCHAR(TRIM(SESSION_USER),128) CONCAT '\''|'\'' CONCAT VARCHAR(TRIM(SYSTEM_USER),128) FROM SYSIBM.SYSDUMMY1"' \
        2>/dev/null) || return 1
      printf '%s\n' "$PTXRAY_DEFS_IDENTITY" | awk '
        /\|/ && $0 !~ /RECORD/ {row=$0;gsub(/^[ \t]+|[ \t]+$/,"",row);if(row!=""){n++;split(row,v,"[|]");gsub(/^[ \t]+|[ \t]+$/,"",v[1]);gsub(/^[ \t]+|[ \t]+$/,"",v[2]);a=toupper(v[1]);b=toupper(v[2])}}
        END{exit !(n==1&&a!="")}' || return 1
      ;;
    *) return 1;;
  esac
  return 0
}

ptxray_defs_valid_ymd() {
  printf '%s\n' "$1" | awk -F- '
    function leap(y){return y%400==0 || (y%4==0 && y%100!=0)}
    NF==3 && $1 ~ /^[0-9][0-9][0-9][0-9]$/ \
      && $2 ~ /^[0-9][0-9]$/ && $3 ~ /^[0-9][0-9]$/ {
      y=$1+0;m=$2+0;d=$3+0
      dim=31
      if(m==4||m==6||m==9||m==11)dim=30
      else if(m==2)dim=leap(y)?29:28
      if(m>=1&&m<=12&&d>=1&&d<=dim)ok=1
    }
    END{exit ok?0:1}'
}

ptxray_defs_day_number() {
  printf '%s\n' "$1" | awk -F- '
    {y=$1+0;m=$2+0;d=$3+0;a=int((14-m)/12);y=y+4800-a;m=m+12*a-3;
     print d+int((153*m+2)/5)+365*y+int(y/4)-int(y/100)+int(y/400)-32045}'
}

ptxray_defs_timestamp_parts() {
  PTXRAY_DEFS_TS=$1
  case "$PTXRAY_DEFS_TS" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z) ;;
    *) return 1;;
  esac
  PTXRAY_DEFS_TS_DATE=${PTXRAY_DEFS_TS%%T*}
  ptxray_defs_valid_ymd "$PTXRAY_DEFS_TS_DATE" || return 1
  PTXRAY_DEFS_TS_TIME=${PTXRAY_DEFS_TS#*T}; PTXRAY_DEFS_TS_TIME=${PTXRAY_DEFS_TS_TIME%Z}
  PTXRAY_DEFS_TS_H=${PTXRAY_DEFS_TS_TIME%%:*}
  PTXRAY_DEFS_TS_REST=${PTXRAY_DEFS_TS_TIME#*:}
  PTXRAY_DEFS_TS_M=${PTXRAY_DEFS_TS_REST%%:*}
  PTXRAY_DEFS_TS_S=${PTXRAY_DEFS_TS_REST#*:}
  PTXRAY_DEFS_TS_H=${PTXRAY_DEFS_TS_H#0}; PTXRAY_DEFS_TS_M=${PTXRAY_DEFS_TS_M#0}; PTXRAY_DEFS_TS_S=${PTXRAY_DEFS_TS_S#0}
  [ -n "$PTXRAY_DEFS_TS_H" ] || PTXRAY_DEFS_TS_H=0
  [ -n "$PTXRAY_DEFS_TS_M" ] || PTXRAY_DEFS_TS_M=0
  [ -n "$PTXRAY_DEFS_TS_S" ] || PTXRAY_DEFS_TS_S=0
  [ "$PTXRAY_DEFS_TS_H" -le 23 ] && [ "$PTXRAY_DEFS_TS_M" -le 59 ] \
    && [ "$PTXRAY_DEFS_TS_S" -le 59 ] || return 1
  PTXRAY_DEFS_TS_DAY=$(ptxray_defs_day_number "$PTXRAY_DEFS_TS_DATE") || return 1
  PTXRAY_DEFS_TS_SECOND=$((PTXRAY_DEFS_TS_H*3600+PTXRAY_DEFS_TS_M*60+PTXRAY_DEFS_TS_S))
}

# Directory owner is trusted when (lower-cased) it is root, bin, qsys,
# qsecofr, or the current user. Literals stay lower-case: PASE ls -l prints
# qsys, not QSYS.
ptxray_defs_owner_trusted() {
  PTXRAY_DEFS_OWNER=$(printf '%s\n' "$1" | tr '[:upper:]' '[:lower:]')
  PTXRAY_DEFS_ME=$(id -un 2>/dev/null) || return 1
  PTXRAY_DEFS_ME=$(printf '%s\n' "$PTXRAY_DEFS_ME" | tr '[:upper:]' '[:lower:]')
  [ "$PTXRAY_DEFS_OWNER" = root ] || [ "$PTXRAY_DEFS_OWNER" = bin ] \
    || [ "$PTXRAY_DEFS_OWNER" = qsys ] || [ "$PTXRAY_DEFS_OWNER" = qsecofr ] \
    || [ "$PTXRAY_DEFS_OWNER" = "$PTXRAY_DEFS_ME" ]
}

# One per-directory trust rule for every ancestor walk.
ptxray_defs_dir_trusted() {
  PTXRAY_DEFS_DIR=$1
  [ -d "$PTXRAY_DEFS_DIR" ] && [ ! -L "$PTXRAY_DEFS_DIR" ] || return 1
  PTXRAY_DEFS_LS=$(LC_ALL=C ls -ld "$PTXRAY_DEFS_DIR" 2>/dev/null) || return 1
  PTXRAY_DEFS_MODE=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $1}')
  PTXRAY_DEFS_OWNER=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $3}')
  PTXRAY_DEFS_GROUP=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $4}')
  ptxray_defs_owner_trusted "$PTXRAY_DEFS_OWNER" || return 1
  # IBM i ships /, /QOpenSys and /home as drwxrwsrwx qsys and /tmp as
  # drwxrwsrwt qsys (measured PASE modes). IFS object authority, not PASE
  # mode bits, governs who can create there. Other directories keep the
  # full ownership and writability rule. The setgid bit (S/s in column 7)
  # is never treated as a write bit.
  case "$PTXRAY_DEFS_DIR" in
    /|/QOpenSys|/home|/tmp)
      [ -n "${PTXRAY_DEFS_PLATFORM:-}" ] \
        || PTXRAY_DEFS_PLATFORM=$(uname -s 2>/dev/null) || return 1
      if [ "$PTXRAY_DEFS_PLATFORM" = OS400 ] \
          && [ "$PTXRAY_DEFS_OWNER" = qsys ]; then
        return 0
      fi
      ;;
  esac
  # World-writable directories are never trusted. Group-writable is allowed
  # only when the owner is root and the group is AIX system (gid 0) or IBM i
  # 0, matching IBM's shipped /opt/freeware 775 layout.
  [ "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c9)" != w ] || return 1
  if [ "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c6)" = w ]; then
    [ "$PTXRAY_DEFS_OWNER" = root ] || return 1
    [ "$PTXRAY_DEFS_GROUP" = system ] || [ "$PTXRAY_DEFS_GROUP" = 0 ] || return 1
  fi
  return 0
}

ptxray_defs_safe_dir() {
  ptxray_defs_dir_trusted "$1"
}

ptxray_defs_trusted_tool() {
  PTXRAY_DEFS_TOOL=$1
  if [ -L "$PTXRAY_DEFS_TOOL" ]; then
    PTXRAY_DEFS_LS=$(LC_ALL=C ls -l "$PTXRAY_DEFS_TOOL" 2>/dev/null) || return 1
    PTXRAY_DEFS_OWNER=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $3}')
    ptxray_defs_owner_trusted "$PTXRAY_DEFS_OWNER" || return 1
    PTXRAY_DEFS_LINK_TARGET=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{
      for (i = 1; i <= NF; i++) if ($i == "->") { print $(i+1); exit }
    }')
    case "$PTXRAY_DEFS_LINK_TARGET" in
      ''|.|..|/*|*/*) return 1;;
    esac
    PTXRAY_DEFS_TOOL=$(dirname "$PTXRAY_DEFS_TOOL")/$PTXRAY_DEFS_LINK_TARGET
  fi
  [ -x "$PTXRAY_DEFS_TOOL" ] && [ -f "$PTXRAY_DEFS_TOOL" ] \
    && [ ! -L "$PTXRAY_DEFS_TOOL" ] || return 1
  PTXRAY_DEFS_LS=$(LC_ALL=C ls -ld "$PTXRAY_DEFS_TOOL" 2>/dev/null) || return 1
  PTXRAY_DEFS_MODE=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $1}')
  PTXRAY_DEFS_LINKS=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $2}')
  PTXRAY_DEFS_OWNER=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $3}')
  [ "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c1)" = - ] \
    && [ "$PTXRAY_DEFS_LINKS" = 1 ] \
    && ptxray_defs_owner_trusted "$PTXRAY_DEFS_OWNER" \
    && [ "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c6)" != w ] \
    && [ "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c9)" != w ] || return 1
  PTXRAY_DEFS_TOOL_DIR=$(CDPATH= cd -- "$(dirname "$PTXRAY_DEFS_TOOL")" \
    2>/dev/null && (pwd -P 2>/dev/null || pwd)) || return 1
  while :; do
    ptxray_defs_safe_dir "$PTXRAY_DEFS_TOOL_DIR" || return 1
    if [ "$PTXRAY_DEFS_TOOL_DIR" = / ]; then
      printf '%s\n' "$PTXRAY_DEFS_TOOL"
      return 0
    fi
    PTXRAY_DEFS_TOOL_PARENT=${PTXRAY_DEFS_TOOL_DIR%/*}
    [ -n "$PTXRAY_DEFS_TOOL_PARENT" ] || PTXRAY_DEFS_TOOL_PARENT=/
    [ "$PTXRAY_DEFS_TOOL_PARENT" != "$PTXRAY_DEFS_TOOL_DIR" ] || return 1
    PTXRAY_DEFS_TOOL_DIR=$PTXRAY_DEFS_TOOL_PARENT
  done
}

# Run snapshots may live below a sticky temporary directory. Sticky writable
# ancestors are safe for an owner-owned child because other users cannot rename
# that child; a writable non-sticky ancestor is rejected. Each directory is
# first tested with the shared helper (IBM i shipped roots, /home/<profile>
# drwxr-sr-x, /tmp/<dir> drwxr-sr-x, setgid-not-write). The sticky exception
# remains for AIX /tmp (drwxrwxrwt root) so that walk is unchanged.
ptxray_defs_private_ancestry_safe() {
  PTXRAY_DEFS_ANCESTOR=$1
  case "$PTXRAY_DEFS_ANCESTOR" in /*) ;; *) return 1;; esac
  while :; do
    if ptxray_defs_dir_trusted "$PTXRAY_DEFS_ANCESTOR"; then
      :
    else
      [ -d "$PTXRAY_DEFS_ANCESTOR" ] && [ ! -L "$PTXRAY_DEFS_ANCESTOR" ] \
        || return 1
      PTXRAY_DEFS_ANCESTOR_LS=$(LC_ALL=C ls -ld "$PTXRAY_DEFS_ANCESTOR" \
        2>/dev/null) || return 1
      PTXRAY_DEFS_ANCESTOR_MODE=$(printf '%s\n' "$PTXRAY_DEFS_ANCESTOR_LS" \
        | awk '{print $1}')
      PTXRAY_DEFS_ANCESTOR_OWNER=$(printf '%s\n' "$PTXRAY_DEFS_ANCESTOR_LS" \
        | awk '{print $3}')
      ptxray_defs_owner_trusted "$PTXRAY_DEFS_ANCESTOR_OWNER" || return 1
      PTXRAY_DEFS_ANCESTOR_GROUP=$(printf '%s' "$PTXRAY_DEFS_ANCESTOR_MODE" \
        | cut -c6)
      PTXRAY_DEFS_ANCESTOR_OTHER=$(printf '%s' "$PTXRAY_DEFS_ANCESTOR_MODE" \
        | cut -c9)
      if [ "$PTXRAY_DEFS_ANCESTOR_GROUP" = w ] \
          || [ "$PTXRAY_DEFS_ANCESTOR_OTHER" = w ]; then
        case "$(printf '%s' "$PTXRAY_DEFS_ANCESTOR_MODE" | cut -c10)" in
          t|T) ;;
          *) return 1;;
        esac
      else
        return 1
      fi
    fi
    [ "$PTXRAY_DEFS_ANCESTOR" = / ] && return 0
    PTXRAY_DEFS_ANCESTOR_PARENT=${PTXRAY_DEFS_ANCESTOR%/*}
    [ -n "$PTXRAY_DEFS_ANCESTOR_PARENT" ] || PTXRAY_DEFS_ANCESTOR_PARENT=/
    [ "$PTXRAY_DEFS_ANCESTOR_PARENT" != "$PTXRAY_DEFS_ANCESTOR" ] || return 1
    PTXRAY_DEFS_ANCESTOR=$PTXRAY_DEFS_ANCESTOR_PARENT
  done
}

# Cached trust inputs are created mode 0600 and must remain single-link regular
# files owned by the privileged caller (or root).  The identity string lets a
# caller prove that the same directory entry survived a bounded read.
ptxray_defs_cache_file_identity() {
  PTXRAY_DEFS_FILE=$1
  [ -f "$PTXRAY_DEFS_FILE" ] && [ ! -L "$PTXRAY_DEFS_FILE" ] \
    && [ -r "$PTXRAY_DEFS_FILE" ] || return 1
  PTXRAY_DEFS_LS=$(LC_ALL=C ls -ldi "$PTXRAY_DEFS_FILE" 2>/dev/null) || return 1
  PTXRAY_DEFS_INODE=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $1}')
  PTXRAY_DEFS_MODE=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $2}')
  PTXRAY_DEFS_LINKS=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $3}')
  PTXRAY_DEFS_OWNER=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $4}')
  PTXRAY_DEFS_SIZE=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $6}')
  PTXRAY_DEFS_ME=$(id -un 2>/dev/null) || return 1
  case "$PTXRAY_DEFS_INODE:$PTXRAY_DEFS_LINKS:$PTXRAY_DEFS_SIZE" in
    *[!0-9:]*|::*|*:|:) return 1;;
  esac
  [ "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c1-10)" = '-rw-------' ] \
    && [ "$PTXRAY_DEFS_LINKS" = 1 ] \
    && { [ "$PTXRAY_DEFS_OWNER" = root ] \
         || [ "$PTXRAY_DEFS_OWNER" = "$PTXRAY_DEFS_ME" ]; } || return 1
  printf '%s|%s|%s|%s\n' "$PTXRAY_DEFS_INODE" "$PTXRAY_DEFS_SIZE" \
    "$PTXRAY_DEFS_OWNER" "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c1-10)"
}

# Owner-only directories are 0700. IBM i IFS inherits setgid from /home
# (drwxrwsrwx); chmod 700 does not clear it, so ls shows drwx--S---.
# Group execute (drwx--s---) and any other group/other rwx stay rejected.
ptxray_defs_owner_only_mode() {
  case "$1" in
    drwx------|drwx--S---) return 0 ;;
    *) return 1 ;;
  esac
}

ptxray_defs_cache_dir_identity() {
  PTXRAY_DEFS_DIR=$1
  [ -d "$PTXRAY_DEFS_DIR" ] && [ ! -L "$PTXRAY_DEFS_DIR" ] || return 1
  PTXRAY_DEFS_LS=$(LC_ALL=C ls -ldi "$PTXRAY_DEFS_DIR" 2>/dev/null) || return 1
  PTXRAY_DEFS_INODE=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $1}')
  PTXRAY_DEFS_MODE=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $2}')
  PTXRAY_DEFS_OWNER=$(printf '%s\n' "$PTXRAY_DEFS_LS" | awk '{print $4}')
  PTXRAY_DEFS_ME=$(id -un 2>/dev/null) || return 1
  case "$PTXRAY_DEFS_INODE" in ''|*[!0-9]*) return 1;; esac
  ptxray_defs_owner_only_mode "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c1-10)" \
    && { [ "$PTXRAY_DEFS_OWNER" = root ] \
         || [ "$PTXRAY_DEFS_OWNER" = "$PTXRAY_DEFS_ME" ]; } || return 1
  printf '%s|%s|%s\n' "$PTXRAY_DEFS_INODE" "$PTXRAY_DEFS_OWNER" \
    "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c1-10)"
}

# Production cache is /var/ptxray/data. The retired /var/ptxray/definitions
# tree is ignored. Non-root IBM i scan profiles cannot mkdir /var/ptxray;
# fall back to an owner-only $HOME/.ptxray/data. Test-build injects an
# isolated cache and keeps it.
ptxray_defs_resolve_cache() {
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -ne 0 ]; then
    return 0
  fi
  if [ -d /var/ptxray/data ] && [ ! -L /var/ptxray/data ]; then
    if ptxray_defs_cache_dir_identity /var/ptxray/data >/dev/null; then
      PTXRAY_DEFS_CACHE=/var/ptxray/data
      return 0
    fi
  fi
  if [ -d /var/ptxray ] && [ ! -L /var/ptxray ]; then
    if ptxray_defs_cache_dir_identity /var/ptxray >/dev/null; then
      PTXRAY_DEFS_CACHE=/var/ptxray/data
      return 0
    fi
  fi
  if [ ! -e /var/ptxray ]; then
    if mkdir -m 700 /var/ptxray 2>/dev/null; then
      PTXRAY_DEFS_CACHE=/var/ptxray/data
      return 0
    fi
  fi
  PTXRAY_DEFS_HOME=${HOME:-}
  case "$PTXRAY_DEFS_HOME" in
    /*)
      if [ -d "$PTXRAY_DEFS_HOME" ] && [ ! -L "$PTXRAY_DEFS_HOME" ] \
          && ptxray_defs_safe_dir "$PTXRAY_DEFS_HOME"; then
        if [ ! -e "$PTXRAY_DEFS_HOME/.ptxray" ]; then
          if ! mkdir -m 700 "$PTXRAY_DEFS_HOME/.ptxray" 2>/dev/null; then
            ptxray_defs_error 'no writable definitions cache: /var/ptxray cannot be created and $HOME is not a safe directory' || return 1
          fi
        fi
        PTXRAY_DEFS_CACHE=$PTXRAY_DEFS_HOME/.ptxray/data
        return 0
      fi
      ;;
  esac
  ptxray_defs_error 'no writable definitions cache: /var/ptxray cannot be created and $HOME is not a safe directory' || return 1
}

ptxray_defs_prepare_cache() {
  PTXRAY_DEFS_PARENT=${PTXRAY_DEFS_CACHE%/*}
  [ -n "$PTXRAY_DEFS_PARENT" ] || PTXRAY_DEFS_PARENT=/
  if [ ! -e "$PTXRAY_DEFS_PARENT" ]; then
    PTXRAY_DEFS_GRAND=${PTXRAY_DEFS_PARENT%/*}; [ -n "$PTXRAY_DEFS_GRAND" ] || PTXRAY_DEFS_GRAND=/
    ptxray_defs_safe_dir "$PTXRAY_DEFS_GRAND" \
      || { ptxray_defs_error "secure definitions cache is unavailable (unsafe-cache): $PTXRAY_DEFS_CACHE"; return 1; }
    mkdir -m 700 "$PTXRAY_DEFS_PARENT" 2>/dev/null \
      || { ptxray_defs_error "secure definitions cache is unavailable (unsafe-cache): $PTXRAY_DEFS_CACHE"; return 1; }
  fi
  ptxray_defs_safe_dir "$PTXRAY_DEFS_PARENT" \
    || { ptxray_defs_error "secure definitions cache is unavailable (unsafe-cache): $PTXRAY_DEFS_CACHE"; return 1; }
  if [ ! -e "$PTXRAY_DEFS_CACHE" ]; then
    mkdir -m 700 "$PTXRAY_DEFS_CACHE" 2>/dev/null \
      || { ptxray_defs_error "secure definitions cache is unavailable (unsafe-cache): $PTXRAY_DEFS_CACHE"; return 1; }
  fi
  ptxray_defs_safe_dir "$PTXRAY_DEFS_CACHE" \
    || { ptxray_defs_error "secure definitions cache is unavailable (unsafe-cache): $PTXRAY_DEFS_CACHE"; return 1; }
  chmod 700 "$PTXRAY_DEFS_CACHE" 2>/dev/null \
    || { ptxray_defs_error "secure definitions cache is unavailable (unsafe-cache): $PTXRAY_DEFS_CACHE"; return 1; }
}

ptxray_defs_make_work() {
  ptxray_defs_prepare_cache || return 1
  PTXRAY_DEFS_TRIES=0
  while [ "$PTXRAY_DEFS_TRIES" -lt 20 ]; do
    PTXRAY_DEFS_TOKEN=$(od -An -N8 -tx1 /dev/urandom 2>/dev/null | tr -dc 0-9a-f)
    [ -n "$PTXRAY_DEFS_TOKEN" ] || PTXRAY_DEFS_TOKEN="$$.$PTXRAY_DEFS_TRIES"
    PTXRAY_DEFS_WORK="$PTXRAY_DEFS_CACHE/.work.$PTXRAY_DEFS_TOKEN"
    if mkdir -m 700 "$PTXRAY_DEFS_WORK" 2>/dev/null; then return 0; fi
    PTXRAY_DEFS_TRIES=$((PTXRAY_DEFS_TRIES+1))
  done
  PTXRAY_DEFS_WORK=
  return 1
}

ptxray_defs_copy_bounded() {
  PTXRAY_DEFS_INPUT=$1; PTXRAY_DEFS_OUTPUT=$2; PTXRAY_DEFS_LIMIT=$3
  [ -f "$PTXRAY_DEFS_INPUT" ] && [ ! -L "$PTXRAY_DEFS_INPUT" ] \
    && [ -r "$PTXRAY_DEFS_INPUT" ] || return 1
  case "$PTXRAY_DEFS_LIMIT" in ''|*[!0-9]*) return 1;; esac
  [ "$PTXRAY_DEFS_LIMIT" -gt 0 ] || return 1
  if [ "$PTXRAY_DEFS_LIMIT" -le 4096 ]; then
    PTXRAY_DEFS_COPY_BS=1
    PTXRAY_DEFS_COPY_COUNT=$((PTXRAY_DEFS_LIMIT+1))
  else
    PTXRAY_DEFS_COPY_BS=1048576
    PTXRAY_DEFS_COPY_COUNT=$((PTXRAY_DEFS_LIMIT/PTXRAY_DEFS_COPY_BS+1))
  fi
  dd if="$PTXRAY_DEFS_INPUT" of="$PTXRAY_DEFS_OUTPUT" \
    bs="$PTXRAY_DEFS_COPY_BS" count="$PTXRAY_DEFS_COPY_COUNT" 2>/dev/null \
    || return 1
  PTXRAY_DEFS_SIZE=$(wc -c <"$PTXRAY_DEFS_OUTPUT" 2>/dev/null | tr -d ' ')
  case "$PTXRAY_DEFS_SIZE" in ''|*[!0-9]*) return 1;; esac
  [ "$PTXRAY_DEFS_SIZE" -gt 0 ] && [ "$PTXRAY_DEFS_SIZE" -le "$PTXRAY_DEFS_LIMIT" ]
}

ptxray_defs_sha256() {
  "$PTXRAY_DEFS_OPENSSL" dgst -sha256 -r "$1" 2>/dev/null | awk '{print $1}'
}

ptxray_defs_nth() {
  printf '%s\n' "$2" | awk -v n="$1" '{ print $n }'
}

ptxray_defs_source_index() {
  printf '%s\n' "$PTXRAY_DEFS_SOURCE_IDS" | awk -v want="$1" '{
    for (i = 1; i <= NF; i++) if ($i == want) { print i; exit 0 }
    exit 1
  }'
}

ptxray_defs_key_id() {
  "$PTXRAY_DEFS_OPENSSL" pkey -pubin -in "$1" -outform DER 2>/dev/null \
    | "$PTXRAY_DEFS_OPENSSL" dgst -sha256 -r 2>/dev/null \
    | awk '{print "sha256:" $1}'
}

ptxray_defs_validate_kev_catalog() {
  awk -v cveout="$2" '
    function fail(){bad=1;exit 1}
    function realdate(v, a,y,m,d,dim,leap){
      if(v!~/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/)return 0
      split(v,a,"-");y=a[1]+0;m=a[2]+0;d=a[3]+0
      if(m<1||m>12)return 0
      dim=31;if(m==4||m==6||m==9||m==11)dim=30
      if(m==2){leap=(y%400==0||(y%4==0&&y%100!=0));dim=leap?29:28}
      return d>=1&&d<=dim
    }
    function cve(v, tail){
      if(v!~/^CVE-[0-9][0-9][0-9][0-9]-[0-9]+$/)return 0
      tail=v;sub(/^CVE-[0-9][0-9][0-9][0-9]-/,"",tail)
      return length(tail)>=4&&length(tail)<=7
    }
    function utc(v, date,time,frac,a){
      if(v!~/^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]([.][0-9]+)?Z$/)return 0
      date=substr(v,1,10);time=substr(v,12,8);split(time,a,":")
      return realdate(date)&&a[1]+0<=23&&a[2]+0<=59&&a[3]+0<=59
    }
    function mark(k){if(seen[depth SUBSEP k]++)fail();key[depth]=k}
    function object_scalar(kind,v, k,allowed,dotted){
      k=key[depth]
      if(depth==1){
        allowed=" title catalogVersion dateReleased count vulnerabilities "
        if(index(allowed," " k " ")==0||k=="vulnerabilities")fail()
        got_top[k]=1
        if(k=="title"){if(kind!="S"||v=="")fail()}
        else if(k=="catalogVersion"){
          if(kind!="S"||v!~/^[0-9][0-9][0-9][0-9][.][0-9][0-9][.][0-9][0-9]$/)fail()
          dotted=v;gsub(/[.]/,"-",dotted);if(!realdate(dotted))fail();version=v
        } else if(k=="dateReleased"){
          if(kind!="S"||!utc(v))fail();released=substr(v,1,10)
        } else if(k=="count"){
          if(kind!="N"||v!~/^(0|[1-9][0-9]*)$/)fail();declared=v+0
        }
      } else if(vuln[depth]){
        allowed=" cveID vendorProject product vulnerabilityName dateAdded shortDescription requiredAction dueDate knownRansomwareCampaignUse notes cwes forensicTriage "
        if(index(allowed," " k " ")==0||k=="cwes"||kind!="S")fail()
        got[depth SUBSEP k]=1
        if(k=="cveID"){
          if(!cve(v)||cves[v]++)fail();vcve[depth]=v
        } else if(k=="dateAdded"||k=="dueDate"){
          if(!realdate(v))fail()
        } else if(k=="forensicTriage"){
          if(v!="Yes"&&v!="No")fail()
        } else if(k!="notes"&&v=="")fail()
      } else fail()
    }
    function scalar(kind,v){
      if(depth<1)fail()
      if(type[depth]=="O"){
        if(state[depth]!=2)fail();object_scalar(kind,v);state[depth]=3
      } else {
        if(state[depth]!=0)fail()
        if(!cwes_array[depth]||kind!="S"||v=="")fail()
        cwes_count[depth]++;state[depth]=1
      }
    }
    function begin(kind, parentkey,isv){
      isv=0
      if(depth==0){if(root_seen++||kind!="O")fail()}
      else if(type[depth]=="O"){
        if(state[depth]!=2)fail();parentkey=key[depth]
        if(depth==1){
          if(parentkey!="vulnerabilities"||kind!="A")fail()
          got_top[parentkey]=1;vuln_array_depth=depth+1
        } else if(vuln[depth]){
          if(parentkey!="cwes"||kind!="A")fail()
          got[depth SUBSEP parentkey]=1;cwes_parent=depth
        } else fail()
        state[depth]=3
      } else {
        if(state[depth]!=0)fail()
        if(depth==vuln_array_depth){if(kind!="O")fail();isv=1}
        else fail()
        state[depth]=1
      }
      depth++;type[depth]=kind;state[depth]=0
      if(isv)vuln[depth]=1
      if(cwes_parent==depth-1&&kind=="A"){cwes_array[depth]=1;cwes_parent=0}
    }
    function end_container(kind, k,required,n,a,parent){
      if(depth<1||type[depth]!=kind)fail()
      if(kind=="O"&&state[depth]!=0&&state[depth]!=3)fail()
      if(kind=="A"&&state[depth]!=0&&state[depth]!=1)fail()
      if(vuln[depth]){
        required="cveID vendorProject product vulnerabilityName dateAdded shortDescription requiredAction dueDate knownRansomwareCampaignUse notes cwes"
        n=split(required,a," ");for(k=1;k<=n;k++)if(!got[depth SUBSEP a[k]])fail()
        if(vcve[depth]=="")fail();actual++
      }
      if(depth==1){
        required="title catalogVersion dateReleased count vulnerabilities"
        n=split(required,a," ");for(k=1;k<=n;k++)if(!got_top[a[k]])fail()
      }
      for(k in seen)if(index(k,depth SUBSEP)==1)delete seen[k]
      for(k in got)if(index(k,depth SUBSEP)==1)delete got[k]
      delete type[depth];delete state[depth];delete key[depth];delete vuln[depth]
      delete vcve[depth];delete cwes_array[depth];delete cwes_count[depth]
      depth--
    }
    function emit_token(kind,v,want){
      if(kind=="{")begin("O")
      else if(kind=="[")begin("A")
      else if(kind=="}")end_container("O")
      else if(kind=="]")end_container("A")
      else if(kind==","){
        want=1;if(type[depth]=="O")want=3
        if(depth<1||state[depth]!=want)fail();state[depth]=0
      } else if(kind==":"){
        if(depth<1||type[depth]!="O"||state[depth]!=1)fail();state[depth]=2
      } else if(kind=="S"){
        if(depth>0&&type[depth]=="O"&&state[depth]==0){mark(v);state[depth]=1}
        else scalar("S",v)
      } else scalar(kind,v)
    }
    function hex4(v){return v~/^[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]$/}
    {
      data=$0 "\n";i=1
      while(i<=length(data)){
        c=substr(data,i,1)
        if(mode=="S"){
          if(esc){
            if(c=="u"){u=substr(data,i+1,4);if(length(u)!=4||!hex4(u))fail();s=s "?";i+=5;esc=0;continue}
            if(index("\"\\/bfnrt",c)==0)fail();s=s c;esc=0;i++;continue
          }
          if(c=="\\"){esc=1;i++;continue}
          if(c=="\""){mode="";emit_token("S",s);s="";i++;continue}
          if(c=="\n"||c=="\r"||c=="\t")fail()
          s=s c;i++;continue
        }
        if(mode=="N"){
          if(c~/[0-9eE+.-]/){num=num c;i++;continue}
          if(num!~/^-?(0|[1-9][0-9]*)([.][0-9]+)?([eE][+-]?[0-9]+)?$/)fail()
          mode="";emit_token("N",num);num="";continue
        }
        if(mode=="L"){
          if(c~/[A-Za-z]/){lit=lit c;i++;continue}
          if(lit!="true"&&lit!="false"&&lit!="null")fail()
          mode="";emit_token("L",lit);lit="";continue
        }
        if(c~/[ \t\r\n]/){i++;continue}
        if(c=="\""){mode="S";s="";i++;continue}
        if(c~/[-0-9]/){mode="N";num=c;i++;continue}
        if(c~/[tfn]/){mode="L";lit=c;i++;continue}
        if(index("{}[],:",c)>0){emit_token(c);i++;continue}
        fail()
      }
    }
    END{
      if(bad||mode!=""||depth!=0||!root_seen||declared!=actual||actual<1)exit 1
      for(v in cves)print v > cveout
      print version "|" released
    }' "$1"
}

# Source validators and the IBM i PSP / FLRT transformers. Each one reads a
# file path, never evaluates fetched text, and rebuilds output from fields
# that passed the checks. PTXRAY_DEFS_TEST_MIN_ROWS and PTXRAY_DEFS_TEST_AWK
# apply only when PTXRAY_DEFS_TEST_BUILD is 1; a production build ignores them.

ptxray_defs_awk() {
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] && [ -n "${PTXRAY_DEFS_TEST_AWK:-}" ]; then
    if [ -f "$PTXRAY_DEFS_TEST_AWK" ] && [ ! -L "$PTXRAY_DEFS_TEST_AWK" ] \
        && [ -x "$PTXRAY_DEFS_TEST_AWK" ]; then
      "$PTXRAY_DEFS_TEST_AWK" "$@"
      return $?
    fi
    return 127
  fi
  awk "$@"
}

ptxray_defs_floor() {
  PTXRAY_DEFS_FLOOR=$1
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ]; then
    case "${PTXRAY_DEFS_TEST_MIN_ROWS:-}" in
      [1-9]|[1-9][0-9]|[1-9][0-9][0-9]|[1-9][0-9][0-9][0-9]|[1-9][0-9][0-9][0-9][0-9])
        PTXRAY_DEFS_FLOOR=$PTXRAY_DEFS_TEST_MIN_ROWS
        ;;
    esac
  fi
}

ptxray_defs_validate_reset() {
  PTXRAY_DEFS_VALIDATE_REASON=
  PTXRAY_DEFS_VALIDATE_ROWS=
  PTXRAY_DEFS_VALIDATE_ASOF=
  PTXRAY_DEFS_VALIDATE_VERSION=
  PTXRAY_DEFS_VALIDATE_TRAILING=0
  PTXRAY_DEFS_FLRT_PATH=
}

ptxray_defs_validate_fail() {
  PTXRAY_DEFS_VALIDATE_REASON=$1
  PTXRAY_DEFS_VALIDATE_ROWS=
  PTXRAY_DEFS_VALIDATE_ASOF=
  PTXRAY_DEFS_VALIDATE_VERSION=
  return 1
}

ptxray_defs_parser_begin() {
  PTXRAY_DEFS_PSEQ=$((${PTXRAY_DEFS_PSEQ:-0} + 1))
  PTXRAY_DEFS_PTMP=${TMPDIR:-/tmp}
  # Unpredictable name: a pre-created directory cannot block the parser.
  PTXRAY_DEFS_PTRY=0
  while :; do
    PTXRAY_DEFS_PTOK=$(od -An -N8 -tx1 /dev/urandom 2>/dev/null | tr -dc 0-9a-f)
    [ -n "$PTXRAY_DEFS_PTOK" ] || PTXRAY_DEFS_PTOK=$PTXRAY_DEFS_PTRY
    PTXRAY_DEFS_PNEW=$PTXRAY_DEFS_PTMP/ptxray-defs-p.$$.$PTXRAY_DEFS_PSEQ.$PTXRAY_DEFS_PTOK
    mkdir -m 700 "$PTXRAY_DEFS_PNEW" 2>/dev/null && break
    PTXRAY_DEFS_PTRY=$((PTXRAY_DEFS_PTRY + 1))
    [ "$PTXRAY_DEFS_PTRY" -lt 20 ] || return 1
  done
  chmod 700 "$PTXRAY_DEFS_PNEW" || { rm -rf "$PTXRAY_DEFS_PNEW"; return 1; }
  PTXRAY_DEFS_PDIR_PREV=${PTXRAY_DEFS_PDIR:-}
  PTXRAY_DEFS_PDIR=$PTXRAY_DEFS_PNEW
  return 0
}

# Copy a prepared body into the parser directory. A missing final newline is
# appended so the last record is terminated. Completeness is a content check.
# PTXRAY_DEFS_VALIDATE_TRAILING stays the original file's condition, so a
# cut-off last record is still reported as truncated.
ptxray_defs_parser_normalize() {
  PTXRAY_DEFS_NORM_SRC=$1
  if [ -z "${PTXRAY_DEFS_PDIR:-}" ] || [ -z "$PTXRAY_DEFS_NORM_SRC" ]; then
    return 1
  fi
  cat "$PTXRAY_DEFS_NORM_SRC" > "$PTXRAY_DEFS_PDIR/body" || return 1
  if [ "$PTXRAY_DEFS_VALIDATE_TRAILING" -eq 0 ]; then
    printf '\n' >> "$PTXRAY_DEFS_PDIR/body" || return 1
  fi
  return 0
}

ptxray_defs_parser_end() {
  PTXRAY_DEFS_PEND=${PTXRAY_DEFS_PDIR:-}
  PTXRAY_DEFS_PTMP=${TMPDIR:-/tmp}
  case "$PTXRAY_DEFS_PEND" in
    "$PTXRAY_DEFS_PTMP"/ptxray-defs-p."$$".[0-9]*)
      rm -rf "$PTXRAY_DEFS_PEND"
      ;;
  esac
  PTXRAY_DEFS_PDIR=${PTXRAY_DEFS_PDIR_PREV:-}
  PTXRAY_DEFS_PDIR_PREV=
}

ptxray_defs_parser_fail() {
  PTXRAY_DEFS_PARSER_WHY=$1
  ptxray_defs_parser_end
  ptxray_defs_validate_fail "$PTXRAY_DEFS_PARSER_WHY"
  return 1
}

ptxray_defs_read_reason() {
  PTXRAY_DEFS_WHY=
  IFS= read -r PTXRAY_DEFS_WHY < "$PTXRAY_DEFS_PDIR/reason" || PTXRAY_DEFS_WHY=
  [ -n "$PTXRAY_DEFS_WHY" ] || PTXRAY_DEFS_WHY=malformed
}

ptxray_defs_take_meta() {
  PTXRAY_DEFS_TAKE=$(printf '%s\n' "$1" | awk -F'|' '
    NF == 3 && $3 ~ /^[0-9][0-9]*$/ {
      printf "%s\n%s\n%s\n", $1, $2, $3
      ok = 1
    }
    END { exit ok ? 0 : 1 }
  ') || return 1
  PTXRAY_DEFS_VALIDATE_VERSION=$(printf '%s\n' "$PTXRAY_DEFS_TAKE" | awk 'NR == 1 { print; exit }')
  PTXRAY_DEFS_VALIDATE_ASOF=$(printf '%s\n' "$PTXRAY_DEFS_TAKE" | awk 'NR == 2 { print; exit }')
  PTXRAY_DEFS_VALIDATE_ROWS=$(printf '%s\n' "$PTXRAY_DEFS_TAKE" | awk 'NR == 3 { print; exit }')
  case "$PTXRAY_DEFS_VALIDATE_ROWS" in
    ''|*[!0-9]*) return 1 ;;
  esac
  return 0
}

ptxray_defs_validate_prepare() {
  PTXRAY_DEFS_PREP_FILE=$1
  PTXRAY_DEFS_PREP_CAP=$2
  if [ -z "$PTXRAY_DEFS_PREP_FILE" ] || [ -L "$PTXRAY_DEFS_PREP_FILE" ] \
      || [ ! -f "$PTXRAY_DEFS_PREP_FILE" ] || [ ! -r "$PTXRAY_DEFS_PREP_FILE" ]; then
    ptxray_defs_validate_fail "unsafe input" || return 1
  fi
  PTXRAY_DEFS_PREP_SIZE=$(wc -c < "$PTXRAY_DEFS_PREP_FILE" | tr -d ' ') || {
    ptxray_defs_validate_fail "unsafe input" || return 1
  }
  case "$PTXRAY_DEFS_PREP_SIZE" in
    ''|*[!0-9]*) ptxray_defs_validate_fail "unsafe input" || return 1 ;;
  esac
  if [ "$PTXRAY_DEFS_PREP_SIZE" -eq 0 ]; then
    ptxray_defs_validate_fail "empty" || return 1
  fi
  if [ "$PTXRAY_DEFS_PREP_SIZE" -gt "$PTXRAY_DEFS_PREP_CAP" ]; then
    ptxray_defs_validate_fail "too large" || return 1
  fi
  PTXRAY_DEFS_PREP_NUL=$(LC_ALL=C tr -cd '\000' < "$PTXRAY_DEFS_PREP_FILE" | wc -c | tr -d ' ')
  [ "$PTXRAY_DEFS_PREP_NUL" -eq 0 ] || { ptxray_defs_validate_fail "nul" || return 1; }
  PTXRAY_DEFS_PREP_CR=$(LC_ALL=C tr -cd '\015' < "$PTXRAY_DEFS_PREP_FILE" | wc -c | tr -d ' ')
  [ "$PTXRAY_DEFS_PREP_CR" -eq 0 ] || { ptxray_defs_validate_fail "cr" || return 1; }
  PTXRAY_DEFS_PREP_CTL=$(LC_ALL=C tr -cd '\001-\010\013\014\016-\037\177' < "$PTXRAY_DEFS_PREP_FILE" | wc -c | tr -d ' ')
  [ "$PTXRAY_DEFS_PREP_CTL" -eq 0 ] || {
    ptxray_defs_validate_fail "control character" || return 1
  }
  PTXRAY_DEFS_PREP_LAST=$(dd if="$PTXRAY_DEFS_PREP_FILE" bs=1 \
    skip=$((PTXRAY_DEFS_PREP_SIZE - 1)) count=1 2>/dev/null \
    | od -An -tx1 | tr -dc '0-9a-f')
  if [ "$PTXRAY_DEFS_PREP_LAST" = 0a ]; then
    PTXRAY_DEFS_VALIDATE_TRAILING=1
  else
    PTXRAY_DEFS_VALIDATE_TRAILING=0
  fi
  return 0
}

ptxray_defs_write_mode600() {
  PTXRAY_DEFS_W600_OUT=$1
  PTXRAY_DEFS_W600_SRC=$2
  if [ -z "$PTXRAY_DEFS_W600_OUT" ] || [ -z "$PTXRAY_DEFS_W600_SRC" ] \
      || [ ! -f "$PTXRAY_DEFS_W600_SRC" ] || [ -L "$PTXRAY_DEFS_W600_SRC" ] \
      || [ "$PTXRAY_DEFS_W600_OUT" = "$PTXRAY_DEFS_W600_SRC" ] \
      || [ -L "$PTXRAY_DEFS_W600_OUT" ] || [ -d "$PTXRAY_DEFS_W600_OUT" ]; then
    ptxray_defs_validate_fail "unsafe output" || return 1
  fi
  if [ -e "$PTXRAY_DEFS_W600_OUT" ] && [ ! -f "$PTXRAY_DEFS_W600_OUT" ]; then
    ptxray_defs_validate_fail "unsafe output" || return 1
  fi
  PTXRAY_DEFS_W600_DIR=$(dirname "$PTXRAY_DEFS_W600_OUT")
  if [ ! -d "$PTXRAY_DEFS_W600_DIR" ] || [ -L "$PTXRAY_DEFS_W600_DIR" ]; then
    ptxray_defs_validate_fail "unsafe output" || return 1
  fi
  PTXRAY_DEFS_W600_TMP=$PTXRAY_DEFS_W600_DIR/.ptxray-defs-w.$$.${PTXRAY_DEFS_PSEQ:-0}
  rm -f "$PTXRAY_DEFS_W600_TMP"
  cat "$PTXRAY_DEFS_W600_SRC" > "$PTXRAY_DEFS_W600_TMP" || {
    rm -f "$PTXRAY_DEFS_W600_TMP"
    ptxray_defs_validate_fail "unsafe output" || return 1
  }
  chmod 600 "$PTXRAY_DEFS_W600_TMP" || {
    rm -f "$PTXRAY_DEFS_W600_TMP"
    ptxray_defs_validate_fail "unsafe output" || return 1
  }
  mv -f "$PTXRAY_DEFS_W600_TMP" "$PTXRAY_DEFS_W600_OUT" || {
    rm -f "$PTXRAY_DEFS_W600_TMP"
    ptxray_defs_validate_fail "unsafe output" || return 1
  }
  chmod 600 "$PTXRAY_DEFS_W600_OUT" || {
    ptxray_defs_validate_fail "unsafe output" || return 1
  }
  return 0
}

# KEV as_of is the newest FIRST ",YYYY-MM-DD," token after the CVE id.
# A comma-date in an earlier field beats dateAdded. A token of that shape
# that is not a real calendar day is a bad date. version is as_of with dots.
ptxray_defs_validate_csv() {
  PTXRAY_DEFS_CSV_KIND=$1
  PTXRAY_DEFS_CSV_FILE=$2
  PTXRAY_DEFS_CSV_CVEOUT=${3:-}
  ptxray_defs_validate_reset
  if [ "$PTXRAY_DEFS_CSV_KIND" = kev ]; then
    PTXRAY_DEFS_CSV_CAP=8388608
    ptxray_defs_floor 1000
  else
    PTXRAY_DEFS_CSV_CAP=8388608
    ptxray_defs_floor 1000
  fi
  if [ -n "$PTXRAY_DEFS_CSV_CVEOUT" ] \
      && [ "$PTXRAY_DEFS_CSV_CVEOUT" = "$PTXRAY_DEFS_CSV_FILE" ]; then
    ptxray_defs_validate_fail "unsafe output" || return 1
  fi
  ptxray_defs_validate_prepare "$PTXRAY_DEFS_CSV_FILE" "$PTXRAY_DEFS_CSV_CAP" || return 1
  PTXRAY_DEFS_TODAY=
  if [ "$PTXRAY_DEFS_CSV_KIND" = apar ]; then
    PTXRAY_DEFS_TODAY=$(date -u +%Y-%m-%d) || {
      ptxray_defs_validate_fail "bad clock" || return 1
    }
    ptxray_defs_valid_ymd "$PTXRAY_DEFS_TODAY" || {
      ptxray_defs_validate_fail "bad clock" || return 1
    }
  fi
  ptxray_defs_parser_begin || { ptxray_defs_validate_fail malformed || return 1; }
  ptxray_defs_parser_normalize "$PTXRAY_DEFS_CSV_FILE" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  cat > "$PTXRAY_DEFS_PDIR/prog.awk" <<'PTXRAY_AWK'
function fail_now(why) {
  if (!bad) {
    bad = 1
    why_reason = why
  }
  exit 1
}
function note(why) {
  if (first_reason == "") {
    first_reason = why
    err_line = nrec
  }
}
function ymd_ok(text, a, y, m, d, dim, leap) {
  if (text !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) return 0
  split(text, a, "-")
  y = a[1] + 0
  m = a[2] + 0
  d = a[3] + 0
  if (m < 1 || m > 12 || d < 1) return 0
  dim = 31
  if (m == 4 || m == 6 || m == 9 || m == 11) dim = 30
  else if (m == 2) {
    leap = (y % 400 == 0 || (y % 4 == 0 && y % 100 != 0))
    dim = leap ? 29 : 28
  }
  return d <= dim
}
function split_csv(rec, f, i, c, n, v, q) {
  n = 1
  v = ""
  q = 0
  for (i = 1; i <= length("" rec); i++) {
    c = substr(rec, i, 1)
    if (q) {
      if (c == "\"") {
        if (substr(rec, i + 1, 1) == "\"") {
          v = v "\""
          i++
        } else q = 0
      } else v = v c
    } else if (c == "\"") q = 1
    else if (c == ",") {
      f[n++] = v
      v = ""
    } else v = v c
  }
  if (q) return 0
  f[n] = v
  return n
}
function quote_odd(rec, t, i, q) {
  t = rec
  gsub(/""/, "", t)
  q = 0
  for (i = 1; i <= length("" t); i++) if (substr(t, i, 1) == "\"") q++
  return q % 2
}
BEGIN {
  if (kind == "kev") {
    header = "cveID,vendorProject,product,vulnerabilityName,dateAdded,shortDescription,requiredAction,dueDate,knownRansomwareCampaignUse,forensicTriage,notes,cwes"
    want = 12
    maxlen = 8192
  } else {
    header = "type,product,versions,abstract,apars,fixedIn,ifixes,bulletinUrl,filesets,issued,updated,siblings,download,cvss,reboot"
    want = 15
    maxlen = 16384
  }
}
{
  line = $0
  nrec++
  if (length("" line) > maxlen) fail_now("line too long")
  if (nrec == 1) {
    if (line != header) note("wrong header")
    next
  }
  if (kind == "apar" && nrec == 2) {
    if (line !~ /^[0-9][0-9.]*,[0-9][0-9][0-9][0-9]\.[0-9][0-9]\.[0-9][0-9]$/) note("bad vintage")
    else {
      version = line
      sub(/,.*/, "", version)
      if (length("" version) > 64 || version !~ /^[0-9][0-9.]*$/) note("bad vintage")
      dotted = line
      sub(/^[^,]*,/, "", dotted)
      asof = dotted
      gsub(/\./, "-", asof)
      if (first_reason == "" && !ymd_ok(asof)) note("bad date")
      else if (first_reason == "" && asof > today) note("future date")
    }
    next
  }
  if (kind == "kev") {
    if (line !~ /^CVE-[0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9]*,/) {
      note("bad row")
      next
    }
  }
  if (quote_odd(line)) {
    note("embedded newline")
    next
  }
  n = split_csv(line, f)
  if (!n) {
    note("embedded newline")
    next
  }
  if (n > want) {
    note("extra column")
    next
  }
  if (n < want) {
    note("missing column")
    next
  }
  rows++
  if (kind == "kev") {
    cve = line
    sub(/,.*/, "", cve)
    if (cveout != "") print cve > cveout
    rest = line
    sub(/^CVE-[0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9]*/, "", rest)
    if (match(rest, /,[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9],/)) {
      tok = substr(rest, RSTART + 1, RLENGTH - 2)
      if (!ymd_ok(tok)) note("bad date")
      else if (newest == "" || tok > newest) newest = tok
    }
  }
}
END {
  if (bad) {
    print why_reason > reasonfile
    exit 1
  }
  reason = ""
  if (first_reason != "") {
    if (trailing + 0 == 0 && err_line == nrec) reason = "truncated"
    else reason = first_reason
  } else if (kind == "apar" && nrec < 2) reason = "truncated"
  else if (rows + 0 < minrows + 0) reason = "too few rows"
  if (reason != "") {
    print reason > reasonfile
    exit 1
  }
  if (kind == "kev") {
    ver = newest
    gsub(/-/, ".", ver)
    printf "%s|%s|%d\n", ver, newest, rows > metafile
  } else {
    printf "%s|%s|%d\n", version, asof, rows > metafile
  }
}
PTXRAY_AWK
  : > "$PTXRAY_DEFS_PDIR/reason"
  : > "$PTXRAY_DEFS_PDIR/meta"
  : > "$PTXRAY_DEFS_PDIR/cves"
  ptxray_defs_awk -v kind="$PTXRAY_DEFS_CSV_KIND" \
    -v minrows="$PTXRAY_DEFS_FLOOR" \
    -v today="$PTXRAY_DEFS_TODAY" \
    -v trailing="$PTXRAY_DEFS_VALIDATE_TRAILING" \
    -v cveout="$PTXRAY_DEFS_PDIR/cves" \
    -v reasonfile="$PTXRAY_DEFS_PDIR/reason" \
    -v metafile="$PTXRAY_DEFS_PDIR/meta" \
    -f "$PTXRAY_DEFS_PDIR/prog.awk" \
    "$PTXRAY_DEFS_PDIR/body"
  PTXRAY_DEFS_AWK_RC=$?
  if [ "$PTXRAY_DEFS_AWK_RC" -ne 0 ]; then
    ptxray_defs_read_reason
    ptxray_defs_parser_fail "$PTXRAY_DEFS_WHY" || return 1
  fi
  IFS= read -r PTXRAY_DEFS_META < "$PTXRAY_DEFS_PDIR/meta" || PTXRAY_DEFS_META=
  ptxray_defs_take_meta "$PTXRAY_DEFS_META" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  if [ "$PTXRAY_DEFS_CSV_KIND" = kev ]; then
    PTXRAY_DEFS_DOTS=$(printf '%s\n' "$PTXRAY_DEFS_VALIDATE_ASOF" | tr '-' '.')
    if [ "$PTXRAY_DEFS_VALIDATE_VERSION" != "$PTXRAY_DEFS_DOTS" ]; then
      ptxray_defs_parser_fail malformed || return 1
    fi
    if [ -n "$PTXRAY_DEFS_CSV_CVEOUT" ]; then
      if [ ! -s "$PTXRAY_DEFS_PDIR/cves" ]; then
        ptxray_defs_parser_fail malformed || return 1
      fi
      LC_ALL=C sort -u "$PTXRAY_DEFS_PDIR/cves" > "$PTXRAY_DEFS_PDIR/cves.sorted" || {
        ptxray_defs_parser_fail malformed || return 1
      }
      ptxray_defs_write_mode600 "$PTXRAY_DEFS_CSV_CVEOUT" "$PTXRAY_DEFS_PDIR/cves.sorted" || {
        ptxray_defs_parser_end
        return 1
      }
    fi
  fi
  if [ "$PTXRAY_DEFS_CSV_KIND" = apar ]; then
    printf '%s|%s\n' "$PTXRAY_DEFS_VALIDATE_VERSION" "$PTXRAY_DEFS_VALIDATE_ASOF"
  fi
  ptxray_defs_parser_end
  return 0
}

ptxray_defs_validate_kev() {
  ptxray_defs_validate_csv kev "$1" "${2:-}"
}

ptxray_defs_validate_apar() {
  ptxray_defs_validate_csv apar "$1"
}

ptxray_defs_psp_to_tsv() {
  PTXRAY_DEFS_PSP_FILE=$1
  PTXRAY_DEFS_PSP_OUT=$2
  ptxray_defs_validate_reset
  ptxray_defs_floor 50
  if [ -z "$PTXRAY_DEFS_PSP_OUT" ] || [ "$PTXRAY_DEFS_PSP_OUT" = "$PTXRAY_DEFS_PSP_FILE" ]; then
    ptxray_defs_validate_fail "unsafe output" || return 1
  fi
  ptxray_defs_validate_prepare "$PTXRAY_DEFS_PSP_FILE" 1048576 || return 1
  ptxray_defs_parser_begin || { ptxray_defs_validate_fail malformed || return 1; }
  ptxray_defs_parser_normalize "$PTXRAY_DEFS_PSP_FILE" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  tr '<' '\n' < "$PTXRAY_DEFS_PDIR/body" > "$PTXRAY_DEFS_PDIR/split" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  cat > "$PTXRAY_DEFS_PDIR/prog.awk" <<'PTXRAY_AWK'
function fail(why) {
  if (!bad) {
    bad = 1
    why_reason = why
  }
  exit 1
}
function ymd_ok(y, m, d, dim, leap) {
  if (m < 1 || m > 12 || d < 1) return 0
  dim = 31
  if (m == 4 || m == 6 || m == 9 || m == 11) dim = 30
  else if (m == 2) {
    leap = (y % 400 == 0 || (y % 4 == 0 && y % 100 != 0))
    dim = leap ? 29 : 28
  }
  return d <= dim
}
function mon_num(name) {
  if (name == "Jan") return 1
  if (name == "Feb") return 2
  if (name == "Mar") return 3
  if (name == "Apr") return 4
  if (name == "May") return 5
  if (name == "Jun") return 6
  if (name == "Jul") return 7
  if (name == "Aug") return 8
  if (name == "Sep") return 9
  if (name == "Oct") return 10
  if (name == "Nov") return 11
  if (name == "Dec") return 12
  return 0
}
function norm_date(s, a, y, m, d, sp, rest, mon, year) {
  if (s ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) {
    split(s, a, "-")
    y = a[1] + 0
    m = a[2] + 0
    d = a[3] + 0
  } else if (s ~ /^[0-9][0-9][0-9][0-9]\.[0-9][0-9]\.[0-9][0-9]$/) {
    split(s, a, ".")
    y = a[1] + 0
    m = a[2] + 0
    d = a[3] + 0
  } else if (s ~ /^[0-9][0-9]\/[0-9][0-9]\/[0-9][0-9][0-9][0-9]$/) {
    split(s, a, "/")
    m = a[1] + 0
    d = a[2] + 0
    y = a[3] + 0
  } else if (s ~ /^[0-9][0-9]? [A-Za-z][A-Za-z][A-Za-z] [0-9][0-9][0-9][0-9]$/) {
    sp = index(s, " ")
    d = substr(s, 1, sp - 1) + 0
    rest = substr(s, sp + 1)
    sp = index(rest, " ")
    mon = substr(rest, 1, sp - 1)
    year = substr(rest, sp + 1)
    m = mon_num(mon)
    y = year + 0
    if (m == 0) return ""
  } else return ""
  if (!ymd_ok(y, m, d)) return ""
  return sprintf("%04d-%02d-%02d", y, m, d)
}
function map_release(s) {
  if (s ~ /^R[0-9][0-9][0-9]$/) {
    return "V" substr(s, 2, 1) "R" substr(s, 3, 1) "M" substr(s, 4, 1)
  }
  if (s ~ /^V[0-9]R[0-9]M[0-9]$/) return s
  return ""
}
function set_leaf(tag, val) {
  if (tag == "release") {
    if (have_rel++) fail("duplicate field")
    rel = val
  } else if (tag == "number") {
    if (have_num++) fail("duplicate field")
    num = val
  } else if (tag == "title") {
    if (have_title++) fail("duplicate field")
    title = val
  } else if (tag == "level") {
    if (have_lvl++) fail("duplicate field")
    lvl = val
  } else if (tag == "date") {
    if (have_date++) fail("duplicate field")
    dt = val
  } else fail("unknown tag")
}
{
  line = $0
  if (line == "") {
    if (state == "" || state == "done") next
    fail("truncated")
  }
  if (substr(line, 1, 1) == "!") {
    if (index(line, "!--") == 1) fail("comment")
    if (index(line, "!ENTITY") == 1) fail("entity")
    fail("doctype")
  }
  if (substr(line, 1, 1) == "?") {
    if (state != "") fail("processing instruction")
    if (line !~ /^\?xml[ \t].*\?>$/) fail("bad declaration")
    state = "decl"
    next
  }
  if (state == "done") fail("trailing data")
  if (state == "") fail("bad declaration")
  if (state == "decl" && line != "all_psps>") fail("missing root")
  if (leaf != "") {
    if (line != "/" leaf ">") fail("nested markup")
    leaf = ""
    next
  }
  if (line == "all_psps>") {
    if (state != "decl" || seen_root) fail("unknown tag")
    seen_root = 1
    state = "root"
    next
  }
  if (line == "/all_psps>") {
    if (state != "root") fail("truncated")
    seen_end = 1
    state = "done"
    next
  }
  if (line == "psp>") {
    if (state != "root") fail("unknown tag")
    state = "psp"
    have_rel = 0
    have_num = 0
    have_title = 0
    have_lvl = 0
    have_date = 0
    rel = ""
    num = ""
    title = ""
    lvl = ""
    dt = ""
    next
  }
  if (line == "/psp>") {
    if (state != "psp") fail("truncated")
    if (!have_rel || !have_num || !have_title || !have_lvl || !have_date) fail("bad row")
    mapped = map_release(rel)
    if (mapped == "") fail("bad release")
    if (num !~ /^SF[0-9][0-9][0-9][0-9][0-9]$/) fail("bad group")
    if (lvl !~ /^[1-9][0-9]*$/) fail("bad level")
    norm = norm_date(dt)
    if (norm == "") fail("bad date")
    key = mapped SUBSEP num
    if (seen[key]++) fail("duplicate group")
    printf "%s\t%s\t%s\t%s\n", mapped, num, lvl, norm > rowfile
    npsp++
    state = "root"
    next
  }
  gt = index(line, ">")
  if (gt < 2) fail("unknown tag")
  tag = substr(line, 1, gt - 1)
  rest = substr(line, gt + 1)
  if (substr(tag, 1, 1) == "/") fail("truncated")
  if (tag !~ /^[A-Za-z][A-Za-z]*$/) fail("unknown tag")
  if (state != "psp") fail("unknown tag")
  set_leaf(tag, rest)
  leaf = tag
}
END {
  if (bad) {
    print why_reason > reasonfile
    exit 1
  }
  if (!seen_root) {
    print "missing root" > reasonfile
    exit 1
  }
  if (!seen_end || state != "done" || leaf != "") {
    print "truncated" > reasonfile
    exit 1
  }
  if (npsp + 0 < minrows + 0) {
    print "too few rows" > reasonfile
    exit 1
  }
}
PTXRAY_AWK
  : > "$PTXRAY_DEFS_PDIR/reason"
  : > "$PTXRAY_DEFS_PDIR/rows"
  ptxray_defs_awk -v minrows="$PTXRAY_DEFS_FLOOR" \
    -v reasonfile="$PTXRAY_DEFS_PDIR/reason" \
    -v rowfile="$PTXRAY_DEFS_PDIR/rows" \
    -f "$PTXRAY_DEFS_PDIR/prog.awk" \
    "$PTXRAY_DEFS_PDIR/split"
  PTXRAY_DEFS_AWK_RC=$?
  if [ "$PTXRAY_DEFS_AWK_RC" -ne 0 ]; then
    ptxray_defs_read_reason
    ptxray_defs_parser_fail "$PTXRAY_DEFS_WHY" || return 1
  fi
  PTXRAY_DEFS_TAB=$(printf '\t')
  LC_ALL=C sort -t "$PTXRAY_DEFS_TAB" -k1,1 -k2,2 \
    "$PTXRAY_DEFS_PDIR/rows" > "$PTXRAY_DEFS_PDIR/sorted" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  PTXRAY_DEFS_PSP_META=$(awk -F "$PTXRAY_DEFS_TAB" '
    {
      if (NF != 4) bad = 1
      n++
      if (max == "" || $4 > max) max = $4
    }
    END {
      if (bad || n < 1) exit 1
      printf "%d\n%s\n", n, max
    }
  ' "$PTXRAY_DEFS_PDIR/sorted") || {
    ptxray_defs_parser_fail malformed || return 1
  }
  PTXRAY_DEFS_VALIDATE_ROWS=$(printf '%s\n' "$PTXRAY_DEFS_PSP_META" | awk 'NR == 1 { print; exit }')
  PTXRAY_DEFS_VALIDATE_ASOF=$(printf '%s\n' "$PTXRAY_DEFS_PSP_META" | awk 'NR == 2 { print; exit }')
  PTXRAY_DEFS_VALIDATE_VERSION=$PTXRAY_DEFS_VALIDATE_ROWS
  case "$PTXRAY_DEFS_VALIDATE_ROWS" in
    ''|*[!0-9]*) ptxray_defs_parser_fail malformed || return 1 ;;
  esac
  if [ "$PTXRAY_DEFS_VALIDATE_ROWS" -lt "$PTXRAY_DEFS_FLOOR" ]; then
    ptxray_defs_parser_fail "too few rows" || return 1
  fi
  ptxray_defs_valid_ymd "$PTXRAY_DEFS_VALIDATE_ASOF" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  ptxray_defs_write_mode600 "$PTXRAY_DEFS_PSP_OUT" "$PTXRAY_DEFS_PDIR/sorted" || {
    ptxray_defs_parser_end
    return 1
  }
  ptxray_defs_parser_end
  return 0
}

ptxray_defs_flrt_request_path() {
  ptxray_defs_validate_reset
  case "$1" in
    [0-9][0-9][0-9][0-9]-[A-Z0-9][A-Z0-9][A-Z0-9]) ;;
    *) ptxray_defs_validate_fail "bad mtm" || return 1 ;;
  esac
  case "$2" in
    ''|*[!A-Za-z0-9._-]*) ptxray_defs_validate_fail "bad seed" || return 1 ;;
  esac
  PTXRAY_DEFS_FLRT_PATH=$(printf '/customercare/flrt/report?format=json&plat=power&ucode=ptxray&p0.mtm=%s&p0.fw=%s' "$1" "$2")
  printf '%s\n' "$PTXRAY_DEFS_FLRT_PATH"
  return 0
}

ptxray_defs_flrt_row() {
  ptxray_defs_validate_reset
  case "$1" in
    [0-9][0-9][0-9][0-9]-[A-Z0-9][A-Z0-9][A-Z0-9]) ;;
    *) ptxray_defs_validate_fail "bad mtm" || return 1 ;;
  esac
  ptxray_defs_validate_prepare "$2" 262144 || return 1
  ptxray_defs_parser_begin || { ptxray_defs_validate_fail malformed || return 1; }
  ptxray_defs_parser_normalize "$2" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  cat > "$PTXRAY_DEFS_PDIR/prog.awk" <<'PTXRAY_AWK'
function fail(why) {
  if (!bad) {
    bad = 1
    why_reason = why
  }
  exit 1
}
function ymd_ok(y, m, d, dim, leap) {
  if (m < 1 || m > 12 || d < 1) return 0
  dim = 31
  if (m == 4 || m == 6 || m == 9 || m == 11) dim = 30
  else if (m == 2) {
    leap = (y % 400 == 0 || (y % 4 == 0 && y % 100 != 0))
    dim = leap ? 29 : 28
  }
  return d <= dim
}
function dot_date(raw, a, y, m, d) {
  if (raw == "") return "-"
  if (raw !~ /^[0-9][0-9][0-9][0-9]\.[0-9][0-9]\.[0-9][0-9]$/) {
    bad_date = 1
    return ""
  }
  split(raw, a, ".")
  y = a[1] + 0
  m = a[2] + 0
  d = a[3] + 0
  if (!ymd_ok(y, m, d)) {
    bad_date = 1
    return ""
  }
  return sprintf("%04d-%02d-%02d", y, m, d)
}
function fw_token(name, rest, sp, token, i, c, n) {
  if (name == "") return "-"
  if (index(name, "System Firmware ") != 1) {
    bad_level = 1
    return ""
  }
  rest = substr(name, 17)
  sp = index(rest, " ")
  if (sp > 0) token = substr(rest, 1, sp - 1)
  else token = rest
  n = length("" token)
  if (n < 1 || n > 64) {
    bad_level = 1
    return ""
  }
  for (i = 1; i <= n; i++) {
    c = substr(token, i, 1)
    if (c !~ /[A-Za-z0-9._-]/) {
      bad_level = 1
      return ""
    }
  }
  return token
}
function want_scalar(key, key_od) {
  if (in_update && key_od == update_od && (key == "name" || key == "releaseDate")) return 1
  if (in_upgrade && key_od == upgrade_od && (key == "name" || key == "releaseDate")) return 1
  if (in_err_obj && key_od == err_obj_od && (key == "text" || key == "type")) return 1
  if (in_mtm_input && key_od == mtm_input_od && key == "version") return 1
  return 0
}
function take_string(key, key_od, val) {
  if (in_update && key_od == update_od && key == "name") {
    if (upd_name_set++) fail("bad shape")
    upd_name = val
  } else if (in_update && key_od == update_od && key == "releaseDate") {
    if (upd_date_set++) fail("bad shape")
    upd_date = val
  } else if (in_upgrade && key_od == upgrade_od && key == "name") {
    if (upg_name_set++) fail("bad shape")
    upg_name = val
  } else if (in_upgrade && key_od == upgrade_od && key == "releaseDate") {
    if (upg_date_set++) fail("bad shape")
    upg_date = val
  } else if (in_err_obj && key_od == err_obj_od && key == "text") {
    err_text = val
    err_text_set = 1
  } else if (in_err_obj && key_od == err_obj_od && key == "type") {
    err_type = val
    err_type_set = 1
  } else if (in_mtm_input && key_od == mtm_input_od && key == "version") {
    if (mtm_ver_set++) fail("bad shape")
    mtm_ver = val
  }
}
function finish_error() {
  if (err_reason != "") return
  if (err_type_set && tolower(err_type) == "unsupported") err_reason = "unsupported-mtm"
  else if (err_text_set && index(tolower(err_text), "unknown version") > 0) err_reason = "unknown-seed"
}
function open_obj() {
  new_od = od + 1
  if (expect_value) {
    obj_key[new_od] = last_key
    if (last_key == "fw" && od >= 1 && obj_key[od] == "System") {
      seen_fw = 1
      fw_od = new_od
    }
    if (seen_fw && last_key == "update" && od == fw_od) {
      in_update = 1
      update_od = new_od
    }
    if (seen_fw && last_key == "upgrade" && od == fw_od) {
      in_upgrade = 1
      upgrade_od = new_od
    }
    if (last_key == "input" && od >= 1 && obj_key[od] == "mtm") {
      in_mtm_input = 1
      mtm_input_od = new_od
      seen_mtm_input = 1
    }
  } else {
    obj_key[new_od] = ""
    if (in_err && ad == err_ad) {
      in_err_obj = 1
      err_obj_od = new_od
      err_text = ""
      err_type = ""
      err_text_set = 0
      err_type_set = 0
    }
  }
  od = new_od
  expect_value = 0
  key_ready = 0
}
function close_obj() {
  if (od < 1) fail("truncated")
  if (in_err_obj && od == err_obj_od) {
    finish_error()
    in_err_obj = 0
  }
  if (in_update && od == update_od) in_update = 0
  if (in_upgrade && od == upgrade_od) in_upgrade = 0
  if (in_mtm_input && od == mtm_input_od) in_mtm_input = 0
  od--
  expect_value = 0
  key_ready = 0
}
function open_arr() {
  if (expect_value && seen_fw && last_key == "error" && od == fw_od) {
    in_err = 1
    err_ad = ad + 1
    seen_err = 1
  }
  ad++
  expect_value = 0
  key_ready = 0
}
function close_arr() {
  if (ad < 1) fail("truncated")
  if (in_err && ad == err_ad) in_err = 0
  ad--
  expect_value = 0
  key_ready = 0
}
function on_string(val) {
  if (expect_value) {
    take_string(last_key, last_key_od, val)
    expect_value = 0
    return
  }
  last_key = val
  last_key_od = od
  key_ready = 1
}
function on_colon() {
  if (!key_ready) fail("bad shape")
  key_ready = 0
  expect_value = 1
  if (want_scalar(last_key, last_key_od)) capture = 1
  else capture = 0
}
function on_other_value() {
  if (capture) {
    if (last_key == "name" || last_key == "version") fail("bad level")
    if (last_key == "releaseDate") fail("bad date")
    fail("bad shape")
  }
  expect_value = 0
  capture = 0
}
function walk(text, i, n, c, val, esc) {
  n = length("" text)
  i = 1
  while (i <= n) {
    c = substr(text, i, 1)
    if (in_str) {
      if (esc) {
        val = val c
        esc = 0
        i++
        continue
      }
      if (c == "\\") {
        esc = 1
        i++
        continue
      }
      if (c == "\"") {
        in_str = 0
        on_string(val)
        val = ""
        i++
        continue
      }
      val = val c
      i++
      continue
    }
    if (c == "\"") {
      in_str = 1
      val = ""
      esc = 0
      i++
      continue
    }
    if (c == " " || c == "\t") {
      i++
      continue
    }
    if (c == "{") {
      if (capture && expect_value) on_other_value()
      open_obj()
      capture = 0
      i++
      continue
    }
    if (c == "}") {
      close_obj()
      capture = 0
      i++
      continue
    }
    if (c == "[") {
      if (capture && expect_value) on_other_value()
      open_arr()
      capture = 0
      i++
      continue
    }
    if (c == "]") {
      close_arr()
      capture = 0
      i++
      continue
    }
    if (c == ":") {
      on_colon()
      i++
      continue
    }
    if (c == ",") {
      expect_value = 0
      key_ready = 0
      capture = 0
      i++
      continue
    }
    if (c ~ /[-0-9tfn]/) {
      if (expect_value) on_other_value()
      i++
      continue
    }
    fail("bad shape")
  }
  if (in_str) fail("truncated")
}
BEGIN {
  if (maxlen + 0 < 1) maxlen = 1024
}
{
  line = $0
  nrec++
  if (length("" line) > maxlen + 0) fail("line too long")
  if (nrec == 1 && index(line, "{\"flrtReport\"") != 1) fail("bad shape")
  if (line != "") last_line = line
  walk(line)
}
END {
  if (bad) {
    print why_reason > reasonfile
    exit 1
  }
  if (od != 0 || ad != 0) {
    print "truncated" > reasonfile
    exit 1
  }
  nlast = length("" last_line)
  if (nlast < 4 || substr(last_line, nlast - 3, 4) != "}}]}") {
    print "truncated" > reasonfile
    exit 1
  }
  if (!seen_fw && !seen_err) {
    print "no fw" > reasonfile
    exit 1
  }
  upd = fw_token(upd_name)
  upg = fw_token(upg_name)
  if (bad_level) {
    print "bad level" > reasonfile
    exit 1
  }
  if (upd == "-" && upd_date != "") {
    print "bad date" > reasonfile
    exit 1
  }
  if (upg == "-" && upg_date != "") {
    print "bad date" > reasonfile
    exit 1
  }
  upd_d = dot_date(upd_date)
  upg_d = dot_date(upg_date)
  if (bad_date) {
    print "bad date" > reasonfile
    exit 1
  }
  if (seen_mtm_input && mtm_ver != mtm) {
    print "mtm mismatch" > reasonfile
    exit 1
  }
  if (upd != "-" || upg != "-") reason = "-"
  else if (err_reason != "") reason = err_reason
  else reason = "no-levels"
  printf "%s\t%s\t%s\t%s\t%s\t%s\n", mtm, upd, upd_d, upg, upg_d, reason > rowfile
  asof = ""
  if (upd_d != "-" && (asof == "" || upd_d > asof)) asof = upd_d
  if (upg_d != "-" && (asof == "" || upg_d > asof)) asof = upg_d
  printf "%s|%s|1\n", asof, asof > metafile
}
PTXRAY_AWK
  : > "$PTXRAY_DEFS_PDIR/reason"
  : > "$PTXRAY_DEFS_PDIR/meta"
  : > "$PTXRAY_DEFS_PDIR/row"
  ptxray_defs_awk -v mtm="$1" -v maxlen=1024 \
    -v reasonfile="$PTXRAY_DEFS_PDIR/reason" \
    -v metafile="$PTXRAY_DEFS_PDIR/meta" \
    -v rowfile="$PTXRAY_DEFS_PDIR/row" \
    -f "$PTXRAY_DEFS_PDIR/prog.awk" \
    "$PTXRAY_DEFS_PDIR/body"
  PTXRAY_DEFS_AWK_RC=$?
  if [ "$PTXRAY_DEFS_AWK_RC" -ne 0 ]; then
    ptxray_defs_read_reason
    ptxray_defs_parser_fail "$PTXRAY_DEFS_WHY" || return 1
  fi
  PTXRAY_DEFS_TAB=$(printf '\t')
  awk -F "$PTXRAY_DEFS_TAB" -v mtm="$1" '
    NR == 1 && NF == 6 && $1 == mtm { ok = 1 }
    { n++ }
    END { exit !(ok && n == 1) }
  ' "$PTXRAY_DEFS_PDIR/row" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  IFS= read -r PTXRAY_DEFS_META < "$PTXRAY_DEFS_PDIR/meta" || PTXRAY_DEFS_META=
  ptxray_defs_take_meta "$PTXRAY_DEFS_META" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  if [ "$PTXRAY_DEFS_VALIDATE_VERSION" != "$PTXRAY_DEFS_VALIDATE_ASOF" ]; then
    ptxray_defs_parser_fail malformed || return 1
  fi
  if [ "$PTXRAY_DEFS_VALIDATE_ROWS" -ne 1 ]; then
    ptxray_defs_parser_fail malformed || return 1
  fi
  cat "$PTXRAY_DEFS_PDIR/row"
  ptxray_defs_parser_end
  return 0
}

ptxray_defs_flrt_assemble() {
  PTXRAY_DEFS_FLRT_DIR=$1
  PTXRAY_DEFS_FLRT_OUT=$2
  PTXRAY_DEFS_FLRT_DATE=$3
  ptxray_defs_validate_reset
  if [ -z "$PTXRAY_DEFS_FLRT_DIR" ] || [ -L "$PTXRAY_DEFS_FLRT_DIR" ] \
      || [ ! -d "$PTXRAY_DEFS_FLRT_DIR" ] || [ ! -r "$PTXRAY_DEFS_FLRT_DIR" ]; then
    ptxray_defs_validate_fail "unsafe input" || return 1
  fi
  if [ -z "$PTXRAY_DEFS_FLRT_OUT" ] || [ -L "$PTXRAY_DEFS_FLRT_OUT" ] \
      || [ -d "$PTXRAY_DEFS_FLRT_OUT" ]; then
    ptxray_defs_validate_fail "unsafe output" || return 1
  fi
  ptxray_defs_valid_ymd "$PTXRAY_DEFS_FLRT_DATE" || {
    ptxray_defs_validate_fail "bad date" || return 1
  }
  case "${PTXRAY_DEFS_FLRT_MTM_LIST:-}" in
    '') ptxray_defs_validate_fail "no models" || return 1 ;;
  esac
  ptxray_defs_parser_begin || { ptxray_defs_validate_fail malformed || return 1; }
  printf '%s\n' "$PTXRAY_DEFS_FLRT_MTM_LIST" > "$PTXRAY_DEFS_PDIR/list" || {
    ptxray_defs_parser_fail malformed || return 1
  }
  : > "$PTXRAY_DEFS_PDIR/rows"
  : > "$PTXRAY_DEFS_PDIR/seen"
  PTXRAY_DEFS_TAB=$(printf '\t')
  PTXRAY_DEFS_FLRT_ANY=0
  while IFS= read -r PTXRAY_DEFS_FLRT_LINE || [ -n "${PTXRAY_DEFS_FLRT_LINE:-}" ]; do
    case "$PTXRAY_DEFS_FLRT_LINE" in
      ''|\#*) continue ;;
    esac
    case "$PTXRAY_DEFS_FLRT_LINE" in
      *$PTXRAY_DEFS_TAB*) ;;
      *) ptxray_defs_parser_fail "bad model list" || return 1 ;;
    esac
    PTXRAY_DEFS_FLRT_MTM=${PTXRAY_DEFS_FLRT_LINE%%$PTXRAY_DEFS_TAB*}
    PTXRAY_DEFS_FLRT_SEED=${PTXRAY_DEFS_FLRT_LINE#*$PTXRAY_DEFS_TAB}
    case "$PTXRAY_DEFS_FLRT_SEED" in
      *$PTXRAY_DEFS_TAB*) ptxray_defs_parser_fail "bad model list" || return 1 ;;
    esac
    case "$PTXRAY_DEFS_FLRT_MTM" in
      [0-9][0-9][0-9][0-9]-[A-Z0-9][A-Z0-9][A-Z0-9]) ;;
      *) ptxray_defs_parser_fail "bad model list" || return 1 ;;
    esac
    case "$PTXRAY_DEFS_FLRT_SEED" in
      ''|*[!A-Za-z0-9._-]*) ptxray_defs_parser_fail "bad model list" || return 1 ;;
    esac
    if grep -F -x -q "$PTXRAY_DEFS_FLRT_MTM" "$PTXRAY_DEFS_PDIR/seen"; then
      ptxray_defs_parser_fail "bad model list" || return 1
    fi
    printf '%s\n' "$PTXRAY_DEFS_FLRT_MTM" >> "$PTXRAY_DEFS_PDIR/seen" || {
      ptxray_defs_parser_fail malformed || return 1
    }
    PTXRAY_DEFS_FLRT_JSON=$PTXRAY_DEFS_FLRT_DIR/$PTXRAY_DEFS_FLRT_MTM.json
    if [ ! -f "$PTXRAY_DEFS_FLRT_JSON" ] || [ -L "$PTXRAY_DEFS_FLRT_JSON" ]; then
      continue
    fi
    if ptxray_defs_flrt_row "$PTXRAY_DEFS_FLRT_MTM" "$PTXRAY_DEFS_FLRT_JSON" \
        > "$PTXRAY_DEFS_PDIR/one"; then
      cat "$PTXRAY_DEFS_PDIR/one" >> "$PTXRAY_DEFS_PDIR/rows" || {
        ptxray_defs_parser_fail malformed || return 1
      }
      PTXRAY_DEFS_FLRT_ANY=1
    fi
  done < "$PTXRAY_DEFS_PDIR/list"
  if [ "$PTXRAY_DEFS_FLRT_ANY" -eq 0 ]; then
    ptxray_defs_parser_fail "no levels" || return 1
  fi
  if ! awk -F "$PTXRAY_DEFS_TAB" '
    $2 != "-" || $4 != "-" { found = 1 }
    END { exit found ? 0 : 1 }
  ' "$PTXRAY_DEFS_PDIR/rows"; then
    ptxray_defs_parser_fail "no levels" || return 1
  fi
  PTXRAY_DEFS_VALIDATE_ROWS=$(wc -l < "$PTXRAY_DEFS_PDIR/rows" | tr -d ' ')
  PTXRAY_DEFS_VALIDATE_VERSION=$PTXRAY_DEFS_FLRT_DATE
  PTXRAY_DEFS_VALIDATE_ASOF=$PTXRAY_DEFS_FLRT_DATE
  PTXRAY_DEFS_VALIDATE_REASON=
  case "$PTXRAY_DEFS_VALIDATE_ROWS" in
    ''|*[!0-9]*) ptxray_defs_parser_fail malformed || return 1 ;;
  esac
  ptxray_defs_write_mode600 "$PTXRAY_DEFS_FLRT_OUT" "$PTXRAY_DEFS_PDIR/rows" || {
    ptxray_defs_parser_end
    return 1
  }
  ptxray_defs_parser_end
  return 0
}

# Quiet fixed-path openssl. A --test-build may point PTXRAY_DEFS_TEST_OPENSSL
# at another binary; a normal build never reads that variable.
ptxray_defs_find_openssl() {
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ]; then
    if [ -n "${PTXRAY_DEFS_TEST_OPENSSL:-}" ]; then
      if [ -x "$PTXRAY_DEFS_TEST_OPENSSL" ] && [ -f "$PTXRAY_DEFS_TEST_OPENSSL" ]; then
        printf '%s\n' "$PTXRAY_DEFS_TEST_OPENSSL"
        return 0
      fi
      return 1
    fi
  fi
  for PTXRAY_DEFS_CAND in \
      /usr/bin/openssl \
      /opt/freeware/bin/openssl \
      /QOpenSys/pkgs/bin/openssl \
      /QOpenSys/QIBM/ProdData/SC1/OpenSSL/bin/openssl
  do
    PTXRAY_DEFS_CAND=$(ptxray_defs_trusted_tool "$PTXRAY_DEFS_CAND") \
      && { printf '%s\n' "$PTXRAY_DEFS_CAND"; return 0; }
  done
  return 1
}

ptxray_defs_sclient_flag() {
  case " $PTXRAY_DEFS_SCLIENT_FLAGS " in
    *" $1 "*) return 0 ;;
    *) return 1 ;;
  esac
}

# Print a symlink's target. A trusted fixed-path readlink is preferred
# (AIX Toolbox, IBM i PASE pkgs); otherwise the "-> target" field of the
# ls -ld line in $2 is used. No ${...} pattern with shell metacharacters:
# ksh88 rejects an unquoted '>' there (live diag gate, d09aa1627).
ptxray_defs_link_target() {
  for PTXRAY_DEFS_RL in /usr/bin/readlink /opt/freeware/bin/readlink \
      /QOpenSys/pkgs/bin/readlink /QOpenSys/usr/bin/readlink; do
    [ -x "$PTXRAY_DEFS_RL" ] || continue
    ptxray_defs_trusted_tool "$PTXRAY_DEFS_RL" >/dev/null 2>&1 || continue
    PTXRAY_DEFS_RL_OUT=$("$PTXRAY_DEFS_RL" "$1" 2>/dev/null) || continue
    [ -n "$PTXRAY_DEFS_RL_OUT" ] || continue
    printf '%s\n' "$PTXRAY_DEFS_RL_OUT"
    return 0
  done
  printf '%s\n' "$2" | awk '{
    i = index($0, " -> "); if (i == 0) exit 1
    print substr($0, i + 4); exit 0
  }'
}

# Resolve a CA store path that may be a symlink (IBM i ships
# /QOpenSys/etc/ssl/certs -> /QOpenSys/var/lib/ca-certificates/openssl and
# cert.pem -> ca-bundle.pem; AIX ships /etc/ssl/certs -> /var/ssl/certs).
# Every link hop must be owned by a trusted owner (at most 8 hops; relative
# targets resolve against the link's directory). The final target must not
# be a symlink, must have a trusted owner and must not be world-writable.
# Sets PTXRAY_DEFS_CA_REAL to the resolved path; callers use that path.
ptxray_defs_ca_resolve() {
  PTXRAY_DEFS_CA_REAL=$1
  PTXRAY_DEFS_CA_HOPS=0
  while [ -L "$PTXRAY_DEFS_CA_REAL" ]; do
    PTXRAY_DEFS_CA_HOPS=$((PTXRAY_DEFS_CA_HOPS + 1))
    [ "$PTXRAY_DEFS_CA_HOPS" -le 8 ] || return 1
    PTXRAY_DEFS_CA_LS=$(LC_ALL=C ls -ld "$PTXRAY_DEFS_CA_REAL" 2>/dev/null) || return 1
    PTXRAY_DEFS_OWNER=$(printf '%s\n' "$PTXRAY_DEFS_CA_LS" | awk '{print $3}')
    ptxray_defs_owner_trusted "$PTXRAY_DEFS_OWNER" || return 1
    PTXRAY_DEFS_CA_LINK=$(ptxray_defs_link_target "$PTXRAY_DEFS_CA_REAL" "$PTXRAY_DEFS_CA_LS") || return 1
    [ -n "$PTXRAY_DEFS_CA_LINK" ] || return 1
    case "$PTXRAY_DEFS_CA_LINK" in
      /*) PTXRAY_DEFS_CA_REAL=$PTXRAY_DEFS_CA_LINK ;;
      *) PTXRAY_DEFS_CA_REAL=$(dirname "$PTXRAY_DEFS_CA_REAL")/$PTXRAY_DEFS_CA_LINK ;;
    esac
  done
  [ -e "$PTXRAY_DEFS_CA_REAL" ] || return 1
  PTXRAY_DEFS_CA_LS=$(LC_ALL=C ls -ld "$PTXRAY_DEFS_CA_REAL" 2>/dev/null) || return 1
  PTXRAY_DEFS_OWNER=$(printf '%s\n' "$PTXRAY_DEFS_CA_LS" | awk '{print $3}')
  ptxray_defs_owner_trusted "$PTXRAY_DEFS_OWNER" || return 1
  PTXRAY_DEFS_MODE=$(printf '%s\n' "$PTXRAY_DEFS_CA_LS" | awk '{print $1}')
  [ "$(printf '%s' "$PTXRAY_DEFS_MODE" | cut -c9)" != w ] || return 1
  return 0
}

ptxray_defs_ca_dir_usable() {
  ptxray_defs_ca_resolve "$1" || return 1
  PTXRAY_DEFS_CA_D=$PTXRAY_DEFS_CA_REAL
  [ -d "$PTXRAY_DEFS_CA_D" ] && [ ! -L "$PTXRAY_DEFS_CA_D" ] && [ -r "$PTXRAY_DEFS_CA_D" ] \
    && [ -x "$PTXRAY_DEFS_CA_D" ] || return 1
  for PTXRAY_DEFS_CA_ENTRY in "$PTXRAY_DEFS_CA_D"/* "$PTXRAY_DEFS_CA_D"/.[!.]* "$PTXRAY_DEFS_CA_D"/..?*; do
    [ -e "$PTXRAY_DEFS_CA_ENTRY" ] || [ -L "$PTXRAY_DEFS_CA_ENTRY" ] || continue
    return 0
  done
  return 1
}

ptxray_defs_ca_file_usable() {
  ptxray_defs_ca_resolve "$1" || return 1
  [ -f "$PTXRAY_DEFS_CA_REAL" ] && [ ! -L "$PTXRAY_DEFS_CA_REAL" ] \
    && [ -r "$PTXRAY_DEFS_CA_REAL" ] && [ -s "$PTXRAY_DEFS_CA_REAL" ]
}

# CA store for the curl fallback: the one s_client found, else the same
# system directories and files in the same order. Needs no openssl.
ptxray_defs_curl_find_ca() {
  [ -n "${PTXRAY_DEFS_SCLIENT_CA:-}" ] && return 0
  PTXRAY_DEFS_CA_DIRS='/var/ssl/certs /QOpenSys/etc/ssl/certs'
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] && [ -n "${PTXRAY_DEFS_TEST_CA_DIRS:-}" ]; then
    PTXRAY_DEFS_CA_DIRS=$PTXRAY_DEFS_TEST_CA_DIRS
  fi
  for PTXRAY_DEFS_CA_CAND in $PTXRAY_DEFS_CA_DIRS \
      /QOpenSys/QIBM/ProdData/SC1/OpenSSL/certs /etc/ssl/certs /etc/pki/tls/certs
  do
    if ptxray_defs_ca_dir_usable "$PTXRAY_DEFS_CA_CAND"; then
      PTXRAY_DEFS_SCLIENT_CA=$PTXRAY_DEFS_CA_REAL
      PTXRAY_DEFS_SCLIENT_CA_MODE=dir
      return 0
    fi
  done
  PTXRAY_DEFS_CA_FILES='/var/ssl/cert.pem /etc/ssl/cert.pem /etc/pki/tls/cert.pem
    /QOpenSys/etc/pki/ca-trust/extracted/pem/tls-ca-bundle.pem
    /QOpenSys/etc/pki/tls/certs/ca-bundle.crt
    /etc/pki/ca-trust/extracted/pem/tls-ca-bundle.pem /etc/pki/tls/certs/ca-bundle.crt
    /var/ssl/certs/ca-bundle.crt'
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] && [ -n "${PTXRAY_DEFS_TEST_CA_FILES:-}" ]; then
    PTXRAY_DEFS_CA_FILES=$PTXRAY_DEFS_TEST_CA_FILES
  fi
  for PTXRAY_DEFS_CA_CAND in $PTXRAY_DEFS_CA_FILES
  do
    if ptxray_defs_ca_file_usable "$PTXRAY_DEFS_CA_CAND"; then
      PTXRAY_DEFS_SCLIENT_CA=$PTXRAY_DEFS_CA_REAL
      PTXRAY_DEFS_SCLIENT_CA_MODE=file
      return 0
    fi
  done
  return 1
}

ptxray_defs_sclient_take_dir() {
  ptxray_defs_sclient_flag -CApath || return 1
  ptxray_defs_ca_dir_usable "$1" || return 1
  PTXRAY_DEFS_SCLIENT_CA=$PTXRAY_DEFS_CA_REAL
  PTXRAY_DEFS_SCLIENT_CA_MODE=dir
  return 0
}

ptxray_defs_sclient_take_file() {
  ptxray_defs_sclient_flag -CAfile || return 1
  ptxray_defs_ca_file_usable "$1" || return 1
  PTXRAY_DEFS_SCLIENT_CA=$PTXRAY_DEFS_CA_REAL
  PTXRAY_DEFS_SCLIENT_CA_MODE=file
  return 0
}

# 0 = test CA applied, 1 = no test override, 2 = override present but unusable.
# The override is not read unless this is a --test-build artifact.
ptxray_defs_sclient_test_ca() {
  [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] || return 1
  [ -n "${PTXRAY_DEFS_TEST_CAFILE:-}" ] || return 1
  ptxray_defs_sclient_take_file "$PTXRAY_DEFS_TEST_CAFILE" || return 2
  return 0
}

# Seconds for openssl probes that do not speak TLS (s_client -help, version -d).
# A test build may shorten this. The fetch itself uses the idle/total pair.
ptxray_defs_probe_secs() {
  PTXRAY_DEFS_PROBE_SECS=15
  [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] || return 0
  case "${PTXRAY_DEFS_TEST_PROBE_SECS:-}" in
    [1-9]|[1-9][0-9]) PTXRAY_DEFS_PROBE_SECS=$PTXRAY_DEFS_TEST_PROBE_SECS ;;
  esac
  return 0
}

# Run a command with stdin from /dev/null and a hard kill. ksh88 has no
# timeout(1) we can trust, and a command substitution inherits the scan
# terminal. The watchdog is a background shell; killing that shell stops it
# from firing after the command has already exited.
ptxray_defs_run_bounded() {
  PTXRAY_DEFS_BOUND_SECS=$1
  shift
  PTXRAY_DEFS_BOUND_DIR=${TMPDIR:-/tmp}
  PTXRAY_DEFS_BOUND_TAG=$$.$PTXRAY_DEFS_BOUND_SECS
  PTXRAY_DEFS_BOUND_OUT=$PTXRAY_DEFS_BOUND_DIR/ptxray-defs-bound.$PTXRAY_DEFS_BOUND_TAG.out
  PTXRAY_DEFS_BOUND_FLAG=$PTXRAY_DEFS_BOUND_DIR/ptxray-defs-bound.$PTXRAY_DEFS_BOUND_TAG.flag
  : > "$PTXRAY_DEFS_BOUND_OUT" || return 1
  : > "$PTXRAY_DEFS_BOUND_FLAG" || { rm -f "$PTXRAY_DEFS_BOUND_OUT"; return 1; }
  chmod 600 "$PTXRAY_DEFS_BOUND_OUT" "$PTXRAY_DEFS_BOUND_FLAG" 2>/dev/null || :
  (
    "$@" </dev/null > "$PTXRAY_DEFS_BOUND_OUT" 2>&1
  ) &
  PTXRAY_DEFS_BOUND_PID=$!
  (
    PTXRAY_DEFS_BOUND_I=0
    while [ "$PTXRAY_DEFS_BOUND_I" -lt "$PTXRAY_DEFS_BOUND_SECS" ]; do
      [ -f "$PTXRAY_DEFS_BOUND_FLAG" ] || exit 0
      sleep 1
      PTXRAY_DEFS_BOUND_I=$((PTXRAY_DEFS_BOUND_I + 1))
    done
    [ -f "$PTXRAY_DEFS_BOUND_FLAG" ] || exit 0
    kill "$PTXRAY_DEFS_BOUND_PID" 2>/dev/null
    sleep 1
    kill -9 "$PTXRAY_DEFS_BOUND_PID" 2>/dev/null
  ) &
  PTXRAY_DEFS_BOUND_WATCH=$!
  wait "$PTXRAY_DEFS_BOUND_PID"
  PTXRAY_DEFS_BOUND_RC=$?
  rm -f "$PTXRAY_DEFS_BOUND_FLAG"
  kill "$PTXRAY_DEFS_BOUND_WATCH" 2>/dev/null
  wait "$PTXRAY_DEFS_BOUND_WATCH" 2>/dev/null
  cat "$PTXRAY_DEFS_BOUND_OUT" 2>/dev/null
  rm -f "$PTXRAY_DEFS_BOUND_OUT"
  case "$PTXRAY_DEFS_BOUND_RC" in
    137|143|265|271) return 124 ;;
  esac
  if [ "$PTXRAY_DEFS_BOUND_RC" -gt 128 ]; then
    return 124
  fi
  return "$PTXRAY_DEFS_BOUND_RC"
}

ptxray_defs_sclient_discover_ca() {
  ptxray_defs_probe_secs
  PTXRAY_DEFS_OPENSSL_VER=$(ptxray_defs_run_bounded "$PTXRAY_DEFS_PROBE_SECS" \
    "$PTXRAY_DEFS_SCLIENT_BIN" version -d) || :
  PTXRAY_DEFS_OPENSSLDIR=$(printf '%s\n' "$PTXRAY_DEFS_OPENSSL_VER" | awk '
    {
      line = $0
      p = index(line, "\"")
      if (p > 0) {
        rest = substr(line, p + 1)
        q = index(rest, "\"")
        if (q > 1) {
          dir = substr(rest, 1, q - 1)
          found = 1
        }
      }
    }
    END {
      if (found) print dir
      else exit 1
    }
  ') || PTXRAY_DEFS_OPENSSLDIR=
  case "$PTXRAY_DEFS_OPENSSLDIR" in
    */) PTXRAY_DEFS_OPENSSLDIR=${PTXRAY_DEFS_OPENSSLDIR%/} ;;
  esac
  # Preference order, verified live: AIX /var/ssl/certs, then IBM i
  # /QOpenSys/etc/ssl/certs, then openssl's own OPENSSLDIR/certs (empty on
  # IBM i SC1 openssl, so it must not come first), then other distro paths.
  # Directories (-CApath) before bundle files. /QOpenSys/etc/ssl/cert.pem is
  # a tiny stub on IBM i and is never used.
  PTXRAY_DEFS_CA_DIRS='/var/ssl/certs /QOpenSys/etc/ssl/certs'
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] && [ -n "${PTXRAY_DEFS_TEST_CA_DIRS:-}" ]; then
    PTXRAY_DEFS_CA_DIRS=$PTXRAY_DEFS_TEST_CA_DIRS
  fi
  for PTXRAY_DEFS_CA_CAND in $PTXRAY_DEFS_CA_DIRS; do
    ptxray_defs_sclient_take_dir "$PTXRAY_DEFS_CA_CAND" && return 0
  done
  if [ -n "$PTXRAY_DEFS_OPENSSLDIR" ]; then
    ptxray_defs_sclient_take_dir "$PTXRAY_DEFS_OPENSSLDIR/certs" && return 0
  fi
  for PTXRAY_DEFS_CA_CAND in \
      /QOpenSys/QIBM/ProdData/SC1/OpenSSL/certs \
      /etc/ssl/certs \
      /etc/pki/tls/certs
  do
    ptxray_defs_sclient_take_dir "$PTXRAY_DEFS_CA_CAND" && return 0
  done
  if [ -n "$PTXRAY_DEFS_OPENSSLDIR" ]; then
    ptxray_defs_sclient_take_file "$PTXRAY_DEFS_OPENSSLDIR/cert.pem" && return 0
  fi
  for PTXRAY_DEFS_CA_CAND in \
      /var/ssl/cert.pem \
      /etc/ssl/cert.pem \
      /etc/pki/tls/cert.pem
  do
    ptxray_defs_sclient_take_file "$PTXRAY_DEFS_CA_CAND" && return 0
  done
  PTXRAY_DEFS_SCLIENT_SKIP='no usable CA directory or file'
  return 1
}

# Probe s_client and record why it cannot be the transport. Does not connect.
ptxray_defs_sclient_prepare() {
  PTXRAY_DEFS_SCLIENT_BIN=
  PTXRAY_DEFS_SCLIENT_CA=
  PTXRAY_DEFS_SCLIENT_CA_MODE=
  PTXRAY_DEFS_SCLIENT_TLS=
  PTXRAY_DEFS_SCLIENT_FLAGS=
  PTXRAY_DEFS_SCLIENT_SKIP=
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] && [ -n "${PTXRAY_DEFS_TEST_OPENSSL:-}" ]; then
    PTXRAY_DEFS_SCLIENT_BIN=$(ptxray_defs_find_openssl) || {
      PTXRAY_DEFS_SCLIENT_SKIP='test openssl is not executable'
      return 1
    }
  else
    PTXRAY_DEFS_SCLIENT_BIN=$(ptxray_defs_find_openssl) || {
      PTXRAY_DEFS_SCLIENT_SKIP='no trusted fixed-path openssl'
      return 1
    }
  fi
  ptxray_defs_probe_secs
  PTXRAY_DEFS_SCLIENT_HELP=$(ptxray_defs_run_bounded "$PTXRAY_DEFS_PROBE_SECS" \
    "$PTXRAY_DEFS_SCLIENT_BIN" s_client -help) || :
  PTXRAY_DEFS_SCLIENT_FLAGS=$(printf '%s\n' "$PTXRAY_DEFS_SCLIENT_HELP" | awk '
    {
      n = split($0, f, /[^A-Za-z0-9_.+-]+/)
      for (i = 1; i <= n; i++) seen[f[i]] = 1
    }
    END {
      list = "-verify_hostname -min_protocol -no_ssl3 -no_tls1 -no_tls1_1 -verify_return_error -quiet -servername -CAfile -CApath -connect"
      n = split(list, want, " ")
      out = ""
      for (i = 1; i <= n; i++) {
        if (seen[want[i]] == 1) {
          if (out != "") out = out " "
          out = out want[i]
        }
      }
      print out
    }
  ') || PTXRAY_DEFS_SCLIENT_FLAGS=
  ptxray_defs_sclient_flag -connect \
    && ptxray_defs_sclient_flag -servername \
    && ptxray_defs_sclient_flag -quiet \
    && ptxray_defs_sclient_flag -verify_return_error || {
      PTXRAY_DEFS_SCLIENT_SKIP='openssl s_client is missing -connect, -servername, -quiet, or -verify_return_error'
      return 1
    }
  # Hostname verification is mandatory. -verify sets a depth; it does not
  # check the name. Without -verify_hostname this transport is not used.
  ptxray_defs_sclient_flag -verify_hostname || {
    PTXRAY_DEFS_SCLIENT_SKIP='openssl s_client has no -verify_hostname'
    return 1
  }
  if ptxray_defs_sclient_flag -min_protocol; then
    PTXRAY_DEFS_SCLIENT_TLS=min
  elif ptxray_defs_sclient_flag -no_ssl3 \
      && ptxray_defs_sclient_flag -no_tls1 \
      && ptxray_defs_sclient_flag -no_tls1_1; then
    PTXRAY_DEFS_SCLIENT_TLS=legacy
  else
    PTXRAY_DEFS_SCLIENT_SKIP='openssl s_client cannot enforce a TLS 1.2 minimum'
    return 1
  fi
  ptxray_defs_sclient_test_ca
  PTXRAY_DEFS_SCLIENT_CA_RC=$?
  if [ "$PTXRAY_DEFS_SCLIENT_CA_RC" -eq 0 ]; then
    return 0
  fi
  if [ "$PTXRAY_DEFS_SCLIENT_CA_RC" -eq 2 ]; then
    PTXRAY_DEFS_SCLIENT_SKIP='test CA file is not a readable bundle'
    return 1
  fi
  ptxray_defs_sclient_discover_ca
  return $?
}

ptxray_defs_sclient_timeouts() {
  PTXRAY_DEFS_SCLIENT_IDLE=30
  PTXRAY_DEFS_SCLIENT_TOTAL=120
  [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] || return 0
  case "${PTXRAY_DEFS_TEST_IDLE_SECS:-}" in
    [1-9]|[1-9][0-9]) PTXRAY_DEFS_SCLIENT_IDLE=$PTXRAY_DEFS_TEST_IDLE_SECS ;;
  esac
  case "${PTXRAY_DEFS_TEST_TOTAL_SECS:-}" in
    [1-9]|[1-9][0-9]|[1-9][0-9][0-9]) PTXRAY_DEFS_SCLIENT_TOTAL=$PTXRAY_DEFS_TEST_TOTAL_SECS ;;
  esac
  if [ "$PTXRAY_DEFS_SCLIENT_TOTAL" -lt "$PTXRAY_DEFS_SCLIENT_IDLE" ]; then
    PTXRAY_DEFS_SCLIENT_TOTAL=$PTXRAY_DEFS_SCLIENT_IDLE
  fi
  return 0
}

# Map an allowlisted host to 127.0.0.1:<port> only in a --test-build.
# SNI, Host, and -verify_hostname stay on the URL host.
ptxray_defs_sclient_connect_target() {
  PTXRAY_DEFS_CONNECT_HOST=$PTXRAY_DEFS_URL_HOST
  PTXRAY_DEFS_CONNECT_PORT=443
  [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] || return 0
  [ -n "${PTXRAY_DEFS_TEST_HOSTMAP:-}" ] || return 0
  for PTXRAY_DEFS_MAP in $PTXRAY_DEFS_TEST_HOSTMAP; do
    case "$PTXRAY_DEFS_MAP" in
      "$PTXRAY_DEFS_URL_HOST"=127.0.0.1:*)
        PTXRAY_DEFS_MAP_PORT=${PTXRAY_DEFS_MAP##*:}
        case "$PTXRAY_DEFS_MAP_PORT" in
          ''|*[!0-9]*) continue ;;
        esac
        [ "$PTXRAY_DEFS_MAP_PORT" -ge 1 ] && [ "$PTXRAY_DEFS_MAP_PORT" -le 65535 ] \
          || continue
        PTXRAY_DEFS_CONNECT_HOST=127.0.0.1
        PTXRAY_DEFS_CONNECT_PORT=$PTXRAY_DEFS_MAP_PORT
        return 0
        ;;
    esac
  done
  return 0
}

ptxray_defs_parse_https_url() {
  PTXRAY_DEFS_URL_HOST=
  PTXRAY_DEFS_URL_PATH=
  case "$PTXRAY_DEFS_FETCH_URL" in
    https://*) ;;
    *) PTXRAY_DEFS_FETCH_REASON='refused non-https URL'; return 1 ;;
  esac
  PTXRAY_DEFS_URL_REST=${PTXRAY_DEFS_FETCH_URL#https://}
  case "$PTXRAY_DEFS_URL_REST" in
    ''|*[!\!-~]*)
      PTXRAY_DEFS_FETCH_REASON='refused non-allowlisted URL'
      return 1
      ;;
  esac
  case "$PTXRAY_DEFS_URL_REST" in
    */*)
      PTXRAY_DEFS_URL_HOST=${PTXRAY_DEFS_URL_REST%%/*}
      PTXRAY_DEFS_URL_PATH=/${PTXRAY_DEFS_URL_REST#*/}
      ;;
    *)
      PTXRAY_DEFS_URL_HOST=$PTXRAY_DEFS_URL_REST
      PTXRAY_DEFS_URL_PATH=/
      ;;
  esac
  case "$PTXRAY_DEFS_URL_HOST" in
    *@*)
      PTXRAY_DEFS_FETCH_REASON='refused non-allowlisted URL'
      return 1
      ;;
    *:*)
      PTXRAY_DEFS_URL_PORT=${PTXRAY_DEFS_URL_HOST#*:}
      PTXRAY_DEFS_URL_HOST=${PTXRAY_DEFS_URL_HOST%%:*}
      case "$PTXRAY_DEFS_URL_PORT" in
        443) ;;
        *)
          PTXRAY_DEFS_FETCH_REASON='refused non-allowlisted URL'
          return 1
          ;;
      esac
      ;;
  esac
  case "$PTXRAY_DEFS_URL_HOST" in
    ''|*:*|*/*) 
      PTXRAY_DEFS_FETCH_REASON='refused non-allowlisted URL'
      return 1
      ;;
  esac
  PTXRAY_DEFS_URL_HOST=$(printf '%s' "$PTXRAY_DEFS_URL_HOST" | tr '[:upper:]' '[:lower:]')
  PTXRAY_DEFS_URL_OK=0
  for PTXRAY_DEFS_URL_ALLOW in $PTXRAY_DEFS_ALLOWED_HOSTS; do
    if [ "$PTXRAY_DEFS_URL_ALLOW" = "$PTXRAY_DEFS_URL_HOST" ]; then
      PTXRAY_DEFS_URL_OK=1
    fi
  done
  [ "$PTXRAY_DEFS_URL_OK" -eq 1 ] || {
    PTXRAY_DEFS_FETCH_REASON='refused non-allowlisted URL'
    return 1
  }
  printf '%s\n' "$PTXRAY_DEFS_URL_PATH" | awk '
    BEGIN { ok = 0 }
    {
      s = $0
      if (s ~ /^\// && s ~ /^[!-~]+$/) ok = 1
    }
    END { exit ok ? 0 : 1 }
  ' || {
    PTXRAY_DEFS_FETCH_REASON='refused non-allowlisted URL'
    return 1
  }
  return 0
}

ptxray_defs_sclient_scrub() {
  [ -z "${PTXRAY_DEFS_SCLIENT_RAW:-}" ] || rm -f "$PTXRAY_DEFS_SCLIENT_RAW"
  [ -z "${PTXRAY_DEFS_SCLIENT_ERR:-}" ] || rm -f "$PTXRAY_DEFS_SCLIENT_ERR"
  [ -z "${PTXRAY_DEFS_SCLIENT_REQ:-}" ] || rm -f "$PTXRAY_DEFS_SCLIENT_REQ"
  [ -z "${PTXRAY_DEFS_SCLIENT_HDR:-}" ] || rm -f "$PTXRAY_DEFS_SCLIENT_HDR"
  [ -z "${PTXRAY_DEFS_SCLIENT_WIN:-}" ] || rm -f "$PTXRAY_DEFS_SCLIENT_WIN"
  [ -z "${PTXRAY_DEFS_SCLIENT_BODY:-}" ] || rm -f "$PTXRAY_DEFS_SCLIENT_BODY"
  [ -z "${PTXRAY_DEFS_SCLIENT_PFX:-}" ] || rm -f "$PTXRAY_DEFS_SCLIENT_PFX"
  [ -z "${PTXRAY_DEFS_SCLIENT_FLAG:-}" ] || rm -f "$PTXRAY_DEFS_SCLIENT_FLAG"
}

ptxray_defs_sclient_fail() {
  PTXRAY_DEFS_FETCH_REASON=$1
  ptxray_defs_sclient_scrub
  return 1
}

# Map s_client stderr. Hostname mismatch is checked before the generic
# "certificate verify failed" line, which that case also prints.
ptxray_defs_sclient_map_stderr() {
  PTXRAY_DEFS_SCLIENT_ERRTEXT=$(tr '[:upper:]' '[:lower:]' < "$PTXRAY_DEFS_SCLIENT_ERR" 2>/dev/null) || \
    PTXRAY_DEFS_SCLIENT_ERRTEXT=
  case "$PTXRAY_DEFS_SCLIENT_ERRTEXT" in
    *'hostname mismatch'*|*'hostname verification'*)
      PTXRAY_DEFS_FETCH_REASON='certificate not trusted'
      return 0
      ;;
  esac
  case "$PTXRAY_DEFS_SCLIENT_ERRTEXT" in
    *'unable to get local issuer'*|*'certificate verify failed'*|*'self-signed'*|*'self signed'*)
      PTXRAY_DEFS_FETCH_REASON="certificate not trusted: this host lacks the CA root for $PTXRAY_DEFS_URL_HOST"
      return 0
      ;;
  esac
  case "$PTXRAY_DEFS_SCLIENT_ERRTEXT" in
    *'verify error'*|*'certificate verify'*)
      PTXRAY_DEFS_FETCH_REASON='certificate not trusted'
      return 0
      ;;
  esac
  return 1
}

ptxray_defs_sclient_exec() {
  if [ "$PTXRAY_DEFS_SCLIENT_TLS" = min ]; then
    if [ "$PTXRAY_DEFS_SCLIENT_CA_MODE" = file ]; then
      exec "$PTXRAY_DEFS_SCLIENT_BIN" s_client \
        -connect "$PTXRAY_DEFS_CONNECT_HOST:$PTXRAY_DEFS_CONNECT_PORT" \
        -servername "$PTXRAY_DEFS_URL_HOST" \
        -quiet \
        -verify_return_error \
        -verify_hostname "$PTXRAY_DEFS_URL_HOST" \
        -min_protocol TLSv1.2 \
        -CAfile "$PTXRAY_DEFS_SCLIENT_CA" \
        < "$PTXRAY_DEFS_SCLIENT_REQ" \
        > "$PTXRAY_DEFS_SCLIENT_RAW" \
        2> "$PTXRAY_DEFS_SCLIENT_ERR"
    fi
    exec "$PTXRAY_DEFS_SCLIENT_BIN" s_client \
      -connect "$PTXRAY_DEFS_CONNECT_HOST:$PTXRAY_DEFS_CONNECT_PORT" \
      -servername "$PTXRAY_DEFS_URL_HOST" \
      -quiet \
      -verify_return_error \
      -verify_hostname "$PTXRAY_DEFS_URL_HOST" \
      -min_protocol TLSv1.2 \
      -CApath "$PTXRAY_DEFS_SCLIENT_CA" \
      < "$PTXRAY_DEFS_SCLIENT_REQ" \
      > "$PTXRAY_DEFS_SCLIENT_RAW" \
      2> "$PTXRAY_DEFS_SCLIENT_ERR"
  fi
  if [ "$PTXRAY_DEFS_SCLIENT_CA_MODE" = file ]; then
    exec "$PTXRAY_DEFS_SCLIENT_BIN" s_client \
      -connect "$PTXRAY_DEFS_CONNECT_HOST:$PTXRAY_DEFS_CONNECT_PORT" \
      -servername "$PTXRAY_DEFS_URL_HOST" \
      -quiet \
      -verify_return_error \
      -verify_hostname "$PTXRAY_DEFS_URL_HOST" \
      -no_ssl3 -no_tls1 -no_tls1_1 \
      -CAfile "$PTXRAY_DEFS_SCLIENT_CA" \
      < "$PTXRAY_DEFS_SCLIENT_REQ" \
      > "$PTXRAY_DEFS_SCLIENT_RAW" \
      2> "$PTXRAY_DEFS_SCLIENT_ERR"
  fi
  exec "$PTXRAY_DEFS_SCLIENT_BIN" s_client \
    -connect "$PTXRAY_DEFS_CONNECT_HOST:$PTXRAY_DEFS_CONNECT_PORT" \
    -servername "$PTXRAY_DEFS_URL_HOST" \
    -quiet \
    -verify_return_error \
    -verify_hostname "$PTXRAY_DEFS_URL_HOST" \
    -no_ssl3 -no_tls1 -no_tls1_1 \
    -CApath "$PTXRAY_DEFS_SCLIENT_CA" \
    < "$PTXRAY_DEFS_SCLIENT_REQ" \
    > "$PTXRAY_DEFS_SCLIENT_RAW" \
    2> "$PTXRAY_DEFS_SCLIENT_ERR"
}

# First CRLFCRLF in the window. Prints the byte offset just past it.
# AIX awk does not keep $0 in END; the offset is saved in a variable.
ptxray_defs_sclient_header_end() {
  od -An -v -t x1 "$1" | awk '
    function nibble(c, u, l, i) {
      u = "0123456789ABCDEF"
      l = "0123456789abcdef"
      i = index(u, c)
      if (i == 0) i = index(l, c)
      if (i == 0) return ""
      return substr(l, i, 1)
    }
    function hexbyte(tok, t, a, b) {
      t = tok
      if (t ~ /^[0-9A-Fa-f]$/) t = "0" t
      if (t !~ /^[0-9A-Fa-f][0-9A-Fa-f]$/) return ""
      a = nibble(substr(t, 1, 1))
      b = nibble(substr(t, 2, 1))
      if (a == "" || b == "") return ""
      return a b
    }
    {
      for (i = 1; i <= NF; i++) {
        h = hexbyte($i)
        if (h == "") continue
        b1 = b2
        b2 = b3
        b3 = b4
        b4 = h
        n++
        if (n >= 4 && b1 == "0d" && b2 == "0a" && b3 == "0d" && b4 == "0a") {
          at = n
          found = 1
          exit
        }
      }
    }
    END {
      if (found) print at
      else exit 1
    }
  '
}

# Exit 0 when the body, after leading space, starts with <!DOCTYPE html or <html.
ptxray_defs_sclient_body_is_html() {
  od -An -v -t x1 "$1" | awk '
    function nibble(c, u, l, i) {
      u = "0123456789ABCDEF"
      l = "0123456789abcdef"
      i = index(u, c)
      if (i == 0) i = index(l, c)
      if (i == 0) return ""
      return substr(l, i, 1)
    }
    function hexbyte(tok, t, a, b) {
      t = tok
      if (t ~ /^[0-9A-Fa-f]$/) t = "0" t
      if (t !~ /^[0-9A-Fa-f][0-9A-Fa-f]$/) return ""
      a = nibble(substr(t, 1, 1))
      b = nibble(substr(t, 2, 1))
      if (a == "" || b == "") return ""
      return a b
    }
    function is_ci(got, low, hi, c) {
      if (got == low) return 1
      c = substr(low, 1, 1)
      if (c == "6") hi = "4" substr(low, 2, 1)
      else if (c == "7") hi = "5" substr(low, 2, 1)
      else return 0
      return got == hi
    }
    {
      if (done == 1) next
      for (i = 1; i <= NF; i++) {
        h = hexbyte($i)
        if (h == "") continue
        if (started != 1) {
          if (h == "20" || h == "09" || h == "0d" || h == "0a") continue
          started = 1
        }
        n++
        b[n] = h
        if (n >= 14) { done = 1; break }
      }
    }
    END {
      if (started != 1 || b[1] != "3c") exit 1
      if (is_ci(b[2], "68") && is_ci(b[3], "74") && is_ci(b[4], "6d") && is_ci(b[5], "6c")) exit 0
      if (b[2] != "21") exit 1
      if (!is_ci(b[3], "64") || !is_ci(b[4], "6f") || !is_ci(b[5], "63") || !is_ci(b[6], "74")) exit 1
      if (!is_ci(b[7], "79") || !is_ci(b[8], "70") || !is_ci(b[9], "65")) exit 1
      if (b[10] != "20") exit 1
      if (is_ci(b[11], "68") && is_ci(b[12], "74") && is_ci(b[13], "6d") && is_ci(b[14], "6c")) exit 0
      exit 1
    }
  '
}

ptxray_defs_sclient_parse_headers() {
  PTXRAY_DEFS_CR=$(printf '\r')
  PTXRAY_DEFS_FETCH_STATUS=
  PTXRAY_DEFS_FETCH_CONTENT_LENGTH=
  PTXRAY_DEFS_FETCH_LAST_MODIFIED=
  PTXRAY_DEFS_FETCH_CONTENT_TYPE=
  PTXRAY_DEFS_FETCH_CHUNKED=0
  PTXRAY_DEFS_FETCH_CL_SET=0
  PTXRAY_DEFS_HDR_FIRST=1
  PTXRAY_DEFS_STATUS_LINE=
  while IFS= read -r PTXRAY_DEFS_HLINE || [ -n "$PTXRAY_DEFS_HLINE" ]; do
    PTXRAY_DEFS_HLINE=${PTXRAY_DEFS_HLINE%"$PTXRAY_DEFS_CR"}
    if [ "$PTXRAY_DEFS_HDR_FIRST" -eq 1 ]; then
      PTXRAY_DEFS_HDR_FIRST=0
      PTXRAY_DEFS_STATUS_LINE=$PTXRAY_DEFS_HLINE
      continue
    fi
    [ -n "$PTXRAY_DEFS_HLINE" ] || continue
    case "$PTXRAY_DEFS_HLINE" in
      *:*) ;;
      *) continue ;;
    esac
    PTXRAY_DEFS_HNAME=${PTXRAY_DEFS_HLINE%%:*}
    PTXRAY_DEFS_HVAL=${PTXRAY_DEFS_HLINE#*:}
    while :; do
      case "$PTXRAY_DEFS_HVAL" in
        ' '*) PTXRAY_DEFS_HVAL=${PTXRAY_DEFS_HVAL# } ;;
        '	'*) PTXRAY_DEFS_HVAL=${PTXRAY_DEFS_HVAL#	} ;;
        *) break ;;
      esac
    done
    PTXRAY_DEFS_HNAME=$(printf '%s' "$PTXRAY_DEFS_HNAME" | tr '[:upper:]' '[:lower:]')
    case "$PTXRAY_DEFS_HNAME" in
      content-length)
        [ "$PTXRAY_DEFS_FETCH_CL_SET" -eq 0 ] || return 1
        case "$PTXRAY_DEFS_HVAL" in
          ''|*[!0-9]*) return 1 ;;
        esac
        PTXRAY_DEFS_FETCH_CONTENT_LENGTH=$PTXRAY_DEFS_HVAL
        PTXRAY_DEFS_FETCH_CL_SET=1
        ;;
      last-modified)
        PTXRAY_DEFS_FETCH_LAST_MODIFIED=$PTXRAY_DEFS_HVAL
        ;;
      content-type)
        PTXRAY_DEFS_FETCH_CONTENT_TYPE=$PTXRAY_DEFS_HVAL
        ;;
      transfer-encoding)
        PTXRAY_DEFS_HVAL_LC=$(printf '%s' "$PTXRAY_DEFS_HVAL" | tr '[:upper:]' '[:lower:]')
        case "$PTXRAY_DEFS_HVAL_LC" in
          *chunked*) PTXRAY_DEFS_FETCH_CHUNKED=1 ;;
        esac
        ;;
    esac
  done < "$PTXRAY_DEFS_SCLIENT_HDR"
  case "$PTXRAY_DEFS_STATUS_LINE" in
    HTTP/1.[0-9]\ [0-9][0-9][0-9]|HTTP/1.[0-9]\ [0-9][0-9][0-9]\ *) ;;
    *) return 1 ;;
  esac
  PTXRAY_DEFS_FETCH_STATUS=$(printf '%s\n' "$PTXRAY_DEFS_STATUS_LINE" | awk '{ print $2; exit }')
  case "$PTXRAY_DEFS_FETCH_STATUS" in
    [0-9][0-9][0-9]) ;;
    *) return 1 ;;
  esac
  return 0
}

ptxray_defs_sclient_write_meta() {
  {
    printf 'content-type\t%s\n' "$PTXRAY_DEFS_FETCH_CONTENT_TYPE"
    printf 'last-modified\t%s\n' "$PTXRAY_DEFS_FETCH_LAST_MODIFIED"
    printf 'content-length\t%s\n' "$PTXRAY_DEFS_FETCH_CONTENT_LENGTH"
    printf 'status\t%s\n' "$PTXRAY_DEFS_FETCH_STATUS"
  } > "$PTXRAY_DEFS_FETCH_OUT.meta" || return 1
  chmod 600 "$PTXRAY_DEFS_FETCH_OUT.meta" 2>/dev/null || return 1
  return 0
}

ptxray_defs_fetch_sclient() {
  PTXRAY_DEFS_SCLIENT_RAW=
  PTXRAY_DEFS_SCLIENT_ERR=
  PTXRAY_DEFS_SCLIENT_REQ=
  PTXRAY_DEFS_SCLIENT_HDR=
  PTXRAY_DEFS_SCLIENT_WIN=
  PTXRAY_DEFS_SCLIENT_BODY=
  PTXRAY_DEFS_SCLIENT_PFX=
  PTXRAY_DEFS_SCLIENT_FLAG=
  PTXRAY_DEFS_SCLIENT_WATCH=
  ptxray_defs_parse_https_url || return 1
  ptxray_defs_sclient_connect_target || return 1
  ptxray_defs_sclient_timeouts || return 1
  PTXRAY_DEFS_SCLIENT_DIR=$(dirname "$PTXRAY_DEFS_FETCH_OUT")
  [ -d "$PTXRAY_DEFS_SCLIENT_DIR" ] && [ ! -L "$PTXRAY_DEFS_SCLIENT_DIR" ] || {
    PTXRAY_DEFS_FETCH_REASON='connect failed'
    return 1
  }
  rm -f "$PTXRAY_DEFS_FETCH_OUT" "$PTXRAY_DEFS_FETCH_OUT.meta"
  PTXRAY_DEFS_SCLIENT_TAG=$$
  PTXRAY_DEFS_SCLIENT_RAW=$PTXRAY_DEFS_SCLIENT_DIR/.sclient.$PTXRAY_DEFS_SCLIENT_TAG.raw
  PTXRAY_DEFS_SCLIENT_ERR=$PTXRAY_DEFS_SCLIENT_DIR/.sclient.$PTXRAY_DEFS_SCLIENT_TAG.err
  PTXRAY_DEFS_SCLIENT_REQ=$PTXRAY_DEFS_SCLIENT_DIR/.sclient.$PTXRAY_DEFS_SCLIENT_TAG.req
  PTXRAY_DEFS_SCLIENT_HDR=$PTXRAY_DEFS_SCLIENT_DIR/.sclient.$PTXRAY_DEFS_SCLIENT_TAG.hdr
  PTXRAY_DEFS_SCLIENT_WIN=$PTXRAY_DEFS_SCLIENT_DIR/.sclient.$PTXRAY_DEFS_SCLIENT_TAG.win
  PTXRAY_DEFS_SCLIENT_BODY=$PTXRAY_DEFS_SCLIENT_DIR/.sclient.$PTXRAY_DEFS_SCLIENT_TAG.body
  PTXRAY_DEFS_SCLIENT_PFX=$PTXRAY_DEFS_SCLIENT_DIR/.sclient.$PTXRAY_DEFS_SCLIENT_TAG.pfx
  : > "$PTXRAY_DEFS_SCLIENT_RAW" || return 1
  : > "$PTXRAY_DEFS_SCLIENT_ERR" || return 1
  chmod 600 "$PTXRAY_DEFS_SCLIENT_RAW" "$PTXRAY_DEFS_SCLIENT_ERR" || return 1
  {
    printf 'GET %s HTTP/1.0\r\n' "$PTXRAY_DEFS_URL_PATH"
    printf 'Host: %s\r\n' "$PTXRAY_DEFS_URL_HOST"
    printf 'User-Agent: PTxray/%s\r\n' "$PTXRAY_DEFS_VERSION"
    printf 'Accept-Encoding: identity\r\n'
    printf 'Connection: close\r\n'
    printf '\r\n'
  } > "$PTXRAY_DEFS_SCLIENT_REQ" || { ptxray_defs_sclient_fail 'connect failed'; return 1; }
  chmod 600 "$PTXRAY_DEFS_SCLIENT_REQ" || { ptxray_defs_sclient_fail 'connect failed'; return 1; }
  # Header allowance is the 16 KiB scan window, plus one ulimit block so a
  # response that fits the caller limit cannot land exactly on the ceiling.
  PTXRAY_DEFS_FETCH_CAP_BYTES=$((PTXRAY_DEFS_FETCH_LIMIT + 16384))
  PTXRAY_DEFS_FETCH_BLOCKS=$(( (PTXRAY_DEFS_FETCH_CAP_BYTES + 511) / 512 + 1 ))
  PTXRAY_DEFS_FETCH_ULIMIT_BYTES=$((PTXRAY_DEFS_FETCH_BLOCKS * 512))
  PTXRAY_DEFS_SCLIENT_FLAG=$PTXRAY_DEFS_SCLIENT_DIR/.sclient.$PTXRAY_DEFS_SCLIENT_TAG.flag
  : > "$PTXRAY_DEFS_SCLIENT_FLAG" || { ptxray_defs_sclient_fail 'connect failed'; return 1; }
  chmod 600 "$PTXRAY_DEFS_SCLIENT_FLAG" 2>/dev/null || :
  (
    ulimit -f "$PTXRAY_DEFS_FETCH_BLOCKS" 2>/dev/null || exit 125
    ptxray_defs_sclient_exec
  ) &
  PTXRAY_DEFS_SCLIENT_PID=$!
  # Backstop. The poll below also kills a quiet s_client. This watchdog
  # still fires if that poll is stuck, so the process cannot outlive TOTAL.
  (
    PTXRAY_DEFS_SCLIENT_WI=0
    while [ "$PTXRAY_DEFS_SCLIENT_WI" -lt "$PTXRAY_DEFS_SCLIENT_TOTAL" ]; do
      [ -f "$PTXRAY_DEFS_SCLIENT_FLAG" ] || exit 0
      sleep 1
      PTXRAY_DEFS_SCLIENT_WI=$((PTXRAY_DEFS_SCLIENT_WI + 1))
    done
    [ -f "$PTXRAY_DEFS_SCLIENT_FLAG" ] || exit 0
    kill "$PTXRAY_DEFS_SCLIENT_PID" 2>/dev/null
    sleep 1
    kill -9 "$PTXRAY_DEFS_SCLIENT_PID" 2>/dev/null
  ) &
  PTXRAY_DEFS_SCLIENT_WATCH=$!
  PTXRAY_DEFS_SCLIENT_ELAPSED=0
  PTXRAY_DEFS_SCLIENT_IDLE_N=0
  PTXRAY_DEFS_SCLIENT_LAST=-1
  PTXRAY_DEFS_SCLIENT_TIMED=0
  while kill -0 "$PTXRAY_DEFS_SCLIENT_PID" 2>/dev/null; do
    sleep 1
    PTXRAY_DEFS_SCLIENT_ELAPSED=$((PTXRAY_DEFS_SCLIENT_ELAPSED + 1))
    PTXRAY_DEFS_SCLIENT_SIZE=$(wc -c < "$PTXRAY_DEFS_SCLIENT_RAW" 2>/dev/null | tr -d ' ')
    case "$PTXRAY_DEFS_SCLIENT_SIZE" in
      ''|*[!0-9]*) PTXRAY_DEFS_SCLIENT_SIZE=0 ;;
    esac
    if [ "$PTXRAY_DEFS_SCLIENT_SIZE" = "$PTXRAY_DEFS_SCLIENT_LAST" ]; then
      PTXRAY_DEFS_SCLIENT_IDLE_N=$((PTXRAY_DEFS_SCLIENT_IDLE_N + 1))
    else
      PTXRAY_DEFS_SCLIENT_IDLE_N=0
      PTXRAY_DEFS_SCLIENT_LAST=$PTXRAY_DEFS_SCLIENT_SIZE
    fi
    if [ "$PTXRAY_DEFS_SCLIENT_IDLE_N" -ge "$PTXRAY_DEFS_SCLIENT_IDLE" ] \
        || [ "$PTXRAY_DEFS_SCLIENT_ELAPSED" -ge "$PTXRAY_DEFS_SCLIENT_TOTAL" ]; then
      PTXRAY_DEFS_SCLIENT_TIMED=1
      kill "$PTXRAY_DEFS_SCLIENT_PID" 2>/dev/null || :
      sleep 1
      kill -9 "$PTXRAY_DEFS_SCLIENT_PID" 2>/dev/null || :
      break
    fi
  done
  rm -f "$PTXRAY_DEFS_SCLIENT_FLAG"
  kill "$PTXRAY_DEFS_SCLIENT_WATCH" 2>/dev/null
  wait "$PTXRAY_DEFS_SCLIENT_WATCH" 2>/dev/null
  wait "$PTXRAY_DEFS_SCLIENT_PID" 2>/dev/null
  PTXRAY_DEFS_SCLIENT_RC=$?
  if [ "$PTXRAY_DEFS_SCLIENT_TIMED" -eq 1 ]; then
    ptxray_defs_sclient_fail timeout
    return 1
  fi
  if [ "$PTXRAY_DEFS_SCLIENT_RC" -eq 125 ]; then
    ptxray_defs_sclient_fail 'too large'
    return 1
  fi
  PTXRAY_DEFS_SCLIENT_RAW_BYTES=$(wc -c < "$PTXRAY_DEFS_SCLIENT_RAW" 2>/dev/null | tr -d ' ')
  case "$PTXRAY_DEFS_SCLIENT_RAW_BYTES" in
    ''|*[!0-9]*) PTXRAY_DEFS_SCLIENT_RAW_BYTES=0 ;;
  esac
  if [ "$PTXRAY_DEFS_SCLIENT_RAW_BYTES" -ge "$PTXRAY_DEFS_FETCH_ULIMIT_BYTES" ] \
      || [ "$PTXRAY_DEFS_SCLIENT_RAW_BYTES" -gt "$PTXRAY_DEFS_FETCH_CAP_BYTES" ]; then
    ptxray_defs_sclient_fail 'too large'
    return 1
  fi
  # Fail closed: any other nonzero s_client exit is not a good transfer.
  if [ "$PTXRAY_DEFS_SCLIENT_RC" -ne 0 ]; then
    if ptxray_defs_sclient_map_stderr; then
      ptxray_defs_sclient_scrub
      return 1
    fi
    if [ ! -s "$PTXRAY_DEFS_SCLIENT_RAW" ]; then
      ptxray_defs_sclient_fail 'connect failed'
      return 1
    fi
    ptxray_defs_sclient_fail "TLS transport failed (openssl exit $PTXRAY_DEFS_SCLIENT_RC)"
    return 1
  fi
  dd if="$PTXRAY_DEFS_SCLIENT_RAW" of="$PTXRAY_DEFS_SCLIENT_WIN" bs=16384 count=1 2>/dev/null || {
    ptxray_defs_sclient_fail 'malformed response'
    return 1
  }
  chmod 600 "$PTXRAY_DEFS_SCLIENT_WIN" 2>/dev/null || :
  PTXRAY_DEFS_SCLIENT_AT=$(ptxray_defs_sclient_header_end "$PTXRAY_DEFS_SCLIENT_WIN") || {
    if ptxray_defs_sclient_map_stderr; then
      ptxray_defs_sclient_scrub
      return 1
    fi
    if [ "$PTXRAY_DEFS_SCLIENT_RAW_BYTES" -eq 0 ]; then
      ptxray_defs_sclient_fail 'connect failed'
    else
      ptxray_defs_sclient_fail 'malformed response'
    fi
    return 1
  }
  case "$PTXRAY_DEFS_SCLIENT_AT" in
    ''|*[!0-9]*) ptxray_defs_sclient_fail 'malformed response'; return 1 ;;
  esac
  [ "$PTXRAY_DEFS_SCLIENT_AT" -gt 0 ] || { ptxray_defs_sclient_fail 'malformed response'; return 1; }
  dd if="$PTXRAY_DEFS_SCLIENT_RAW" of="$PTXRAY_DEFS_SCLIENT_HDR" bs="$PTXRAY_DEFS_SCLIENT_AT" count=1 2>/dev/null \
    || { ptxray_defs_sclient_fail 'malformed response'; return 1; }
  dd if="$PTXRAY_DEFS_SCLIENT_RAW" of="$PTXRAY_DEFS_SCLIENT_BODY" bs="$PTXRAY_DEFS_SCLIENT_AT" skip=1 2>/dev/null \
    || { ptxray_defs_sclient_fail 'malformed response'; return 1; }
  chmod 600 "$PTXRAY_DEFS_SCLIENT_HDR" "$PTXRAY_DEFS_SCLIENT_BODY" 2>/dev/null || :
  if ! ptxray_defs_sclient_parse_headers; then
    if ptxray_defs_sclient_map_stderr; then
      ptxray_defs_sclient_scrub
      return 1
    fi
    ptxray_defs_sclient_fail 'malformed response'
    return 1
  fi
  ptxray_defs_sclient_write_meta || { ptxray_defs_sclient_fail 'malformed response'; return 1; }
  if [ "$PTXRAY_DEFS_FETCH_CHUNKED" -eq 1 ]; then
    ptxray_defs_sclient_fail 'unexpected chunked encoding'
    return 1
  fi
  case "$PTXRAY_DEFS_FETCH_STATUS" in
    200) ;;
    403)
      ptxray_defs_sclient_fail 'HTTP 403'
      return 1
      ;;
    3[0-9][0-9])
      ptxray_defs_sclient_fail 'URL moved; update PTxray'
      return 1
      ;;
    *)
      ptxray_defs_sclient_fail "HTTP $PTXRAY_DEFS_FETCH_STATUS"
      return 1
      ;;
  esac
  PTXRAY_DEFS_BODY_BYTES=$(wc -c < "$PTXRAY_DEFS_SCLIENT_BODY" | tr -d ' ')
  case "$PTXRAY_DEFS_BODY_BYTES" in
    ''|*[!0-9]*) ptxray_defs_sclient_fail 'malformed response'; return 1 ;;
  esac
  if [ "$PTXRAY_DEFS_FETCH_CL_SET" -eq 1 ]; then
    case "$PTXRAY_DEFS_FETCH_CONTENT_LENGTH" in
      ??????????*)
        ptxray_defs_sclient_fail 'too large'
        return 1
        ;;
    esac
    if [ "$PTXRAY_DEFS_FETCH_CONTENT_LENGTH" -gt "$PTXRAY_DEFS_FETCH_LIMIT" ]; then
      ptxray_defs_sclient_fail 'too large'
      return 1
    fi
  fi
  if [ "$PTXRAY_DEFS_BODY_BYTES" -gt "$PTXRAY_DEFS_FETCH_LIMIT" ]; then
    ptxray_defs_sclient_fail 'too large'
    return 1
  fi
  if [ "$PTXRAY_DEFS_FETCH_CL_SET" -eq 1 ] \
      && [ "$PTXRAY_DEFS_FETCH_CONTENT_LENGTH" -ne "$PTXRAY_DEFS_BODY_BYTES" ]; then
    ptxray_defs_sclient_fail truncated
    return 1
  fi
  # No Content-Length: the body must at least end on a record boundary
  # (newline, or the close of a JSON or XML document). Format validators
  # still run on it after this.
  if [ "$PTXRAY_DEFS_FETCH_CL_SET" -ne 1 ] \
      && ! ptxray_defs_body_ends_complete "$PTXRAY_DEFS_SCLIENT_BODY"; then
    ptxray_defs_sclient_fail truncated
    return 1
  fi
  if [ "$PTXRAY_DEFS_FETCH_HTML" = reject-html ]; then
    dd if="$PTXRAY_DEFS_SCLIENT_BODY" of="$PTXRAY_DEFS_SCLIENT_PFX" bs=64 count=1 2>/dev/null || :
    chmod 600 "$PTXRAY_DEFS_SCLIENT_PFX" 2>/dev/null || :
    if ptxray_defs_sclient_body_is_html "$PTXRAY_DEFS_SCLIENT_PFX"; then
      ptxray_defs_sclient_fail 'html error page'
      return 1
    fi
  fi
  chmod 600 "$PTXRAY_DEFS_SCLIENT_BODY" || { ptxray_defs_sclient_fail 'malformed response'; return 1; }
  mv -f "$PTXRAY_DEFS_SCLIENT_BODY" "$PTXRAY_DEFS_FETCH_OUT" \
    || { ptxray_defs_sclient_fail 'malformed response'; return 1; }
  PTXRAY_DEFS_SCLIENT_BODY=
  ptxray_defs_sclient_scrub
  return 0
}

# Body ends on a record boundary: after trailing blanks, tabs and CRs the
# body ends in a newline, or in '}', ']' or '>' (close of a JSON or XML
# document). Uses tail/tr only (no od), so platform od spacing cannot change
# the answer. Format validators still run afterwards. Empty is incomplete.
ptxray_defs_body_ends_complete() {
  [ -s "$1" ] || return 1
  PTXRAY_DEFS_NLMARK=$(printf '\001')
  PTXRAY_DEFS_LAST_CH=$(tail -c 256 "$1" 2>/dev/null | tr -d ' \t\r' | tr '\n' '\001' | tail -c 1)
  case "$PTXRAY_DEFS_LAST_CH" in
    "$PTXRAY_DEFS_NLMARK"|'}'|']'|'>') return 0 ;;
  esac
  return 1
}

# Build a private CA bundle for curl from the s_client CA (file or hashed
# directory) so curl never falls back to its compiled-in default bundle.
ptxray_defs_curl_ca_bundle() {
  PTXRAY_DEFS_CURL_CA=$1
  : > "$PTXRAY_DEFS_CURL_CA" || return 1
  chmod 600 "$PTXRAY_DEFS_CURL_CA" 2>/dev/null || :
  case "$PTXRAY_DEFS_SCLIENT_CA_MODE" in
    file) cat "$PTXRAY_DEFS_SCLIENT_CA" > "$PTXRAY_DEFS_CURL_CA" || return 1 ;;
    *)
      for PTXRAY_DEFS_CURL_CERT in "$PTXRAY_DEFS_SCLIENT_CA"/*; do
        [ -f "$PTXRAY_DEFS_CURL_CERT" ] && [ -r "$PTXRAY_DEFS_CURL_CERT" ] || continue
        grep -q 'BEGIN CERTIFICATE' "$PTXRAY_DEFS_CURL_CERT" 2>/dev/null || continue
        cat "$PTXRAY_DEFS_CURL_CERT" >> "$PTXRAY_DEFS_CURL_CA" || return 1
        printf '\n' >> "$PTXRAY_DEFS_CURL_CA" || return 1
      done
      ;;
  esac
  grep -q 'BEGIN CERTIFICATE' "$PTXRAY_DEFS_CURL_CA" 2>/dev/null
}

ptxray_defs_fetch_one() {
  PTXRAY_DEFS_FETCH_URL=$1; PTXRAY_DEFS_FETCH_OUT=$2; PTXRAY_DEFS_FETCH_LIMIT=$3
  PTXRAY_DEFS_FETCH_HTML=${4:-}
  PTXRAY_DEFS_FETCH_REASON=
  PTXRAY_DEFS_FETCH_STATUS=
  PTXRAY_DEFS_FETCH_CONTENT_LENGTH=
  PTXRAY_DEFS_FETCH_LAST_MODIFIED=
  PTXRAY_DEFS_FETCH_CONTENT_TYPE=
  case "$PTXRAY_DEFS_FETCHER" in
    sclient)
      ptxray_defs_fetch_sclient
      return $?
      ;;
  esac
  PTXRAY_DEFS_FETCH_BLOCKS=$(( (PTXRAY_DEFS_FETCH_LIMIT+511)/512 ))
  PTXRAY_DEFS_CURL_CAFILE=
  if [ "$PTXRAY_DEFS_FETCHER" = curl ]; then
    PTXRAY_DEFS_CURL_CAFILE=$(dirname "$PTXRAY_DEFS_FETCH_OUT")/.curl-ca.$$.pem
    ptxray_defs_curl_ca_bundle "$PTXRAY_DEFS_CURL_CAFILE" || {
      rm -f "$PTXRAY_DEFS_CURL_CAFILE"
      PTXRAY_DEFS_FETCH_REASON='certificate not trusted: no usable CA store for curl'
      return 1
    }
  fi
  (
    # POSIX/AIX ksh file-size limits cap chunked and unknown-length bodies while
    # bytes are arriving.  If the platform cannot install the cap, no request is
    # made; post-transfer size checks remain a second boundary.
    ulimit -f "$PTXRAY_DEFS_FETCH_BLOCKS" 2>/dev/null || exit 125
    case "$PTXRAY_DEFS_FETCHER" in
      perl)
        exec "$PTXRAY_DEFS_FETCH_TOOL" -e "$PTXRAY_DEFS_PERL_FETCH" -- \
          "$PTXRAY_DEFS_FETCH_URL" "$PTXRAY_DEFS_FETCH_OUT" "$PTXRAY_DEFS_FETCH_LIMIT" \
          "$PTXRAY_DEFS_USER_AGENT" "$PTXRAY_DEFS_CA_DIR" "$PTXRAY_DEFS_FETCH_CA_FILE" \
          "$PTXRAY_DEFS_ALLOWED_HOSTS" </dev/null
        ;;
      python3)
        exec "$PTXRAY_DEFS_FETCH_TOOL" -I -c "$PTXRAY_DEFS_PYTHON_FETCH" \
          "$PTXRAY_DEFS_FETCH_URL" "$PTXRAY_DEFS_FETCH_OUT" "$PTXRAY_DEFS_FETCH_LIMIT" \
          "$PTXRAY_DEFS_USER_AGENT" "$PTXRAY_DEFS_CA_DIR" "$PTXRAY_DEFS_FETCH_CA_FILE" \
          "$PTXRAY_DEFS_ALLOWED_HOSTS" </dev/null
        ;;
      curl) ;;
      *) exit 1;;
    esac
    exec "$PTXRAY_DEFS_CURL" --disable \
      --fail --silent --show-error \
      --request GET \
      --proto '=https' \
      --tlsv1.2 \
      --connect-timeout 15 \
      --max-time 60 \
      --max-filesize "$PTXRAY_DEFS_FETCH_LIMIT" \
      --max-redirs 0 \
      --proto-redir '=https' \
      --cacert "$PTXRAY_DEFS_CURL_CAFILE" \
      --proxy '' \
      --noproxy '*' \
      --user-agent "$PTXRAY_DEFS_USER_AGENT" \
      --output "$PTXRAY_DEFS_FETCH_OUT" \
      "$PTXRAY_DEFS_FETCH_URL"
  )
  PTXRAY_DEFS_FETCH_ONE_RC=$?
  [ -z "$PTXRAY_DEFS_CURL_CAFILE" ] || rm -f "$PTXRAY_DEFS_CURL_CAFILE"
  return "$PTXRAY_DEFS_FETCH_ONE_RC"
}

# Local unsigned envelope. Checked-at stays usable for PTXRAY_DATA_MAX_AGE_DAYS
# (default 30). Status freshness is a different clock: age_days > 7 is stale,
# and 7 days exactly stays current. FLRT omits a failed model instead of
# applying the 95% whole-source reject, which would throw away a partial list.
# KEY-ID is sha256 and 64 zeros: this host signed nothing.

ptxray_defs_restore_ifs() {
  PTXRAY_DEFS_IFS_NL=$(printf '\n')
  IFS=" ${PTXRAY_DEFS_IFS_NL}	"
}

ptxray_defs_now() {
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ] && [ -n "${PTXRAY_DEFS_TEST_NOW:-}" ]; then
    printf '%s\n' "$PTXRAY_DEFS_TEST_NOW"
    return 0
  fi
  PTXRAY_DEFS_NOW_TRY=$(date -u +%s 2>/dev/null) || PTXRAY_DEFS_NOW_TRY=
  case "$PTXRAY_DEFS_NOW_TRY" in
    [1-9]|[1-9][0-9]*) printf '%s\n' "$PTXRAY_DEFS_NOW_TRY"; return 0 ;;
  esac
  awk 'BEGIN { srand(); print srand() }'
}

ptxray_defs_epoch_iso() {
  printf '%s\n' "$1" | awk '
    function ymd(z, era, doe, yoe, y, doy, mp, d, m) {
      z += 719468
      if (z < 0) {
        era = int((z - 146096) / 146097)
      } else {
        era = int(z / 146097)
      }
      doe = z - era * 146097
      yoe = int((doe - int(doe / 1460) + int(doe / 36524) - int(doe / 146096)) / 365)
      y = yoe + era * 400
      doy = doe - (365 * yoe + int(yoe / 4) - int(yoe / 100))
      mp = int((5 * doy + 2) / 153)
      d = doy - int((153 * mp + 2) / 5) + 1
      if (mp < 10) {
        m = mp + 3
      } else {
        m = mp - 9
      }
      if (m <= 2) {
        y += 1
      }
      return sprintf("%04d-%02d-%02d", y, m, d)
    }
    {
      n = $1 + 0
      if (n < 0) n = 0
      day = int(n / 86400)
      sec = n - day * 86400
      hh = int(sec / 3600)
      rest = sec - hh * 3600
      mm = int(rest / 60)
      ss = rest - mm * 60
      printf "%sT%02d:%02d:%02dZ\n", ymd(day), hh, mm, ss
    }
  '
}

ptxray_defs_epoch_ymd() {
  PTXRAY_DEFS_EPOCH_ISO=$(ptxray_defs_epoch_iso "$1") || return 1
  printf '%s\n' "${PTXRAY_DEFS_EPOCH_ISO%%T*}"
}

ptxray_defs_load_max_age() {
  PTXRAY_DEFS_DATA_MAX_AGE=${PTXRAY_DATA_MAX_AGE_DAYS:-30}
  case "$PTXRAY_DEFS_DATA_MAX_AGE" in
    0|[1-9]|[1-9][0-9]|[1-9][0-9][0-9]) ;;
    *) PTXRAY_DEFS_DATA_MAX_AGE=30 ;;
  esac
  # The stale window can be shortened, never extended past 30 days.
  if [ "$PTXRAY_DEFS_DATA_MAX_AGE" -gt 30 ]; then
    PTXRAY_DEFS_DATA_MAX_AGE=30
  fi
}

ptxray_defs_age_days() {
  case "$1" in
    ''|*[!0-9]*) printf '\n'; return 1 ;;
  esac
  if [ "$1" -gt "$PTXRAY_DEFS_RUN_NOW" ]; then
    printf '0\n'
    return 0
  fi
  printf '%s\n' $(( (PTXRAY_DEFS_RUN_NOW - $1) / 86400 ))
}

ptxray_defs_within_24h() {
  case "$1" in
    ''|*[!0-9]*) return 1 ;;
  esac
  [ "$1" -le "$PTXRAY_DEFS_RUN_NOW" ] || return 1
  [ $((PTXRAY_DEFS_RUN_NOW - $1)) -lt 86400 ]
}

ptxray_defs_platform() {
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -eq 1 ]; then
    case "${PTXRAY_DEFS_TEST_PLATFORM:-}" in
      aix|ibmi) printf '%s\n' "$PTXRAY_DEFS_TEST_PLATFORM"; return 0 ;;
      '') ;;
      *) ptxray_defs_error 'test platform is invalid'; return 1 ;;
    esac
  fi
  PTXRAY_DEFS_UNAME_S=$(uname -s 2>/dev/null) || PTXRAY_DEFS_UNAME_S=
  case "$PTXRAY_DEFS_UNAME_S" in
    AIX) printf 'aix\n'; return 0 ;;
    OS400) printf 'ibmi\n'; return 0 ;;
  esac
  ptxray_defs_error 'definitions platform is not AIX or IBM i'
  return 1
}

ptxray_defs_source_url() {
  case "$1" in
    cisa-kev) printf '%s\n' "$PTXRAY_DEFS_URL_KEV" ;;
    ibm-apar-csv) printf '%s\n' "$PTXRAY_DEFS_URL_APAR" ;;
    ibmi-psp-group-levels) printf '%s\n' "$PTXRAY_DEFS_URL_PSP" ;;
    ibm-flrt-firmware)
      printf '%s/customercare/flrt/report?format=json&plat=power&ucode=ptxray\n' \
        "$PTXRAY_DEFS_URL_FLRT"
      ;;
    *) return 1 ;;
  esac
}

ptxray_defs_source_cap() {
  case "$1" in
    cisa-kev) printf '%s\n' "$PTXRAY_DEFS_CAP_KEV" ;;
    ibm-apar-csv) printf '%s\n' "$PTXRAY_DEFS_CAP_APAR" ;;
    ibmi-psp-group-levels) printf '%s\n' "$PTXRAY_DEFS_CAP_PSP" ;;
    ibm-flrt-firmware) printf '%s\n' "$PTXRAY_DEFS_CAP_FLRT" ;;
    *) return 1 ;;
  esac
}

ptxray_defs_snapshot_name() {
  case "$1" in
    cisa-kev) printf 'cisa-kev.csv\n' ;;
    ibm-apar-csv) printf 'ibm-apar-csv.csv\n' ;;
    ibmi-psp-group-levels) printf 'ibmi-psp-group-levels.tsv\n' ;;
    ibm-flrt-firmware) printf 'ibm-flrt-firmware.tsv\n' ;;
    *) return 1 ;;
  esac
}

ptxray_defs_one_line() {
  printf '%s\n' "$1" | awk '
    {
      gsub(/\t/, " ")
      gsub(/\|/, " ")
      gsub(/\r/, " ")
      printf "%s", $0
    }
    END { printf "\n" }
  '
}

ptxray_defs_ensure_dir() {
  if [ -L "$1" ]; then
    return 1
  fi
  if [ ! -e "$1" ]; then
    mkdir -m 700 "$1" || return 1
  fi
  if [ ! -d "$1" ]; then
    return 1
  fi
  chmod 700 "$1" || return 1
  ptxray_defs_cache_dir_identity "$1" >/dev/null
}

ptxray_defs_install_600() {
  PTXRAY_DEFS_INS_SRC=$1
  PTXRAY_DEFS_INS_DST=$2
  [ -f "$PTXRAY_DEFS_INS_SRC" ] && [ ! -L "$PTXRAY_DEFS_INS_SRC" ] || return 1
  [ ! -L "$PTXRAY_DEFS_INS_DST" ] && [ ! -d "$PTXRAY_DEFS_INS_DST" ] || return 1
  PTXRAY_DEFS_INS_DIR=$(dirname "$PTXRAY_DEFS_INS_DST")
  PTXRAY_DEFS_INS_TMP=$PTXRAY_DEFS_INS_DIR/.new.$$
  rm -f "$PTXRAY_DEFS_INS_TMP"
  cat "$PTXRAY_DEFS_INS_SRC" > "$PTXRAY_DEFS_INS_TMP" || {
    rm -f "$PTXRAY_DEFS_INS_TMP"
    return 1
  }
  chmod 600 "$PTXRAY_DEFS_INS_TMP" || {
    rm -f "$PTXRAY_DEFS_INS_TMP"
    return 1
  }
  mv -f "$PTXRAY_DEFS_INS_TMP" "$PTXRAY_DEFS_INS_DST" || {
    rm -f "$PTXRAY_DEFS_INS_TMP"
    return 1
  }
  ptxray_defs_cache_file_identity "$PTXRAY_DEFS_INS_DST" >/dev/null
}

ptxray_defs_meta_field() {
  awk -F'|' -v n="$2" 'NR == 1 { print $n; exit }' "$1"
}

ptxray_defs_valid_generation_name() {
  printf '%s\n' "$1" | awk -F- '
    function hex64(s, i, c) {
      if (length("" s) != 64) return 0
      for (i = 1; i <= 64; i++) {
        c = substr(s, i, 1)
        if (c !~ /[0-9a-f]/) return 0
      }
      return 1
    }
    NF == 3 && $1 == "g" && $2 ~ /^[1-9][0-9]*$/ && length("" $2) <= 18 && hex64($3) { ok = 1 }
    END { exit ok ? 0 : 1 }
  '
}

ptxray_defs_cache_payload_body() {
  PTXRAY_DEFS_OK_ID=$1
  PTXRAY_DEFS_OK_DIR=$PTXRAY_DEFS_CACHE/$PTXRAY_DEFS_OK_ID
  PTXRAY_DEFS_OK_CUR=$PTXRAY_DEFS_OK_DIR/current
  PTXRAY_DEFS_OK_META=$PTXRAY_DEFS_OK_DIR/meta
  ptxray_defs_cache_file_identity "$PTXRAY_DEFS_OK_CUR" >/dev/null || return 1
  ptxray_defs_cache_file_identity "$PTXRAY_DEFS_OK_META" >/dev/null || return 1
  PTXRAY_DEFS_OK_CHECKED=$(ptxray_defs_meta_field "$PTXRAY_DEFS_OK_META" 1)
  PTXRAY_DEFS_OK_ASOF=$(ptxray_defs_meta_field "$PTXRAY_DEFS_OK_META" 2)
  PTXRAY_DEFS_OK_VERSION=$(ptxray_defs_meta_field "$PTXRAY_DEFS_OK_META" 3)
  PTXRAY_DEFS_OK_SHA=$(ptxray_defs_meta_field "$PTXRAY_DEFS_OK_META" 4)
  PTXRAY_DEFS_OK_BYTES=$(ptxray_defs_meta_field "$PTXRAY_DEFS_OK_META" 5)
  PTXRAY_DEFS_OK_ROWS=$(ptxray_defs_meta_field "$PTXRAY_DEFS_OK_META" 6)
  case "$PTXRAY_DEFS_OK_CHECKED" in
    ''|*[!0-9]*) return 1 ;;
  esac
  case "$PTXRAY_DEFS_OK_BYTES" in
    ''|*[!0-9]*) return 1 ;;
  esac
  case "$PTXRAY_DEFS_OK_ROWS" in
    ''|*[!0-9]*) return 1 ;;
  esac
  printf '%s\n' "$PTXRAY_DEFS_OK_SHA" | awk '
    length("" $0) == 64 && $0 ~ /^[0-9a-f][0-9a-f]*$/ { ok = 1 }
    END { exit ok ? 0 : 1 }
  ' || return 1
  [ "$(ptxray_defs_sha256 "$PTXRAY_DEFS_OK_CUR")" = "$PTXRAY_DEFS_OK_SHA" ] || return 1
  PTXRAY_DEFS_OK_SIZE=$(wc -c < "$PTXRAY_DEFS_OK_CUR" | tr -d ' ')
  [ "$PTXRAY_DEFS_OK_SIZE" = "$PTXRAY_DEFS_OK_BYTES" ] || return 1
  case "$PTXRAY_DEFS_OK_ID" in
    cisa-kev)
      ptxray_defs_validate_kev "$PTXRAY_DEFS_OK_CUR" "$PTXRAY_DEFS_WORK/reval-cves" || return 1
      ;;
    ibm-apar-csv)
      ptxray_defs_validate_apar "$PTXRAY_DEFS_OK_CUR" > "$PTXRAY_DEFS_WORK/reval-apar" || return 1
      ;;
    ibmi-psp-group-levels)
      ptxray_defs_cache_file_identity "$PTXRAY_DEFS_OK_DIR/raw" >/dev/null || return 1
      ptxray_defs_psp_to_tsv "$PTXRAY_DEFS_OK_DIR/raw" "$PTXRAY_DEFS_WORK/reval-psp.tsv" || return 1
      cmp -s "$PTXRAY_DEFS_WORK/reval-psp.tsv" "$PTXRAY_DEFS_OK_CUR" || return 1
      ;;
    ibm-flrt-firmware)
      [ -d "$PTXRAY_DEFS_OK_DIR/models" ] && [ ! -L "$PTXRAY_DEFS_OK_DIR/models" ] || return 1
      ptxray_defs_flrt_assemble "$PTXRAY_DEFS_OK_DIR/models" \
        "$PTXRAY_DEFS_WORK/reval-flrt.tsv" "$PTXRAY_DEFS_OK_VERSION" || return 1
      cmp -s "$PTXRAY_DEFS_WORK/reval-flrt.tsv" "$PTXRAY_DEFS_OK_CUR" || return 1
      ;;
    *) return 1 ;;
  esac
  [ "$PTXRAY_DEFS_VALIDATE_VERSION" = "$PTXRAY_DEFS_OK_VERSION" ] || return 1
  [ "$PTXRAY_DEFS_VALIDATE_ASOF" = "$PTXRAY_DEFS_OK_ASOF" ] || return 1
  [ "$PTXRAY_DEFS_VALIDATE_ROWS" = "$PTXRAY_DEFS_OK_ROWS" ] || return 1
  PTXRAY_DEFS_HIT_CHECKED=$PTXRAY_DEFS_OK_CHECKED
  PTXRAY_DEFS_HIT_ASOF=$PTXRAY_DEFS_OK_ASOF
  PTXRAY_DEFS_HIT_VERSION=$PTXRAY_DEFS_OK_VERSION
  PTXRAY_DEFS_HIT_SHA=$PTXRAY_DEFS_OK_SHA
  PTXRAY_DEFS_HIT_BYTES=$PTXRAY_DEFS_OK_BYTES
  PTXRAY_DEFS_HIT_ROWS=$PTXRAY_DEFS_OK_ROWS
  return 0
}

ptxray_defs_cache_payload_ok() {
  ptxray_defs_cache_payload_body "$1"
  PTXRAY_DEFS_OK_RC=$?
  ptxray_defs_restore_ifs
  return "$PTXRAY_DEFS_OK_RC"
}

ptxray_defs_rec_open() {
  PTXRAY_DEFS_REC=$PTXRAY_DEFS_WORK/rec/$1
  [ -d "$PTXRAY_DEFS_WORK/rec" ] || mkdir -m 700 "$PTXRAY_DEFS_WORK/rec" || return 1
  [ -d "$PTXRAY_DEFS_REC" ] || mkdir -m 700 "$PTXRAY_DEFS_REC" || return 1
}

ptxray_defs_rec_set() {
  printf '%s\n' "$2" > "$PTXRAY_DEFS_REC/$1"
}

ptxray_defs_rec_get() {
  PTXRAY_DEFS_REC_FILE=$PTXRAY_DEFS_WORK/rec/$1/$2
  if [ -f "$PTXRAY_DEFS_REC_FILE" ] && [ ! -L "$PTXRAY_DEFS_REC_FILE" ]; then
    awk 'NR == 1 { print; exit }' "$PTXRAY_DEFS_REC_FILE"
  fi
}

ptxray_defs_fill_hit() {
  ptxray_defs_rec_set checked_at "$PTXRAY_DEFS_HIT_CHECKED"
  ptxray_defs_rec_set age_days "$(ptxray_defs_age_days "$PTXRAY_DEFS_HIT_CHECKED")"
  ptxray_defs_rec_set as_of "$PTXRAY_DEFS_HIT_ASOF"
  ptxray_defs_rec_set version "$PTXRAY_DEFS_HIT_VERSION"
  ptxray_defs_rec_set sha256 "$PTXRAY_DEFS_HIT_SHA"
  ptxray_defs_rec_set bytes "$PTXRAY_DEFS_HIT_BYTES"
  ptxray_defs_rec_set rows "$PTXRAY_DEFS_HIT_ROWS"
}

ptxray_defs_warn_source() {
  PTXRAY_DEFS_WARN_ID=$1
  PTXRAY_DEFS_WARN_KIND=$2
  PTXRAY_DEFS_WARN_REASON=$(ptxray_defs_one_line "$3")
  PTXRAY_DEFS_WARN_CHECKED=$4
  PTXRAY_DEFS_WARN_ASOF=$5
  PTXRAY_DEFS_WARN_AGE=$6
  case "$PTXRAY_DEFS_WARN_ID" in
    cisa-kev)
      PTXRAY_DEFS_WARN_NOUN='CISA KEV list'
      PTXRAY_DEFS_WARN_HOST='www.cisa.gov'
      PTXRAY_DEFS_WARN_DATA='CISA data'
      PTXRAY_DEFS_WARN_IMPACT='Known-exploited flags in this report may be out of date. Re-run when the network is available.'
      PTXRAY_DEFS_WARN_ABSENT='Known-exploited flags will NOT be assessed. This is not a clean result.'
      ;;
    ibm-apar-csv)
      PTXRAY_DEFS_WARN_NOUN='IBM APAR feed'
      PTXRAY_DEFS_WARN_HOST='esupport.ibm.com'
      PTXRAY_DEFS_WARN_DATA='IBM data'
      PTXRAY_DEFS_WARN_IMPACT='The AIX vulnerability exposure scan may be out of date. Re-run when the network is available.'
      PTXRAY_DEFS_WARN_ABSENT='The AIX vulnerability exposure scan will NOT be assessed. This is not a clean result.'
      ;;
    ibmi-psp-group-levels)
      PTXRAY_DEFS_WARN_NOUN='IBM i PSP group levels'
      PTXRAY_DEFS_WARN_HOST='public.dhe.ibm.com'
      PTXRAY_DEFS_WARN_DATA='IBM data'
      PTXRAY_DEFS_WARN_IMPACT='IBM i PTF group currency in this report may be out of date. Re-run when the network is available.'
      PTXRAY_DEFS_WARN_ABSENT='IBM i PTF group currency will NOT be assessed. This is not a clean result.'
      ;;
    ibm-flrt-firmware)
      PTXRAY_DEFS_WARN_NOUN='IBM FLRT firmware list'
      PTXRAY_DEFS_WARN_HOST='esupport.ibm.com'
      PTXRAY_DEFS_WARN_DATA='IBM data'
      PTXRAY_DEFS_WARN_IMPACT='IBM i firmware currency in this report may be out of date. Re-run when the network is available.'
      PTXRAY_DEFS_WARN_ABSENT='IBM i firmware currency will NOT be assessed. This is not a clean result.'
      ;;
    *) return 0 ;;
  esac
  [ -n "$PTXRAY_DEFS_WARN_ASOF" ] || PTXRAY_DEFS_WARN_ASOF=unknown
  case "$PTXRAY_DEFS_WARN_KIND" in
    use)
      PTXRAY_DEFS_WARN_YMD=$(ptxray_defs_epoch_ymd "$PTXRAY_DEFS_WARN_CHECKED") || PTXRAY_DEFS_WARN_YMD=unknown
      printf 'ptxray: WARNING: could not download %s from %s (%s).\n' \
        "$PTXRAY_DEFS_WARN_NOUN" "$PTXRAY_DEFS_WARN_HOST" "$PTXRAY_DEFS_WARN_REASON" >&2
      printf 'ptxray: Using the copy this host downloaded on %s (%s days old; %s dated %s).\n' \
        "$PTXRAY_DEFS_WARN_YMD" "$PTXRAY_DEFS_WARN_AGE" "$PTXRAY_DEFS_WARN_DATA" \
        "$PTXRAY_DEFS_WARN_ASOF" >&2
      printf 'ptxray: %s\n' "$PTXRAY_DEFS_WARN_IMPACT" >&2
      ;;
    none)
      if [ "$PTXRAY_DEFS_WARN_REASON" = offline ]; then
        printf 'ptxray: WARNING: %s NOT available (offline) and this host has no earlier copy.\n' \
          "$PTXRAY_DEFS_WARN_NOUN" >&2
      else
        printf 'ptxray: WARNING: %s NOT available (%s: %s) and this host has no earlier copy.\n' \
          "$PTXRAY_DEFS_WARN_NOUN" "$PTXRAY_DEFS_WARN_HOST" "$PTXRAY_DEFS_WARN_REASON" >&2
      fi
      printf 'ptxray: %s\n' "$PTXRAY_DEFS_WARN_ABSENT" >&2
      ;;
    stale)
      printf 'ptxray: WARNING: %s NOT available (%s: %s) and the copy on this host is older than %s days.\n' \
        "$PTXRAY_DEFS_WARN_NOUN" "$PTXRAY_DEFS_WARN_HOST" "$PTXRAY_DEFS_WARN_REASON" \
        "$PTXRAY_DEFS_DATA_MAX_AGE" >&2
      printf 'ptxray: %s\n' "$PTXRAY_DEFS_WARN_ABSENT" >&2
      ;;
  esac
}

ptxray_defs_note_url() {
  PTXRAY_DEFS_NOTE_URL=$(ptxray_defs_source_url "$1") || PTXRAY_DEFS_NOTE_URL=
  ptxray_defs_rec_set url "$PTXRAY_DEFS_NOTE_URL"
}

ptxray_defs_meta_checked() {
  PTXRAY_DEFS_META_PATH=$PTXRAY_DEFS_CACHE/$1/meta
  ptxray_defs_cache_file_identity "$PTXRAY_DEFS_META_PATH" >/dev/null || return 1
  PTXRAY_DEFS_META_CHECKED=$(ptxray_defs_meta_field "$PTXRAY_DEFS_META_PATH" 1)
  case "$PTXRAY_DEFS_META_CHECKED" in
    ''|*[!0-9]*) return 1 ;;
  esac
  printf '%s\n' "$PTXRAY_DEFS_META_CHECKED"
}

ptxray_defs_keep_cache() {
  PTXRAY_DEFS_KEEP_ID=$1
  PTXRAY_DEFS_KEEP_STATE=$2
  PTXRAY_DEFS_KEEP_REASON=$3
  PTXRAY_DEFS_KEEP_WARN=$4
  if ptxray_defs_cache_payload_ok "$PTXRAY_DEFS_KEEP_ID"; then
    PTXRAY_DEFS_KEEP_AGE=$(ptxray_defs_age_days "$PTXRAY_DEFS_HIT_CHECKED") || PTXRAY_DEFS_KEEP_AGE=0
    if [ "$PTXRAY_DEFS_KEEP_AGE" -le "$PTXRAY_DEFS_DATA_MAX_AGE" ]; then
      ptxray_defs_rec_set state "$PTXRAY_DEFS_KEEP_STATE"
      ptxray_defs_rec_set origin cache
      ptxray_defs_rec_set reason "$PTXRAY_DEFS_KEEP_REASON"
      ptxray_defs_rec_set usable 1
      ptxray_defs_fill_hit
      if [ "$PTXRAY_DEFS_KEEP_WARN" -eq 1 ]; then
        ptxray_defs_warn_source "$PTXRAY_DEFS_KEEP_ID" use "$PTXRAY_DEFS_KEEP_REASON" \
          "$PTXRAY_DEFS_HIT_CHECKED" "$PTXRAY_DEFS_HIT_ASOF" "$PTXRAY_DEFS_KEEP_AGE"
      fi
      return 0
    fi
    ptxray_defs_rec_set state stale
    ptxray_defs_rec_set origin none
    ptxray_defs_rec_set reason "$PTXRAY_DEFS_KEEP_REASON"
    ptxray_defs_rec_set usable 0
    ptxray_defs_fill_hit
    ptxray_defs_warn_source "$PTXRAY_DEFS_KEEP_ID" stale "$PTXRAY_DEFS_KEEP_REASON" \
      "$PTXRAY_DEFS_HIT_CHECKED" "$PTXRAY_DEFS_HIT_ASOF" "$PTXRAY_DEFS_KEEP_AGE"
    return 0
  fi
  PTXRAY_DEFS_KEEP_OLD=$(ptxray_defs_meta_checked "$PTXRAY_DEFS_KEEP_ID") || PTXRAY_DEFS_KEEP_OLD=
  if [ -n "$PTXRAY_DEFS_KEEP_OLD" ]; then
    PTXRAY_DEFS_KEEP_AGE=$(ptxray_defs_age_days "$PTXRAY_DEFS_KEEP_OLD") || PTXRAY_DEFS_KEEP_AGE=0
    if [ "$PTXRAY_DEFS_KEEP_AGE" -gt "$PTXRAY_DEFS_DATA_MAX_AGE" ]; then
      ptxray_defs_rec_set state stale
      ptxray_defs_rec_set origin none
      ptxray_defs_rec_set reason "$PTXRAY_DEFS_KEEP_REASON"
      ptxray_defs_rec_set usable 0
      ptxray_defs_rec_set checked_at "$PTXRAY_DEFS_KEEP_OLD"
      ptxray_defs_rec_set age_days "$PTXRAY_DEFS_KEEP_AGE"
      ptxray_defs_warn_source "$PTXRAY_DEFS_KEEP_ID" stale "$PTXRAY_DEFS_KEEP_REASON" \
        "$PTXRAY_DEFS_KEEP_OLD" unknown "$PTXRAY_DEFS_KEEP_AGE"
      return 0
    fi
  fi
  ptxray_defs_rec_set state unavailable
  ptxray_defs_rec_set origin none
  ptxray_defs_rec_set reason "$PTXRAY_DEFS_KEEP_REASON"
  ptxray_defs_rec_set usable 0
  ptxray_defs_warn_source "$PTXRAY_DEFS_KEEP_ID" none "$PTXRAY_DEFS_KEEP_REASON" \
    0 unknown 0
  return 0
}

ptxray_defs_asof_worse() {
  [ -n "$1" ] || return 1
  [ -n "$2" ] || return 0
  [ "$2" = "$1" ] && return 1
  [ "$(printf '%s\n%s\n' "$2" "$1" | LC_ALL=C sort | head -n 1)" = "$2" ]
}

ptxray_defs_rows_worse() {
  case "$1" in
    ''|*[!0-9]*) return 0 ;;
  esac
  case "$2" in
    ''|*[!0-9]*) return 0 ;;
  esac
  [ "$1" -gt 0 ] || return 1
  [ $(($2 * 100)) -lt $(($1 * 95)) ]
}

ptxray_defs_publish_payload() {
  PTXRAY_DEFS_PUB_ID=$1
  PTXRAY_DEFS_PUB_FILE=$2
  PTXRAY_DEFS_PUB_CHECKED=$3
  PTXRAY_DEFS_PUB_PREV=$4
  PTXRAY_DEFS_PUB_RAW=$5
  PTXRAY_DEFS_PUB_DIR=$PTXRAY_DEFS_CACHE/$PTXRAY_DEFS_PUB_ID
  ptxray_defs_ensure_dir "$PTXRAY_DEFS_PUB_DIR" || return 1
  if [ "$PTXRAY_DEFS_PUB_PREV" -eq 1 ]; then
    ptxray_defs_install_600 "$PTXRAY_DEFS_PUB_DIR/current" \
      "$PTXRAY_DEFS_PUB_DIR/previous" || return 1
  fi
  ptxray_defs_install_600 "$PTXRAY_DEFS_PUB_FILE" \
    "$PTXRAY_DEFS_PUB_DIR/current" || return 1
  if [ -n "$PTXRAY_DEFS_PUB_RAW" ]; then
    ptxray_defs_install_600 "$PTXRAY_DEFS_PUB_RAW" \
      "$PTXRAY_DEFS_PUB_DIR/raw" || return 1
  fi
  PTXRAY_DEFS_PUB_SHA=$(ptxray_defs_sha256 "$PTXRAY_DEFS_PUB_DIR/current") || return 1
  PTXRAY_DEFS_PUB_BYTES=$(wc -c < "$PTXRAY_DEFS_PUB_DIR/current" | tr -d ' ')
  case "$PTXRAY_DEFS_PUB_VER" in
    '') PTXRAY_DEFS_PUB_VER=none ;;
  esac
  printf '%s|%s|%s|%s|%s|%s\n' \
    "$PTXRAY_DEFS_PUB_CHECKED" "$PTXRAY_DEFS_PUB_ASOF" "$PTXRAY_DEFS_PUB_VER" \
    "$PTXRAY_DEFS_PUB_SHA" "$PTXRAY_DEFS_PUB_BYTES" "$PTXRAY_DEFS_PUB_ROWS" \
    > "$PTXRAY_DEFS_WORK/new-meta" || return 1
  chmod 600 "$PTXRAY_DEFS_WORK/new-meta" || return 1
  ptxray_defs_install_600 "$PTXRAY_DEFS_WORK/new-meta" \
    "$PTXRAY_DEFS_PUB_DIR/meta" || return 1
  PTXRAY_DEFS_HIT_CHECKED=$PTXRAY_DEFS_PUB_CHECKED
  PTXRAY_DEFS_HIT_ASOF=$PTXRAY_DEFS_PUB_ASOF
  PTXRAY_DEFS_HIT_VERSION=$PTXRAY_DEFS_PUB_VER
  PTXRAY_DEFS_HIT_SHA=$PTXRAY_DEFS_PUB_SHA
  PTXRAY_DEFS_HIT_BYTES=$PTXRAY_DEFS_PUB_BYTES
  PTXRAY_DEFS_HIT_ROWS=$PTXRAY_DEFS_PUB_ROWS
  return 0
}

ptxray_defs_remember_new() {
  PTXRAY_DEFS_NEW_VERSION=$PTXRAY_DEFS_VALIDATE_VERSION
  PTXRAY_DEFS_NEW_ASOF=$PTXRAY_DEFS_VALIDATE_ASOF
  PTXRAY_DEFS_NEW_ROWS=$PTXRAY_DEFS_VALIDATE_ROWS
  case "$PTXRAY_DEFS_NEW_VERSION" in
    ''|*[!A-Za-z0-9._-]*) PTXRAY_DEFS_NEW_VERSION=none ;;
  esac
}

ptxray_defs_accept_new() {
  PTXRAY_DEFS_ACC_ID=$1
  PTXRAY_DEFS_ACC_FILE=$2
  PTXRAY_DEFS_ACC_RAW=$3
  PTXRAY_DEFS_ACC_PREV=0
  if ptxray_defs_cache_payload_ok "$PTXRAY_DEFS_ACC_ID"; then
    PTXRAY_DEFS_ACC_WHY=
    if ptxray_defs_rows_worse "$PTXRAY_DEFS_HIT_ROWS" "$PTXRAY_DEFS_NEW_ROWS"; then
      PTXRAY_DEFS_ACC_WHY='row count'
    elif ptxray_defs_asof_worse "$PTXRAY_DEFS_HIT_ASOF" "$PTXRAY_DEFS_NEW_ASOF"; then
      PTXRAY_DEFS_ACC_WHY='as-of earlier'
    fi
    if [ -n "$PTXRAY_DEFS_ACC_WHY" ]; then
      ptxray_defs_keep_cache "$PTXRAY_DEFS_ACC_ID" rejected "$PTXRAY_DEFS_ACC_WHY" 1
      return 0
    fi
    PTXRAY_DEFS_ACC_PREV=1
  fi
  PTXRAY_DEFS_PUB_VER=$PTXRAY_DEFS_NEW_VERSION
  PTXRAY_DEFS_PUB_ASOF=$PTXRAY_DEFS_NEW_ASOF
  PTXRAY_DEFS_PUB_ROWS=$PTXRAY_DEFS_NEW_ROWS
  if ! ptxray_defs_publish_payload "$PTXRAY_DEFS_ACC_ID" "$PTXRAY_DEFS_ACC_FILE" \
      "$PTXRAY_DEFS_RUN_NOW" "$PTXRAY_DEFS_ACC_PREV" "$PTXRAY_DEFS_ACC_RAW"; then
    ptxray_defs_keep_cache "$PTXRAY_DEFS_ACC_ID" unavailable 'cache write failed' 1
    return 0
  fi
  if [ "$PTXRAY_DEFS_ACC_ID" = cisa-kev ]; then
    ptxray_defs_install_600 "$PTXRAY_DEFS_WORK/new-cves" \
      "$PTXRAY_DEFS_CACHE/cisa-kev-cves.txt" || return 1
  fi
  ptxray_defs_rec_set state ok
  ptxray_defs_rec_set origin direct
  ptxray_defs_rec_set reason ''
  ptxray_defs_rec_set usable 1
  ptxray_defs_fill_hit
  PTXRAY_DEFS_RUN_DIRECT=1
  return 0
}

ptxray_defs_reject_new() {
  PTXRAY_DEFS_REJ_WHY=$(ptxray_defs_one_line "${PTXRAY_DEFS_VALIDATE_REASON:-malformed}")
  [ -n "$PTXRAY_DEFS_REJ_WHY" ] || PTXRAY_DEFS_REJ_WHY=malformed
  ptxray_defs_keep_cache "$1" rejected "$PTXRAY_DEFS_REJ_WHY" 1
}

ptxray_defs_fetch_simple() {
  PTXRAY_DEFS_SIM_ID=$1
  ptxray_defs_rec_open "$PTXRAY_DEFS_SIM_ID" || return 1
  ptxray_defs_note_url "$PTXRAY_DEFS_SIM_ID"
  if ptxray_defs_cache_payload_ok "$PTXRAY_DEFS_SIM_ID" \
      && ptxray_defs_within_24h "$PTXRAY_DEFS_HIT_CHECKED"; then
    ptxray_defs_rec_set state cache
    ptxray_defs_rec_set origin cache
    ptxray_defs_rec_set reason ''
    ptxray_defs_rec_set usable 1
    ptxray_defs_fill_hit
    if [ "$PTXRAY_DEFS_SIM_ID" = cisa-kev ]; then
      ptxray_defs_install_600 "$PTXRAY_DEFS_WORK/reval-cves" \
        "$PTXRAY_DEFS_CACHE/cisa-kev-cves.txt" || return 1
    fi
    return 0
  fi
  if [ "$PTXRAY_DEFS_RUN_OFFLINE" -eq 1 ]; then
    if ptxray_defs_cache_payload_ok "$PTXRAY_DEFS_SIM_ID"; then
      PTXRAY_DEFS_OFF_AGE=$(ptxray_defs_age_days "$PTXRAY_DEFS_HIT_CHECKED") || PTXRAY_DEFS_OFF_AGE=999
      if [ "$PTXRAY_DEFS_OFF_AGE" -le "$PTXRAY_DEFS_DATA_MAX_AGE" ]; then
        ptxray_defs_rec_set state cache
        ptxray_defs_rec_set origin cache
        ptxray_defs_rec_set reason ''
        ptxray_defs_rec_set usable 1
        ptxray_defs_fill_hit
        if [ "$PTXRAY_DEFS_SIM_ID" = cisa-kev ]; then
          ptxray_defs_install_600 "$PTXRAY_DEFS_WORK/reval-cves" \
            "$PTXRAY_DEFS_CACHE/cisa-kev-cves.txt" || return 1
        fi
        return 0
      fi
    fi
    ptxray_defs_keep_cache "$PTXRAY_DEFS_SIM_ID" cache offline 1
    return 0
  fi
  if [ -z "$PTXRAY_DEFS_FETCHER" ]; then
    ptxray_defs_keep_cache "$PTXRAY_DEFS_SIM_ID" cache 'no HTTPS transport' 1
    return 0
  fi
  PTXRAY_DEFS_SIM_URL=$(ptxray_defs_source_url "$PTXRAY_DEFS_SIM_ID") || return 1
  PTXRAY_DEFS_SIM_CAP=$(ptxray_defs_source_cap "$PTXRAY_DEFS_SIM_ID") || return 1
  if ! ptxray_defs_fetch_one "$PTXRAY_DEFS_SIM_URL" \
      "$PTXRAY_DEFS_WORK/download" "$PTXRAY_DEFS_SIM_CAP" reject-html; then
    PTXRAY_DEFS_SIM_WHY=${PTXRAY_DEFS_FETCH_REASON:-connect failed}
    ptxray_defs_keep_cache "$PTXRAY_DEFS_SIM_ID" cache "$PTXRAY_DEFS_SIM_WHY" 1
    return 0
  fi
  case "$PTXRAY_DEFS_SIM_ID" in
    cisa-kev)
      if ! ptxray_defs_validate_kev "$PTXRAY_DEFS_WORK/download" \
          "$PTXRAY_DEFS_WORK/new-cves"; then
        ptxray_defs_reject_new "$PTXRAY_DEFS_SIM_ID"
        return 0
      fi
      PTXRAY_DEFS_SIM_PAYLOAD=$PTXRAY_DEFS_WORK/download
      PTXRAY_DEFS_SIM_RAW=
      ;;
    ibm-apar-csv)
      if ! ptxray_defs_validate_apar "$PTXRAY_DEFS_WORK/download" \
          > "$PTXRAY_DEFS_WORK/apar-stdout"; then
        ptxray_defs_reject_new "$PTXRAY_DEFS_SIM_ID"
        return 0
      fi
      PTXRAY_DEFS_SIM_PAYLOAD=$PTXRAY_DEFS_WORK/download
      PTXRAY_DEFS_SIM_RAW=
      ;;
    ibmi-psp-group-levels)
      if ! ptxray_defs_psp_to_tsv "$PTXRAY_DEFS_WORK/download" \
          "$PTXRAY_DEFS_WORK/psp.tsv"; then
        ptxray_defs_reject_new "$PTXRAY_DEFS_SIM_ID"
        return 0
      fi
      PTXRAY_DEFS_SIM_PAYLOAD=$PTXRAY_DEFS_WORK/psp.tsv
      PTXRAY_DEFS_SIM_RAW=$PTXRAY_DEFS_WORK/download
      ;;
    *) return 1 ;;
  esac
  ptxray_defs_remember_new
  ptxray_defs_accept_new "$PTXRAY_DEFS_SIM_ID" "$PTXRAY_DEFS_SIM_PAYLOAD" \
    "$PTXRAY_DEFS_SIM_RAW"
}

ptxray_defs_flrt_have_row() {
  awk -F '	' -v mtm="$1" '
    $1 == mtm { found = 1 }
    END { exit found ? 0 : 1 }
  ' "$2"
}

ptxray_defs_flrt_sync_models() {
  PTXRAY_DEFS_FLRT_MODELS=$PTXRAY_DEFS_CACHE/ibm-flrt-firmware/models
  ptxray_defs_ensure_dir "$PTXRAY_DEFS_FLRT_MODELS" || return 1
  for PTXRAY_DEFS_FLRT_OLD in "$PTXRAY_DEFS_FLRT_MODELS"/*.json; do
    [ -f "$PTXRAY_DEFS_FLRT_OLD" ] && [ ! -L "$PTXRAY_DEFS_FLRT_OLD" ] || continue
    PTXRAY_DEFS_FLRT_BASE=$(basename "$PTXRAY_DEFS_FLRT_OLD")
    if [ ! -f "$PTXRAY_DEFS_WORK/flrt-in/$PTXRAY_DEFS_FLRT_BASE" ]; then
      rm -f "$PTXRAY_DEFS_FLRT_OLD"
    fi
  done
  for PTXRAY_DEFS_FLRT_NEW in "$PTXRAY_DEFS_WORK/flrt-in"/*.json; do
    [ -f "$PTXRAY_DEFS_FLRT_NEW" ] && [ ! -L "$PTXRAY_DEFS_FLRT_NEW" ] || continue
    PTXRAY_DEFS_FLRT_BASE=$(basename "$PTXRAY_DEFS_FLRT_NEW")
    ptxray_defs_install_600 "$PTXRAY_DEFS_FLRT_NEW" \
      "$PTXRAY_DEFS_FLRT_MODELS/$PTXRAY_DEFS_FLRT_BASE" || return 1
  done
  return 0
}

ptxray_defs_fetch_flrt() {
  PTXRAY_DEFS_FLRT_ID=ibm-flrt-firmware
  ptxray_defs_rec_open "$PTXRAY_DEFS_FLRT_ID" || return 1
  ptxray_defs_note_url "$PTXRAY_DEFS_FLRT_ID"
  if ptxray_defs_cache_payload_ok "$PTXRAY_DEFS_FLRT_ID" \
      && ptxray_defs_within_24h "$PTXRAY_DEFS_HIT_CHECKED"; then
    ptxray_defs_rec_set state cache
    ptxray_defs_rec_set origin cache
    ptxray_defs_rec_set reason ''
    ptxray_defs_rec_set usable 1
    ptxray_defs_fill_hit
    return 0
  fi
  if [ "$PTXRAY_DEFS_RUN_OFFLINE" -eq 1 ]; then
    if ptxray_defs_cache_payload_ok "$PTXRAY_DEFS_FLRT_ID"; then
      PTXRAY_DEFS_OFF_AGE=$(ptxray_defs_age_days "$PTXRAY_DEFS_HIT_CHECKED") || PTXRAY_DEFS_OFF_AGE=999
      if [ "$PTXRAY_DEFS_OFF_AGE" -le "$PTXRAY_DEFS_DATA_MAX_AGE" ]; then
        ptxray_defs_rec_set state cache
        ptxray_defs_rec_set origin cache
        ptxray_defs_rec_set reason ''
        ptxray_defs_rec_set usable 1
        ptxray_defs_fill_hit
        return 0
      fi
    fi
    ptxray_defs_keep_cache "$PTXRAY_DEFS_FLRT_ID" cache offline 1
    return 0
  fi
  if [ -z "$PTXRAY_DEFS_FETCHER" ]; then
    ptxray_defs_keep_cache "$PTXRAY_DEFS_FLRT_ID" cache 'no HTTPS transport' 1
    return 0
  fi
  rm -rf "$PTXRAY_DEFS_WORK/flrt-in"
  mkdir -m 700 "$PTXRAY_DEFS_WORK/flrt-in" || return 1
  PTXRAY_DEFS_FLRT_DIRECT=0
  PTXRAY_DEFS_FLRT_CARRIED=
  PTXRAY_DEFS_FLRT_OMITTED=
  PTXRAY_DEFS_FLRT_LAST=
  printf '%s\n' "$PTXRAY_DEFS_FLRT_MTM_LIST" > "$PTXRAY_DEFS_WORK/flrt-list" || return 1
  while read -r PTXRAY_DEFS_FLRT_LINE; do
    case "$PTXRAY_DEFS_FLRT_LINE" in
      ''|\#*) continue ;;
    esac
    PTXRAY_DEFS_FLRT_MTM=${PTXRAY_DEFS_FLRT_LINE%%	*}
    PTXRAY_DEFS_FLRT_SEED=${PTXRAY_DEFS_FLRT_LINE#*	}
    PTXRAY_DEFS_FLRT_REQ=$(ptxray_defs_flrt_request_path \
      "$PTXRAY_DEFS_FLRT_MTM" "$PTXRAY_DEFS_FLRT_SEED") || {
      PTXRAY_DEFS_FLRT_LAST=bad-path
      PTXRAY_DEFS_FLRT_OMITTED=${PTXRAY_DEFS_FLRT_OMITTED:+$PTXRAY_DEFS_FLRT_OMITTED,}$PTXRAY_DEFS_FLRT_MTM
      continue
    }
    PTXRAY_DEFS_FLRT_URL=$PTXRAY_DEFS_URL_FLRT$PTXRAY_DEFS_FLRT_REQ
    PTXRAY_DEFS_FLRT_GOT=0
    if ptxray_defs_fetch_one "$PTXRAY_DEFS_FLRT_URL" \
        "$PTXRAY_DEFS_WORK/flrt-one.json" "$PTXRAY_DEFS_CAP_FLRT" reject-html \
        && ptxray_defs_flrt_row "$PTXRAY_DEFS_FLRT_MTM" \
          "$PTXRAY_DEFS_WORK/flrt-one.json" > "$PTXRAY_DEFS_WORK/flrt-one.row"; then
      cp "$PTXRAY_DEFS_WORK/flrt-one.json" \
        "$PTXRAY_DEFS_WORK/flrt-in/$PTXRAY_DEFS_FLRT_MTM.json" || return 1
      chmod 600 "$PTXRAY_DEFS_WORK/flrt-in/$PTXRAY_DEFS_FLRT_MTM.json" || return 1
      PTXRAY_DEFS_FLRT_GOT=1
      PTXRAY_DEFS_FLRT_DIRECT=1
    else
      [ -n "$PTXRAY_DEFS_FETCH_REASON" ] && PTXRAY_DEFS_FLRT_LAST=$PTXRAY_DEFS_FETCH_REASON
      [ -n "$PTXRAY_DEFS_VALIDATE_REASON" ] && PTXRAY_DEFS_FLRT_LAST=$PTXRAY_DEFS_VALIDATE_REASON
      [ -n "$PTXRAY_DEFS_FLRT_LAST" ] || PTXRAY_DEFS_FLRT_LAST='model failed'
    fi
    if [ "$PTXRAY_DEFS_FLRT_GOT" -eq 0 ]; then
      PTXRAY_DEFS_FLRT_SAVED=$PTXRAY_DEFS_CACHE/ibm-flrt-firmware/models/$PTXRAY_DEFS_FLRT_MTM.json
      PTXRAY_DEFS_FLRT_CUR=$PTXRAY_DEFS_CACHE/ibm-flrt-firmware/current
      PTXRAY_DEFS_FLRT_OLD=$(ptxray_defs_meta_checked ibm-flrt-firmware) || PTXRAY_DEFS_FLRT_OLD=
      PTXRAY_DEFS_FLRT_CARRY=0
      if [ -n "$PTXRAY_DEFS_FLRT_OLD" ] \
          && ptxray_defs_cache_file_identity "$PTXRAY_DEFS_FLRT_SAVED" >/dev/null \
          && ptxray_defs_cache_file_identity "$PTXRAY_DEFS_FLRT_CUR" >/dev/null \
          && ptxray_defs_flrt_have_row "$PTXRAY_DEFS_FLRT_MTM" "$PTXRAY_DEFS_FLRT_CUR"; then
        PTXRAY_DEFS_FLRT_AGE=$(ptxray_defs_age_days "$PTXRAY_DEFS_FLRT_OLD") || PTXRAY_DEFS_FLRT_AGE=999
        if [ "$PTXRAY_DEFS_FLRT_AGE" -le "$PTXRAY_DEFS_DATA_MAX_AGE" ]; then
          cp "$PTXRAY_DEFS_FLRT_SAVED" \
            "$PTXRAY_DEFS_WORK/flrt-in/$PTXRAY_DEFS_FLRT_MTM.json" || return 1
          chmod 600 "$PTXRAY_DEFS_WORK/flrt-in/$PTXRAY_DEFS_FLRT_MTM.json" || return 1
          PTXRAY_DEFS_FLRT_CARRY=1
          PTXRAY_DEFS_FLRT_CARRIED=${PTXRAY_DEFS_FLRT_CARRIED:+$PTXRAY_DEFS_FLRT_CARRIED,}$PTXRAY_DEFS_FLRT_MTM
        fi
      fi
      if [ "$PTXRAY_DEFS_FLRT_CARRY" -eq 0 ]; then
        PTXRAY_DEFS_FLRT_OMITTED=${PTXRAY_DEFS_FLRT_OMITTED:+$PTXRAY_DEFS_FLRT_OMITTED,}$PTXRAY_DEFS_FLRT_MTM
      fi
    fi
  done < "$PTXRAY_DEFS_WORK/flrt-list"
  ptxray_defs_restore_ifs
  PTXRAY_DEFS_FLRT_YMD=$(ptxray_defs_epoch_ymd "$PTXRAY_DEFS_RUN_NOW") || return 1
  if ! ptxray_defs_flrt_assemble "$PTXRAY_DEFS_WORK/flrt-in" \
      "$PTXRAY_DEFS_WORK/flrt.tsv" "$PTXRAY_DEFS_FLRT_YMD"; then
    ptxray_defs_restore_ifs
    PTXRAY_DEFS_FLRT_WHY=${PTXRAY_DEFS_FLRT_LAST:-no levels}
    ptxray_defs_keep_cache "$PTXRAY_DEFS_FLRT_ID" cache "$PTXRAY_DEFS_FLRT_WHY" 1
    return 0
  fi
  ptxray_defs_restore_ifs
  ptxray_defs_remember_new
  PTXRAY_DEFS_FLRT_REASON=
  if [ -n "$PTXRAY_DEFS_FLRT_CARRIED" ]; then
    PTXRAY_DEFS_FLRT_REASON=carried:$PTXRAY_DEFS_FLRT_CARRIED
  fi
  if [ -n "$PTXRAY_DEFS_FLRT_OMITTED" ]; then
    if [ -n "$PTXRAY_DEFS_FLRT_REASON" ]; then
      PTXRAY_DEFS_FLRT_REASON="$PTXRAY_DEFS_FLRT_REASON omitted:$PTXRAY_DEFS_FLRT_OMITTED"
    else
      PTXRAY_DEFS_FLRT_REASON=omitted:$PTXRAY_DEFS_FLRT_OMITTED
    fi
  fi
  PTXRAY_DEFS_ACC_PREV=0
  if ptxray_defs_cache_payload_ok "$PTXRAY_DEFS_FLRT_ID"; then
    PTXRAY_DEFS_ACC_PREV=1
    PTXRAY_DEFS_FLRT_OLD_CHECKED=$PTXRAY_DEFS_HIT_CHECKED
  else
    PTXRAY_DEFS_FLRT_OLD_CHECKED=
  fi
  if [ "$PTXRAY_DEFS_FLRT_DIRECT" -eq 1 ]; then
    PTXRAY_DEFS_PUB_VER=$PTXRAY_DEFS_NEW_VERSION
    PTXRAY_DEFS_PUB_ASOF=$PTXRAY_DEFS_NEW_ASOF
    PTXRAY_DEFS_PUB_ROWS=$PTXRAY_DEFS_NEW_ROWS
    if ! ptxray_defs_publish_payload "$PTXRAY_DEFS_FLRT_ID" \
        "$PTXRAY_DEFS_WORK/flrt.tsv" "$PTXRAY_DEFS_RUN_NOW" \
        "$PTXRAY_DEFS_ACC_PREV" ''; then
      ptxray_defs_keep_cache "$PTXRAY_DEFS_FLRT_ID" unavailable 'cache write failed' 1
      return 0
    fi
    ptxray_defs_flrt_sync_models || return 1
    ptxray_defs_rec_set state ok
    ptxray_defs_rec_set origin direct
    ptxray_defs_rec_set reason "$PTXRAY_DEFS_FLRT_REASON"
    ptxray_defs_rec_set usable 1
    ptxray_defs_fill_hit
    PTXRAY_DEFS_RUN_DIRECT=1
    return 0
  fi
  if [ -z "$PTXRAY_DEFS_FLRT_OLD_CHECKED" ]; then
    ptxray_defs_keep_cache "$PTXRAY_DEFS_FLRT_ID" cache "${PTXRAY_DEFS_FLRT_LAST:-model failed}" 1
    return 0
  fi
  PTXRAY_DEFS_PUB_VER=$PTXRAY_DEFS_NEW_VERSION
  PTXRAY_DEFS_PUB_ASOF=$PTXRAY_DEFS_NEW_ASOF
  PTXRAY_DEFS_PUB_ROWS=$PTXRAY_DEFS_NEW_ROWS
  if ! ptxray_defs_publish_payload "$PTXRAY_DEFS_FLRT_ID" \
      "$PTXRAY_DEFS_WORK/flrt.tsv" "$PTXRAY_DEFS_FLRT_OLD_CHECKED" \
      0 ''; then
    ptxray_defs_keep_cache "$PTXRAY_DEFS_FLRT_ID" unavailable 'cache write failed' 1
    return 0
  fi
  ptxray_defs_flrt_sync_models || return 1
  ptxray_defs_rec_set state cache
  ptxray_defs_rec_set origin cache
  ptxray_defs_rec_set reason "${PTXRAY_DEFS_FLRT_REASON:-${PTXRAY_DEFS_FLRT_LAST:-model failed}}"
  ptxray_defs_rec_set usable 1
  ptxray_defs_fill_hit
  PTXRAY_DEFS_FLRT_AGE=$(ptxray_defs_age_days "$PTXRAY_DEFS_FLRT_OLD_CHECKED") || PTXRAY_DEFS_FLRT_AGE=0
  ptxray_defs_warn_source "$PTXRAY_DEFS_FLRT_ID" use \
    "${PTXRAY_DEFS_FLRT_LAST:-model failed}" \
    "$PTXRAY_DEFS_FLRT_OLD_CHECKED" "$PTXRAY_DEFS_NEW_ASOF" "$PTXRAY_DEFS_FLRT_AGE"
  return 0
}

ptxray_defs_b64_wrap() {
  "$PTXRAY_DEFS_OPENSSL" base64 < "$1" > "$PTXRAY_DEFS_WORK/b64.raw" || return 1
  awk '
    {
      gsub(/\r/, "")
      buf = buf $0
    }
    END {
      n = length("" buf)
      i = 1
      while (i <= n) {
        print substr(buf, i, 64)
        i += 64
      }
    }
  ' "$PTXRAY_DEFS_WORK/b64.raw" > "$2" || return 1
  [ -s "$2" ] || return 1
  awk '{ n += length("" $0) } END { print n + 0 }' "$2"
}

ptxray_defs_envelope_check() {
  PTXRAY_DEFS_ENV_FILE=$1
  [ -f "$PTXRAY_DEFS_ENV_FILE" ] && [ ! -L "$PTXRAY_DEFS_ENV_FILE" ] || return 1
  PTXRAY_DEFS_ENV_SIZE=$(wc -c < "$PTXRAY_DEFS_ENV_FILE" | tr -d ' ')
  case "$PTXRAY_DEFS_ENV_SIZE" in
    ''|*[!0-9]*) return 1 ;;
  esac
  [ "$PTXRAY_DEFS_ENV_SIZE" -gt 0 ] && [ "$PTXRAY_DEFS_ENV_SIZE" -le "$PTXRAY_DEFS_MAX_BUNDLE" ] || return 1
  PTXRAY_DEFS_ENV_LAST=$(dd if="$PTXRAY_DEFS_ENV_FILE" bs=1 \
    skip=$((PTXRAY_DEFS_ENV_SIZE - 1)) count=1 2>/dev/null \
    | od -An -tx1 | tr -dc '0-9a-f')
  [ "$PTXRAY_DEFS_ENV_LAST" = 0a ] || return 1
  PTXRAY_DEFS_ENV_BAD=$(LC_ALL=C tr -d '\n\040-\176' < "$PTXRAY_DEFS_ENV_FILE" | wc -c | tr -d ' ')
  [ "$PTXRAY_DEFS_ENV_BAD" -eq 0 ] || return 1
  PTXRAY_DEFS_ENV_FOOT=$(tail -n 1 "$PTXRAY_DEFS_ENV_FILE")
  PTXRAY_DEFS_ENV_DECLARED=$(printf '%s\n' "$PTXRAY_DEFS_ENV_FOOT" | awk -F'|' '
    function hex64(s, i, c) {
      if (length("" s) != 64) return 0
      for (i = 1; i <= 64; i++) {
        c = substr(s, i, 1)
        if (c !~ /[0-9a-f]/) return 0
      }
      return 1
    }
    NF == 3 && $1 == "END-BUNDLE" && $2 == "1" && hex64($3) { print $3 }
  ')
  [ -n "$PTXRAY_DEFS_ENV_DECLARED" ] || return 1
  sed '$d' "$PTXRAY_DEFS_ENV_FILE" > "$PTXRAY_DEFS_WORK/env-body" || return 1
  [ "$(ptxray_defs_sha256 "$PTXRAY_DEFS_WORK/env-body")" = "$PTXRAY_DEFS_ENV_DECLARED" ] || return 1
  rm -rf "$PTXRAY_DEFS_WORK/envcheck"
  mkdir -m 700 "$PTXRAY_DEFS_WORK/envcheck" || return 1
  mkdir -m 700 "$PTXRAY_DEFS_WORK/envcheck/b64" || return 1
  awk -v out="$PTXRAY_DEFS_WORK/envcheck" -v reason="$PTXRAY_DEFS_WORK/env-reason" '
    function die(msg) { print msg > reason; bad = 1; exit 1 }
    function hex64(s, i, c) {
      if (length("" s) != 64) return 0
      for (i = 1; i <= 64; i++) {
        c = substr(s, i, 1)
        if (c !~ /[0-9a-f]/) return 0
      }
      return 1
    }
    BEGIN {
      stage = "magic"
      ns = 0
      zeros = ""
      i = 0
      while (i < 64) { zeros = zeros "0"; i++ }
      printf "" > (out "/manifest")
      printf "" > (out "/ids")
      close(out "/manifest")
      close(out "/ids")
    }
    {
      line = $0
      if (stage == "magic") {
        if (line != "PTXRAY-DEFINITION-BUNDLE|1") die("magic")
        stage = "key"
        next
      }
      if (stage == "key") {
        if (line != "KEY-ID|sha256:" zeros) die("key")
        stage = "seq"
        next
      }
      if (stage == "seq") {
        if (line !~ /^SEQUENCE\|[1-9][0-9]*$/) die("sequence")
        if (length("" substr(line, 10)) > 18) die("sequence")
        stage = "created"
        next
      }
      if (stage == "created") {
        if (line !~ /^CREATED-AT\|/) die("created")
        stage = "count"
        next
      }
      if (stage == "count") {
        if (line !~ /^SOURCE-COUNT\|[1-9][0-9]*$/) die("count")
        want = substr(line, 14) + 0
        stage = "source"
        next
      }
      if (stage == "source") {
        if (line ~ /^END-BUNDLE\|/) { stage = "done"; next }
        n = split(line, f, "|")
        if (n != 7 || f[1] != "SOURCE") die("source")
        if (f[2] !~ /^[a-z0-9][a-z0-9-]*$/) die("source")
        if (f[3] == "") die("source")
        if (f[4] !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) die("source")
        if (f[5] !~ /^[1-9][0-9]*$/ && f[5] != "0") die("source")
        if (f[6] !~ /^[1-9][0-9]*$/) die("source")
        if (!hex64(f[7])) die("source")
        ns++
        id = f[2]
        printf "%s|%s|%s|%s|%s|%s\n", f[2], f[3], f[4], f[5], f[6], f[7] >> (out "/manifest")
        printf "%s\n", id >> (out "/ids")
        b64 = out "/b64/" id
        printf "" > b64
        close(b64)
        stage = "begin"
        next
      }
      if (stage == "begin") {
        if (line != "BEGIN-PAYLOAD|" id) die("begin")
        stage = "payload"
        next
      }
      if (stage == "payload") {
        if (line == "END-PAYLOAD|" id) {
          close(b64)
          stage = "source"
          next
        }
        if (line !~ /^[A-Za-z0-9+\/=]+$/) die("payload")
        if (length("" line) < 1 || length("" line) > 64) die("payload-len")
        print line >> b64
        next
      }
      die("extra")
    }
    END {
      if (bad) exit 1
      if (stage != "done") { print "truncated" > reason; exit 1 }
      if (ns != want) { print "count" > reason; exit 1 }
    }
  ' "$PTXRAY_DEFS_ENV_FILE" || return 1
  [ -s "$PTXRAY_DEFS_WORK/envcheck/manifest" ] || return 1
  PTXRAY_DEFS_ENV_CREATED=$(awk 'NR == 4 { sub(/^CREATED-AT\|/, ""); print; exit }' \
    "$PTXRAY_DEFS_ENV_FILE")
  ptxray_defs_timestamp_parts "$PTXRAY_DEFS_ENV_CREATED" || return 1
  mkdir -m 700 "$PTXRAY_DEFS_WORK/envcheck/raw" || return 1
  while read -r PTXRAY_DEFS_ENV_MAN; do
    PTXRAY_DEFS_ENV_ID=$(printf '%s\n' "$PTXRAY_DEFS_ENV_MAN" | awk -F'|' 'NR==1{print $1; exit}')
    PTXRAY_DEFS_ENV_ENC=$(printf '%s\n' "$PTXRAY_DEFS_ENV_MAN" | awk -F'|' 'NR==1{print $4; exit}')
    PTXRAY_DEFS_ENV_DEC=$(printf '%s\n' "$PTXRAY_DEFS_ENV_MAN" | awk -F'|' 'NR==1{print $5; exit}')
    PTXRAY_DEFS_ENV_SHA=$(printf '%s\n' "$PTXRAY_DEFS_ENV_MAN" | awk -F'|' 'NR==1{print $6; exit}')
    PTXRAY_DEFS_ENV_ASOF=$(printf '%s\n' "$PTXRAY_DEFS_ENV_MAN" | awk -F'|' 'NR==1{print $3; exit}')
    ptxray_defs_valid_ymd "$PTXRAY_DEFS_ENV_ASOF" || return 1
    ptxray_defs_snapshot_name "$PTXRAY_DEFS_ENV_ID" >/dev/null || return 1
    PTXRAY_DEFS_ENV_CHARS=$(awk '{ n += length("" $0) } END { print n + 0 }' \
      "$PTXRAY_DEFS_WORK/envcheck/b64/$PTXRAY_DEFS_ENV_ID")
    [ "$PTXRAY_DEFS_ENV_CHARS" = "$PTXRAY_DEFS_ENV_ENC" ] || return 1
    "$PTXRAY_DEFS_OPENSSL" base64 -d \
      -out "$PTXRAY_DEFS_WORK/envcheck/raw/$PTXRAY_DEFS_ENV_ID" \
      < "$PTXRAY_DEFS_WORK/envcheck/b64/$PTXRAY_DEFS_ENV_ID" || return 1
    chmod 600 "$PTXRAY_DEFS_WORK/envcheck/raw/$PTXRAY_DEFS_ENV_ID" || return 1
    PTXRAY_DEFS_ENV_GOT=$(wc -c < "$PTXRAY_DEFS_WORK/envcheck/raw/$PTXRAY_DEFS_ENV_ID" | tr -d ' ')
    [ "$PTXRAY_DEFS_ENV_GOT" = "$PTXRAY_DEFS_ENV_DEC" ] || return 1
    [ "$(ptxray_defs_sha256 "$PTXRAY_DEFS_WORK/envcheck/raw/$PTXRAY_DEFS_ENV_ID")" = "$PTXRAY_DEFS_ENV_SHA" ] || return 1
  done < "$PTXRAY_DEFS_WORK/envcheck/manifest"
  return 0
}

ptxray_defs_envelope_write() {
  PTXRAY_DEFS_ENV_N=0
  while read -r PTXRAY_DEFS_ENV_ID; do
    [ "$(ptxray_defs_rec_get "$PTXRAY_DEFS_ENV_ID" usable)" = 1 ] || continue
    PTXRAY_DEFS_ENV_N=$((PTXRAY_DEFS_ENV_N + 1))
  done < "$PTXRAY_DEFS_WORK/order"
  [ "$PTXRAY_DEFS_ENV_N" -gt 0 ] || return 1
  PTXRAY_DEFS_ENV_ISO=$(ptxray_defs_epoch_iso "$PTXRAY_DEFS_RUN_NOW") || return 1
  {
    printf '%s\n' 'PTXRAY-DEFINITION-BUNDLE|1'
    printf '%s\n' 'KEY-ID|sha256:0000000000000000000000000000000000000000000000000000000000000000'
    printf 'SEQUENCE|%s\n' "$PTXRAY_DEFS_RUN_NOW"
    printf 'CREATED-AT|%s\n' "$PTXRAY_DEFS_ENV_ISO"
    printf 'SOURCE-COUNT|%s\n' "$PTXRAY_DEFS_ENV_N"
  } > "$PTXRAY_DEFS_WORK/env-body" || return 1
  while read -r PTXRAY_DEFS_ENV_ID; do
    [ "$(ptxray_defs_rec_get "$PTXRAY_DEFS_ENV_ID" usable)" = 1 ] || continue
    PTXRAY_DEFS_ENV_VER=$(ptxray_defs_rec_get "$PTXRAY_DEFS_ENV_ID" version)
    PTXRAY_DEFS_ENV_ASOF=$(ptxray_defs_rec_get "$PTXRAY_DEFS_ENV_ID" as_of)
    PTXRAY_DEFS_ENV_FILE=$PTXRAY_DEFS_CACHE/$PTXRAY_DEFS_ENV_ID/current
    ptxray_defs_valid_ymd "$PTXRAY_DEFS_ENV_ASOF" || return 1
    [ -n "$PTXRAY_DEFS_ENV_VER" ] || return 1
    PTXRAY_DEFS_ENV_SHA=$(ptxray_defs_sha256 "$PTXRAY_DEFS_ENV_FILE") || return 1
    PTXRAY_DEFS_ENV_DEC=$(wc -c < "$PTXRAY_DEFS_ENV_FILE" | tr -d ' ')
    PTXRAY_DEFS_ENV_ENC=$(ptxray_defs_b64_wrap "$PTXRAY_DEFS_ENV_FILE" \
      "$PTXRAY_DEFS_WORK/env-b64") || return 1
    {
      printf 'SOURCE|%s|%s|%s|%s|%s|%s\n' \
        "$PTXRAY_DEFS_ENV_ID" "$PTXRAY_DEFS_ENV_VER" "$PTXRAY_DEFS_ENV_ASOF" \
        "$PTXRAY_DEFS_ENV_ENC" "$PTXRAY_DEFS_ENV_DEC" "$PTXRAY_DEFS_ENV_SHA"
      printf 'BEGIN-PAYLOAD|%s\n' "$PTXRAY_DEFS_ENV_ID"
      cat "$PTXRAY_DEFS_WORK/env-b64"
      printf 'END-PAYLOAD|%s\n' "$PTXRAY_DEFS_ENV_ID"
    } >> "$PTXRAY_DEFS_WORK/env-body" || return 1
  done < "$PTXRAY_DEFS_WORK/order"
  PTXRAY_DEFS_ENV_BODY_SHA=$(ptxray_defs_sha256 "$PTXRAY_DEFS_WORK/env-body") || return 1
  {
    cat "$PTXRAY_DEFS_WORK/env-body"
    printf 'END-BUNDLE|1|%s\n' "$PTXRAY_DEFS_ENV_BODY_SHA"
  } > "$PTXRAY_DEFS_WORK/envelope" || return 1
  chmod 600 "$PTXRAY_DEFS_WORK/envelope" || return 1
  if ! ptxray_defs_envelope_check "$PTXRAY_DEFS_WORK/envelope"; then
    PTXRAY_DEFS_ENV_WHY=$(awk 'NR == 1 { print; exit }' "$PTXRAY_DEFS_WORK/env-reason" 2>/dev/null) || PTXRAY_DEFS_ENV_WHY=
    ptxray_defs_error "envelope check failed${PTXRAY_DEFS_ENV_WHY:+: $PTXRAY_DEFS_ENV_WHY}"
    return 1
  fi
  PTXRAY_DEFS_ENV_FULL=$(ptxray_defs_sha256 "$PTXRAY_DEFS_WORK/envelope") || return 1
  printf 'g-%s-%s\n' "$PTXRAY_DEFS_RUN_NOW" "$PTXRAY_DEFS_ENV_FULL" \
    > "$PTXRAY_DEFS_WORK/generation" || return 1
  chmod 600 "$PTXRAY_DEFS_WORK/generation" || return 1
  ptxray_defs_valid_generation_name "$(awk 'NR==1{print; exit}' "$PTXRAY_DEFS_WORK/generation")" || return 1
  ptxray_defs_install_600 "$PTXRAY_DEFS_WORK/envelope" \
    "$PTXRAY_DEFS_CACHE/envelope" || return 1
  ptxray_defs_install_600 "$PTXRAY_DEFS_WORK/generation" \
    "$PTXRAY_DEFS_CACHE/generation" || return 1
  return 0
}

ptxray_defs_write_sources() {
  : > "$PTXRAY_DEFS_WORK/sources.tsv"
  while read -r PTXRAY_DEFS_SRC_ID; do
    PTXRAY_DEFS_SRC_STATE=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" state)
    PTXRAY_DEFS_SRC_ORIGIN=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" origin)
    PTXRAY_DEFS_SRC_CHECKED=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" checked_at)
    PTXRAY_DEFS_SRC_AGE=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" age_days)
    PTXRAY_DEFS_SRC_ASOF=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" as_of)
    PTXRAY_DEFS_SRC_VER=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" version)
    PTXRAY_DEFS_SRC_SHA=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" sha256)
    PTXRAY_DEFS_SRC_BYTES=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" bytes)
    PTXRAY_DEFS_SRC_URL=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" url)
    PTXRAY_DEFS_SRC_REASON=$(ptxray_defs_rec_get "$PTXRAY_DEFS_SRC_ID" reason)
    PTXRAY_DEFS_SRC_ISO=
    case "$PTXRAY_DEFS_SRC_CHECKED" in
      ''|*[!0-9]*) ;;
      *) PTXRAY_DEFS_SRC_ISO=$(ptxray_defs_epoch_iso "$PTXRAY_DEFS_SRC_CHECKED") || PTXRAY_DEFS_SRC_ISO= ;;
    esac
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$PTXRAY_DEFS_SRC_ID" "$PTXRAY_DEFS_SRC_STATE" "$PTXRAY_DEFS_SRC_ORIGIN" \
      "$PTXRAY_DEFS_SRC_ISO" "$PTXRAY_DEFS_SRC_AGE" "$PTXRAY_DEFS_SRC_ASOF" \
      "$PTXRAY_DEFS_SRC_VER" "$PTXRAY_DEFS_SRC_SHA" "$PTXRAY_DEFS_SRC_BYTES" \
      "$PTXRAY_DEFS_SRC_URL" "$PTXRAY_DEFS_SRC_REASON" \
      >> "$PTXRAY_DEFS_WORK/sources.tsv" || return 1
  done < "$PTXRAY_DEFS_WORK/order"
  chmod 600 "$PTXRAY_DEFS_WORK/sources.tsv" || return 1
  ptxray_defs_install_600 "$PTXRAY_DEFS_WORK/sources.tsv" \
    "$PTXRAY_DEFS_CACHE/defs-sources.tsv"
}

ptxray_defs_drop_generation() {
  for PTXRAY_DEFS_DROP in "$PTXRAY_DEFS_CACHE/envelope" "$PTXRAY_DEFS_CACHE/generation"; do
    if [ ! -L "$PTXRAY_DEFS_DROP" ] && [ -f "$PTXRAY_DEFS_DROP" ]; then
      rm -f "$PTXRAY_DEFS_DROP"
    fi
  done
}

ptxray_defs_emit_status() {
  PTXRAY_DEFS_ST_N=0
  PTXRAY_DEFS_ST_IDS=
  PTXRAY_DEFS_ST_OLDEST=
  while read -r PTXRAY_DEFS_ST_ID; do
    [ "$(ptxray_defs_rec_get "$PTXRAY_DEFS_ST_ID" usable)" = 1 ] || continue
    PTXRAY_DEFS_ST_N=$((PTXRAY_DEFS_ST_N + 1))
    if [ -z "$PTXRAY_DEFS_ST_IDS" ]; then
      PTXRAY_DEFS_ST_IDS=$PTXRAY_DEFS_ST_ID
    else
      PTXRAY_DEFS_ST_IDS=$PTXRAY_DEFS_ST_IDS,$PTXRAY_DEFS_ST_ID
    fi
    PTXRAY_DEFS_ST_CHECKED=$(ptxray_defs_rec_get "$PTXRAY_DEFS_ST_ID" checked_at)
    case "$PTXRAY_DEFS_ST_CHECKED" in
      ''|*[!0-9]*) continue ;;
    esac
    if [ -z "$PTXRAY_DEFS_ST_OLDEST" ] || [ "$PTXRAY_DEFS_ST_CHECKED" -lt "$PTXRAY_DEFS_ST_OLDEST" ]; then
      PTXRAY_DEFS_ST_OLDEST=$PTXRAY_DEFS_ST_CHECKED
    fi
  done < "$PTXRAY_DEFS_WORK/order"
  if [ "$PTXRAY_DEFS_RUN_DIRECT" -eq 1 ]; then
    PTXRAY_DEFS_ST_MODE=update
  else
    PTXRAY_DEFS_ST_MODE=cache
  fi
  if [ "$PTXRAY_DEFS_ST_N" -eq 0 ]; then
    printf 'PTXRAY-DEFS|2|none|%s|checked_at=%s|sources=\n' \
      "$PTXRAY_DEFS_ST_MODE" "$PTXRAY_DEFS_RUN_NOW"
    return 3
  fi
  PTXRAY_DEFS_ST_AGE=$(ptxray_defs_age_days "$PTXRAY_DEFS_ST_OLDEST") || return 1
  # age_days > 7 is stale. Seven whole days stays current. This is not the
  # 30-day checked-at limit that decides whether a cache may still be used.
  if [ "$PTXRAY_DEFS_ST_AGE" -gt 7 ]; then
    PTXRAY_DEFS_ST_FRESH=stale
  else
    PTXRAY_DEFS_ST_FRESH=current
  fi
  PTXRAY_DEFS_ST_GEN=$(awk 'NR == 1 { print; exit }' "$PTXRAY_DEFS_CACHE/generation")
  printf 'PTXRAY-DEFS|2|ok|%s|checked_at=%s|age_days=%s|freshness=%s|generation=%s|sources=%s\n' \
    "$PTXRAY_DEFS_ST_MODE" "$PTXRAY_DEFS_RUN_NOW" "$PTXRAY_DEFS_ST_AGE" \
    "$PTXRAY_DEFS_ST_FRESH" "$PTXRAY_DEFS_ST_GEN" "$PTXRAY_DEFS_ST_IDS"
  return 0
}

ptxray_defs_refresh() {
  case "$1" in
    update|cache) ;;
    *) return 2 ;;
  esac
  PTXRAY_DEFS_OPENSSL=$(ptxray_defs_find_openssl) || {
    ptxray_defs_error 'openssl is unavailable'
    return 3
  }
  PTXRAY_DEFS_RUN_PLATFORM=$(ptxray_defs_platform) || return 3
  PTXRAY_DEFS_RUN_NOW=$(ptxray_defs_now) || return 3
  case "$PTXRAY_DEFS_RUN_NOW" in
    [1-9]|[1-9][0-9]*) ;;
    *) ptxray_defs_error 'clock is unavailable'; return 3 ;;
  esac
  ptxray_defs_load_max_age
  PTXRAY_DEFS_RUN_DIRECT=0
  PTXRAY_DEFS_RUN_OFFLINE=0
  if [ "$1" = cache ] || [ "${PTXRAY_OFFLINE:-}" = 1 ]; then
    PTXRAY_DEFS_RUN_OFFLINE=1
  fi
  ptxray_defs_make_work || return 3
  case "$PTXRAY_DEFS_RUN_PLATFORM" in
    aix) printf 'cisa-kev\nibm-apar-csv\n' ;;
    ibmi) printf 'ibmi-psp-group-levels\nibm-flrt-firmware\n' ;;
    *) return 3 ;;
  esac > "$PTXRAY_DEFS_WORK/order" || return 3
  PTXRAY_DEFS_NEED_NET=0
  if [ "$PTXRAY_DEFS_RUN_OFFLINE" -eq 0 ]; then
    while read -r PTXRAY_DEFS_NEED_ID; do
      PTXRAY_DEFS_NEED_CHECKED=$(ptxray_defs_meta_checked "$PTXRAY_DEFS_NEED_ID") || PTXRAY_DEFS_NEED_CHECKED=
      if [ -z "$PTXRAY_DEFS_NEED_CHECKED" ] || ! ptxray_defs_within_24h "$PTXRAY_DEFS_NEED_CHECKED"; then
        PTXRAY_DEFS_NEED_NET=1
        break
      fi
      ptxray_defs_cache_payload_ok "$PTXRAY_DEFS_NEED_ID" || PTXRAY_DEFS_NEED_NET=1
      [ "$PTXRAY_DEFS_NEED_NET" -eq 1 ] && break
    done < "$PTXRAY_DEFS_WORK/order"
  fi
  if [ "$PTXRAY_DEFS_NEED_NET" -eq 1 ]; then
    ptxray_defs_space_preflight "$PTXRAY_DEFS_CACHE" || return 5
    if ! ptxray_defs_select_fetcher; then
      PTXRAY_DEFS_FETCHER=
    fi
    PTXRAY_DEFS_DL_LINE=
    while read -r PTXRAY_DEFS_DL_ID; do
      PTXRAY_DEFS_DL_URL=$(ptxray_defs_source_url "$PTXRAY_DEFS_DL_ID") || continue
      PTXRAY_DEFS_DL_LINE="$PTXRAY_DEFS_DL_LINE $PTXRAY_DEFS_DL_URL"
    done < "$PTXRAY_DEFS_WORK/order"
    printf 'ptxray: downloading%s\n' "$PTXRAY_DEFS_DL_LINE" >&2
  fi
  while read -r PTXRAY_DEFS_RUN_ID; do
    case "$PTXRAY_DEFS_RUN_ID" in
      ibm-flrt-firmware) ptxray_defs_fetch_flrt || return 3 ;;
      *) ptxray_defs_fetch_simple "$PTXRAY_DEFS_RUN_ID" || return 3 ;;
    esac
  done < "$PTXRAY_DEFS_WORK/order"
  if [ "$(ptxray_defs_rec_get cisa-kev usable)" != 1 ]; then
    if [ ! -L "$PTXRAY_DEFS_CACHE/cisa-kev-cves.txt" ] \
        && [ -f "$PTXRAY_DEFS_CACHE/cisa-kev-cves.txt" ]; then
      rm -f "$PTXRAY_DEFS_CACHE/cisa-kev-cves.txt"
    fi
  fi
  ptxray_defs_write_sources || return 3
  PTXRAY_DEFS_RUN_USABLE=0
  while read -r PTXRAY_DEFS_RUN_ID; do
    [ "$(ptxray_defs_rec_get "$PTXRAY_DEFS_RUN_ID" usable)" = 1 ] || continue
    PTXRAY_DEFS_RUN_USABLE=1
    break
  done < "$PTXRAY_DEFS_WORK/order"
  if [ "$PTXRAY_DEFS_RUN_USABLE" -eq 1 ]; then
    if ! ptxray_defs_envelope_write; then
      ptxray_defs_error 'local definition envelope could not be written'
      ptxray_defs_drop_generation
      return 3
    fi
  else
    ptxray_defs_drop_generation
  fi
  ptxray_defs_emit_status
  return $?
}

ptxray_defs_load_generation() {
  PTXRAY_DEFS_OPENSSL=$(ptxray_defs_find_openssl) || {
    ptxray_defs_error 'openssl is unavailable'
    return 1
  }
  ptxray_defs_make_work || return 1
  PTXRAY_DEFS_GEN_FILE=$PTXRAY_DEFS_CACHE/generation
  ptxray_defs_cache_file_identity "$PTXRAY_DEFS_GEN_FILE" >/dev/null || return 1
  [ "$(wc -l < "$PTXRAY_DEFS_GEN_FILE" | tr -d ' ')" -eq 1 ] || return 1
  PTXRAY_DEFS_GENERATION=$(awk 'NR == 1 { print; exit }' "$PTXRAY_DEFS_GEN_FILE")
  ptxray_defs_valid_generation_name "$PTXRAY_DEFS_GENERATION" || return 1
  ptxray_defs_cache_file_identity "$PTXRAY_DEFS_CACHE/envelope" >/dev/null || return 1
  ptxray_defs_envelope_check "$PTXRAY_DEFS_CACHE/envelope" || return 1
  [ "$(ptxray_defs_sha256 "$PTXRAY_DEFS_CACHE/envelope")" = "${PTXRAY_DEFS_GENERATION##*-}" ] || return 1
  return 0
}

ptxray_defs_snapshot_copy() {
  PTXRAY_DEFS_SNAPSHOT_SOURCE=$1
  PTXRAY_DEFS_SNAPSHOT_NAME=$2
  PTXRAY_DEFS_SNAPSHOT_EXPECTED=$3
  PTXRAY_DEFS_SNAPSHOT_LIMIT=$PTXRAY_DEFS_MAX_PAYLOAD
  [ "$#" -ge 4 ] && PTXRAY_DEFS_SNAPSHOT_LIMIT=$4
  PTXRAY_DEFS_SNAPSHOT_PATH=$PTXRAY_DEFS_SNAPSHOT_DIR/$PTXRAY_DEFS_SNAPSHOT_NAME
  [ ! -e "$PTXRAY_DEFS_SNAPSHOT_PATH" ] && [ ! -L "$PTXRAY_DEFS_SNAPSHOT_PATH" ] || return 1
  (set -C; umask 077; : > "$PTXRAY_DEFS_SNAPSHOT_PATH") 2>/dev/null || return 1
  ptxray_defs_copy_bounded "$PTXRAY_DEFS_SNAPSHOT_SOURCE" \
    "$PTXRAY_DEFS_SNAPSHOT_PATH" "$PTXRAY_DEFS_SNAPSHOT_LIMIT" || return 1
  chmod 600 "$PTXRAY_DEFS_SNAPSHOT_PATH" 2>/dev/null || return 1
  PTXRAY_DEFS_SNAPSHOT_FILE_ID=$(ptxray_defs_cache_file_identity \
    "$PTXRAY_DEFS_SNAPSHOT_PATH") || return 1
  [ "$(ptxray_defs_sha256 "$PTXRAY_DEFS_SNAPSHOT_PATH")" = "$PTXRAY_DEFS_SNAPSHOT_EXPECTED" ] || return 1
  [ "$PTXRAY_DEFS_SNAPSHOT_FILE_ID" = "$(ptxray_defs_cache_file_identity \
    "$PTXRAY_DEFS_SNAPSHOT_PATH")" ] || return 1
}

ptxray_defs_snapshot_cmd() {
  PTXRAY_DEFS_SNAPSHOT_REQUESTED=$1
  PTXRAY_DEFS_SNAPSHOT_DIR=$2
  case "$PTXRAY_DEFS_SNAPSHOT_DIR" in
    /*) ;;
    *) ptxray_defs_error 'snapshot directory is not absolute'; return 3 ;;
  esac
  PTXRAY_DEFS_SNAPSHOT_DIR=$(CDPATH= cd -- "$PTXRAY_DEFS_SNAPSHOT_DIR" \
    2>/dev/null && (pwd -P 2>/dev/null || pwd)) || {
    ptxray_defs_error 'snapshot directory is unavailable'
    return 3
  }
  ptxray_defs_private_ancestry_safe "$PTXRAY_DEFS_SNAPSHOT_DIR" || {
    ptxray_defs_error 'snapshot directory is not a private path'
    return 3
  }
  PTXRAY_DEFS_SNAPSHOT_DIR_ID=$(ptxray_defs_cache_dir_identity \
    "$PTXRAY_DEFS_SNAPSHOT_DIR") || {
    ptxray_defs_error 'snapshot directory is not owner-only'
    return 3
  }
  PTXRAY_DEFS_SNAPSHOT_CONTENTS=$(LC_ALL=C ls -a "$PTXRAY_DEFS_SNAPSHOT_DIR" \
    2>/dev/null | awk '$0 != "." && $0 != ".." { n++ } END { print n + 0 }') || return 3
  [ "$PTXRAY_DEFS_SNAPSHOT_CONTENTS" -eq 0 ] || {
    ptxray_defs_error 'snapshot directory is not empty'
    return 3
  }
  ptxray_defs_load_generation || {
    ptxray_defs_error 'definition cache is unavailable'
    return 3
  }
  [ "$PTXRAY_DEFS_GENERATION" = "$PTXRAY_DEFS_SNAPSHOT_REQUESTED" ] || {
    ptxray_defs_error 'selected definitions generation is not current'
    return 3
  }
  PTXRAY_DEFS_SNAPSHOT_ACTIVE=1
  while read -r PTXRAY_DEFS_SNAPSHOT_ID; do
    PTXRAY_DEFS_SNAPSHOT_NAME=$(ptxray_defs_snapshot_name "$PTXRAY_DEFS_SNAPSHOT_ID") || return 3
    PTXRAY_DEFS_SNAPSHOT_SHA=$(ptxray_defs_sha256 \
      "$PTXRAY_DEFS_WORK/envcheck/raw/$PTXRAY_DEFS_SNAPSHOT_ID") || return 3
    ptxray_defs_snapshot_copy "$PTXRAY_DEFS_WORK/envcheck/raw/$PTXRAY_DEFS_SNAPSHOT_ID" \
      "$PTXRAY_DEFS_SNAPSHOT_NAME" "$PTXRAY_DEFS_SNAPSHOT_SHA" || return 3
  done < "$PTXRAY_DEFS_WORK/envcheck/ids"
  if awk 'NR == 1 && $0 == "cisa-kev" { found = 1 } $0 == "cisa-kev" { found = 1 } END { exit found ? 0 : 1 }' \
      "$PTXRAY_DEFS_WORK/envcheck/ids"; then
    PTXRAY_DEFS_SNAPSHOT_CVES=$PTXRAY_DEFS_CACHE/cisa-kev-cves.txt
    ptxray_defs_cache_file_identity "$PTXRAY_DEFS_SNAPSHOT_CVES" >/dev/null || return 3
    PTXRAY_DEFS_SNAPSHOT_CVES_SHA=$(ptxray_defs_sha256 "$PTXRAY_DEFS_SNAPSHOT_CVES") || return 3
    ptxray_defs_snapshot_copy "$PTXRAY_DEFS_SNAPSHOT_CVES" \
      cisa-kev-cves.txt "$PTXRAY_DEFS_SNAPSHOT_CVES_SHA" || return 3
  fi
  ptxray_defs_cache_file_identity "$PTXRAY_DEFS_CACHE/defs-sources.tsv" >/dev/null || return 3
  PTXRAY_DEFS_SNAPSHOT_TSV_SHA=$(ptxray_defs_sha256 "$PTXRAY_DEFS_CACHE/defs-sources.tsv") || return 3
  ptxray_defs_snapshot_copy "$PTXRAY_DEFS_CACHE/defs-sources.tsv" \
    defs-sources.tsv "$PTXRAY_DEFS_SNAPSHOT_TSV_SHA" || return 3
  PTXRAY_DEFS_SNAPSHOT_BUNDLE_SHA=$(ptxray_defs_sha256 "$PTXRAY_DEFS_CACHE/envelope") || return 3
  ptxray_defs_snapshot_copy "$PTXRAY_DEFS_CACHE/envelope" \
    bundle.ptxray-defs "$PTXRAY_DEFS_SNAPSHOT_BUNDLE_SHA" "$PTXRAY_DEFS_MAX_BUNDLE" || return 3
  [ "$PTXRAY_DEFS_SNAPSHOT_DIR_ID" = "$(ptxray_defs_cache_dir_identity \
    "$PTXRAY_DEFS_SNAPSHOT_DIR")" ] || return 3
  printf 'PTXRAY-DEFS|2|snapshot|generation=%s\n' "$PTXRAY_DEFS_GENERATION"
  PTXRAY_DEFS_SNAPSHOT_ACTIVE=0
  PTXRAY_DEFS_SNAPSHOT_DIR=
  PTXRAY_DEFS_SNAPSHOT_DIR_ID=
  return 0
}

ptxray_defs_payload_cmd() {
  ptxray_defs_load_generation || {
    ptxray_defs_error 'definition cache is unavailable'
    return 3
  }
  [ "$PTXRAY_DEFS_GENERATION" = "$1" ] || {
    ptxray_defs_error 'selected definitions generation is not current'
    return 3
  }
  if [ "$2" = cisa-kev-cves ]; then
    awk '$0 == "cisa-kev" { found = 1 } END { exit found ? 0 : 1 }' \
      "$PTXRAY_DEFS_WORK/envcheck/ids" || {
      ptxray_defs_error 'verified definitions payload could not be emitted'
      return 3
    }
    ptxray_defs_cache_file_identity "$PTXRAY_DEFS_CACHE/cisa-kev-cves.txt" >/dev/null || {
      ptxray_defs_error 'verified definitions payload could not be emitted'
      return 3
    }
    cat "$PTXRAY_DEFS_CACHE/cisa-kev-cves.txt" || return 3
    return 0
  fi
  awk -v id="$2" '$0 == id { found = 1 } END { exit found ? 0 : 1 }' \
    "$PTXRAY_DEFS_WORK/envcheck/ids" || {
    ptxray_defs_error 'verified definitions payload could not be emitted'
    return 3
  }
  cat "$PTXRAY_DEFS_WORK/envcheck/raw/$2" || {
    ptxray_defs_error 'verified definitions payload could not be emitted'
    return 3
  }
}

ptxray_defs_status_cmd() {
  PTXRAY_DEFS_GEN_FILE=$PTXRAY_DEFS_CACHE/generation
  if ptxray_defs_cache_file_identity "$PTXRAY_DEFS_GEN_FILE" >/dev/null; then
    PTXRAY_DEFS_GEN_LINE=$(awk 'NR == 1 { print; exit }' "$PTXRAY_DEFS_GEN_FILE")
    if ptxray_defs_valid_generation_name "$PTXRAY_DEFS_GEN_LINE"; then
      printf 'PTXRAY-DEFS|2|status|cache-present|%s\n' "$PTXRAY_DEFS_CACHE"
      return 0
    fi
  fi
  printf 'PTXRAY-DEFS|2|status|cache-absent\n'
  return 0
}

ptxray_defs_sources_cmd() {
  ptxray_defs_cache_file_identity "$PTXRAY_DEFS_CACHE/defs-sources.tsv" >/dev/null || {
    ptxray_defs_error 'definitions source record is unavailable'
    return 3
  }
  cat "$PTXRAY_DEFS_CACHE/defs-sources.tsv"
}

ptxray_defs_payload_source_ok() {
  [ "$1" = "cisa-kev-cves" ] && return 0
  ptxray_defs_source_index "$1" >/dev/null
}

# The pinned engine is outside the definition cache. Only this command
# contacts IBM for that zip; assessment stays offline.
ptxray_defs_select_unzip() {
  for PTXRAY_FLRTVC_UNZIP in /usr/bin/unzip /opt/freeware/bin/unzip /QOpenSys/pkgs/bin/unzip; do
    PTXRAY_FLRTVC_UNZIP=$(ptxray_defs_trusted_tool "$PTXRAY_FLRTVC_UNZIP") \
      && { printf '%s\n' "$PTXRAY_FLRTVC_UNZIP"; return 0; }
  done
  return 1
}

# Perl IO::Uncompress::Unzip: walk every member, refuse absolute, drive, back-
# slash or ".." names and duplicate engines, then emit only flrtvc.ksh (<=1 MiB,
# CRC checked by Strict). No single quotes may appear in this text.
PTXRAY_FLRTVC_PERL_UNZIP='use strict; use warnings;
use IO::Uncompress::Unzip qw($UnzipError);
my $z = IO::Uncompress::Unzip->new($ARGV[0], Strict => 1, Transparent => 0)
  or do { print STDERR "perl unzip: $UnzipError\n"; exit 1 };
my ($found, $data, $status) = (0, "", 1);
while ($status > 0) {
  my $name = $z->getHeaderInfo->{Name};
  if (!defined $name || $name eq "" || $name =~ m{\A/} || $name =~ m{\\}
      || $name =~ m{\A[A-Za-z]:} || $name =~ m{(?:\A|/)\.\.(?:/|\z)}) {
    print STDERR "perl unzip: unsafe member name refused\n"; exit 1 }
  my $want = $name eq "flrtvc.ksh";
  if ($want && $found) { print STDERR "perl unzip: duplicate flrtvc.ksh\n"; exit 1 }
  my ($buf, $rc);
  while (($rc = $z->read($buf)) > 0) {
    next unless $want; $data .= $buf;
    if (length($data) > 1048576) { print STDERR "perl unzip: member too large\n"; exit 1 } }
  if ($rc < 0) { print STDERR "perl unzip: $UnzipError\n"; exit 1 }
  $found = 1 if $want;
  $status = $z->nextStream;
}
if ($status < 0) { print STDERR "perl unzip: $UnzipError\n"; exit 1 }
$found or do { print STDERR "perl unzip: flrtvc.ksh missing\n"; exit 1 };
binmode STDOUT; print $data or exit 1; close(STDOUT) or exit 1; exit 0;'

PTXRAY_FLRTVC_PYTHON_UNZIP='import sys, zipfile
def die(m):
    sys.stderr.write("python3 zipfile: " + m + "\n"); sys.exit(1)
try:
    z = zipfile.ZipFile(sys.argv[1])
    names = z.namelist()
    for n in names:
        parts = n.split("/")
        if not n or n.startswith("/") or "\\" in n or ":" in parts[0] or ".." in parts:
            die("unsafe member name refused")
    if names.count("flrtvc.ksh") != 1: die("expected exactly one flrtvc.ksh")
    info = z.getinfo("flrtvc.ksh")
    if info.file_size > 1048576: die("member too large")
    with z.open(info) as m: data = m.read(1048577)
    if len(data) > 1048576: die("member too large")
except SystemExit: raise
except Exception as e:
    die(type(e).__name__ + ": " + str(e)[:200])
sys.stdout.buffer.write(data); sys.stdout.flush()'

# Reads a member list on stdin; succeeds only if every name is safe and
# flrtvc.ksh appears exactly once.
ptxray_defs_zip_names_safe() {
  awk 'BEGIN { bad = 0; seen = 0 }
    { if ($0 == "" || $0 ~ /^\// || index($0, "\\") || $0 ~ /^[A-Za-z]:/ \
          || $0 ~ /(^|\/)\.\.(\/|$)/) bad = 1
      if ($0 == "flrtvc.ksh") seen++ }
    END { exit !(bad == 0 && seen == 1) }'
}

# Ordered extractor selection: perl IO::Uncompress::Unzip, python3 zipfile,
# jar, then fixed-path unzip (each lister must exit 0). gunzip/zcat are never used (they read only the
# first member). Sets PTXRAY_FLRTVC_EXTRACTOR and PTXRAY_FLRTVC_EXTRACT_TOOL.
ptxray_defs_select_extractor() {
  PTXRAY_FLRTVC_EXTRACTOR=
  PTXRAY_FLRTVC_EXTRACT_TOOL=
  for PTXRAY_DEFS_CAND in /usr/bin/perl /opt/freeware/bin/perl; do
    PTXRAY_DEFS_CAND=$(ptxray_defs_trusted_interpreter "$PTXRAY_DEFS_CAND") || continue
    "$PTXRAY_DEFS_CAND" -e 'use IO::Uncompress::Unzip 2.0; exit 0' \
      </dev/null >/dev/null 2>&1 || continue
    PTXRAY_FLRTVC_EXTRACTOR=perl
    PTXRAY_FLRTVC_EXTRACT_TOOL=$PTXRAY_DEFS_CAND
    return 0
  done
  for PTXRAY_DEFS_CAND in /usr/opt/python3/bin/python3 /usr/bin/python3 /opt/freeware/bin/python3; do
    PTXRAY_DEFS_CAND=$(ptxray_defs_trusted_interpreter "$PTXRAY_DEFS_CAND") || continue
    "$PTXRAY_DEFS_CAND" -I -c 'import zipfile' </dev/null >/dev/null 2>&1 || continue
    PTXRAY_FLRTVC_EXTRACTOR=python3
    PTXRAY_FLRTVC_EXTRACT_TOOL=$PTXRAY_DEFS_CAND
    return 0
  done
  for PTXRAY_DEFS_CAND in /usr/java8_64/bin/jar /usr/java8/bin/jar \
      /usr/java11_64/bin/jar /usr/java17_64/bin/jar; do
    PTXRAY_DEFS_CAND=$(ptxray_defs_trusted_tool "$PTXRAY_DEFS_CAND") || continue
    PTXRAY_FLRTVC_EXTRACTOR=jar
    PTXRAY_FLRTVC_EXTRACT_TOOL=$PTXRAY_DEFS_CAND
    return 0
  done
  if PTXRAY_DEFS_CAND=$(ptxray_defs_select_unzip); then
    PTXRAY_FLRTVC_EXTRACTOR=unzip
    PTXRAY_FLRTVC_EXTRACT_TOOL=$PTXRAY_DEFS_CAND
    return 0
  fi
  return 1
}

# Emit exactly the flrtvc.ksh member of $1 on stdout, under file-size and CPU
# caps. Never extracts arbitrary paths; jar extracts the one named member into
# a fresh private directory inside the work tree after the name list passed.
ptxray_defs_flrtvc_extract() {
  PTXRAY_FLRTVC_ZIP=$1
  (ulimit -f 2048 2>/dev/null || exit 125
   ulimit -t 30 2>/dev/null || exit 125
   case "$PTXRAY_FLRTVC_EXTRACTOR" in
     perl)
       exec "$PTXRAY_FLRTVC_EXTRACT_TOOL" -e "$PTXRAY_FLRTVC_PERL_UNZIP" -- "$PTXRAY_FLRTVC_ZIP"
       ;;
     python3)
       exec "$PTXRAY_FLRTVC_EXTRACT_TOOL" -I -c "$PTXRAY_FLRTVC_PYTHON_UNZIP" "$PTXRAY_FLRTVC_ZIP"
       ;;
     jar)
       "$PTXRAY_FLRTVC_EXTRACT_TOOL" tf "$PTXRAY_FLRTVC_ZIP" \
         >"$PTXRAY_DEFS_WORK/zip-names" 2>/dev/null || exit 1
       ptxray_defs_zip_names_safe <"$PTXRAY_DEFS_WORK/zip-names" || exit 1
       PTXRAY_FLRTVC_JAR_DIR=$PTXRAY_DEFS_WORK/jar-extract
       mkdir -m 700 "$PTXRAY_FLRTVC_JAR_DIR" || exit 1
       (cd "$PTXRAY_FLRTVC_JAR_DIR" \
         && exec "$PTXRAY_FLRTVC_EXTRACT_TOOL" xf "$PTXRAY_FLRTVC_ZIP" flrtvc.ksh) \
         >/dev/null 2>&1 || exit 1
       [ -f "$PTXRAY_FLRTVC_JAR_DIR/flrtvc.ksh" ] \
         && [ ! -L "$PTXRAY_FLRTVC_JAR_DIR/flrtvc.ksh" ] || exit 1
       exec cat "$PTXRAY_FLRTVC_JAR_DIR/flrtvc.ksh"
       ;;
     unzip)
       "$PTXRAY_FLRTVC_EXTRACT_TOOL" -Z1 "$PTXRAY_FLRTVC_ZIP" \
         >"$PTXRAY_DEFS_WORK/zip-names" 2>/dev/null || exit 1
       ptxray_defs_zip_names_safe <"$PTXRAY_DEFS_WORK/zip-names" || exit 1
       exec "$PTXRAY_FLRTVC_EXTRACT_TOOL" -p "$PTXRAY_FLRTVC_ZIP" flrtvc.ksh 2>/dev/null
       ;;
   esac
   exit 1
  ) </dev/null
}

ptxray_defs_flrtvc_valid() {
  PTXRAY_FLRTVC_CHECK_ID=$(ptxray_defs_cache_file_identity "$1") || return 1
  PTXRAY_FLRTVC_CHECK_SIZE=$(printf '%s\n' "$PTXRAY_FLRTVC_CHECK_ID" | awk -F'|' '{print $2}')
  [ "$PTXRAY_FLRTVC_CHECK_SIZE" -gt 0 ] && [ "$PTXRAY_FLRTVC_CHECK_SIZE" -le 1048576 ] || return 1
  [ "$(ptxray_defs_sha256 "$1")" = "$PTXRAY_FLRTVC_SHA256" ] \
    && [ "$PTXRAY_FLRTVC_CHECK_ID" = "$(ptxray_defs_cache_file_identity "$1")" ]
}

ptxray_defs_flrtvc() {
  PTXRAY_FLRTVC_MODE=$1
  PTXRAY_FLRTVC_DEST=$2
  case "$PTXRAY_FLRTVC_DEST" in /*) ;; *) return 1;; esac
  [ ! -L "$PTXRAY_FLRTVC_DEST" ] || return 1
  PTXRAY_FLRTVC_DEST=$(CDPATH= cd -- "$PTXRAY_FLRTVC_DEST" 2>/dev/null && pwd -P) || return 1
  ptxray_defs_private_ancestry_safe "$PTXRAY_FLRTVC_DEST" || return 1
  PTXRAY_FLRTVC_DEST_ID=$(ptxray_defs_cache_dir_identity "$PTXRAY_FLRTVC_DEST") || return 1
  [ ! -e "$PTXRAY_FLRTVC_DEST/flrtvc.ksh" ] && [ ! -L "$PTXRAY_FLRTVC_DEST/flrtvc.ksh" ] || return 1
  PTXRAY_DEFS_OPENSSL=$(ptxray_defs_select_openssl) || return 1
  ptxray_defs_make_work || return 1
  PTXRAY_FLRTVC_CACHED=$PTXRAY_DEFS_CACHE/flrtvc-$PTXRAY_FLRTVC_SHA256.ksh
  case "$PTXRAY_FLRTVC_MODE" in
    cache)
      ptxray_defs_flrtvc_valid "$PTXRAY_FLRTVC_CACHED" || return 1
      ptxray_defs_copy_bounded "$PTXRAY_FLRTVC_CACHED" "$PTXRAY_DEFS_WORK/flrtvc.ksh" 1048576 || return 1
      ;;
    update)
      ptxray_defs_space_preflight "$PTXRAY_DEFS_CACHE" "$PTXRAY_FLRTVC_DEST" \
        || { PTXRAY_FLRTVC_NOSPACE=1; return 1; }
      ptxray_defs_select_extractor \
        || { ptxray_defs_error 'FLRTVC update requires a ZIP extractor: none of perl IO::Uncompress::Unzip, python3 zipfile, jar, or a trusted fixed-path unzip is available'; return 1; }
      ptxray_defs_select_fetcher || { ptxray_defs_no_fetcher; return 1; }
      printf '%s\n' "ptxray-defs: FLRTVC HTTPS transport: $(ptxray_defs_fetcher_label)" \
        "ptxray-defs: FLRTVC extractor: $PTXRAY_FLRTVC_EXTRACTOR ($PTXRAY_FLRTVC_EXTRACT_TOOL)" >&2
      ptxray_defs_fetch_one "https://esupport.ibm.com/customercare/sas/f/flrt3/FLRTVC-$PTXRAY_FLRTVC_VERSION.zip" \
        "$PTXRAY_DEFS_WORK/flrtvc.zip" 2097152 \
        || { ptxray_defs_error "FLRTVC download failed via $PTXRAY_DEFS_FETCHER"; return 1; }
      PTXRAY_FLRTVC_ZIP_SIZE=$(wc -c <"$PTXRAY_DEFS_WORK/flrtvc.zip" | tr -d ' ')
      [ "$PTXRAY_FLRTVC_ZIP_SIZE" -gt 0 ] && [ "$PTXRAY_FLRTVC_ZIP_SIZE" -le 2097152 ] || return 1
      # Stream exactly this member, never extract paths. A file-size cap bounds
      # decompression even for a malicious ZIP; CRC and hash must both pass.
      ptxray_defs_flrtvc_extract "$PTXRAY_DEFS_WORK/flrtvc.zip" \
        >"$PTXRAY_DEFS_WORK/flrtvc.ksh" \
        || { ptxray_defs_error "FLRTVC extraction failed via $PTXRAY_FLRTVC_EXTRACTOR"; return 1; }
      ;;
    *) return 1;;
  esac
  chmod 600 "$PTXRAY_DEFS_WORK/flrtvc.ksh" || return 1
  ptxray_defs_flrtvc_valid "$PTXRAY_DEFS_WORK/flrtvc.ksh" || return 1
  if [ "$PTXRAY_FLRTVC_MODE" != cache ]; then
    if [ -e "$PTXRAY_FLRTVC_CACHED" ] || [ -L "$PTXRAY_FLRTVC_CACHED" ]; then
      ptxray_defs_flrtvc_valid "$PTXRAY_FLRTVC_CACHED" || return 1
    else
      # Exclusive link publishes complete verified bytes without overwriting.
      ln "$PTXRAY_DEFS_WORK/flrtvc.ksh" "$PTXRAY_FLRTVC_CACHED" || return 1
      rm -f "$PTXRAY_DEFS_WORK/flrtvc.ksh" || return 1
      ptxray_defs_flrtvc_valid "$PTXRAY_FLRTVC_CACHED" || return 1
      ptxray_defs_copy_bounded "$PTXRAY_FLRTVC_CACHED" "$PTXRAY_DEFS_WORK/flrtvc.ksh" 1048576 || return 1
    fi
  fi
  [ "$PTXRAY_FLRTVC_DEST_ID" = "$(ptxray_defs_cache_dir_identity "$PTXRAY_FLRTVC_DEST")" ] || return 1
  # Reserve the absent output exclusively, then validate the actual staged copy.
  PTXRAY_FLRTVC_STAGE=$PTXRAY_FLRTVC_DEST/flrtvc.ksh
  (set -C; : >"$PTXRAY_FLRTVC_STAGE") 2>/dev/null || return 1
  PTXRAY_FLRTVC_STAGE_ID=$(ptxray_defs_cache_file_identity "$PTXRAY_FLRTVC_STAGE") || return 1
  ptxray_defs_copy_bounded "$PTXRAY_DEFS_WORK/flrtvc.ksh" "$PTXRAY_FLRTVC_STAGE" 1048576 || return 1
  PTXRAY_FLRTVC_STAGE_ID=$(ptxray_defs_cache_file_identity "$PTXRAY_FLRTVC_STAGE") || return 1
  ptxray_defs_flrtvc_valid "$PTXRAY_FLRTVC_STAGE" || return 1
  [ "$PTXRAY_FLRTVC_DEST_ID" = "$(ptxray_defs_cache_dir_identity "$PTXRAY_FLRTVC_DEST")" ] || return 1
  PTXRAY_FLRTVC_STAGE=
  printf 'PTXRAY-FLRTVC|1|%s|version=%s|sha256=%s\n' \
    "$PTXRAY_FLRTVC_MODE" "$PTXRAY_FLRTVC_VERSION" "$PTXRAY_FLRTVC_SHA256"
}

usage() {
  echo "usage: $0 --update|--cache|--status|--sources|--payload GENERATION SOURCE|--snapshot GENERATION DIRECTORY|--flrtvc-update DIRECTORY|--flrtvc-cache DIRECTORY" >&2
  exit 2
}

[ "$#" -gt 0 ] || usage
MODE=$1
shift
PAYLOAD_GENERATION=
PAYLOAD_SOURCE=
case "$MODE" in
  --flrtvc-update|--flrtvc-cache) [ "$#" -eq 1 ] || usage; PAYLOAD_SOURCE=$1;;
  --update|--cache|--status|--sources) [ "$#" -eq 0 ] || usage;;
  --payload)
    [ "$#" -eq 2 ] || usage
    PAYLOAD_GENERATION=$1
    PAYLOAD_SOURCE=$2
    ptxray_defs_valid_generation_name "$PAYLOAD_GENERATION" || usage
    ptxray_defs_payload_source_ok "$PAYLOAD_SOURCE" || usage
    ;;
  --snapshot)
    [ "$#" -eq 2 ] || usage
    PAYLOAD_GENERATION=$1
    PAYLOAD_SOURCE=$2
    ptxray_defs_valid_generation_name "$PAYLOAD_GENERATION" || usage
    case "$PAYLOAD_SOURCE" in /*) ;; *) usage;; esac
    ;;
  --test-fetch)
    if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -ne 1 ]; then
      echo "ptxray-defs: test hook is refused" >&2
      exit 2
    fi
    [ "$#" -eq 3 ] || [ "$#" -eq 4 ] || usage
    TEST_FETCH_URL=$1
    TEST_FETCH_OUT=$2
    TEST_FETCH_LIMIT=$3
    TEST_FETCH_HTML=
    if [ "$#" -eq 4 ]; then
      [ "$4" = reject-html ] || usage
      TEST_FETCH_HTML=$4
    fi
    case "$TEST_FETCH_LIMIT" in
      ''|*[!0-9]*) usage ;;
    esac
    [ "$TEST_FETCH_LIMIT" -gt 0 ] || usage
    ;;
  --test-select)
    if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -ne 1 ]; then
      echo "ptxray-defs: test hook is refused" >&2
      exit 2
    fi
    [ "$#" -eq 0 ] || usage
    ;;
  --test-validate)
    if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -ne 1 ]; then
      echo "ptxray-defs: test hook is refused" >&2
      exit 2
    fi
    [ "$#" -ge 1 ] || usage
    TV_KIND=$1
    shift
    TV_FILE=
    TV_OUT=
    TV_MTM=
    TV_SEED=
    TV_DATE=
    case "$TV_KIND" in
      kev|apar)
        [ "$#" -eq 1 ] || [ "$#" -eq 2 ] || usage
        TV_FILE=$1
        if [ "$#" -eq 2 ]; then
          TV_OUT=$2
        fi
        ;;
      psp)
        [ "$#" -eq 2 ] || usage
        TV_FILE=$1
        TV_OUT=$2
        ;;
      flrt-row)
        [ "$#" -eq 2 ] || [ "$#" -eq 3 ] || usage
        TV_MTM=$1
        TV_FILE=$2
        if [ "$#" -eq 3 ]; then
          TV_OUT=$3
        fi
        ;;
      flrt-assemble)
        [ "$#" -eq 3 ] || usage
        TV_FILE=$1
        TV_OUT=$2
        TV_DATE=$3
        ;;
      flrt-path)
        [ "$#" -eq 2 ] || usage
        TV_MTM=$1
        TV_SEED=$2
        ;;
      *) usage ;;
    esac
    ;;
  *) usage;;
esac

if [ -n "${PTXRAY_DEFS_TEST_NOW:-}" ]; then
  if [ "${PTXRAY_DEFS_TEST_BUILD:-0}" -ne 1 ]; then
    echo "ptxray-defs: test clock is refused" >&2
    exit 2
  fi
  printf '%s\n' "$PTXRAY_DEFS_TEST_NOW" | awk '
    $0 ~ /^[1-9][0-9]*$/ && length("" $0) <= 18 { ok = 1 }
    END { exit ok ? 0 : 1 }
  ' || { echo "ptxray-defs: test clock is invalid" >&2; exit 2; }
fi

ptxray_defs_require_identity \
  || { ptxray_defs_error 'AIX root or a resolvable IBM i session identity is required'; exit 2; }

ptxray_defs_resolve_cache || exit 3

case "$MODE" in
  --flrtvc-update|--flrtvc-cache)
    PTXRAY_FLRTVC_NOSPACE=0
    ptxray_defs_flrtvc "${MODE#--flrtvc-}" "$PAYLOAD_SOURCE" \
      || { ptxray_defs_error 'pinned FLRTVC acquisition failed; no engine staged successfully'
           [ "$PTXRAY_FLRTVC_NOSPACE" -eq 1 ] && exit "$PTXRAY_DEFS_EXIT_NOSPACE"; exit 3; }
    ;;
  --status)
    ptxray_defs_status_cmd
    ;;
  --sources)
    ptxray_defs_sources_cmd
    exit $?
    ;;
  --cache)
    ptxray_defs_refresh cache
    exit $?
    ;;
  --update)
    ptxray_defs_refresh update
    exit $?
    ;;
  --payload)
    ptxray_defs_payload_cmd "$PAYLOAD_GENERATION" "$PAYLOAD_SOURCE"
    exit $?
    ;;
  --snapshot)
    ptxray_defs_snapshot_cmd "$PAYLOAD_GENERATION" "$PAYLOAD_SOURCE"
    exit $?
    ;;
  --test-select)
    ptxray_defs_select_fetcher || PTXRAY_DEFS_FETCHER=${PTXRAY_DEFS_FETCHER:-none}
    [ -n "$PTXRAY_DEFS_FETCHER" ] || PTXRAY_DEFS_FETCHER=none
    printf 'PTXRAY_DEFS_FETCHER=%s\n' "$PTXRAY_DEFS_FETCHER"
    printf 'PTXRAY_DEFS_SCLIENT_SKIP=%s\n' "$PTXRAY_DEFS_SCLIENT_SKIP"
    printf 'PTXRAY_DEFS_SCLIENT_CA=%s\n' "$PTXRAY_DEFS_SCLIENT_CA"
    [ "$PTXRAY_DEFS_FETCHER" != none ]
    exit $?
    ;;
  --test-fetch)
    ptxray_defs_select_fetcher || { ptxray_defs_no_fetcher; exit 3; }
    ptxray_defs_fetch_one "$TEST_FETCH_URL" "$TEST_FETCH_OUT" "$TEST_FETCH_LIMIT" "$TEST_FETCH_HTML"
    PTXRAY_DEFS_TEST_FETCH_RC=$?
    printf 'PTXRAY_DEFS_FETCHER=%s\n' "$PTXRAY_DEFS_FETCHER"
    printf 'PTXRAY_DEFS_FETCH_REASON=%s\n' "$PTXRAY_DEFS_FETCH_REASON"
    printf 'PTXRAY_DEFS_FETCH_STATUS=%s\n' "$PTXRAY_DEFS_FETCH_STATUS"
    printf 'PTXRAY_DEFS_FETCH_CONTENT_TYPE=%s\n' "$PTXRAY_DEFS_FETCH_CONTENT_TYPE"
    printf 'PTXRAY_DEFS_FETCH_LAST_MODIFIED=%s\n' "$PTXRAY_DEFS_FETCH_LAST_MODIFIED"
    printf 'PTXRAY_DEFS_FETCH_CONTENT_LENGTH=%s\n' "$PTXRAY_DEFS_FETCH_CONTENT_LENGTH"
    printf 'PTXRAY_DEFS_SCLIENT_RC=%s\n' "${PTXRAY_DEFS_SCLIENT_RC:-}"
    exit "$PTXRAY_DEFS_TEST_FETCH_RC"
    ;;
  --test-validate)
    PTXRAY_DEFS_TV_RC=0
    case "$TV_KIND" in
      kev)
        ptxray_defs_validate_kev "$TV_FILE" "$TV_OUT"
        PTXRAY_DEFS_TV_RC=$?
        ;;
      apar)
        PTXRAY_DEFS_TV_TMP=${TMPDIR:-/tmp}/ptxray-defs-tv.$$
        rm -f "$PTXRAY_DEFS_TV_TMP"
        ptxray_defs_validate_apar "$TV_FILE" > "$PTXRAY_DEFS_TV_TMP"
        PTXRAY_DEFS_TV_RC=$?
        if [ "$PTXRAY_DEFS_TV_RC" -eq 0 ]; then
          PTXRAY_DEFS_APAR_GOT=$(awk '
            NR == 1 { line = $0 }
            END { if (NR != 1) exit 1; print line }
          ' "$PTXRAY_DEFS_TV_TMP") || PTXRAY_DEFS_TV_RC=1
          if [ "$PTXRAY_DEFS_TV_RC" -eq 0 ]; then
            PTXRAY_DEFS_APAR_WANT=$(printf '%s|%s' \
              "$PTXRAY_DEFS_VALIDATE_VERSION" "$PTXRAY_DEFS_VALIDATE_ASOF")
            if [ "$PTXRAY_DEFS_APAR_GOT" != "$PTXRAY_DEFS_APAR_WANT" ]; then
              PTXRAY_DEFS_VALIDATE_REASON=malformed
              PTXRAY_DEFS_TV_RC=1
            fi
          else
            PTXRAY_DEFS_VALIDATE_REASON=malformed
          fi
        fi
        rm -f "$PTXRAY_DEFS_TV_TMP"
        ;;
      psp)
        ptxray_defs_psp_to_tsv "$TV_FILE" "$TV_OUT"
        PTXRAY_DEFS_TV_RC=$?
        ;;
      flrt-row)
        PTXRAY_DEFS_TV_TMP=${TMPDIR:-/tmp}/ptxray-defs-tv.$$
        rm -f "$PTXRAY_DEFS_TV_TMP"
        ptxray_defs_flrt_row "$TV_MTM" "$TV_FILE" > "$PTXRAY_DEFS_TV_TMP"
        PTXRAY_DEFS_TV_RC=$?
        if [ "$PTXRAY_DEFS_TV_RC" -eq 0 ] && [ -n "$TV_OUT" ]; then
          ptxray_defs_write_mode600 "$TV_OUT" "$PTXRAY_DEFS_TV_TMP" || PTXRAY_DEFS_TV_RC=$?
        fi
        rm -f "$PTXRAY_DEFS_TV_TMP"
        ;;
      flrt-assemble)
        ptxray_defs_flrt_assemble "$TV_FILE" "$TV_OUT" "$TV_DATE"
        PTXRAY_DEFS_TV_RC=$?
        ;;
      flrt-path)
        ptxray_defs_flrt_request_path "$TV_MTM" "$TV_SEED" >/dev/null
        PTXRAY_DEFS_TV_RC=$?
        if [ "$PTXRAY_DEFS_TV_RC" -eq 0 ]; then
          printf 'OK path=%s\n' "$PTXRAY_DEFS_FLRT_PATH"
          exit 0
        fi
        printf 'FAIL reason=%s\n' "$PTXRAY_DEFS_VALIDATE_REASON"
        exit 1
        ;;
      *) usage ;;
    esac
    if [ "$PTXRAY_DEFS_TV_RC" -eq 0 ]; then
      printf 'OK rows=%s version=%s as_of=%s\n' \
        "$PTXRAY_DEFS_VALIDATE_ROWS" \
        "$PTXRAY_DEFS_VALIDATE_VERSION" \
        "$PTXRAY_DEFS_VALIDATE_ASOF"
      exit 0
    fi
    printf 'FAIL reason=%s\n' "$PTXRAY_DEFS_VALIDATE_REASON"
    exit 1
    ;;
  *)
    echo "ptxray-defs: definitions command is unavailable" >&2
    exit 3
    ;;
esac
