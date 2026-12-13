#!/system/bin/sh
# service.sh - Start OpenSSH server on boot (late_start service)

MODDIR=${0%/*}
DBDIR=/data/adb/openssh
SSHDBIN="$DBDIR/bin/sshd"

# Wait for post-fs-data to complete
sleep 3

# Check autostart flag
if [ -f "$DBDIR/.no_autostart" ]; then
    exit 0
fi

# Verify binary exists
if [ ! -x "$SSHDBIN" ]; then
    exit 1
fi

# ========== 确保 /dev/ 符号链接存在 ==========
# /dev/ 是 tmpfs，重启后可能被清理，这里重新创建
for f in passwd shadow group; do
    if [ ! -e "/dev/$f" ]; then
        ln -s "$DBDIR/etc/$f" "/dev/$f" 2>/dev/null
    fi
done

# ========== 确保 /dev/empty 存在 ==========
mkdir -p /dev/empty 2>/dev/null

# Get port
PORT=$(cat "$DBDIR/.port" 2>/dev/null)
if [ -z "$PORT" ]; then
    PORT=22
fi

# Start sshd
$SSHDBIN -f "$DBDIR/etc/sshd_config" -p "$PORT" -E "$DBDIR/sshd.log" 2>/dev/null &

# Wait and check
sleep 2
if [ -f "$DBDIR/sshd.pid" ]; then
    PID=$(cat "$DBDIR/sshd.pid")
    if kill -0 "$PID" 2>/dev/null; then
        echo "OpenSSH started on port $PORT (PID: $PID)"
    fi
fi
