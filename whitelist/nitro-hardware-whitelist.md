# `nitro` (Acer Nitro AN515-45) Donanım ve Çekirdek Modül Beyaz Listesi

Tarih: 2026-12-21 · Kaynak: Canlı `lspci -nnk`, `lsmod`, `findmnt`, `/proc/crypto`, `aplay -l`, `/boot/config-7.3.9-300.fc45.x86_64`.

Bu dosya, `nitro-znver3` özel Linux çekirdeği derlenirken **kesinlikle korunması gereken** donanım, dosya sistemi, kripto, güvenlik ve yazılım bağımlılıklarının kanıta dayalı beyaz listesidir.

---

## 1. CPU, Anakart, Platform & Güç
| Donanım / Özellik | PCI / DMI Kimlik | Sürücü / Modül | Kconfig |
| :--- | :--- | :--- | :--- |
| AMD Ryzen 7 5800H (Cezanne · Zen 3) | `1022:1630`, `1022:166a..1671` | `amd-pstate-epp` (`active`), `k10temp`, `edac_mce_amd`, `amd_atl`, `intel_rapl_msr` | `CPU_SUP_AMD`, `AMD_PSTATE`, `SENSORS_K10TEMP`, `X86_AMD_PSTATE` |
| AMD IOMMU & KVM Sanallaştırma | `1022:1631` | `kvm`, `kvm_amd` | `AMD_IOMMU`, `KVM`, `KVM_AMD`, `VHOST_NET` |
| AMD PSP / CCP Kripto | `1022:15df` | `ccp` | `CRYPTO_DEV_CCP`, `CRYPTO_DEV_SP_PSP` |
| AMD FCH SMBus & Watchdog | `1022:790b`, `1022:790e` | `i2c_piix4`, `sp5100_tco`, `ee1004` | `I2C_PIIX4`, `SP5100_TCO` |
| Acer Platform / WMI / Fan / RGB | `Acer Nitro AN515-45 / Scala_CAS` | `acer_wmi` (**AN515-45 yamalı**), `acer_wireless`, `wmi_bmof`, `sparse_keymap` | `ACER_WMI`, `ACER_WIRELESS`, `ACPI_WMI`, `WMI_BMOF`, `HWMON` |

## 2. Grafik & Ekran
| Donanım / Özellik | PCI Kimlik | Sürücü / Modül | Kconfig |
| :--- | :--- | :--- | :--- |
| AMD Cezanne Radeon Vega (iGPU) | `1002:1638` | `amdgpu`, `drm_buddy`, `drm_display_helper`, `ttm`, `amdxcp` | `DRM_AMDGPU`, `DRM_AMD_DC` |
| NVIDIA RTX 3060 Mobile (dGPU) | `10de:2520` | `akmod-nvidia` (out-of-tree, `binrpm-pkg` ile otomatik) | `DRM_SIMPLEDRM`, `SYSFB_SIMPLEFB`, `FB_EFI` (`DRM_NOUVEAU` kapalı) |
| UScreen Sanal Ekran | DKMS | `evdi` (out-of-tree) | `DRM_KMS_HELPER`, `FB_SYS_*` |

## 3. Depolama, Kripto & Dosya Sistemleri
| Katman | Donanım / Kullanım | Sürücü / Modül |
| :--- | :--- | :--- |
| 2× Kingston NVMe SSD (`512G + 512G`) | `2646:500d`, `2646:5017` | `nvme`, `nvme_core`, `nvme_auth`, `nvme_keyring` |
| AMD FCH SATA AHCI (`1 TB NITRO_BACKUP`) | `1022:7901` | `ahci`, `libahci`, `sd_mod` |
| LUKS Tam Disk Şifreleme (`/`, `/home`) | AES-NI / VAES-AVX2 + XTS | `dm_crypt`, `aesni_intel`, `crypto_xts`, `sha256`, `essiv` |
| Kök & Sistem Dosya Sistemleri | `/`, `/home`, `/boot`, `/games`, `/boot/efi` | `btrfs` (+ `zstd`, `lz4`), `ext4`, `vfat` (+ `nls_cp437`, `nls_iso8859_1`, `nls_utf8`) |
| Harici & Kullanıcı FS | NTFS HDD, SD kart, Flatpak/AppImage, Docker | `ntfs3`, `exfat`, `fuse`, `overlay`, `binfmt_misc`, `tmpfs` |
| Sıkıştırılmış RAM Swap | `zram0` | `zram`, `zstd`, `lz4hc` |

## 4. Ağ, VPN, `zapret` & Konteynerler
| Donanım / Kullanım | Kimlik / Detay | Sürücü / Modül |
| :--- | :--- | :--- |
| Realtek Killer E2600 GbE | `10ec:2600` | `r8169`, `realtek` PHY |
| MediaTek MT7921 Wi-Fi 6 | `14c3:7961` | `mt7921e`, `mt7921_common`, `mt76`, `mac80211`, `cfg80211` |
| MediaTek MT7921 Bluetooth | `04ca:3802` | `btusb`, `btmtk`, `bluetooth`, `bnep`, `rfcomm`, `uhid` |
| Tailscale & ProtonVPN | L3 tünel | `tun`, `wireguard` |
| `zapret` (`nfqws3`) | Paket yönlendirme / DPI | `nfnetlink_queue`, `nft_queue`, `xt_NFQUEUE`, `xt_mark`, `xt_connmark`, `xt_conntrack`, `xt_MASQUERADE`, `nf_tables`, `nf_nat`, `nf_conntrack` |
| Docker / Podman / libvirt | Sanal ağ & izolasyon | `veth`, `bridge`, `br_netfilter`, `vxlan`, `macvlan`, `tap`, `cgroup2`, `seccomp`, `bpf` |

## 5. Ses, Kamera, Giriş & Oyun
| Donanım / Kullanım | Kimlik / Detay | Sürücü / Modül |
| :--- | :--- | :--- |
| Realtek ALC295 Analog + AMD ACP | `1022:15e3`, `1022:15e2` | `snd_hda_intel`, `snd_hda_codec_realtek`, `snd_hda_codec_alc269`, `snd_sof_amd_renoir` |
| NVIDIA GA106 HDMI Audio | `10de:228e` | `snd_hda_codec_hdmi`, `snd_hda_codec_nvhdmi` |
| USB Ses / MIDI / Mikrofon | Harici ses cihazları | `snd_usb_audio`, `snd_rawmidi`, `snd_ump` |
| Chicony HD Web Kamerası | `04f2:b72b` | `uvcvideo`, `videobuf2_*` |
| ELAN I2C-HID Touchpad | `04f3:31b1` | `i2c_hid_acpi`, `hid_multitouch` |
| SteelSeries Rival 3 + 2.4G + USB | `1038:1872`, `0c45:fefe`, `1022:1639` | `xhci_pci`, `xhci_hcd`, `usbhid`, `hid_generic`, `uinput`, `joydev` |
| Oyun & Wine / Proton | Steam, Lutris/umu, Gamepad | **`ntsync` (built-in!)**, `xpad`, `hid_playstation`, `hid_nintendo` |
| Tak-Çıkar Güvenlik Ağı | SD okuyucu, USB disk, Android ADB/MTP | `usb_storage`, `uas`, `cdc_acm`, `rndis_host`, `cdc_ether`, `r8152` |

## 6. Güvenlik & Fedora Uyumu (Kapatılmaz!)
- **SELinux:** `CONFIG_SECURITY_SELINUX=y`, `CONFIG_DEFAULT_SECURITY_SELINUX=y` (Fedora zorunluluğu).
- **Secure Boot / MOK:** `CONFIG_EFI_STUB=y`, `CONFIG_MODULE_SIG=y`, `CONFIG_MODULE_SIG_SHA512=y` (derlenen `vmlinuz` `/var/lib/dkms/mok.key` ile `sbsign` imzalanır).
- **Kırpılacak Gereksiz Sınıflar:** Intel CPU/GPU (`i915`/`xe`)/Wi-Fi (`iwlwifi`), Broadcom/Atheros/Realtek Wi-Fi, Dell/HP/Lenovo/ThinkPad/ASUS/MSI/Toshiba/Fujitsu platform sürücüleri, eski SCSI/RAID/FC/Infiniband/ISDN/ATM/CAN/Hamradio/DVB-TV kartları, `nouveau`.
