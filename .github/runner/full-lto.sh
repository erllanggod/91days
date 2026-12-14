#!/usr/bin/env bash
set -euo pipefail

if [[ "${1:-}" == "--watch" ]]; then
  while sleep 60; do
    mem="$(free -m | awk '/^Mem:/{printf "ram %s/%s MB (avail %s MB)", $3, $2, $7}')"
    swp="$(awk 'NR>1{printf "%s:%d/%dMB ", $1, $4/1024, $3/1024}' /proc/swaps 2>/dev/null || true)"
    top_p="$(ps -eo rss=,comm= --sort=-rss | awk 'NR==1{printf "%s %d MB", $2, $1/1024}')"
    echo "[full-lto $(date -u +%H:%M:%S)] $mem | swap ${swp:-none}| top: $top_p"
  done
  exit 0
fi

ZRAM_GB="${1:-24}"
DISK_SWAP_GB="${2:-28}"

free -h

for svc in docker.socket docker containerd snapd.socket snapd mysql postgresql apache2 nginx mono-xsp4; do
  sudo systemctl stop "$svc" 2>/dev/null || true
done

sudo swapoff -a || true
sudo rm -f /mnt/swapfile

ZRAM_OK=0
if ! sudo modprobe zram 2>/dev/null; then
  sudo apt-get install -y -q "linux-modules-extra-$(uname -r)" >/dev/null 2>&1 || true
  sudo modprobe zram 2>/dev/null || true
fi

if [[ -b /dev/zram0 ]] && command -v zramctl >/dev/null 2>&1; then
  if [[ -f /sys/module/zswap/parameters/enabled ]]; then
    echo N | sudo tee /sys/module/zswap/parameters/enabled >/dev/null || true
  fi
  sudo zramctl --reset /dev/zram0 2>/dev/null || true
  if sudo zramctl --algorithm zstd --size "${ZRAM_GB}G" /dev/zram0 2>/dev/null \
    || sudo zramctl --size "${ZRAM_GB}G" /dev/zram0 2>/dev/null; then
    sudo mkswap /dev/zram0 >/dev/null
    sudo swapon -p 100 /dev/zram0
    ZRAM_OK=1
  fi
fi

if [[ "$ZRAM_OK" == 0 && -f /sys/module/zswap/parameters/enabled ]]; then
  echo zstd | sudo tee /sys/module/zswap/parameters/compressor >/dev/null 2>&1 || true
  echo 50 | sudo tee /sys/module/zswap/parameters/max_pool_percent >/dev/null 2>&1 || true
  echo Y | sudo tee /sys/module/zswap/parameters/enabled >/dev/null 2>&1 || true
fi

sudo fallocate -l "${DISK_SWAP_GB}G" /mnt/swapfile
sudo chmod 600 /mnt/swapfile
sudo mkswap /mnt/swapfile >/dev/null
sudo swapon -p 10 /mnt/swapfile

sudo sysctl -q vm.swappiness=100
sudo sysctl -q vm.page-cluster=0
sudo sysctl -q vm.watermark_scale_factor=125 || true
sync
echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null || true

free -h
swapon --show
