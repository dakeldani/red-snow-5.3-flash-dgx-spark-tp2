#!/usr/bin/env bash
# Pre-flight checks on this host (run on the head; run the same on the worker over ssh).
# Read-only: nothing is started or changed.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/config.sh"

ok=0; bad=0
pass() { printf '[OK]   %s\n' "$*"; ok=$((ok + 1)); }
fail() { printf '[FAIL] %s\n' "$*"; bad=$((bad + 1)); }

# Engine binary and pinned version
if [[ -x "$TF_BIN" ]] && "$TF_BIN" --version 2>/dev/null | grep -q "${TF_TAG#v}"; then
  pass "tensorfold $TF_TAG at $TF_BIN"
else
  fail "tensorfold $TF_TAG missing at $TF_BIN (run scripts/fetch-engine.sh)"
fi

# GPU
if "$TF_BIN" device 2>/dev/null | grep -q "GB10"; then pass "NVIDIA GB10 (sm_121)"; else fail "GB10 not detected"; fi

# Doctor: the 1.4.10 doctor prints its summary and can then exit 134 on GB10 hosts; read the summary.
doc="$("$TF_BIN" doctor 2>&1 || true)"
if grep -q "0 failure(s)" <<<"$doc"; then pass "tensorfold doctor: no failures"; else fail "tensorfold doctor reported a failure"; fi

# Memory: MemAvailable >= 100 GiB
avail_kib="$(awk '/^MemAvailable:/{print $2}' /proc/meminfo)"
avail_gib=$((avail_kib / 1048576))
if ((avail_gib >= 100)); then pass "memory available ${avail_gib} GiB"; else fail "memory available ${avail_gib} GiB (< 100 GiB)"; fi

# Disk
free_g="$(df -BG --output=avail / | tail -1 | tr -dc '0-9')"
if ((free_g >= 10)); then pass "disk free ${free_g} GiB on /"; else fail "disk free ${free_g} GiB on / (< 10 GiB)"; fi

# Secrets (mode 600)
for f in "$RANK_SECRET" "$API_KEY_FILE"; do
  if [[ -s "$f" ]] && [[ "$(stat -c %a "$f")" == 600 ]]; then
    pass "secret $(basename "$f") (0600)"
  else
    fail "secret $f missing or not 0600 (run scripts/rank-key.sh)"
  fi
done

# Pack (head has it; the worker has it once the export is mounted)
if [[ -f "$MODEL_DIR/config.json" ]]; then
  if "$TF_BIN" exl3 inspect "$MODEL_DIR" 2>/dev/null | grep -q "mcg=37152"; then
    pass "pack: EXL3 mcg 4.0bpw ($MODEL_DIR)"
  else
    fail "pack check failed ($MODEL_DIR)"
  fi
else
  fail "pack not found at $MODEL_DIR"
fi

# Direct link. ROLE=head (default) checks LINK_SELF here and pings LINK_PEER;
# ROLE=worker swaps them — LINK_SELF is the head's address, never present here —
# and checks the worker's own interface when WORKER_LINK_IFACE is set.
# Usage: scripts/check.sh  |  ROLE=worker scripts/check.sh
ROLE="${ROLE:-head}"
if [[ "$ROLE" == worker ]]; then
  CHECK_SELF="$LINK_PEER"; CHECK_PEER="$LINK_SELF"
  CHECK_IFACE="${WORKER_LINK_IFACE:-$LINK_IFACE}"
else
  CHECK_SELF="$LINK_SELF"; CHECK_PEER="$LINK_PEER"
  CHECK_IFACE="$LINK_IFACE"
fi
if ping -c1 -W2 "$CHECK_PEER" >/dev/null 2>&1; then pass "link: $CHECK_PEER reachable"; else fail "link: $CHECK_PEER unreachable"; fi
if ip -br addr | grep -q "$CHECK_SELF/"; then pass "link: $CHECK_SELF on $(ip -br addr | awk -v a="$CHECK_SELF/" 'index($0, a) {print $1}')"; else fail "link: $CHECK_SELF not on any interface"; fi
if [[ "$ROLE" == worker && -n "${WORKER_LINK_IFACE:-}" ]] && ! ip -br addr | grep -q "^$CHECK_IFACE "; then
  fail "link: worker interface $CHECK_IFACE not present"
fi

# Ports
for p in "$API_PORT" "$MASTER_PORT" "$((MASTER_PORT + 1))" "$NFS_PORT"; do
  if ss -ltn 2>/dev/null | grep -q ":$p "; then fail "port $p busy"; else pass "port $p free"; fi
done

echo "summary: $ok ok, $bad failed"
((bad == 0))
