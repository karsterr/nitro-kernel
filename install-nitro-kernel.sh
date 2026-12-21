#!/usr/bin/env bash
# Safe installer for nitro-znver3 custom kernel RPM (preserves stock Fedora kernel in GRUB!)
# Must be run with sudo.
set -euo pipefail

if [[ "$EUID" -ne 0 ]]; then
  echo "Run with sudo: sudo $0" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KVER="${1:-7.3.10-nitro.znver3}"
VER_UNDER="${KVER//-/_}"
RPM="$(ls -1t "$ROOT"/out/kernel-"${VER_UNDER}"-*.x86_64.rpm | head -n 1)"
SRCDIR="$ROOT/src/linux-${KVER%%-*}"
MOK_KEY="/var/lib/dkms/mok.key"
MOK_DER="/var/lib/dkms/mok.pub"
MOK_PEM="/tmp/nitro-mok-$$.pem"

trap 'rm -f "$MOK_PEM"' EXIT

echo "==> Installing RPM (kernel only, skipping kernel-headers): $(basename "$RPM")"
dnf install -y --nogpgcheck "$RPM"

echo "==> Installing kernel-devel headers to /usr/src/kernels/${KVER} (world-readable for akmods)..."
DEVEL_DIR="/usr/src/kernels/${KVER}"
rm -rf "$DEVEL_DIR"
(cd "$SRCDIR" && srctree=. SRCARCH=x86 CC=gcc HOSTCC=gcc MAKE=make ./scripts/package/install-extmod-build "$DEVEL_DIR")
cp "$SRCDIR/.config" "$DEVEL_DIR/.config"
chown -R root:root "$DEVEL_DIR"
chmod -R a+rX "$DEVEL_DIR"
ln -sfn "$DEVEL_DIR" "/lib/modules/${KVER}/build"

echo "==> Signing vmlinuz with enrolled DKMS MOK key for Secure Boot..."
openssl x509 -inform DER -in "$MOK_DER" -out "$MOK_PEM"
for img in "/boot/vmlinuz-${KVER}" "/lib/modules/${KVER}/vmlinuz"; do
  if [[ -f "$img" ]]; then
    sbsign --key "$MOK_KEY" --cert "$MOK_PEM" --output "${img}.signed" "$img"
    mv "${img}.signed" "$img"
    sbverify --cert "$MOK_PEM" "$img"
  fi
done

echo "==> Building DKMS modules (e.g. evdi) for ${KVER}..."
dkms autoinstall -k "$KVER" || echo "WARN: dkms autoinstall returned non-zero (check logs)"

echo "==> Installing kernel-devel-uname-r bridge RPM (if present) for akmods..."
DEVEL_RPM="$(ls -1t "$ROOT"/out/kernel-devel-nitro-"${VER_UNDER}"-*.x86_64.rpm 2>/dev/null | head -n 1 || true)"
if [[ -n "$DEVEL_RPM" ]]; then
  dnf install -y --nogpgcheck "$DEVEL_RPM"
fi

echo "==> Checking akmods (NVIDIA) for ${KVER}..."
(cd /tmp && akmods --force --kernels "$KVER") || echo "WARN: akmods returned non-zero (check /var/cache/akmods/nvidia/)"

echo "==> Regenerating initramfs to include signed modules..."
dracut --force "/boot/initramfs-${KVER}.img" "$KVER"

echo "==> GRUB boot entries (official Fedora kernel remains available as fallback!):"
grubby --info=ALL | grep -E '^(index|title|kernel)='
echo ""
echo "==> Default GRUB entry:"
grubby --default-kernel
