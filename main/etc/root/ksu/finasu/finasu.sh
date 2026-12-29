ROOT_LABEL="FinaSU"
ROOT_REPO="https://github.com/LyraVoid/FinaSU"
ROOT_BRANCH="master"

ROOT_MAKEVARS=(
  KSU_EXPECTED_SIZE2=0x02cc
  KSU_EXPECTED_HASH2=2d89b50aaf1db013c2b6738f973f48b62ea21a3a8d7216bfec3521065d448458
  KSU_SECOND_SIGNATURE_RELEASE=1
)

REQUIRED=(KPROBES KALLSYMS_ALL EXT4_FS
          KSU KSU_SUSFS KSU_HOOK_SUSFS_INLINE
          KSU_SUSFS_SUS_PATH KSU_SUSFS_SUS_MOUNT KSU_SUSFS_SUS_KSTAT KSU_SUSFS_SPOOF_UNAME
          KSU_SUSFS_ENABLE_LOG KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG
          KSU_SUSFS_OPEN_REDIRECT KSU_SUSFS_SUS_MAP KSU_SUSFS_PRIORITY_UID_FILTER)

PROBES=("KSU_HOOK_SUSFS_INLINE ksu_handle_sys_reboot" "KSU_SUSFS susfs_init")

root_post_apply() {
  local root_dir="$1" ksrc="$2"
  local f="$root_dir/kernel/feature/path_hide.c"
  local decl='extern bool susfs_is_fuse_dirent_sus_path(struct super_block *sb, u64 ino);'
  [[ -f "$f" ]] || return 0
  grep -qxF "$decl" "$f" || return 0
  if grep -qE '\bsusfs_is_fuse_dirent_sus_path\s*\(' "$ksrc/fs/susfs.c" 2>/dev/null; then
    return 0
  fi
  python3 - "$f" "$decl" <<'PY'
import sys
p, decl = sys.argv[1], sys.argv[2]
txt = open(p).read()
stub = "static inline bool susfs_is_fuse_dirent_sus_path(struct super_block *sb, u64 ino) { (void)sb; (void)ino; return false; }"
assert decl in txt
open(p, "w").write(txt.replace(decl, stub, 1))
PY
  echo "   stubbed missing susfs_is_fuse_dirent_sus_path in FinaSU path_hide.c"
}
