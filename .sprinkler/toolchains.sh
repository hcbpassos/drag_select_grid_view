#!/usr/bin/env bash
# Flutter for the agents (the manifest's files.toolchains): stable, in the project user's home, owned by that user.
# The agent box runs it at setup, as root, from a private copy in /tmp (so it uses nothing beside itself), from /, in an
# empty environment except PATH, HOME, LANG and:
#   PROJECT_USER, PROJECT_HOME   the Linux user the agents run as, and its home
#   PROJECT_PROFILE              a file whose shell lines set PATH for the agents' sessions
#   PROJECT_AS_USER              a command that runs its arguments as that user (no login shell; stdin passes through)
#   toolchains.sh agents
# Root downloads and checks; everything in the SDK is written, run and read as the user, never as root (the agents own
# it and can change it): the archive is unpacked from stdin by the user, and every flutter, dart, git or du call goes
# through PROJECT_AS_USER, with a timeout.
# Steps: the latest stable release from Flutter's releases_linux.json (its x64 archive); kept when the SDK's git HEAD is
# already that release's commit and its tracked files are unchanged, else downloaded, its sha256 checked, unpacked
# beside the old one and swapped in; analytics off, CLI
# animations off, every platform off (the package is tested with `flutter test`, which needs none); `flutter precache
# --universal`; the PATH line written to PROJECT_PROFILE; a smoke test in a throwaway package (flutter test, flutter
# analyze, dart format); the SDK's and the pub cache's sizes. Idempotent: a second run keeps the SDK and redoes the rest.
# One `ts= event=` line per step on stdout. Exit 0 when Flutter is installed and the smoke test passed.
# FLUTTER_RELEASES overrides the release list's URL (tests only).
set -uo pipefail
role=${1:-}
[ "$role" = agents ] || { echo "usage: toolchains.sh agents" >&2; exit 2; }
t0=$SECONDS
log() { echo "ts=$(date -Is) event=$*"; }
W=""
trap 'rc=$?; [ -z "$W" ] || rm -rf -- "$W"; log "toolchains_end role=$role rc=$rc secs=$((SECONDS - t0))"' EXIT
die() { log "flutter step=$1 result=failed${2:+ $2}"; exit 1; }
log "toolchains_start role=$role user=${PROJECT_USER:-} home=${PROJECT_HOME:-}"
for v in PROJECT_USER PROJECT_HOME PROJECT_PROFILE PROJECT_AS_USER; do [ -n "${!v:-}" ] || die args "reason=missing:$v"; done
AS=$PROJECT_AS_USER H=$PROJECT_HOME SDK=$PROJECT_HOME/flutter
# What Flutter's own scripts need (its Linux requirements), from the system: none is installed here.
for t in curl git tar xz unzip python3 sha256sum timeout; do command -v "$t" >/dev/null || die tools "reason=missing:$t"; done
u() { local s=$1; shift; "$AS" timeout -k 10 "$s" "$@"; }   # as the user, at most $s seconds (then killed, 10 s after)
fl() { local s=$1; shift; u "$s" "$SDK/bin/flutter" "$@"; }

# The release: base_url, the stable commit, and that release's archive and sha256.
REL=${FLUTTER_RELEASES:-https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json}
W=$(mktemp -d) || die tmp
curl -fsSL --retry 3 --max-time 60 -o "$W/releases.json" "$REL" || die releases "reason=download"
read -r base hash ver archive sum < <(python3 - "$W/releases.json" <<'PY'
import json, re, sys
d = json.load(open(sys.argv[1]))
h = d["current_release"]["stable"]
r = next(x for x in d["releases"] if x["hash"] == h and x["channel"] == "stable" and x.get("dart_sdk_arch") == "x64")
ok = (re.fullmatch(r"https://[A-Za-z0-9./_-]+", d["base_url"]) and re.fullmatch(r"[0-9a-f]{40}", h)
      and re.fullmatch(r"[0-9][0-9A-Za-z.+-]*", r["version"]) and re.fullmatch(r"[A-Za-z0-9._/-]+\.tar\.xz", r["archive"])
      and ".." not in r["archive"] and re.fullmatch(r"[0-9a-f]{64}", r["sha256"]))
if ok:
    print(d["base_url"], h, r["version"], r["archive"], r["sha256"])
PY
) || true
[ -n "${sum:-}" ] || die releases "reason=parse"

# Kept or installed. The SDK's HEAD is read as the user (git refuses another owner's repository, and root reads nothing
# the agents can change); an answer that isn't a commit id counts as none. Kept only when its tracked files are as the
# release has them too (staged or not; bin/cache and the like are ignored files, not tracked): an agent may have
# edited bin/flutter or the framework while debugging.
had=$(u 60 git -C "$SDK" rev-parse HEAD 2>/dev/null) || had=""
[[ "$had" =~ ^[0-9a-f]{40}$ ]] || had=none
clean=0
if [ "$had" = "$hash" ] && u 120 git -C "$SDK" diff --quiet HEAD -- && u 120 git -C "$SDK" diff --cached --quiet --; then clean=1; fi
if [ "$clean" = 1 ]; then
  log "toolchain name=flutter want=$ver had=$had action=kept"
else
  curl -fsSL --retry 3 --max-time 1800 -o "$W/flutter.tar.xz" "$base/$archive" || die download "url=$base/$archive"
  got=$(sha256sum <"$W/flutter.tar.xz" | cut -c1-64)
  [ "$got" = "$sum" ] || die sha256 "want=$sum got=$got"
  # Unpacked by the user into a fresh folder of its home, then swapped in; a failure leaves the old SDK in place.
  new=$(u 60 mktemp -d "$H/.flutter-new.XXXXXX") && [[ "$new" == "$H/.flutter-new."* ]] || die stage
  u 1800 tar -xJ -C "$new" <"$W/flutter.tar.xz" || { u 600 rm -rf -- "$new"; die unpack; }
  u 120 bash -c 'set -e; [ -d "$1/flutter/bin" ]; rm -rf -- "$2.old"; if [ -e "$2" ] || [ -L "$2" ]; then mv -- "$2" "$2.old"; fi
    mv -- "$1/flutter" "$2"; rmdir -- "$1"; rm -rf -- "$2.old"' swap "$new" "$SDK" || { u 600 rm -rf -- "$new"; die swap; }
  now=$(u 60 git -C "$SDK" rev-parse HEAD 2>/dev/null) || now=""
  [ "$now" = "$hash" ] || die verify "want=$hash got=${now:-none}"
  why=release; [ "$had" = none ] && why=none; [ "$had" = "$hash" ] && why=changed   # why: no SDK, another release, or edited
  log "toolchain name=flutter want=$ver had=$had action=installed reason=$why sha256=${sum:0:12}"
fi

# Settings, in the user's own config (a session gets only PATH and LANG from the profile). Every flag here is in
# flutter_tools' own parser on stable: the global --disable-analytics, config's cli-animations and each platform's
# enable-<platform> setting; dart's global --disable-analytics.
fl 600 --disable-analytics >/dev/null || die analytics "tool=flutter"
u 120 "$SDK/bin/dart" --disable-analytics >/dev/null || die analytics "tool=dart"
fl 120 config --no-cli-animations --no-enable-android --no-enable-ios --no-enable-web --no-enable-linux-desktop \
  --no-enable-macos-desktop --no-enable-windows-desktop --no-enable-fuchsia --no-enable-custom-devices >/dev/null || die config
log "flutter step=settings analytics=off cli_animations=off platforms=none"
s=$SECONDS; fl 1800 precache --universal >/dev/null || die precache
log "flutter step=precache result=ok secs=$((SECONDS - s))"

# The agents' sessions find flutter, dart and pub's global tools first.
echo 'export PATH="$HOME/flutter/bin:$HOME/.pub-cache/bin:$PATH"' >"$PROJECT_PROFILE" || die profile
log "flutter step=profile result=written"

# The smoke test: what the quality gate runs, in a throwaway package of the user's.
P=$(u 60 mktemp -d /tmp/flutter-smoke.XXXXXX) && [[ "$P" == /tmp/flutter-smoke.* ]] || die smoke "reason=tmp"
smoke() {   # smoke <name> <secs> <command...>: in the package, as the user, logged
  local n=$1 secs=$2 s=$SECONDS r; shift 2
  u "$secs" bash -c 'cd "$1/smoke_pkg" && shift && exec "$@"' smoke "$P" "$@" >/dev/null 2>&1; r=$?
  log "flutter step=smoke check=$n rc=$r secs=$((SECONDS - s))"; return "$r"
}
s=$SECONDS
u 600 bash -c 'cd "$1" && exec "$2" create --template=package smoke_pkg' smoke "$P" "$SDK/bin/flutter" >/dev/null 2>&1; r=$?
log "flutter step=smoke check=create rc=$r secs=$((SECONDS - s))"
src=$r
if [ "$r" = 0 ]; then
  smoke test 600 "$SDK/bin/flutter" test || src=1
  smoke analyze 600 "$SDK/bin/flutter" analyze || src=1
  smoke format 120 "$SDK/bin/dart" format --output=none --set-exit-if-changed . || src=1
fi
u 120 rm -rf -- "$P"
sdk_mb=$(u 300 du -sm "$SDK" 2>/dev/null | cut -f1); pub_mb=$(u 300 du -sm "$H/.pub-cache" 2>/dev/null | cut -f1)
log "flutter step=du sdk_mb=${sdk_mb:-none} pub_cache_mb=${pub_mb:-none}"
[ "$src" = 0 ] || die smoke "reason=checks"
log "flutter step=smoke result=ok version=$ver"
