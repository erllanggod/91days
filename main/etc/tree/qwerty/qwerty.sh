source "$PROJ/main/config/pins.lock"

TREE_LABEL="ACK LTS"
TREE_REPO="erllanggod/qwerty"
TREE_BRANCH="$KERNEL_COMMON_BRANCH"
TREE_REF="$KERNEL_COMMON_REF"
TREE_UPSTREAM_REF="$KERNEL_COMMON_UPSTREAM_REF"

TREE_DEFCONFIG="$PROJ/main/config/vanilla_defconfig"
TREE_SERIES="$PROJ/main/etc/cpatch/series"

TREE_PATCHES=(kabi-genksyms-lts.patch)
TREE_BACKPORTS=(crc32-pmull rcu-lazy epoll-lazy-slack epoll-kfree-rcu swap-readahead erofs-fastpath f2fs-dentry-bounds fd-fastpath cow-lru-drain pipe-poll-once f2fs-hole-readahead)
TREE_ADDONS=(baseband-guard boeffla rekernel sss tcpbrutal uname-spoof)

TREE_BULLETS=(
  "ADIOS I/O Scheduler"
  "Baseband Guard"
  "Boeffla Wakelock Blocker"
  "BORE Scheduler"
  "kcompressd + le9uo"
  "NTSync"
  "Re:Kernel"
  "Reflex CPU Governor"
  "SSS CPU Governor"
  "TCP: BBRv3, Brutal"
)
