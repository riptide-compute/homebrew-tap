#!/bin/bash
# update-0.4.1.sh: move Formula/raya.rb and Formula/riptorch.rb to 0.4.1 and set their sha256 values.
#   raya.rb:     from the raya v0.4.1 SHA256SUMS: the draft's asset when the draft exists, else the staged
#                RAYA_SUMS_S3 (default s3://riptide-linux-build-783764583133/release-0.4.1/raya/SHA256SUMS)
#   riptorch.rb: from RIPTORCH_SUMS (the staged wheels' dist/SHA256SUMS; the PyPI files are those wheels)
#
#   ./update-0.4.1.sh            dry run (default): show what would change
#   ./update-0.4.1.sh --write    apply, ruby -c both formulae, commit locally on branch release/0.4.1
#
# The zip layout check (one top folder raya-sdk/, bin/raya, no bin/dart) reads the draft's zips; without a draft it
# is skipped with a note (the publish preflight and downloads-stage.sh check the same zips).
# Never pushes: publish-0.4.1.sh --publish --only tap pushes release/0.4.1 to main. Never prompts. Bash 3.2 compatible.
set -Eeuo pipefail

VERSION=0.4.1
TAG=v0.4.1
OLD=0.4.0
REPO=riptide-compute/raya
TAP_DIR=$(cd "$(dirname "$0")" && pwd)
FORMULA=$TAP_DIR/Formula/raya.rb
RFORMULA=$TAP_DIR/Formula/riptorch.rb
RAYA_SUMS_S3=${RAYA_SUMS_S3:-s3://riptide-linux-build-783764583133/release-$VERSION/raya/SHA256SUMS}
RIPTORCH_SUMS=${RIPTORCH_SUMS:-}
export AWS_PROFILE=${AWS_PROFILE:-s7} AWS_PAGER=""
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

HAVE_DRAFT=0
if gh release download "$TAG" -R "$REPO" -p SHA256SUMS -O "$SUMS" >/dev/null 2>&1; then HAVE_DRAFT=1; echo "SHA256SUMS from $REPO $TAG:"
else aws s3 cp --only-show-errors "$RAYA_SUMS_S3" "$SUMS" </dev/null; echo "SHA256SUMS from $RAYA_SUMS_S3 (no $TAG draft yet):"; fi
sed 's/^/  /' "$SUMS"

# 0.4.1: version + url bump first (0.4.0 -> 0.4.1 in version "..." and every download url)
sed -e "s/version \"$OLD\"/version \"$VERSION\"/" -e "s#/download/v$OLD/raya-$OLD-#/download/$TAG/raya-$VERSION-#" "$FORMULA" >"$TMP/raya.in.rb"
# Rewrite: for every url line naming raya-$VERSION-<platform>.zip, set the next sha256 line to that file's sum.
awk -v sums="$SUMS" -v ver="$VERSION" '
  BEGIN { while ((getline l < sums) > 0) { split(l, p, /[ \t]+/); f = p[2]; sub(/^\*/, "", f); s[f] = p[1] } }
  {
    if (match($0, "raya-" ver "-[a-z0-9]+-[a-z0-9]+\\.zip")) { want = substr($0, RSTART, RLENGTH); if (!(want in s)) { print "MISSING " want > "/dev/stderr"; bad = 1 } }
    else if (want != "" && $0 ~ /^ *sha256 "/) { if (want in s) sub(/sha256 "[^"]*"/, "sha256 \"" s[want] "\""); want = "" }
    print
  }
  END { exit bad }
' "$TMP/raya.in.rb" >"$TMP/raya.rb" || { echo "SHA256SUMS lacks a file the formula names; formula not changed" >&2; exit 1; }

# Layout (channels/RAYA-LAYOUT-0.4.0.md): every zip the formula names must have exactly one top folder, raya-sdk/,
# with bin/raya and no bin/dart. Homebrew unpacks into that folder, so the formula itself never names it. Only each
# zip's central directory is read (HTTP range requests on the release asset, a few KB each; nothing is downloaded whole).
EXPECT_TOP=${EXPECT_TOP:-raya-sdk}
if [ "$HAVE_DRAFT" = 1 ]; then
gh release view "$TAG" -R "$REPO" --json assets -q '.assets[]|"\(.name)\t\(.apiUrl)\t\(.size)"' >"$TMP/assets.tsv"
grep -o "raya-$VERSION-[a-z0-9]*-[a-z0-9]*\\.zip" "$TMP/raya.rb" | sort -u >"$TMP/zips.txt"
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
else echo "note: no $TAG draft yet: zip layout check skipped (re-run after the draft has its zips)"; fi

# riptorch.rb: version + wheel urls + per-arch sha256 from the staged dist/SHA256SUMS
cp "$RFORMULA" "$TMP/riptorch.rb"
if [ -n "$RIPTORCH_SUMS" ]; then
  case "$RIPTORCH_SUMS" in s3://*) aws s3 cp --only-show-errors "$RIPTORCH_SUMS" "$TMP/RSUMS" </dev/null ;; *) cp "$RIPTORCH_SUMS" "$TMP/RSUMS" ;; esac
  sed -e "s/version \"$OLD\"/version \"$VERSION\"/" -e "s#/riptorch-$OLD-py3-none-#/riptorch-$VERSION-py3-none-#" "$RFORMULA" >"$TMP/riptorch.in.rb"
  awk -v sums="$TMP/RSUMS" -v ver="$VERSION" '
    BEGIN { while ((getline l < sums) > 0) { split(l, p, /[ \t]+/); f = p[2]; sub(/^\*/, "", f); s[f] = p[1] } }
    {
      if (match($0, "riptorch-" ver "-py3-none-[a-z0-9_]+\\.whl")) { want = substr($0, RSTART, RLENGTH); if (!(want in s)) { print "MISSING " want > "/dev/stderr"; bad = 1 } }
      else if (want != "" && $0 ~ /^ *sha256 "/) { if (want in s) sub(/sha256 "[^"]*"/, "sha256 \"" s[want] "\""); want = "" }
      print
    }
    END { exit bad }
  ' "$TMP/riptorch.in.rb" >"$TMP/riptorch.rb" || { echo "RIPTORCH_SUMS lacks a wheel the formula names; nothing changed" >&2; exit 1; }
else echo "note: RIPTORCH_SUMS not set: riptorch.rb left at its current version"; fi

if cmp -s "$FORMULA" "$TMP/raya.rb" && cmp -s "$RFORMULA" "$TMP/riptorch.rb"; then echo "formulae already match: nothing to do"; exit 0; fi
echo "changes:"
diff -u "$FORMULA" "$TMP/raya.rb" | sed 's/^/  /' || true
diff -u "$RFORMULA" "$TMP/riptorch.rb" | sed 's/^/  /' || true

if [ "$MODE" = dry ]; then echo "dry run: re-run with --write to apply and commit (no push)"; exit 0; fi

ruby -c "$TMP/raya.rb" >/dev/null
ruby -c "$TMP/riptorch.rb" >/dev/null
[ "$(git -C "$TAP_DIR" rev-parse --abbrev-ref HEAD)" = "release/$VERSION" ] || { echo "tap is not on branch release/$VERSION; nothing written" >&2; exit 1; }
cp "$TMP/raya.rb" "$FORMULA"
cp "$TMP/riptorch.rb" "$RFORMULA"
git -C "$TAP_DIR" add Formula/raya.rb Formula/riptorch.rb
git -C "$TAP_DIR" commit -q -m "Raya + Riptorch $VERSION: version, urls and sha256 from the staged $VERSION SHA256SUMS"
echo "committed $(git -C "$TAP_DIR" rev-parse --short HEAD) (not pushed)"
