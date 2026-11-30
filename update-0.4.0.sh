#!/bin/bash
# update-0.4.0.sh: refresh the sha256 values in Formula/raya.rb from the raya v0.4.0 release's SHA256SUMS asset
# (the draft before publish, the public release after; that file is what users download).
#
#   ./update-0.4.0.sh            dry run (default): download SHA256SUMS, show what would change
#   ./update-0.4.0.sh --write    apply the change, ruby -c the formula, commit locally on main
#
# Also checks every zip the formula names has the final layout (one top folder raya-sdk/, bin/raya, no bin/dart;
# EXPECT_TOP=dart-sdk for the pre-branding zips). Never pushes (publish-0.4.0.sh --publish --only tap does that).
# Never prompts. Bash 3.2 compatible.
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

# Layout (channels/RAYA-LAYOUT-0.4.0.md): every zip the formula names must have exactly one top folder, raya-sdk/,
# with bin/raya and no bin/dart. Homebrew unpacks into that folder, so the formula itself never names it. Only each
# zip's central directory is read (HTTP range requests on the release asset, a few KB each; nothing is downloaded whole).
EXPECT_TOP=${EXPECT_TOP:-raya-sdk}
gh release view "$TAG" -R "$REPO" --json assets -q '.assets[]|"\(.name)\t\(.apiUrl)\t\(.size)"' >"$TMP/assets.tsv"
grep -o "raya-$VERSION-[a-z0-9]*-[a-z0-9]*\\.zip" "$FORMULA" | sort -u >"$TMP/zips.txt"
GH_TOKEN_FOR_LAYOUT=$(gh auth token) EXPECT_TOP=$EXPECT_TOP python3 -I - "$TMP/assets.tsv" "$TMP/zips.txt" <<'PY' || { echo "layout check failed; formula not changed" >&2; exit 1; }
import os, struct, sys, urllib.request, urllib.error
tok = os.environ["GH_TOKEN_FOR_LAYOUT"]; expect = os.environ["EXPECT_TOP"]
assets = {l.split("\t")[0]: l.rstrip("\n").split("\t")[1:] for l in open(sys.argv[1]) if "\t" in l}
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k): return None
def signed(api):  # the asset API answers with a redirect to a short-lived download URL (which takes Range, no auth)
    r = urllib.request.Request(api, headers={"Authorization": "Bearer " + tok, "Accept": "application/octet-stream"})
    try: urllib.request.build_opener(NoRedirect).open(r, timeout=60); raise SystemExit("no redirect for " + api)
    except urllib.error.HTTPError as e:
        if e.code in (301, 302, 303, 307, 308): return e.headers["Location"]
        raise
def rng(url, spec):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"Range": "bytes=" + spec}), timeout=120).read()
bad = 0
for z in [l.strip() for l in open(sys.argv[2]) if l.strip()]:
    if z not in assets: print(f"  {z}: not on the release"); bad = 1; continue
    api, total = assets[z][0], int(assets[z][1])  # the download host takes only first-last ranges, not suffix ones
    url = signed(api); tail = rng(url, f"{max(0, total - 70000)}-{total - 1}"); i = tail.rfind(b"PK\x05\x06")
    if i < 0: print(f"  {z}: no zip end record"); bad = 1; continue
    n, size, off = struct.unpack("<HII", tail[i + 10:i + 20])
    if off == 0xFFFFFFFF or size == 0xFFFFFFFF:  # zip64
        j = tail.rfind(b"PK\x06\x06"); n, size, off = struct.unpack("<QQQ", tail[j + 32:j + 56])
    cd = rng(url, f"{off}-{off + size - 1}"); names = []; p = 0
    while p + 46 <= len(cd) and cd[p:p + 4] == b"PK\x01\x02":
        ln, le, lc = struct.unpack("<HHH", cd[p + 28:p + 34]); names.append(cd[p + 46:p + 46 + ln].decode("utf-8", "replace")); p += 46 + ln + le + lc
    tops = sorted({x.split("/")[0] for x in names})
    bins = sorted({x.split("/")[2] for x in names if x.count("/") == 2 and x.split("/")[1] == "bin" and x.split("/")[2]})
    ok = tops == [expect] and f"{expect}/bin/raya" in names and (expect != "raya-sdk" or not any(b in ("dart", "dart.exe") for b in bins))
    print(f"  {z}: {len(names)} entries, top {tops}, bin {bins}: {'ok' if ok else 'NOT the ' + expect + '/ layout'}")
    bad |= not ok
sys.exit(bad)
PY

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
