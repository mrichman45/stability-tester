#!/usr/bin/env bash
# Checks the packages installed from outside the official repos and reports which are out of date.
#
#   ./check-updates.sh           report only (changes nothing)
#   ./check-updates.sh --build   also rebuild out-of-date local packages into a local pacman repo
#
# Installing is left to `paru -Syu` afterwards, so this script never runs sudo.
# One-time setup for --build (the repo lives in /srv because pacman's download user cannot read
# a home folder that is closed to others):
#   sudo mkdir -p /srv/nyarch-local && sudo chown "$USER" /srv/nyarch-local
# and add this to /etc/pacman.conf above the first [section] header:
#   [nyarch-local]
#   SigLevel = Optional TrustAll
#   Server = file:///srv/nyarch-local
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="${NYARCH_REPO:-/srv/nyarch-local}"
BUILD=0
[ "${1:-}" = "--build" ] && BUILD=1

# Packages built from this repo: "name|folder that holds its PKGBUILD"
LOCAL=(
  "nyarch-customize-kde|$ROOT/alternatives/nyarch-kde/customize"
  "plasma-splash-nyarch|$ROOT/alternatives/nyarch-kde/plasma-splash"
  "plymouth-theme-nyarch-logo|$ROOT/alternatives/nyarch-kde/plymouth"
)

# Packages from your GitHub repos, "name|folder of a local clone". Add them here once their
# folders are known; until then the script says they aren't checked.
GITHUB=()

installed_ver() { pacman -Q "$1" 2>/dev/null | awk '{print $2}' || true; }

build_local() {   # build_local NAME DIR
  local name="$1" dir="$2" work
  work="$(mktemp -d)"
  cp -r "$dir"/. "$work"/
  (cd "$work" && makepkg -f --noconfirm)
  mkdir -p "$REPO"
  cp "$work"/"$name"-*.pkg.tar.* "$REPO"/
  repo-add -q "$REPO/nyarch-local.db.tar.zst" "$REPO/$name"-*.pkg.tar.*
  # pacman reads nyarch-local.db and nyarch-local.files, which must link to the .tar.zst files
  ln -sf nyarch-local.db.tar.zst "$REPO/nyarch-local.db"
  ln -sf nyarch-local.files.tar.zst "$REPO/nyarch-local.files"
  rm -rf "$work"
  echo "   built into $REPO"
}

echo "== Local packages (built from stability-tester) =="
for entry in "${LOCAL[@]}"; do
  name="${entry%%|*}"
  dir="${entry#*|}"
  want="$(bash -c "cd '$dir' && source ./PKGBUILD && echo \"\$pkgver-\$pkgrel\"")"
  have="$(installed_ver "$name")"
  if [ -z "$have" ]; then
    echo "  $name: not installed (PKGBUILD says $want)"
  elif [ "$have" = "$want" ]; then
    echo "  $name: up to date ($have)"
  else
    echo "  $name: OUT OF DATE  installed $have, PKGBUILD $want"
    [ "$BUILD" = 1 ] && build_local "$name" "$dir"
  fi
done

echo
echo "== AUR packages =="
if command -v paru >/dev/null 2>&1; then
  paru -Qua || echo "  (none out of date)"
else
  echo "  paru isn't installed"
fi

echo
echo "== GitHub packages =="
if [ "${#GITHUB[@]}" -eq 0 ]; then
  echo "  not checked yet: catgirldownloaderqt-git, er-save-manager, kcm-webcam (their folders aren't configured)"
fi
for entry in "${GITHUB[@]+"${GITHUB[@]}"}"; do
  name="${entry%%|*}"
  dir="${entry#*|}"
  upstream="$(git -C "$dir" ls-remote origin HEAD | cut -f1)"
  echo "  $name: upstream HEAD ${upstream:0:7} (compare with the installed build by hand for -git packages)"
done

echo
if [ "$BUILD" = 1 ]; then
  echo "Next: sudo pacman -Syu (or paru -Syu) to install the rebuilt packages."
else
  echo "Next: ./check-updates.sh --build to rebuild the out-of-date local packages, then paru -Syu."
fi
