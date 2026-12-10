TREE_LABEL="CLO LTS"
TREE_REPO="erllanggod/clo91"
TREE_UPSTREAM_URL="https://git.codelinaro.org/clo/la/kernel/qcom.git"
TREE_BRANCH="kernel.lnx.6.6.r17-rel"
TREE_REF="268f4bc356f9698987e612574b9a440483a02e64"
TREE_UPSTREAM_REF="807d8c34a74fa74debabf4e5a72b950baddd3c9b"

TREE_DEFCONFIG="$DIR/clo_defconfig"
TREE_SERIES=""

TREE_PATCHES=(gki-protect-no-module-exports.patch kabi-genksyms-counted-by.patch)
TREE_BACKPORTS=(crc32-pmull rcu-lazy epoll-lazy-slack epoll-kfree-rcu swap-readahead erofs-fastpath f2fs-dentry-bounds fd-fastpath cow-lru-drain pipe-poll-once f2fs-hole-readahead ntsync bbr3 hid-ds4-clones)
TREE_ADDONS=(baseband-guard boeffla rekernel tcpbrutal ufs-compat)

TREE_BULLETS=(
  "Base: CLO + ACK LTS ($TREE_BRANCH + 6.6.164)"
  "Baseband Guard"
  "Boeffla Wakelock Blocker"
  "Native Qualcomm WALT"
  "NTSync"
  "Re:Kernel"
  "TCP: BBRv3, Brutal"
)
