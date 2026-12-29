TREE_LABEL="CLO LTS"
TREE_REPO="erllanggod/clo91"
TREE_UPSTREAM_URL="https://git.codelinaro.org/clo/la/kernel/qcom.git"
TREE_BRANCH="kernel.lnx.6.6.r17-rel"
TREE_REF="0980b69922ea43e5d991d7b5c44ea8a5b6ac2b6d"
TREE_UPSTREAM_REF="560b5a4e0cc57d85e49216df185fb0e9c273b748"

TREE_DEFCONFIG="$DIR/clo_defconfig"
TREE_SERIES=""

TREE_PATCHES=(gki-protect-no-module-exports.patch kabi-genksyms-counted-by.patch kabi-genksyms-lts.patch)
TREE_BACKPORTS=(crc32-pmull rcu-lazy epoll-lazy-slack epoll-kfree-rcu swap-readahead erofs-fastpath f2fs-dentry-bounds fd-fastpath cow-lru-drain pipe-poll-once f2fs-hole-readahead ntsync bbr3 hid-ds4-clones)
TREE_ADDONS=(baseband-guard boeffla rekernel tcpbrutal uname-spoof)

TREE_BULLETS=(
  "Base: CLO + ACK LTS ($TREE_BRANCH + 6.6.166)"
  "Baseband Guard"
  "Boeffla Wakelock Blocker"
  "Native Qualcomm WALT"
  "NTSync"
  "Re:Kernel"
  "TCP: BBRv3, Brutal"
)
