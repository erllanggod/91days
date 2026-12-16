TREE_LABEL="CLO LTS"
TREE_REPO="erllanggod/clo91"
TREE_UPSTREAM_URL="https://git.codelinaro.org/clo/la/kernel/qcom.git"
TREE_BRANCH="kernel.lnx.6.6.r17-rel"
TREE_REF="81c3646d1e33aaeee32b83f12a214bc80ad8f9ab"
TREE_UPSTREAM_REF="1f631231f0090365435d5418bd75de46ef9c3eca"

TREE_DEFCONFIG="$DIR/clo_defconfig"
TREE_SERIES=""

TREE_PATCHES=(gki-protect-no-module-exports.patch kabi-genksyms-counted-by.patch)
TREE_BACKPORTS=(crc32-pmull rcu-lazy epoll-lazy-slack epoll-kfree-rcu swap-readahead erofs-fastpath f2fs-dentry-bounds fd-fastpath cow-lru-drain pipe-poll-once f2fs-hole-readahead ntsync bbr3 hid-ds4-clones)
TREE_ADDONS=(baseband-guard boeffla rekernel tcpbrutal uname-spoof)

TREE_BULLETS=(
  "Base: CLO + ACK LTS ($TREE_BRANCH + 6.6.165)"
  "Baseband Guard"
  "Boeffla Wakelock Blocker"
  "Native Qualcomm WALT"
  "NTSync"
  "Re:Kernel"
  "Stock GKI Uname Spoof"
  "TCP: BBRv3, Brutal"
)
