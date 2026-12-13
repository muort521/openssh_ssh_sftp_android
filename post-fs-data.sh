#!/system/bin/sh
# post-fs-data.sh - Set up OpenSSH environment on boot
# Runs early in boot after /data is mounted, before zygote
#
# 核心原理：sshd 二进制已补丁，将 /etc/passwd→/dev/passwd, /etc/shadow→/dev/shadow,
# /etc/group→/dev/group。在 /dev/ (tmpfs, 始终可写) 创建符号链接指向 /data/adb/openssh/etc/
# 完全不依赖 /system 目录，不需要任何 mount 操作。

MODDIR=${0%/*}
DBDIR=/data/adb/openssh
LOGFILE="$DBDIR/boot.log"

log() {
    echo "$(date '+%H:%M:%S') $1" >> "$LOGFILE" 2>/dev/null
}

# 清空旧日志
echo "=== Boot $(date) ===" > "$LOGFILE" 2>/dev/null
log "post-fs-data.sh started"
log "MODDIR=$MODDIR"

# ========== 清理旧版本的残留文件 ==========
rm -rf "$DBDIR/sysetc" "$DBDIR/etc_upper" "$DBDIR/etc_work" 2>/dev/null
log "Cleaned up legacy mount artifacts"

# ========== 创建目录结构 ==========
mkdir -p "$DBDIR/bin" "$DBDIR/etc" "$DBDIR/home/.ssh"

# ========== 复制二进制文件 ==========
MODULE_VERSION=$(grep "^version=" "$MODDIR/module.prop" 2>/dev/null | cut -d= -f2)
INSTALLED_VERSION=$(cat "$DBDIR/.version" 2>/dev/null)

if [ "$MODULE_VERSION" != "$INSTALLED_VERSION" ]; then
    log "Copying binaries (version: $INSTALLED_VERSION -> $MODULE_VERSION)"
    cp "$MODDIR/openssh/bin/sshd" "$DBDIR/bin/sshd"
    cp "$MODDIR/openssh/bin/sftp-server" "$DBDIR/bin/sftp-server"
    cp "$MODDIR/openssh/bin/mkpasswd" "$DBDIR/bin/mkpasswd"
    chmod 755 "$DBDIR/bin/sshd" "$DBDIR/bin/sftp-server" "$DBDIR/bin/mkpasswd"
    echo "$MODULE_VERSION" > "$DBDIR/.version"
    log "Binaries copied"
else
    log "Binaries up to date (version: $MODULE_VERSION)"
fi

# ========== 复制配置文件 ==========
# sshd_config 每次都更新 (端口由 -p 参数控制)
cp "$MODDIR/openssh/etc/sshd_config" "$DBDIR/etc/sshd_config"

# passwd/shadow/group/shells 仅首次复制 (用户可能已改密码)
for f in passwd shadow group shells; do
    if [ ! -f "$DBDIR/etc/$f" ]; then
        cp "$MODDIR/openssh/etc/$f" "$DBDIR/etc/$f"
        log "Copied default $f"
    fi
done

# 主机密钥仅首次复制
for key in ssh_host_rsa_key ssh_host_ecdsa_key ssh_host_ed25519_key; do
    if [ ! -f "$DBDIR/etc/$key" ]; then
        cp "$MODDIR/openssh/etc/$key" "$DBDIR/etc/$key" 2>/dev/null
        cp "$MODDIR/openssh/etc/${key}.pub" "$DBDIR/etc/${key}.pub" 2>/dev/null
        log "Copied host key: $key"
    fi
done

# ========== 设置文件权限 ==========
chmod 755 "$DBDIR/bin/sshd" "$DBDIR/bin/sftp-server" "$DBDIR/bin/mkpasswd"
chmod 644 "$DBDIR/etc/passwd" "$DBDIR/etc/group" "$DBDIR/etc/shells" "$DBDIR/etc/sshd_config"
chmod 600 "$DBDIR/etc/shadow"
chmod 600 "$DBDIR/etc/ssh_host_rsa_key" "$DBDIR/etc/ssh_host_ecdsa_key" "$DBDIR/etc/ssh_host_ed25519_key" 2>/dev/null
chmod 644 "$DBDIR/etc/ssh_host_rsa_key.pub" "$DBDIR/etc/ssh_host_ecdsa_key.pub" "$DBDIR/etc/ssh_host_ed25519_key.pub" 2>/dev/null

# authorized_keys
if [ ! -f "$DBDIR/home/.ssh/authorized_keys" ]; then
    touch "$DBDIR/home/.ssh/authorized_keys"
fi
chmod 700 "$DBDIR/home/.ssh"
chmod 600 "$DBDIR/home/.ssh/authorized_keys"

# ========== 创建 /dev/empty (特权分离目录) ==========
mkdir -p /dev/empty
chown root:root /dev/empty
chmod 755 /dev/empty
log "/dev/empty created"

# ========== 创建 /var 目录 (可能失败，没关系) ==========
mkdir -p /var/run /var/log 2>/dev/null
touch /var/log/lastlog /var/log/btmp 2>/dev/null
chmod 644 /var/log/lastlog /var/log/btmp 2>/dev/null

# ==========================================================
# 关键：在 /dev/ 创建符号链接，让补丁后的 sshd 能找到密码文件
# ==========================================================
# sshd 二进制已补丁:
#   /etc/passwd  -> /dev/passwd   (musl getpwnam)
#   /etc/shadow  -> /dev/shadow   (musl getspnam)
#   /etc/group   -> /dev/group    (musl getgrent)
#
# /dev/ 是 tmpfs，始终可写，不受 EROFS/SELinux 限制
# 符号链接指向 /data/adb/openssh/etc/ 中的实际文件
# 修改密码时只需更新 /data/adb/openssh/etc/shadow，符号链接自动生效
# ==========================================================

create_dev_symlinks() {
    log "Creating /dev/ symlinks..."
    for f in passwd shadow group; do
        # Remove existing symlink or file
        rm -f "/dev/$f" 2>/dev/null
        # Create symlink
        if ln -s "$DBDIR/etc/$f" "/dev/$f" 2>/dev/null; then
            log "  /dev/$f -> $DBDIR/etc/$f: OK"
        else
            log "  /dev/$f: FAILED to create symlink"
        fi
    done
}

create_dev_symlinks

# ========== 验证 ==========
for f in passwd shadow group; do
    if [ -f "/dev/$f" ] || [ -L "/dev/$f" ]; then
        if [ -f "$DBDIR/etc/$f" ]; then
            LINE=$(head -1 "$DBDIR/etc/$f" 2>/dev/null)
            log "VERIFY /dev/$f: OK (content: ${LINE:0:40}...)"
        else
            log "VERIFY /dev/$f: SYMLINK EXISTS BUT TARGET MISSING"
        fi
    else
        log "VERIFY /dev/$f: NOT FOUND - password auth will fail!"
    fi
done

# ========== 设置默认端口 ==========
if [ ! -f "$DBDIR/.port" ]; then
    echo -n "22" > "$DBDIR/.port"
fi

log "post-fs-data.sh completed"
