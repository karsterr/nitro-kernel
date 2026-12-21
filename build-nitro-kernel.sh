#!/usr/bin/env bash
# Reproducible hybrid kernel builder for nitro (Acer Nitro AN515-45, Fedora 45)
# Usage: ./build-nitro-kernel.sh [7.3.10] [--config-only]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KVER="${1:-7.3.10}"
CONFIG_ONLY="${2:-}"
MAJOR="${KVER%%.*}"
TARBALL="$ROOT/src/linux-${KVER}.tar.xz"
SRCDIR="$ROOT/src/linux-${KVER}"
BASE_CFG="/boot/config-$(uname -r)"
FRAG_CFG="$ROOT/config/nitro-znver3.config"
EXTRA_MODS="$ROOT/config/extra-modules-whitelist.txt"
OUTDIR="$ROOT/out"

mkdir -p "$ROOT/src" "$OUTDIR"

# 1. Fetch & extract kernel source
if [[ ! -f "$TARBALL" ]]; then
  echo "==> Downloading linux-${KVER}.tar.xz..."
  curl -fL "https://cdn.kernel.org/pub/linux/kernel/v${MAJOR}.x/linux-${KVER}.tar.xz" -o "$TARBALL"
fi

if [[ ! -d "$SRCDIR" ]]; then
  echo "==> Extracting linux-${KVER}..."
  tar -xf "$TARBALL" -C "$ROOT/src"
fi

cd "$SRCDIR"

# 2. Apply local patches cleanly (idempotent)
for p in "$ROOT"/patches/*.patch; do
  [[ -e "$p" ]] || continue
  name="$(basename "$p")"
  if patch -p1 --dry-run -R -f -s < "$p" >/dev/null 2>&1; then
    echo "==> Patch already applied: $name"
  elif patch -p1 --dry-run -f -s < "$p" >/dev/null 2>&1; then
    echo "==> Applying patch: $name"
    patch -p1 < "$p"
  else
    echo "ERROR: Patch failed cleanly on linux-${KVER}: $name" >&2
    exit 1
  fi
done

# 3. Build combined LSMOD list (running modules + extra hardware safety-net whitelist)
LSMOD_FILE="$ROOT/src/lsmod-combined.txt"
{
  lsmod
  grep -vE '^\s*(#|$)' "$EXTRA_MODS" | awk '{print $1, 0, 0}'
} > "$LSMOD_FILE"

echo "==> Seeding .config from $BASE_CFG and trimming via localmodconfig..."
cp "$BASE_CFG" .config
make LSMOD="$LSMOD_FILE" localmodconfig </dev/null >/dev/null

echo "==> Merging nitro-znver3.config fragment..."
./scripts/kconfig/merge_config.sh -m .config "$FRAG_CFG"
make olddefconfig >/dev/null

# 4. Mandatory Kconfig preflight check (fail fast before compiling!)
echo "==> Running mandatory Kconfig preflight check..."
MUST_HAVE=(
  CONFIG_X86_NATIVE_CPU
  CONFIG_PREEMPT_LAZY
  CONFIG_HZ_1000
  CONFIG_DEBUG_INFO_BTF
  CONFIG_SCHED_CLASS_EXT
  CONFIG_X86_AMD_PSTATE
  CONFIG_LRU_GEN_ENABLED
  CONFIG_NTSYNC
  CONFIG_DEFAULT_BBR
  CONFIG_ZRAM_DEF_COMP_ZSTD
  CONFIG_SECURITY_SELINUX
  CONFIG_EFI_STUB
  CONFIG_BTRFS_FS
  CONFIG_EXT4_FS
  CONFIG_DM_CRYPT
  CONFIG_CRYPTO_XTS
  CONFIG_BLK_DEV_NVME
  CONFIG_SATA_AHCI
  CONFIG_NTFS3_FS
  CONFIG_EXFAT_FS
  CONFIG_FUSE_FS
  CONFIG_OVERLAY_FS
  CONFIG_DRM_AMDGPU
  CONFIG_ACER_WMI
  CONFIG_MT7921E
  CONFIG_R8169
  CONFIG_BT_MTK
  CONFIG_KVM_AMD
  CONFIG_TUN
  CONFIG_WIREGUARD
  CONFIG_NF_TABLES
  CONFIG_NETFILTER_NETLINK_QUEUE
  CONFIG_NFT_QUEUE
  CONFIG_NETFILTER_XT_TARGET_NFQUEUE
  CONFIG_SND_HDA_CODEC_REALTEK
  CONFIG_HID_MULTITOUCH
  CONFIG_USB_STORAGE
  CONFIG_USB_UAS
)

MISSING=0
for sym in "${MUST_HAVE[@]}"; do
  if ! grep -qE "^${sym}=(y|m)$" .config; then
    echo "  [FAIL] Missing required option: $sym" >&2
    MISSING=1
  fi
done

if [[ "$MISSING" -ne 0 ]]; then
  echo "ERROR: Preflight failed! Fix config/nitro-znver3.config before building." >&2
  exit 1
fi

MOD_COUNT=$(grep -c '=m$' .config)
Y_COUNT=$(grep -c '=y$' .config)
echo "==> Preflight PASSED! (built-in: $Y_COUNT, modules: $MOD_COUNT)"
grep -E '^(CONFIG_LOCALVERSION|CONFIG_X86_NATIVE_CPU|CONFIG_DEFAULT_TCP_CONG|CONFIG_ZRAM_DEF_COMP|CONFIG_NTSYNC|CONFIG_HZ=|CONFIG_DEBUG_INFO_BTF)' .config

if [[ "$CONFIG_ONLY" == "--config-only" ]]; then
  echo "==> --config-only requested; stopping before build."
  exit 0
fi

# 5. Build Fedora-native binary RPM package with ccache
echo "==> Building binary RPM with $(nproc) threads (ccache enabled)..."
export CC="ccache gcc"
make -j"$(nproc)" CC="ccache gcc" binrpm-pkg

cp -v rpmbuild/RPMS/x86_64/kernel-"${KVER//-/_}"*.rpm "$OUTDIR/"

# 6. Build lightweight Provides bridge RPM so Fedora akmods (NVIDIA) finds kernel-uname-r & kernel-devel-uname-r
FULL_KVER="$(cat include/config/kernel.release)"
VER_UNDER="${FULL_KVER//-/_}"
META_TOP="$ROOT/src/devel-meta-rpm"
mkdir -p "$META_TOP/SPECS"
cat <<SPEC > "$META_TOP/SPECS/kernel-devel-nitro.spec"
Name: kernel-devel-nitro
Version: ${VER_UNDER}
Release: 1.fc45
Summary: RPM Provides bridge for ${FULL_KVER} (Fedora akmods support)
License: GPL-2.0-only
Provides: kernel-uname-r = ${FULL_KVER}
Provides: kernel-devel-uname-r = ${FULL_KVER}
Provides: kernel-devel = ${VER_UNDER}-1.fc45
BuildArch: x86_64

%description
Provides kernel-uname-r and kernel-devel-uname-r for ${FULL_KVER}.

%files
SPEC
rpmbuild -bb --define "_topdir $META_TOP" "$META_TOP/SPECS/kernel-devel-nitro.spec" >/dev/null
cp -v "$META_TOP/RPMS/x86_64/kernel-devel-nitro-${VER_UNDER}"-*.rpm "$OUTDIR/"

echo ""
echo "==> BUILD COMPLETE! Generated RPMs in $OUTDIR:"
ls -lh "$OUTDIR"/kernel-*.rpm
