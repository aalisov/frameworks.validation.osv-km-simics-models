#!/usr/bin/env bash
# Publish osv-km-simics-models tarball next to an OSBV web drop.
#
# This is the ONLY script that packs/publishes the Simics models kit.
# Do not confuse with publish-km-artifacts.sh (OSBV/emul boot images).
#
#   ./km-hps-files/scripts/artifacts/publish-simics-models.sh \
#     --dest /DISK1/nfs/webdata/osbv-yo/KM --latest
#
#   # under sudo, pass an absolute --repo (or rely on SUDO_USER lookup):
#   sudo ./km-hps-files/scripts/artifacts/publish-simics-models.sh \
#     --dest /DISK1/nfs/webdata/osbv-yo/KM --latest \
#     --repo /home/alisov/osbv_simics/frameworks.validation.osv-km-simics-models
#
# Writes:
#   $DEST/$DATE/simics-models/osv-km-simics-models.tar.gz
#   $DEST/$DATE/simics-models/SHA256SUMS
#   $DEST/$DATE/simics-models/MANIFEST.txt
#   $DEST/$DATE/simics-models/fetch-simics-models.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
die() { echo "ERROR: $*" >&2; exit 1; }
info() { echo "$*"; }

DEST=""
DATE="$(date +%F)"
LATEST=0
REPO=""

usage() {
  sed -n '2,22p' "$0"
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dest) DEST="${2:?}"; shift 2 ;;
    --date) DATE="${2:?}"; shift 2 ;;
    --latest) LATEST=1; shift ;;
    --repo|--models-repo) REPO="${2:?}"; shift 2 ;;
    -h|--help) usage ;;
    *) die "unknown arg: $1 (try --help)" ;;
  esac
done

[[ -n "$DEST" ]] || die "--dest is required"
DEST="${DEST%/}"
[[ -d "$DEST" ]] || die "--dest must exist: $DEST"
[[ -w "$DEST" ]] || die "--dest not writable: $DEST"
[[ "$DATE" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || die "bad --date: $DATE"

resolve_repo() {
  local c
  if [[ -n "$REPO" ]]; then
    printf '%s\n' "$REPO"
    return 0
  fi
  # Script lives in <repo>/km-hps-files/scripts/artifacts/
  c="$(cd "$HERE/../../.." && pwd)"
  if [[ -f "$c/setup-into-simics-project.sh" ]]; then
    printf '%s\n' "$c"
    return 0
  fi
  # sudo: $HOME becomes /root — prefer invoking user
  if [[ -n "${SUDO_USER:-}" ]]; then
    c="$(getent passwd "$SUDO_USER" | cut -d: -f6)/osbv_simics/frameworks.validation.osv-km-simics-models"
    if [[ -f "$c/setup-into-simics-project.sh" ]]; then
      printf '%s\n' "$c"
      return 0
    fi
  fi
  for c in \
    "${HOME}/osbv_simics/frameworks.validation.osv-km-simics-models" \
    /home/alisov/osbv_simics/frameworks.validation.osv-km-simics-models
  do
    if [[ -f "$c/setup-into-simics-project.sh" ]]; then
      printf '%s\n' "$c"
      return 0
    fi
  done
  return 1
}

REPO="$(resolve_repo)" || die "cannot find models repo; pass --repo /path/to/frameworks.validation.osv-km-simics-models"
[[ -f "$REPO/setup-into-simics-project.sh" ]] || die "bad --repo: $REPO"
PACK="$HERE/pack-simics-models.sh"
[[ -x "$PACK" ]] || die "missing $PACK"
FETCH="$HERE/../arc/fetch-simics-models.sh"

drop="$DEST/$DATE/simics-models"
mkdir -p "$drop"
find "$drop" -mindepth 1 -maxdepth 1 -exec rm -rf {} +

info "publish-simics-models: repo=$REPO"
info "publish-simics-models: dest=$drop"

out_line=$("$PACK" --repo "$REPO" --out "$drop/osv-km-simics-models.tar.gz" \
  | tee /dev/stderr | grep '^PACK_' || true)
sha=$(printf '%s\n' "$out_line" | sed -n 's/^PACK_SHA256=//p' | tail -1)
git_rev=$(printf '%s\n' "$out_line" | sed -n 's/^PACK_GIT=//p' | tail -1)
[[ -f "$drop/osv-km-simics-models.tar.gz" ]] || die "pack failed"
[[ -n "$sha" ]] || sha=$(sha256sum "$drop/osv-km-simics-models.tar.gz" | awk '{print $1}')

printf '%s  %s\n' "$sha" "osv-km-simics-models.tar.gz" > "$drop/SHA256SUMS"
if [[ -f "$FETCH" ]]; then
  cp -a "$FETCH" "$drop/fetch-simics-models.sh"
  chmod +x "$drop/fetch-simics-models.sh"
fi
{
  echo "date: $DATE"
  echo "published: $(date -Is)"
  echo "models_git: ${git_rev:-unknown}"
  echo "models_repo: $REPO"
  echo "tarball: osv-km-simics-models.tar.gz"
  echo "sha256: $sha"
} > "$drop/MANIFEST.txt"

# Refresh top-level MANIFEST fragment if present / create stub entry
top="$DEST/$DATE/MANIFEST.txt"
if [[ -f "$top" ]]; then
  # Drop prior [simics-models] section then append
  awk '
    BEGIN{skip=0}
    /^\[simics-models\]/{skip=1; next}
    /^\[/{skip=0}
    skip==0{print}
  ' "$top" > "$top.tmp" || true
  {
    cat "$top.tmp"
    echo "[simics-models]"
    awk '{print $1 "  simics-models/" $2}' "$drop/SHA256SUMS"
    echo ""
  } > "$top"
  rm -f "$top.tmp"
  info "Updated $top"
else
  {
    echo "date: $DATE"
    echo "published: $(date -Is)"
    echo ""
    echo "[simics-models]"
    awk '{print $1 "  simics-models/" $2}' "$drop/SHA256SUMS"
    echo ""
  } > "$top"
fi

if [[ $LATEST -eq 1 ]]; then
  ln -sfn "$DATE" "$DEST/latest"
  info "Updated $DEST/latest -> $DATE"
fi

info "Published simics-models → $drop"
ls -la "$drop"
