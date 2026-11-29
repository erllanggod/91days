ROOT_LABEL="MidoriSU"
ROOT_REPO="https://github.com/erllanggod/KernelSU"
ROOT_BRANCH="main"

# main has no built-in SUSFS, so the glue (Kconfig, hooks, supercall) is applied as a patch on top of the pin.
# If a newer commit stops matching, the apply fails and scout falls back to the last good pin.
ROOT_PATCHES=(susfs-glue)

SUSFS_KEY="susfs_next"

REQUIRED=(KPROBES KALLSYMS_ALL EXT4_FS
          KSU KSU_SUSFS
          KSU_SUSFS_SUS_PATH KSU_SUSFS_SUS_MOUNT KSU_SUSFS_SUS_KSTAT KSU_SUSFS_SPOOF_UNAME
          KSU_SUSFS_ENABLE_LOG KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG
          KSU_SUSFS_OPEN_REDIRECT KSU_SUSFS_SUS_MAP KSU_SUSFS_PRIORITY_UID_FILTER)

PROBES=("KSU_SUSFS susfs_init")
