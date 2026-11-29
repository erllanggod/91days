# MidoriSU = KOWX712/KernelSU plus midori01's commits from the `kow` branch of midori01/KernelSU
# (de-inlined SUSFS glue and extras), the same recipe as midori01/gki_ksu_workflow.
# SUSFS is applied "de-inlined": susfs-hooks-deinlined.patch is susfs-hooks.patch with the KernelSU inline hooks and
# SELinux hunks stripped (generated with midori01's susfs_deinlined tooling), because MidoriSU brings its own hooks.
ROOT_LABEL="MidoriSU"
ROOT_REPO="https://github.com/KOWX712/KernelSU"
ROOT_BRANCH="master"

ROOT_EXTRAS=("midorisu_kow https://github.com/midori01/KernelSU kow")
# midori01's tip commit is the de-inlined SUSFS glue; ~1 is "extra", ~2 is "temp fix". Applied oldest first.
ROOT_COMMITS=("midorisu_kow 2" "midorisu_kow 1" "midorisu_kow 0")
ROOT_KBUILD_APPEND=("ccflags-y += -Wno-pointer-bool-conversion")

SUSFS_PATCH="susfs-hooks-deinlined"
SUSFS_KEY="susfs_next"

# Manager package and signature of the MidoriSU manager (values from midori01/KernelSU main), so the
# manager signature is still verified instead of being switched off.
ROOT_MAKEVARS=(
  KSU_PACKAGE_NAME=com.midori.supermanager
  KSU_EXPECTED_SIZE=0x0368
  KSU_EXPECTED_HASH=b9ee6759de4794f954883458b722b97ae6527cb7709a051db9a2348c0eea1e42
)

# The MidoriSU manager expects its own version scheme: 30999 + number of commits on midori01/KernelSU main.
ROOT_TAGS_REPO="https://github.com/midori01/KernelSU"
root_dynamic_makevars() {
  local d n; d="$(mktemp -d)"
  if git -C "$d" init -q && git -C "$d" fetch -q --filter=tree:0 "$ROOT_TAGS_REPO" main 2>/dev/null; then
    n="$(git -C "$d" rev-list --count FETCH_HEAD)"
    echo "KSU_VERSION=$((30999 + n))"
  else
    echo "midorisu: cannot count commits on midori01/KernelSU, keeping the default version code" >&2
  fi
  rm -rf "$d"
}

REQUIRED=(KPROBES KALLSYMS_ALL EXT4_FS
          KSU KSU_SUSFS
          KSU_SUSFS_SUS_PATH KSU_SUSFS_SUS_MOUNT KSU_SUSFS_SUS_KSTAT KSU_SUSFS_SPOOF_UNAME
          KSU_SUSFS_ENABLE_LOG KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG
          KSU_SUSFS_OPEN_REDIRECT KSU_SUSFS_SUS_MAP KSU_SUSFS_PRIORITY_UID_FILTER)

PROBES=("KSU_SUSFS susfs_init")
