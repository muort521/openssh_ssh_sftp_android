#!/system/bin/sh
# changepw.sh - Change SSH root password
# Usage: echo "newpassword" | sh changepw.sh
#
# 密码哈希存储在 /data/adb/openssh/etc/shadow
# /dev/shadow 是指向此文件的符号链接，修改后立即生效
# 无需同步到 overlay/bind mount 目录

DBDIR=/data/adb/openssh
SHADOW="$DBDIR/etc/shadow"

# Find mkpasswd binary
MKPASSWD="$DBDIR/bin/mkpasswd"

# Read password from stdin
NEWPASS=$(cat)
if [ -z "$NEWPASS" ]; then
    echo "ERROR: password is empty"
    exit 1
fi

if [ ! -x "$MKPASSWD" ]; then
    echo "ERROR: mkpasswd not found"
    exit 1
fi

# Generate SHA-512 hash with random salt
HASH=$("$MKPASSWD" "$NEWPASS" 2>/dev/null)
if [ -z "$HASH" ]; then
    echo "ERROR: failed to generate password hash"
    exit 1
fi

# Update shadow file
if [ ! -f "$SHADOW" ]; then
    echo "ERROR: shadow file not found at $SHADOW"
    exit 1
fi

# Create new shadow file (replace root's hash)
TEMP=$(mktemp 2>/dev/null || echo "/data/adb/openssh/.shadow.tmp")
while IFS= read -r line; do
    USER=$(echo "$line" | cut -d: -f1)
    if [ "$USER" = "root" ]; then
        REST=$(echo "$line" | cut -d: -f3-)
        echo "root:${HASH}:${REST}"
    else
        echo "$line"
    fi
done < "$SHADOW" > "$TEMP"

mv "$TEMP" "$SHADOW"
chmod 600 "$SHADOW"

# 确保 /dev/shadow 符号链接存在
if [ ! -e "/dev/shadow" ]; then
    ln -s "$SHADOW" /dev/shadow 2>/dev/null
fi

echo "OK: password changed successfully"
