#!/bin/bash
#
# resolve_and_ping.sh
#
# Takes a wordlist of hostnames, resolves each via nslookup (optionally
# against a specific DNS server), then pings every resolved IP to check
# reachability.
#
# Usage:
#   ./resolve_and_ping.sh -f hostnames.txt [--dns-server x.x.x.x] [-o output_dir]
#
# Outputs (in output_dir, default ./resolve_and_ping_results):
#   - resolved.txt     -> hostname,ip (only for names that resolved)
#   - unresolved.txt   -> hostnames that failed to resolve
#   - alive.txt        -> hostname,ip for hosts that responded to ping
#   - dead.txt         -> hostname,ip for hosts that did not respond

set -uo pipefail

WORDLIST=""
DNS_SERVER=""
OUTDIR="./resolve_and_ping_results"

usage() {
    echo "Usage: $0 -f <wordlist_file> [--dns-server <ip>] [-o <output_dir>]"
    echo
    echo "  -f, --file         Path to wordlist of hostnames (required)"
    echo "  --dns-server       DNS server to query instead of the system default"
    echo "  -o, --outdir       Output directory (default: ./resolve_and_ping_results)"
    echo "  -h, --help         Show this help"
    exit 1
}

# ---- Argument parsing ----
while [[ $# -gt 0 ]]; do
    case "$1" in
        -f|--file)
            WORDLIST="${2:-}"
            shift 2
            ;;
        --dns-server)
            DNS_SERVER="${2:-}"
            shift 2
            ;;
        -o|--outdir)
            OUTDIR="${2:-}"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "[!] Unknown option: $1"
            usage
            ;;
    esac
done

if [[ -z "$WORDLIST" ]]; then
    echo "[!] -f/--file is required"
    usage
fi

if [[ ! -f "$WORDLIST" ]]; then
    echo "[!] Wordlist not found: $WORDLIST"
    exit 1
fi

mkdir -p "$OUTDIR"
RESOLVED="$OUTDIR/resolved.txt"
UNRESOLVED="$OUTDIR/unresolved.txt"
ALIVE="$OUTDIR/alive.txt"
DEAD="$OUTDIR/dead.txt"

> "$RESOLVED"
> "$UNRESOLVED"
> "$ALIVE"
> "$DEAD"

PING_COUNT=1
PING_TIMEOUT=1   # seconds, per ping (-W)

echo "[*] Reading hostnames from: $WORDLIST"
if [[ -n "$DNS_SERVER" ]]; then
    echo "[*] Using DNS server: $DNS_SERVER"
fi
echo "[*] Output directory: $OUTDIR"
echo

# Strip CR, blank lines, and surrounding whitespace defensively
mapfile -t HOSTS < <(tr -d '\r' < "$WORDLIST" | sed 's/^[ \t]*//; s/[ \t]*$//' | grep -v '^$')

TOTAL=${#HOSTS[@]}
echo "[*] Loaded $TOTAL hostnames"
echo

# ---- Step 1: Resolve ----
echo "[*] Resolving hostnames..."
for host in "${HOSTS[@]}"; do
    if [[ -n "$DNS_SERVER" ]]; then
        ip=$(nslookup "$host" "$DNS_SERVER" 2>/dev/null | awk '/^Address: / { print $2 }' | tail -n1)
    else
        ip=$(nslookup "$host" 2>/dev/null | awk '/^Address: / { print $2 }' | tail -n1)
    fi

    if [[ -n "$ip" ]]; then
        echo "$host,$ip" >> "$RESOLVED"
        echo "    [+] $host -> $ip"
    else
        echo "$host" >> "$UNRESOLVED"
        echo "    [-] $host -> no resolution"
    fi
done

RESOLVED_COUNT=$(wc -l < "$RESOLVED")
UNRESOLVED_COUNT=$(wc -l < "$UNRESOLVED")
echo
echo "[*] Resolved: $RESOLVED_COUNT / $TOTAL  (unresolved: $UNRESOLVED_COUNT -> $UNRESOLVED)"
echo

# ---- Step 2: Ping reachability ----
echo "[*] Pinging resolved hosts..."
while IFS=',' read -r host ip; do
    [[ -z "$ip" ]] && continue

    if ping -c "$PING_COUNT" -W "$PING_TIMEOUT" "$ip" &>/dev/null; then
        echo "$host,$ip" >> "$ALIVE"
        echo "    [+] $host ($ip) is ALIVE"
    else
        echo "$host,$ip" >> "$DEAD"
        echo "    [-] $host ($ip) no response"
    fi
done < "$RESOLVED"

ALIVE_COUNT=$(wc -l < "$ALIVE")
DEAD_COUNT=$(wc -l < "$DEAD")

echo
echo "===================== SUMMARY ====================="
echo "Total hostnames   : $TOTAL"
echo "Resolved          : $RESOLVED_COUNT   -> $RESOLVED"
echo "Unresolved        : $UNRESOLVED_COUNT   -> $UNRESOLVED"
echo "Alive (ping OK)   : $ALIVE_COUNT   -> $ALIVE"
echo "Dead (no ping)    : $DEAD_COUNT   -> $DEAD"
echo "====================================================="


