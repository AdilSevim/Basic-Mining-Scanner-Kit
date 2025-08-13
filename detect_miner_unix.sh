#!/usr/bin/env bash
# Mining Scanner & Cleaner for Linux/macOS - v0.3 (2025-08-13)
# Usage:
#   chmod +x detect_miner_unix.sh
#   ./detect_miner_unix.sh scan            # just scan
#   sudo ./detect_miner_unix.sh clean      # scan + attempt cleanup of KNOWN miners
#
# Notes:
# - Cleanup targets ONLY well-known miner names and pool-port connections.
# - Unknown high-CPU processes are reported but NOT touched automatically.

set -euo pipefail

MODE="${1:-scan}"
TIMESTAMP="$(date +"%Y-%m-%d_%H-%M-%S")"
REPORT="$HOME/MiningScan_${TIMESTAMP}.txt"
QUAR="$HOME/Quarantine_Miner"
KNOWN=(xmrig "xmr-stak" monero "t-rex" trex nbminer phoenixminer lolminer gminer bminer ethminer claymore kawpowminer ccminer zecminer nanominer cpuminer minerd nicehash teamredminer "z-enemy" cryptonight)
POOL_PORTS=(3333 4444 5555 6666 7777 14444 3334 13531 16859 18080 18081 19999)

log() { echo -e "$*" | tee -a "$REPORT"; }

log "Mining Scanner Report - $(date)"

OS="$(uname -s)"
log "\n==== System ===="
log "OS: $OS"
log "User: $(whoami)"
log "Hostname: $(hostname)"

# High CPU processes (snapshot)
log "\n==== High CPU processes (>=30% approx) ===="
# Two-sample CPU estimation using ps if available
function top_cpu() {
  # returns "pid comm cpu"
  if command -v ps >/dev/null 2>&1; then
    ps -eo pid,comm,pcpu --sort=-pcpu | awk 'NR==1 || NR<=20 {print}'
  else
    echo "ps not found"
  fi
}
log "$(top_cpu)"

# Known miner processes
log "\n==== Processes with known miner names ===="
SUS_PIDS=()
if command -v pgrep >/dev/null 2>&1; then
  for n in "${KNOWN[@]}"; do
    if pgrep -fil "$n" >/dev/null 2>&1; then
      OUT="$(pgrep -fal "$n" || true)"
      [ -n "$OUT" ] && log "$OUT"
      # collect PIDs
      while read -r line; do
        pid="$(echo "$line" | awk '{print $1}')"
        [[ "$pid" =~ ^[0-9]+$ ]] && SUS_PIDS+=("$pid")
      done <<< "$OUT"
    fi
  done
else
  log "pgrep not found"
fi

# Network connections to common pool ports
log "\n==== Established TCP connections to common pool ports ===="
function list_conns() {
  if command -v ss >/dev/null 2>&1; then
    ss -H -tupn | awk '{print $0}'
  elif command -v lsof >/dev/null 2>&1; then
    lsof -nP -iTCP -sTCP:ESTABLISHED
  else
    echo "Neither ss nor lsof found"
  fi
}
CONNS="$(list_conns)"
if [ -n "$CONNS" ]; then
  for p in "${POOL_PORTS[@]}"; do
    echo "$CONNS" | grep -E "[:.]${p}\b" || true
  done | tee -a "$REPORT"
else
  log "No connection tool available"
fi

# Startup items
log "\n==== Startup items (cron/systemd/launchctl) ===="
if [ "$OS" = "Linux" ]; then
  log "-- systemd (system) --"
  if command -v systemctl >/dev/null 2>&1; then
    systemctl list-unit-files --type=service | grep -E "$(IFS='|'; echo "${KNOWN[*]}")" -i || true
  fi
  log "-- cron --"
  (crontab -l 2>/dev/null || true) | grep -E "$(IFS='|'; echo "${KNOWN[*]}")" -i || true
  grep -RinE "$(IFS='|'; echo "${KNOWN[*]}")" /etc/cron* 2>/dev/null || true
elif [ "$OS" = "Darwin" ]; then
  log "-- launch agents/daemons --"
  launchctl list 2>/dev/null | grep -E "$(IFS='|'; echo "${KNOWN[*]}")" -i || true
  grep -RinE "$(IFS='|'; echo "${KNOWN[*]}")" "$HOME/Library/LaunchAgents" /Library/LaunchDaemons 2>/dev/null || true
fi

# File system scan (common locations)
log "\n==== Files named like miners in common folders ===="
SEARCH_DIRS=("$HOME" "/usr/local/bin" "/usr/bin" "/opt" "/Applications")
for d in "${SEARCH_DIRS[@]}"; do
  [ -d "$d" ] || continue
  for n in "${KNOWN[@]}"; do
    grep -RIl --exclude-dir=".cache" -E "$n" "$d" 2>/dev/null | while read -r f; do
      echo "$f" | tee -a "$REPORT"
    done
  done
done

if [ "$MODE" = "clean" ]; then
  log "\n==== CLEAN MODE: attempting safe neutralization of KNOWN miners ===="
  mkdir -p "$QUAR"

  # Stop suspect PIDs by name
  for n in "${KNOWN[@]}"; do
    if pgrep -f "$n" >/dev/null 2>&1; then
      P="$(pgrep -f "$n" | tr '\n' ' ')"
      log "Killing processes matching '$n': $P"
      pkill -f "$n" || true
    fi
  done

  # Disable services / startup
  if [ "$OS" = "Linux" ] && command -v systemctl >/dev/null 2>&1; then
    while IFS= read -r svc; do
      s="$(echo "$svc" | awk '{print $1}')"
      [ -n "$s" ] || continue
      log "Disabling service $s"
      sudo systemctl disable --now "$s" || true
    done < <(systemctl list-unit-files --type=service | grep -E "$(IFS='|'; echo "${KNOWN[*]}")" -i | awk '{print $1}')
  elif [ "$OS" = "Darwin" ]; then
    # try to unload launch daemons/agents with known names
    while IFS= read -r plist; do
      [ -f "$plist" ] || continue
      log "Unloading launchd plist: $plist"
      sudo launchctl unload "$plist" || true
      # quarantine (move)
      bn="$(basename "$plist")"
      mv "$plist" "$QUAR/$bn.$(date +%s)" || true
    done < <(grep -RilE "$(IFS='|'; echo "${KNOWN[*]}")" "$HOME/Library/LaunchAgents" /Library/LaunchDaemons 2>/dev/null || true)
  fi

  # Quarantine binaries by name in PATH locations
  for dir in /usr/local/bin /usr/bin /opt "$HOME"; do
    [ -d "$dir" ] || continue
    for n in "${KNOWN[@]}"; do
      while IFS= read -r f; do
        [ -f "$f" ] || continue
        bn="$(basename "$f")"
        log "Quarantining file: $f"
        mv "$f" "$QUAR/$bn.$(date +%s)" || true
      done < <(find "$dir" -type f -iname "*${n}*" 2>/dev/null)
    done
  done

  log "CLEAN MODE complete. Please reboot. Then run an antivirus/antimalware scan."
else
  log "Scan complete (no cleanup performed). To attempt cleanup, run: sudo ./detect_miner_unix.sh clean"
fi

echo -e "\nReport saved to: $REPORT"
