#!/usr/bin/env bash
# usage: drive.sh <repo-root-with-bin> ; drives real fm-lock.sh against a live pid whose ps identity is unreadable
ROOT=$1; set -u
W=$(mktemp -d "${TMPDIR:-/tmp}/fm-drive.XXXXXX"); mkdir -p $W/home/state $W/fakebin
REAL_PS=$(command -v ps)
cat > $W/fakebin/ps <<'SH'
#!/usr/bin/env bash
args=("$@"); pid=
while [ "$#" -gt 0 ]; do case "$1" in -p) pid=$2; shift 2;; *) shift;; esac; done
[ "$pid" != "${FM_TEST_UNREADABLE_PID:-}" ] || exit 1
exec "$FM_TEST_REAL_PS" "${args[@]}"
SH
chmod +x $W/fakebin/ps
# a harness-named launcher so the caller's ancestry is a verified harness
ln -s "$(command -v bash)" $W/claude
sleep 300 & V=$!
printf '%s\n' $V > $W/home/state/.lock; printf 'S1\n' > $W/home/state/.lock-session
run() { # sid args
  env -u CLAUDE_CODE_SESSION_ID -u CLAUDE_PID FM_HOME=$W/home FM_TEST_REAL_PS=$REAL_PS FM_TEST_UNREADABLE_PID=$V FM_TEST_SID="$1" FM_TEST_ARG="${2:-}" PATH=$W/fakebin:$PATH \
   $W/claude -c '[ -z "$FM_TEST_SID" ] || export CLAUDE_CODE_SESSION_ID="$FM_TEST_SID" CLAUDE_PID=$$; '"$ROOT"'/bin/fm-lock.sh $FM_TEST_ARG; echo "rc=$?"' 2>&1
}
echo "owner pid $V alive: $(kill -0 $V && echo yes); lock=$(cat $W/home/state/.lock) sidecar=$(cat $W/home/state/.lock-session)"
echo "--- caller session S2 (different): status"; run S2 status
echo "--- caller session S2: acquire"; run S2
echo "lock after: $(cat $W/home/state/.lock)"
echo "--- caller session S1 (recorded): status"; run S1 status
echo "--- caller session S1: acquire"; run S1
echo "lock after: $(cat $W/home/state/.lock) (owner pid was $V)"
kill $V 2>/dev/null; wait $V 2>/dev/null; rm -rf $W
