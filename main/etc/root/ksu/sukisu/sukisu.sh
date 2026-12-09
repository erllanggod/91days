ZAKO="https://git.zako.shirkneko.top:20004/shirkneko/SukiSU.git"
ROOT_LABEL="SukiSU-Nova"
ROOT_REPO="$ZAKO"
ROOT_MIRROR_REPO="https://github.com/erllanggod/SukiSU-Nova.git"
ROOT_BRANCH="builtin"

ROOT_LOCAL_REFS=("main $ZAKO main")
ROOT_TAGS_REPO="$ZAKO"
ROOT_KBUILD_APPEND=(
  'ifneq ($(shell grep -q "avc_has_perm.struct selinux_state" $(srctree)/security/selinux/include/avc.h; echo $$?),0)'
  'CFLAGS_core/init.o := $(filter-out -DKSU_COMPAT_HAS_SELINUX_STATE,$(CFLAGS_core/init.o))'
  'endif'
)

SUSFS_KEY="susfs_next"

REQUIRED=(KSU KSU_SUSFS KSU_SUSFS_INLINE_HOOK
          KSU_SUSFS_SUS_PATH KSU_SUSFS_SUS_MOUNT KSU_SUSFS_SUS_KSTAT KSU_SUSFS_SPOOF_UNAME
          KSU_SUSFS_ENABLE_LOG KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG
          KSU_SUSFS_OPEN_REDIRECT KSU_SUSFS_SUS_MAP KSU_SUSFS_PRIORITY_UID_FILTER)

PROBES=("KSU_SUSFS susfs_init")

root_dynamic_makevars() {
  local n; n="$(git -C "$WORK/$ROOT" rev-list --count main 2>/dev/null || true)"
  [[ -n "$n" ]] && echo "KSU_VERSION=$((30996 + n))"
  return 0
}
