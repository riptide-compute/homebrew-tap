#!/bin/bash
# update-0.4.0.sh: refresh the sha256 values in Formula/raya.rb from the raya v0.4.0 release's SHA256SUMS asset
# (the draft before publish, the public release after; that file is what users download).
#
#   ./update-0.4.0.sh            dry run (default): download SHA256SUMS, show what would change
#   ./update-0.4.0.sh --write    apply the change, ruby -c the formula, commit locally on main
#
# Never pushes (publish-0.4.0.sh --publish --only tap does that). Never prompts. Bash 3.2 compatible.
set -Eeuo pipefail

VERSION=0.4.0
TAG=v0.4.0
REPO=riptide-compute/raya
TAP_DIR=$(cd "$(dirname "$0")" && pwd)
FORMULA=$TAP_DIR/Formula/raya.rb
export GH_PROMPT_DISABLED=1 GIT_TERMINAL_PROMPT=0

MODE=dry
case "${1:-}" in
  "") ;;
  --write) MODE=write ;;
  -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) echo "unknown argument: $1 (use --write or nothing)" >&2; exit 2 ;;
esac

TMP=$(mktemp -d "${TMPDIR:-/tmp}/raya-tap-update.XXXXXX")
trap 'rm -rf "${TMP:?}"' EXIT
SUMS=$TMP/SHA256SUMS

gh release download "$TAG" -R "$REPO" -p SHA256SUMS -O "$SUMS" >/dev/null
echo "SHA256SUMS from $REPO $TAG:"
sed 's/^/  /' "$SUMS"

# Rewrite: for every url line naming raya-$VERSION-<platform>.zip, set the next sha256 line to that file's sum.
awk -v sums="$SUMS" -v ver="$VERSION" '
  BEGIN { while ((getline l < sums) > 0) { split(l, p, /[ \t]+/); f = p[2]; sub(/^\*/, "", f); s[f] = p[1] } }
  {
    if (match($0, "raya-" ver "-[a-z0-9]+-[a-z0-9]+\\.zip")) { want = substr($0, RSTART, RLENGTH); if (!(want in s)) { print "MISSING " want > "/dev/stderr"; bad = 1 } }
    else if (want != "" && $0 ~ /^ *sha256 "/) { if (want in s) sub(/sha256 "[^"]*"/, "sha256 \"" s[want] "\""); want = "" }
    print
  }
  END { exit bad }
' "$FORMULA" >"$TMP/raya.rb" || { echo "SHA256SUMS lacks a file the formula names; formula not changed" >&2; exit 1; }

if cmp -s "$FORMULA" "$TMP/raya.rb"; then echo "formula sums already match: nothing to do"; exit 0; fi
echo "changes:"
diff -u "$FORMULA" "$TMP/raya.rb" | sed 's/^/  /' || true

if [ "$MODE" = dry ]; then echo "dry run: re-run with --write to apply and commit (no push)"; exit 0; fi

ruby -c "$TMP/raya.rb" >/dev/null
cp "$TMP/raya.rb" "$FORMULA"
[ "$(git -C "$TAP_DIR" rev-parse --abbrev-ref HEAD)" = main ] || { echo "tap is not on main; formula written but not committed" >&2; exit 1; }
git -C "$TAP_DIR" add Formula/raya.rb
git -C "$TAP_DIR" commit -q -m "Raya $VERSION: refresh sha256 from the $TAG SHA256SUMS"
echo "committed $(git -C "$TAP_DIR" rev-parse --short HEAD) (not pushed)"
