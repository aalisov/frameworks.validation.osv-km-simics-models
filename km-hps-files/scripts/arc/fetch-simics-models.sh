#!/usr/bin/env bash
# Download osv-km-simics-models tarball from the OSBV web share and unpack to hotel.
#
#   # bootstrap (no local git/rsync needed):
#   curl -fsSL http://alisubun1.sj.altera.com/osbv-yo/KM/latest/simics-models/fetch-simics-models.sh \
#     | bash -s -- --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest
#
#   # or from an already-unpacked kit / project:
#   ./scripts/arc/fetch-simics-models.sh --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest
#
# Env defaults: WS=$HOTEL/km-simics, MODELS=$WS/osv-km-simics-models
set -euo pipefail

die() { echo "ERROR: $*" >&2; exit 1; }
info() { echo "$*"; }

WS="${WS:-${HOTEL:-}/km-simics}"
FROM="${KM_OSBV_FROM:-http://alisubun1.sj.altera.com/osbv-yo/KM}"
DATE="${KM_OSBV_DATE:-latest}"
MODELS=""
CACHE=""
FORCE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --from) FROM="${2:?}"; shift 2 ;;
    --date) DATE="${2:?}"; shift 2 ;;
    --ws) WS="${2:?}"; shift 2 ;;
    --out|--models) MODELS="${2:?}"; shift 2 ;;
    --cache) CACHE="${2:?}"; shift 2 ;;
    --force) FORCE=1; shift ;;
    -h|--help)
      sed -n '2,16p' "$0"
      exit 0
      ;;
    *) die "unknown arg: $1" ;;
  esac
done

[[ -n "$WS" ]] || die "set WS or HOTEL"
WS="${WS%/}"
FROM="${FROM%/}"
MODELS="${MODELS:-$WS/osv-km-simics-models}"
CACHE="${CACHE:-${KM_ARTIFACT_CACHE:-$WS/cache/KM}/simics-models/$DATE}"
mkdir -p "$CACHE" "$WS"

tarball="$CACHE/osv-km-simics-models.tar.gz"
url="$FROM/$DATE/simics-models/osv-km-simics-models.tar.gz"
sums_url="$FROM/$DATE/simics-models/SHA256SUMS"

info "[fetch] $url"
info "[fetch] cache=$CACHE"

# Prefer curl; fall back to wget
download() {
  local u="$1" o="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 --retry-delay 2 -o "$o" "$u"
  elif command -v wget >/dev/null 2>&1; then
    wget -O "$o" "$u"
  else
    die "need curl or wget"
  fi
}

download "$url" "$tarball.tmp"
mv -f "$tarball.tmp" "$tarball"

if download "$sums_url" "$CACHE/SHA256SUMS" 2>/dev/null; then
  expect=$(awk '/osv-km-simics-models\.tar\.gz/{print $1; exit}' "$CACHE/SHA256SUMS" || true)
  if [[ -n "$expect" ]]; then
    got=$(sha256sum "$tarball" | awk '{print $1}')
    [[ "$got" == "$expect" ]] || die "sha256 mismatch: got $got want $expect"
    info "[fetch] sha256 OK"
  fi
else
  info "[fetch] WARN: no SHA256SUMS next to tarball (skipping verify)"
fi

if [[ -e "$MODELS" && $FORCE -eq 0 ]]; then
  bak="$MODELS.bak.$(date +%Y%m%d%H%M%S)"
  info "[fetch] moving existing $MODELS -> $bak"
  mv "$MODELS" "$bak"
elif [[ -e "$MODELS" && $FORCE -eq 1 ]]; then
  rm -rf "$MODELS"
fi

tar -xzf "$tarball" -C "$WS"
[[ -d "$MODELS" ]] || die "unpack did not create $MODELS"
[[ -x "$MODELS/setup-into-simics-project.sh" ]] || die "missing setup script in $MODELS"
[[ -f "$MODELS/PACKED.txt" ]] && info "[fetch] $(tr '\n' ' ' < "$MODELS/PACKED.txt")"
info "[fetch] ready: $MODELS"
echo "MODELS=$MODELS"
