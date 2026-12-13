#!/system/bin/sh
# restart.sh - Manage OpenSSH server (start/stop/restart/status)

MODDIR=${0%/*}
DBDIR=/data/adb/openssh
SSHDBIN="$DBDIR/bin/sshd"
PIDFILE="$DBDIR/sshd.pid"
LOGFILE="$DBDIR/sshd.log"

# 确保 /dev/ 符号链接存在 (补丁后的 sshd 通过 /dev/ 读取密码文件)
ensure_dev_links() {
    for f in passwd shadow group; do
        if [ ! -e "/dev/$f" ]; then
            ln -s "$DBDIR/etc/$f" "/dev/$f" 2>/dev/null
        fi
    done
    mkdir -p /dev/empty 2>/dev/null
}

get_port() {
    PORT=$(cat "$DBDIR/.port" 2>/dev/null)
    if [ -z "$PORT" ]; then
        PORT=22
    fi
    echo "$PORT"
}

case "$1" in
    status)
        if [ -f "$PIDFILE" ]; then
            PID=$(cat "$PIDFILE")
            if kill -0 "$PID" 2>/dev/null; then
                echo "RUNNING:$PID"
                exit 0
            fi
        fi
        echo "STOPPED"
        ;;
    start)
        if [ ! -x "$SSHDBIN" ]; then
            echo "FAILED"
            echo "---LOG---"
            echo "sshd binary not found at $DBDIR/bin/sshd"
            exit 1
        fi
        ensure_dev_links
        PORT=$(get_port)
        $SSHDBIN -f "$DBDIR/etc/sshd_config" -p "$PORT" -E "$LOGFILE" 2>/dev/null &
        sleep 2
        if [ -f "$PIDFILE" ]; then
            PID=$(cat "$PIDFILE")
            if kill -0 "$PID" 2>/dev/null; then
                echo "STARTED:$PID"
                exit 0
            fi
        fi
        echo "FAILED"
        # Show last few log lines on failure
        if [ -f "$LOGFILE" ]; then
            echo "---LOG---"
            tail -5 "$LOGFILE"
        fi
        exit 1
        ;;
    stop)
        if [ -f "$PIDFILE" ]; then
            PID=$(cat "$PIDFILE")
            kill "$PID" 2>/dev/null
            sleep 1
            kill -9 "$PID" 2>/dev/null
            rm -f "$PIDFILE"
            echo "STOPPED"
        else
            # Try to find by process name
            pkill -x sshd 2>/dev/null
            echo "STOPPED"
        fi
        ;;
    restart)
        sh "$0" stop
        sleep 2
        sh "$0" start
        ;;
    *)
        echo "Usage: $0 {start|stop|restart|status}"
        exit 1
        ;;
esac
