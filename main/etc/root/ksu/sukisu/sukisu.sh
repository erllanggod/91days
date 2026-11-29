# SukiSU-Nova by ShirkNeko, built into the kernel from the `builtin` branch, which carries its own SUSFS glue
# (KSU_SUSFS_* Kconfig, sus_path uid filter), so only the kernel side SUSFS patch is applied.
# Development happens on ShirkNeko's own git server; the GitHub copy (SukiSU-Nova/SukiSU-Nova) lags behind by days
# and has a different history, so its commit counts and version codes do not match the released manager.
ZAKO="https://git.zako.shirkneko.top:20004/shirkneko/SukiSU.git"
ROOT_LABEL="SukiSU-Nova"
ROOT_REPO="$ZAKO"
ROOT_BRANCH="builtin"

# The version code is 30000 + number of commits on `main` + 996, for the kernel and the manager APK alike (kbuild-config/version.mk).
ROOT_LOCAL_REFS=("main $ZAKO main")
ROOT_TAGS_REPO="$ZAKO"
# The compat probe turns on the old avc_has_perm(&selinux_state, ...) call whenever `struct selinux_state` exists, but
# 6.4+ kernels (including this 6.6) keep the struct and dropped the argument. Only keep the flag when avc.h still has it.
ROOT_KBUILD_APPEND=(
  'ifneq ($(shell grep -q "avc_has_perm.struct selinux_state" $(srctree)/security/selinux/include/avc.h; echo $$?),0)'
  'CFLAGS_core/init.o := $(filter-out -DKSU_COMPAT_HAS_SELINUX_STATE,$(CFLAGS_core/init.o))'
  'endif'
)

# Has the sus_path uid filter, so it needs the newer SUSFS like KernelSU-Next and BakaSU.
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
