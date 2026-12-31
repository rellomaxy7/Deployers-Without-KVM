#!/usr/bin/env bash
# EXPERIMENTAL: Cloud Deployer V1 without systemd. Choose 1 in the menu.
set -e
[ -d /run/systemd/system ] && { echo "systemd is running; use the normal installer."; exit 1; }
cd /root
[ -d tr1qz-deployers-main ] || curl -fsSL https://github.com/rellomaxy7/tr1qz-deployers/archive/main.tar.gz | tar xz
cd tr1qz-deployers-main/cloud-deployer
sed '/systemd is not running/d; /^main "\$@"$/d; s#https://ifconfig.co#https://api.ipify.org#' install.sh > nosystemd-install.sh
cat >> nosystemd-install.sh <<'OVR'

ask_warp() { WARP=0; }

cat > /usr/local/bin/deployer-incus <<'INC'
#!/bin/bash
mount --make-rshared / 2>/dev/null
cg=/sys/fs/cgroup
mkdir -p $cg/init 2>/dev/null
for p in $(cat $cg/cgroup.procs); do echo $p > $cg/init/cgroup.procs 2>/dev/null; done
for c in $(cat $cg/cgroup.controllers); do echo +$c > $cg/cgroup.subtree_control 2>/dev/null; done
groupadd -f incus-admin
grep -q '^root:' /etc/subuid || echo 'root:1000000:1000000000' >> /etc/subuid
grep -q '^root:' /etc/subgid || echo 'root:1000000:1000000000' >> /etc/subgid
mkdir -p /var/log/incus
incus info >/dev/null 2>&1 && exit 0
bin=/usr/libexec/incus/incusd; [ -x $bin ] || bin=$(command -v incusd)
setsid nohup $bin --group incus-admin --logfile /var/log/incus/incus.log >/var/log/incus/out.log 2>&1 &
for i in $(seq 30); do sleep 2; incus info >/dev/null 2>&1 && exit 0; done
tail -n 20 /var/log/incus/out.log; exit 1
INC
chmod 755 /usr/local/bin/deployer-incus

v1_incus() {
  apt_ install -yq procps
  /usr/local/bin/deployer-incus
  incus storage list -f csv | grep -q . || incus admin init --auto --storage-backend dir
  touch /tmp/deployer-dir-storage
  mkdir -p /etc/systemd/system
}

start_services() {
  cat > /usr/local/bin/deployer-start <<'RUN'
#!/bin/bash
/usr/local/bin/deployer-stop
/usr/local/bin/deployer-incus || exit 1
/usr/local/sbin/zenero-firewall || exit 1
install -d -o zenero-agent -g zenero-bot -m 750 /run/zenero
loop() { n=$1; shift; setsid nohup bash -c 'while true; do "$@"; sleep 5; done' deployer-loop "$@" >/var/log/deployer-$n.log 2>&1 & echo $! >>/run/deployer.pids; }
cd /opt/zenero
loop agent setpriv --reuid=zenero-agent --regid=zenero-bot --init-groups env HOME=/run/zenero .venv/bin/python -u agent.py
sleep 5
loop bot setpriv --reuid=zenero-bot --regid=zenero-bot --init-groups env HOME=/tmp .venv/bin/python -u bot.py
loop router setpriv --reuid=zenero-piper --regid=zenero-piper --init-groups /opt/sshpiper/sshpiperd -p 22000 -i /var/lib/zenero-piper/host_key /opt/sshpiper/plugins/yaml --config /var/lib/zenero-route/routes.yaml --no-check-perm
RUN
  cat > /usr/local/bin/deployer-stop <<'STOP'
#!/bin/bash
[ -f /run/deployer.pids ] && for p in $(cat /run/deployer.pids); do kill -- -$p 2>/dev/null; done
rm -f /run/deployer.pids
STOP
  chmod 755 /usr/local/bin/deployer-start /usr/local/bin/deployer-stop
  /usr/local/bin/deployer-start
  sleep 15
  local p bad=0
  for p in '^\.venv/bin/python -u agent\.py' '^\.venv/bin/python -u bot\.py' '^/opt/sshpiper/sshpiperd -p'; do
    pgrep -f "$p" >/dev/null || { echo "$p is not running"; bad=1; }
  done
  tail -n 8 /var/log/deployer-*.log
  [ $bad = 0 ]
}
main "$@"
OVR
bash nosystemd-install.sh
