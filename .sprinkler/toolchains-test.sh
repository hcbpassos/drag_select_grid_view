#!/usr/bin/env bash
# Tests for .sprinkler/toolchains.sh with stubs: no download, no Flutter, no root. curl serves a fake release list
# and a fake Flutter archive (a git repo whose bin/flutter and bin/dart only record how they were called), and
# PROJECT_AS_USER runs commands as the caller in an empty environment, as the box's does for the project's user.
#   bash .sprinkler/toolchains-test.sh
# Everything runs in a throwaway folder. Prints one line per check and exits 1 if any failed.
set -u
S=$(readlink -f "$(dirname "$0")/toolchains.sh")
T=$(mktemp -d /tmp/toolchains-test.XXXX); trap 'chmod -R u+w "$T" 2>/dev/null; rm -rf "$T"' EXIT
pass=0; fail=0
ok() { pass=$((pass + 1)); echo "ok   $1"; }
no() { fail=$((fail + 1)); echo "FAIL $1${2:+: $2}"; }
expect() { if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "got [$2], want [$3]"; fi; }
g() { env -i PATH=/usr/bin:/bin HOME="$T" GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t git "$@"; }

CALLS=$T/calls.log; mkdir -p "$T/stub" "$T/srv" "$T/home"
# A fake Flutter release <version>: an archive with flutter/ (a git repo) and its entry in the release list.
release() {
  local v=$1 d=$T/build-$1
  mkdir -p "$d/flutter/bin"
  for tool in flutter dart; do
    cat >"$d/flutter/bin/$tool" <<SH
#!/bin/bash
# Records each call; refuses one that didn't come through PROJECT_AS_USER (root must never run the SDK).
[ -n "\${AS_CALL:-}" ] || { echo "$tool NOT-AS-USER \$*" >>"$CALLS"; exit 99; }
echo "$tool \$*" >>"$CALLS"
case "\$1" in create) mkdir -p "\${@: -1}" ;; test) [ ! -e "$T/fail-test" ] ;; esac
SH
    chmod +x "$d/flutter/bin/$tool"
  done
  echo "$v" >"$d/flutter/version"
  g -C "$d/flutter" init -q && g -C "$d/flutter" add -A && g -C "$d/flutter" commit -qm "$v"
  tar -cJf "$T/srv/flutter_linux_$v-stable.tar.xz" -C "$d" flutter
  HASH=$(g -C "$d/flutter" rev-parse HEAD); SUM=$(sha256sum <"$T/srv/flutter_linux_$v-stable.tar.xz" | cut -c1-64)
  python3 - "$v" "$HASH" "$SUM" >"$T/srv/releases_linux.json" <<'PY'
import json, sys
v, h, s = sys.argv[1:]
print(json.dumps({"base_url": "https://example.invalid/releases", "current_release": {"stable": h, "beta": "0" * 40},
  "releases": [{"hash": "0" * 40, "channel": "beta", "version": "9.9.9-pre", "archive": "beta/linux/x.tar.xz", "sha256": "1" * 64},
               {"hash": h, "channel": "stable", "version": v, "dart_sdk_arch": "arm64", "archive": f"stable/linux/flutter_linux_arm64_{v}-stable.tar.xz", "sha256": "2" * 64},
               {"hash": h, "channel": "stable", "version": v, "dart_sdk_arch": "x64", "archive": f"stable/linux/flutter_linux_{v}-stable.tar.xz", "sha256": s}]}))
PY
}
# curl: the release list and the archives from $T/srv, each call recorded.
cat >"$T/stub/curl" <<SH
#!/bin/bash
out=""; url=""
while [ \$# -gt 0 ]; do case \$1 in -o) out=\$2; shift 2 ;; --retry|--max-time) shift 2 ;; -*) shift ;; *) url=\$1; shift ;; esac; done
echo "curl \$url" >>"$T/curl.log"
cp "$T/srv/\$(basename "\$url")" "\$out" 2>/dev/null
SH
chmod +x "$T/stub/curl"
# git, du and tar on root's PATH only (PROJECT_AS_USER's PATH doesn't have them): one that touches the user's home ran
# as root, which must never read or run what the agents own.
for t in git du tar; do
  cat >"$T/stub/$t" <<SH
#!/bin/bash
case " \$* " in *"$T/home"*) echo "$t NOT-AS-USER \$*" >>"$CALLS"; exit 99 ;; esac
exec /usr/bin/$t "\$@"
SH
  chmod +x "$T/stub/$t"
done
# PROJECT_AS_USER: as the box's, an empty environment with the user's home; AS_CALL marks what went through it. Its
# PATH starts with a timeout that records its arguments, then runs the real one.
mkdir -p "$T/ubin"
cat >"$T/ubin/timeout" <<SH
#!/bin/bash
echo "\$1 \$2 \$3" >>"$T/timeout.log"
exec /usr/bin/timeout "\$@"
SH
cat >"$T/as-user" <<SH
#!/bin/bash
cd / || exit 1
exec env -i PATH=$T/ubin:/usr/local/bin:/usr/bin:/bin HOME="$T/home" USER=u LOGNAME=u LANG=C.UTF-8 AS_CALL=1 "\$@"
SH
chmod +x "$T/as-user" "$T/ubin/timeout"
run() {   # the script as setup runs it: an empty environment, the project's values, from /
  : >"$T/profile"
  (cd / && env -i PATH="$T/stub:/usr/bin:/bin" HOME="$T" LANG=C.UTF-8 PROJECT_NAME=lib PROJECT_USER=u \
    PROJECT_HOME="$T/home" PROJECT_PROFILE="$T/profile" PROJECT_AS_USER="$T/as-user" \
    FLUTTER_RELEASES=https://example.invalid/releases_linux.json bash "$S" "$@" </dev/null)
}
field() { grep -oE "(^| )$1=[^ ]*" <<<"$2" | tail -1 | cut -d= -f2; }

echo "== a first install"
release 3.50.3; H1=$HASH
smokes() { find /tmp -maxdepth 1 -name 'flutter-smoke.*' -user "$(id -u)" 2>/dev/null | wc -l; }
before=$(smokes)
out=$(run agents); rc=$?
expect "rc 0" "$rc" 0
expect "installed the stable release" "$(grep 'name=flutter' <<<"$out" | grep -oE 'want=[^ ]* had=[^ ]* action=[a-z]*')" "want=3.50.3 had=none action=installed"
expect "the SDK is the release's commit, in the user's home" "$(g -C "$T/home/flutter" rev-parse HEAD)" "$H1"
expect "no stage left" "$(ls -A "$T/home" | grep -c flutter-new)" 0
expect "the profile puts flutter, dart and pub's tools first" "$(cat "$T/profile")" 'export PATH="$HOME/flutter/bin:$HOME/.pub-cache/bin:$PATH"'
expect "nothing ran the SDK outside PROJECT_AS_USER" "$(grep -c NOT-AS-USER "$CALLS")" 0
for c in "flutter --disable-analytics" "dart --disable-analytics" \
  "flutter config --no-cli-animations --no-enable-android --no-enable-ios --no-enable-web --no-enable-linux-desktop --no-enable-macos-desktop --no-enable-windows-desktop --no-enable-fuchsia --no-enable-custom-devices" \
  "flutter precache --universal" "flutter create --template=package smoke_pkg" "flutter test" "flutter analyze" \
  "dart format --output=none --set-exit-if-changed ."; do
  grep -qxF "$c" "$CALLS" && ok "ran: $c" || no "ran: $c" "$(tr '\n' '|' <"$CALLS")"
done
expect "the smoke test is logged, each check" "$(grep -c 'step=smoke check=[a-z]* rc=0' <<<"$out")" 4
grep -qE 'step=du sdk_mb=[0-9]+ pub_cache_mb=' <<<"$out" && ok "the sizes are logged" || no "the sizes are logged" "$out"
expect "it ends logged" "$(grep -oE 'toolchains_end role=agents rc=[0-9]+' <<<"$out")" "toolchains_end role=agents rc=0"
expect "no smoke package left" "$(smokes)" "$before"
expect "the x64 archive, not another architecture's of the same release" "$(grep -c arm64 "$T/curl.log")|$(grep -c 'flutter_linux_3.50.3-stable.tar.xz' "$T/curl.log")" "0|1"
expect "every call as the user has a time limit, and a kill 10 s after it" "$(grep -vc '^-k 10 [0-9]' "$T/timeout.log")|$([ -s "$T/timeout.log" ] && echo some)" "0|some"

echo "== again: idempotent"
: >"$T/curl.log"; : >"$CALLS"
out=$(run agents); rc=$?
expect "rc 0, kept" "$rc|$(grep 'name=flutter' <<<"$out" | grep -oE 'action=[a-z]*')" "0|action=kept"
expect "only the release list is downloaded" "$(grep -c 'tar.xz' "$T/curl.log")" 0
grep -qxF "flutter precache --universal" "$CALLS" && ok "settings and precache run again" || no "settings and precache run again"

echo "== an SDK the agents changed is installed again"
echo edited >>"$T/home/flutter/version"; : >"$T/curl.log"
out=$(run agents); rc=$?
expect "a tracked file edited: installed again (reason=changed), clean after" "$rc|$(grep 'name=flutter' <<<"$out" | grep -oE 'action=[a-z]* reason=[a-z]*')|$(g -C "$T/home/flutter" status --porcelain | wc -l)" "0|action=installed reason=changed|0"
echo edited >>"$T/home/flutter/version"; g -C "$T/home/flutter" add version; g -C "$T/home/flutter" show HEAD:version >"$T/home/flutter/version"
expect "... a change only staged (the files as HEAD has them): installed again too" "$(g -C "$T/home/flutter" diff --quiet HEAD -- && echo files-clean)|$(run agents | grep 'name=flutter' | grep -oE 'action=[a-z]* reason=[a-z]*')" "files-clean|action=installed reason=changed"
echo untracked >"$T/home/flutter/untracked.txt"
expect "... an untracked file only (as the SDK's own caches): kept" "$(run agents | grep 'name=flutter' | grep -oE 'action=[a-z]*')" "action=kept"
rm -rf "$T/home/flutter"; ln -s "$T/nowhere" "$T/home/flutter"
out=$(run agents); rc=$?
expect "a dangling symlink where the SDK goes: installed, a real folder there now" "$rc|$(grep 'name=flutter' <<<"$out" | grep -oE 'action=[a-z]*')|$([ -d "$T/home/flutter" ] && [ ! -L "$T/home/flutter" ] && echo dir)|$(g -C "$T/home/flutter" rev-parse HEAD)" "0|action=installed|dir|$H1"

echo "== a new stable release"
rm -rf "$T/build-3.50.3"; release 3.51.0; H2=$HASH
out=$(run agents); rc=$?
expect "rc 0, installed, had the old one" "$rc|$(grep 'name=flutter' <<<"$out" | grep -oE 'had=[^ ]* action=[a-z]*')" "0|had=$H1 action=installed"
expect "the SDK is the new release" "$(g -C "$T/home/flutter" rev-parse HEAD)" "$H2"
expect "the old SDK is gone" "$(ls -A "$T/home" | grep -c 'flutter\.old')" 0

echo "== a bad archive"
cp "$T/srv/releases_linux.json" "$T/good.json"
rm -rf "$T/build-3.51.0"; release 3.52.0
echo junk >>"$T/srv/flutter_linux_3.52.0-stable.tar.xz"
out=$(run agents); rc=$?
expect "a sha256 mismatch fails" "$rc|$(grep -oE 'step=sha256 result=failed' <<<"$out")" "1|step=sha256 result=failed"
expect "... and keeps the SDK there was" "$(g -C "$T/home/flutter" rev-parse HEAD)" "$H2"
printf '{"base_url": "https://example.invalid", "current_release": {"stable": "%s"}, "releases": [{"hash": "%s", "channel": "stable", "dart_sdk_arch": "x64", "version": "1", "archive": "../../etc/x.tar.xz", "sha256": "%s"}]}' \
  "$H2" "$H2" "$(printf 'a%.0s' {1..64})" >"$T/srv/releases_linux.json"
out=$(run agents); rc=$?
expect "an archive path climbing out is refused" "$rc|$(grep -oE 'step=releases result=failed reason=[a-z]*' <<<"$out")" "1|step=releases result=failed reason=parse"
cp "$T/good.json" "$T/srv/releases_linux.json"

echo "== failures"
touch "$T/fail-test"
out=$(run agents); rc=$?
expect "a failing smoke test fails the run" "$rc|$(grep -oE 'step=smoke check=test rc=[0-9]+' <<<"$out")|$(grep -oE 'step=smoke result=failed reason=checks' <<<"$out")" \
  "1|step=smoke check=test rc=1|step=smoke result=failed reason=checks"
rm -f "$T/fail-test"
out=$( (cd / && env -i PATH="$T/stub:/usr/bin:/bin" PROJECT_USER=u PROJECT_HOME="$T/home" PROJECT_PROFILE="$T/profile" bash "$S" agents) ); rc=$?
expect "no PROJECT_AS_USER: fails before anything" "$rc|$(grep -oE 'step=args result=failed reason=[^ ]*' <<<"$out")" "1|step=args result=failed reason=missing:PROJECT_AS_USER"
out=$(bash "$S" ci 2>&1); expect "only the agents role" "$?" 2

echo "== $pass passed, $fail failed"
[ "$fail" -eq 0 ]
