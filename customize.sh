#!/system/bin/sh
# customize.sh - Magisk module installation script

SKIPUNZIP=0

ui_print "==============================="
ui_print " OpenSSH SSH/SFTP Server"
ui_print " Static Build v9.7p1"
ui_print " Android 16 Compatible"
ui_print "==============================="
ui_print ""
ui_print "• OpenSSH 9.7p1 (OpenSSL 3.3.0)"
ui_print "• SFTP with umask support"
ui_print "• Password + Public Key auth"
ui_print "• AES-GCM / ChaCha20 support"
ui_print "• WebUI for management"
ui_print "• Android 11-16 compatible"
ui_print ""
ui_print "Default password: 1234"
ui_print "Default port: 22"
ui_print ""

# Set permissions for binaries
set_perm $MODPATH/openssh/bin/sshd 0 0 0755
set_perm $MODPATH/openssh/bin/sftp-server 0 0 0755
set_perm $MODPATH/openssh/bin/mkpasswd 0 0 0755

# Set permissions for etc files
set_perm $MODPATH/openssh/etc/passwd 0 0 0644
set_perm $MODPATH/openssh/etc/shadow 0 0 0600
set_perm $MODPATH/openssh/etc/group 0 0 0644
set_perm $MODPATH/openssh/etc/shells 0 0 0644

# Set permissions for host keys
set_perm $MODPATH/openssh/etc/ssh_host_rsa_key 0 0 0600
set_perm $MODPATH/openssh/etc/ssh_host_ecdsa_key 0 0 0600
set_perm $MODPATH/openssh/etc/ssh_host_ed25519_key 0 0 0600
set_perm $MODPATH/openssh/etc/ssh_host_rsa_key.pub 0 0 0644
set_perm $MODPATH/openssh/etc/ssh_host_ecdsa_key.pub 0 0 0644
set_perm $MODPATH/openssh/etc/ssh_host_ed25519_key.pub 0 0 0644
set_perm $MODPATH/openssh/etc/sshd_config 0 0 0644

# Set permissions for scripts
set_perm $MODPATH/post-fs-data.sh 0 0 0755
set_perm $MODPATH/service.sh 0 0 0755
set_perm $MODPATH/restart.sh 0 0 0755
set_perm $MODPATH/changepw.sh 0 0 0755

ui_print "Installation complete!"
ui_print ""
ui_print "Important: Reboot to start SSH server."
ui_print ""
ui_print "After reboot, connect with:"
ui_print "  ssh root@<device-ip>"
ui_print "  Password: 1234"
ui_print ""
ui_print "Use WebUI to change password and manage service."
ui_print ""
ui_print "Note: Binaries are patched to read password"
ui_print "  files via /dev/ symlinks -> /data/adb/openssh/"
ui_print "  No mount operations, no /system dependency."
