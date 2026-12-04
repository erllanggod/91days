PATCHES=()

REQUIRED=(SYSVIPC POSIX_MQUEUE IPC_NS PID_NS DEVTMPFS NETFILTER_XT_MATCH_ADDRTYPE)

OPTIONAL=(USER_NS IP6_NF_NAT IP6_NF_TARGET_MASQUERADE MACVLAN
          IP_NF_TARGET_REJECT IP6_NF_TARGET_REJECT NETFILTER_XT_TARGET_LOG NETFILTER_XT_MATCH_RECENT
          IP_SET IP_SET_HASH_IP IP_SET_HASH_NET NETFILTER_XT_SET
          TMPFS_POSIX_ACL TMPFS_XATTR)

PROBES=("SYSVIPC __arm64_sys_semget")

addon_apply() {
  local ksrc="$1" p f
  local patches=(sysvipc)
  [[ -f "$ksrc/kernel/sched/bore.c" ]] && patches=(bore-relocate sysvipc)
  for p in "${patches[@]}"; do
    f="$PROJ/main/etc/kabi/$p.patch"
    [[ -f "$f" ]] || { echo "addon 'droidspace': missing $f" >&2; return 1; }
    git -C "$ksrc" apply --check "$f" 2>/dev/null || { echo "addon 'droidspace': $p.patch does not apply cleanly" >&2; return 1; }
    git -C "$ksrc" apply "$f"
    echo "   applied $p.patch"
  done
}
