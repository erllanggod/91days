# SukiSU-Nova (SukiSU-Ultra, renamed) built into the kernel from the `builtin-new` branch, which carries its own
# SUSFS glue (KSU_SUSFS_* Kconfig, sus_path uid filter), so only the kernel side SUSFS patch is applied.
ROOT_LABEL="SukiSU-Nova"
ROOT_REPO="https://github.com/SukiSU-Nova/SukiSU-Nova"
ROOT_BRANCH="builtin-new"

# The builtin Makefile only counts commits since the v3.0.0 tag (30000 + count(main) - 4001 = 30007). The manager APK
# uses 30000 + count(main) + 996 (manager/build.gradle.kts, ci.yml), so the kernel gets the same number via a make var.
ROOT_LOCAL_REFS=("main https://github.com/SukiSU-Nova/SukiSU-Nova main")
ROOT_TAGS_REPO="https://github.com/SukiSU-Nova/SukiSU-Nova"
ROOT_KBUILD_APPEND=()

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
