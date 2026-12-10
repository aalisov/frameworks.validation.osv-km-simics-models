#!/usr/bin/env bash
# Pack frameworks.validation.osv-km-simics-models for the OSBV web share.
#
#   ./km-hps-files/scripts/artifacts/pack-simics-models.sh
#   ./km-hps-files/scripts/artifacts/pack-simics-models.sh --out /tmp/osv-km-simics-models.tar.gz
#
# Output is a .tar.gz whose top-level directory is osv-km-simics-models/
# (setup script, modules, patches, km-hps-files, docs). Build products and .git are omitted.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
# artifacts/ -> scripts/ -> km-hps-files/ -> repo root
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
OUT=""
NAME="osv-km-simics-models"

die() { echo "ERROR: $*" >&2; exit 1; }
info() { echo "$*"; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --out) OUT="${2:?}"; shift 2 ;;
    --repo) REPO_ROOT="${2:?}"; shift 2 ;;
    -h|--help)
      sed -n '2,12p' "$0"
      exit 0
      ;;
    *) die "unknown arg: $1" ;;
  esac
done

[[ -f "$REPO_ROOT/setup-into-simics-project.sh" ]] || die "not a models repo: $REPO_ROOT"
[[ -d "$REPO_ROOT/km-hps-files" ]] || die "missing km-hps-files in $REPO_ROOT"

if [[ -z "$OUT" ]]; then
  OUT="${TMPDIR:-/tmp}/${NAME}.tar.gz"
fi
OUT="$(readlink -f "$(dirname "$OUT")")/$(basename "$OUT")"
mkdir -p "$(dirname "$OUT")"

git_rev="nogit"
if git -C "$REPO_ROOT" rev-parse --short HEAD >/dev/null 2>&1; then
  git_rev="$(git -C "$REPO_ROOT" rev-parse --short HEAD)"
fi

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
dst="$stage/$NAME"
mkdir -p "$dst"

# Curated tree — keep source + scripts; drop build products and VCS
rsync -a \
  --exclude='.git/' \
  --exclude='linux64/' \
  --exclude='*.so' \
  --exclude='*.o' \
  --exclude='*.d' \
  --exclude='.dmldep' \
  --exclude='__pycache__/' \
  --exclude='*.pyc' \
  --exclude='.module-backups/' \
  --exclude='*.bak.*' \
  "$REPO_ROOT/" "$dst/"

# Small stamp for consumers
{
  echo "name: $NAME"
  echo "packed: $(date -Is)"
  echo "host: $(hostname -f 2>/dev/null || hostname)"
  echo "git: $git_rev"
  echo "repo: $REPO_ROOT"
} > "$dst/PACKED.txt"

tar -C "$stage" -czf "$OUT" "$NAME"
sha=$(sha256sum "$OUT" | awk '{print $1}')
info "Packed $OUT"
info "  size=$(du -h "$OUT" | awk '{print $1}') sha256=$sha git=$git_rev"
# Machine-readable for publish scripts
echo "PACK_OUT=$OUT"
echo "PACK_SHA256=$sha"
echo "PACK_GIT=$git_rev"
