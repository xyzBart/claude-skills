#!/usr/bin/env bash
# Connect to an already-paired Android phone via wireless ADB.
# Rediscovers the current debug port (it changes each session) and connects.
#
# Usage: connect-phone.sh <ip> [range_start] [range_end]
#   connect-phone.sh 192.168.1.22            # Samsung  (scans 30000-45000)
#   connect-phone.sh 192.168.1.20            # Redmi A5
#   connect-phone.sh 192.168.1.20 40000 41000  # narrow range for speed

set -u

HOST="${1:-}"
RANGE_START="${2:-30000}"
RANGE_END="${3:-45000}"

if [ -z "$HOST" ]; then
    echo "Usage: $0 <ip> [range_start] [range_end]" >&2
    exit 2
fi

echo "Scanning $HOST:$RANGE_START-$RANGE_END for the ADB debug port..."
PORT=""
for port in $(seq "$RANGE_START" "$RANGE_END"); do
    (echo >"/dev/tcp/$HOST/$port") 2>/dev/null && PORT=$port && break
done

if [ -z "$PORT" ]; then
    echo "No open port found in $RANGE_START-$RANGE_END." >&2
    echo "Make sure Wireless Debugging is enabled on the phone, then retry." >&2
    echo "Tip: the exact debug port is shown on the phone under" >&2
    echo "     Wireless debugging → 'IP address & Port'." >&2
    exit 1
fi

echo "Found open port $PORT, connecting..."
adb connect "$HOST:$PORT"

if ! adb -s "$HOST:$PORT" shell echo ok 2>/dev/null | grep -q ok; then
    echo "" >&2
    echo "Connection failed (keys may need re-pairing)." >&2
    echo "On the phone: Wireless debugging → Pair device with pairing code," >&2
    echo "then: adb pair $HOST:<pairing-port> <6-digit-code>  and re-run." >&2
    exit 1
fi

MODEL=$(adb -s "$HOST:$PORT" shell getprop ro.product.model 2>/dev/null | tr -d '\r')
echo "Connected: $HOST:$PORT  (model: ${MODEL:-unknown})"
echo "Shell:  adb -s $HOST:$PORT shell"
