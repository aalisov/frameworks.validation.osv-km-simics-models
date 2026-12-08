# KM Simics \- Common Setup

This page covers the build and workspace plumbing shared by the per-peripheral Simics testing guides: building ATF / U-Boot / Linux, assembling a Simics workspace, staging the binaries, and launching Simics.

It is intentionally version- and model-agnostic. Your peripheral testing guide pins the specifics that drift over time:

- the Simics package version,
- the base target script (for example `km-universal.simics` vs `km4-mudv-board.simics`),
- the source-tree refs (branches / commits),
- and the peripheral-specific source changes.

**Typical flow:** start in your peripheral guide, follow its "Prerequisites" pointer here, complete the steps on this page (applying your guide's source changes where prompted), then return to the peripheral guide for the target script and test cases.

Image recipes (root filesystem, FAT, ext4, UBI, RPD) live on a shared cookbook:

- <https://altera-corp.atlassian.net/wiki/x/nQAZUw>

**Prefer automation? You can skip the manual steps.** Everything on this page — clone, check out refs, build ATF/U-Boot/Linux, initialize the workspace, stage binaries, pad `u-boot.itb`, and launch — can be driven by a single config-driven helper script. If you don't need to run the steps by hand, jump straight to <https://altera-corp.atlassian.net/wiki/spaces/PSGLinux/pages/1393786890/KM+Simics+-+Common+Setup#Automation-(Optional)> section.

## Conventions

- `$WS` — the workspace base directory that holds the three source trees and the Simics workspace. Set it once: `export WS=/path/to/your/workspace`.
- `$SIMICS_VERSION` — the Simics package version your peripheral guide pins. Set it once: `export SIMICS_VERSION=<version>` (for example `export SIMICS_VERSION=6483`). The Simics workspace lives at `$WS/$SIMICS_VERSION`.
- Repo refs (ATF / U-Boot / Linux) come from your peripheral guide's Environment section.

Expected workspace layout:

```bash
$WS/
├── atf-src/                 # ARM Trusted Firmware
├── uboot-src/               # U-Boot
├── linux-src/               # Linux kernel
└── $SIMICS_VERSION/         # Simics workspace
    └── km-soc-hps-bin/      # final binaries + images consumed by the target script
```

The final build artifacts all land in `$SIMICS_VERSION/km-soc-hps-bin/`, which is where the target script looks for them.

## 1. Toolchain Shell

All build steps run inside an `arc shell` that provides the cross toolchain and host tools:

```bash
arc shell arm_gnu/linaro/aarch64,acds,soceds,python/3.9.7
```

Once inside that shell, set the cross-build environment (do this once per shell):

```bash
export ARCH=arm64
export CROSS_COMPILE=aarch64-none-linux-gnu-
source /nfs/site/disks/swip_etools_1/parser_generator/env.sh   # adds bison/flex/libtool to PATH
```

## 2. Clone and Check Out the Sources

Clone the three repositories. Check out the refs listed in your peripheral guide's Environment section (they differ per peripheral); the commands below show the clone step and where the checkout goes.

```bash
cd $WS

git clone https://github.com/altera-innersource/applications.fpga.soc.arm-trusted-firmware-dev atf-src
git -C atf-src checkout <ATF_REF>      # from your peripheral guide

git clone https://github.com/altera-innersource/applications.fpga.soc.uboot-socfpga-dev uboot-src
git -C uboot-src checkout <UBOOT_REF>  # from your peripheral guide

git clone https://github.com/altera-innersource/applications.fpga.soc.linux-socfpga-dev linux-src
git -C linux-src checkout <LINUX_REF>  # from your peripheral guide
```

## 3. Apply Your Peripheral's Source Changes

Before building, apply the source changes from your peripheral guide's "Source changes" section (e.g. device-tree and defconfig edits that enable the peripheral). Apply them now, in the matching source tree, then continue with the build steps below.

## 4. Build ATF

```bash
cd $WS/atf-src
make -j"$(nproc)" PLAT=km bl31
```

This produces `build/km/release/bl31.bin`, consumed by the U-Boot build.

## 5. Build U-Boot

U-Boot needs `bl31.bin` from ATF in its top directory:

```bash
cd $WS/uboot-src
cp ../atf-src/build/km/release/bl31.bin .
```

U-Boot's host tools (mkimage, etc.) link against OpenSSL. If your host's OpenSSL is newer than what U-Boot expects and the build fails on OpenSSL symbols, point the host build at a known-good 1.1.1 first:

```bash
OPENSSL_ROOT=/p/psg/ctools/openssl/1.1.1l/1/linux64/rel
export HOSTCFLAGS="-I${OPENSSL_ROOT}/include"
export HOSTLDFLAGS="-L${OPENSSL_ROOT}/lib"
export HOSTCXXFLAGS="-I${OPENSSL_ROOT}/include"
export LD_LIBRARY_PATH="${OPENSSL_ROOT}/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
```

Then configure and build:

```bash
make socfpga_km_defconfig
make -j"$(nproc)"
```

## 6. Build Linux

```bash
cd $WS/linux-src
make defconfig
make -j"$(nproc)" Image
make -j"$(nproc)" intel/socfpga_km.dtb
```

## 7. Initialize the Simics Workspace

Create the workspace directory and let Simics scaffold it (one time):

```bash
cd $WS
mkdir -p $SIMICS_VERSION
cd $SIMICS_VERSION
arc shell fpga_simics_test/main/$SIMICS_VERSION -- simics_intelfpga_cli --reinitialize
cd $WS
```

## 8. Place Binaries and Images

Copy the build outputs into `$SIMICS_VERSION/km-soc-hps-bin/`:

```bash
BIN=$WS/$SIMICS_VERSION/km-soc-hps-bin
mkdir -p "$BIN"

# U-Boot
cp $WS/uboot-src/u-boot                      "$BIN/"
cp $WS/uboot-src/u-boot.itb                  "$BIN/"
cp $WS/uboot-src/spl/u-boot-spl              "$BIN/"
cp $WS/uboot-src/spl/u-boot-spl-dtb.bin      "$BIN/"
cp $WS/uboot-src/spl/u-boot-spl-dtb.hex      "$BIN/"

# Linux
cp $WS/linux-src/arch/arm64/boot/Image                     "$BIN/"
cp $WS/linux-src/arch/arm64/boot/dts/intel/socfpga_km.dtb  "$BIN/"
```

You also need a root filesystem and an SD image. Build the rootfs as described on [KM Image Creation](<https://altera-corp.atlassian.net/wiki/spaces/PSGLinux/pages/1394147485/KM+Image+Creation#1.1-Create-a-New-Ramdisk-(cpio)>) (your peripheral guide states which `MODULES`, if any, it needs), then copy the resulting ramdisk into `$BIN`. The SD image is provided by the reference design:

```bash
# rootfs.cpio.gz.u-boot is produced per the Image Creation page
cp /path/to/rootfs.cpio.gz.u-boot                  "$BIN/"
# SD image - adjust to the reference design / revision you are using
cp /path/to/gsrd-console-image-agilex5.wic         "$BIN/"
```

Any other test-case-specific images (for example a FAT image or an ext4 rootfs for USB) are also created from the [KM Image Creation](https://altera-corp.atlassian.net/wiki/spaces/PSGLinux/pages/1394147485/KM+Image+Creation) cookbook; the peripheral guide's test case sections say which ones it needs.

## 9. Pad `u-boot.itb` to the OSPI Slot

The Simics boot ROM reads U-Boot from a fixed 5 MiB OSPI partition. Pad the FIT image out to that size and save it as `u-boot.bin`, otherwise the boot ROM reads past end-of-file:

```bash
cp "$BIN/u-boot.itb" "$BIN/u-boot.bin"
truncate -s 5242880 "$BIN/u-boot.bin"
```

## 10. Launching Simics

Your peripheral guide provides the target script (for example `targets/test.simics`) under `$SIMICS_VERSION/targets/`. Launch it with:

```bash
cd $WS/$SIMICS_VERSION
arc shell fpga_simics_test/main/$SIMICS_VERSION -- ./simics targets/<your-script>.simics
```

This brings up the platform and runs SPL then U-Boot proper. Wait for the U-Boot prompt on the HPS serial console.

## Automation (Optional)

All of the steps above (clone, check out, build ATF/U-Boot/Linux, initialize the workspace, stage binaries, pad `u-boot.itb`, and launch) can be driven by a single config-driven helper script instead of running each command by hand. Point a variable at it:

```bash
export SIMICS_UTIL=/nfs/site/disks/swuser_work_haseebtx/scripts/simics/simics_util.sh
```

The script reads a `config.ini` from the current directory that pins the Simics version, target script, source repositories/refs, and image paths. Your peripheral guide provides the `config.ini` to use (see its "Automation config" section). Unlike the manual steps, the script enters the required `arc shell` itself, so you do not need to start one first.

Run it from the workspace base directory `$WS`:

```bash
cd $WS

# 1. Create/edit config.ini (scaffolds a template on first run); paste in the
#    config.ini from your peripheral guide.
"$SIMICS_UTIL" config

# 2. Clone, check out the configured refs, build all three sources, initialize the
#    workspace, stage binaries, and pad u-boot.itb (Sections 1-9).
"$SIMICS_UTIL" reinit

# 3. Launch Simics with the configured target script (Section 10).
"$SIMICS_UTIL" run
```

Re-run `reinit` after changing a source tree or `config.ini`.

The peripheral source changes (your guide's "Source changes" section) must be present in the cloned trees before they are built. If they are not already committed on the configured refs, apply them in the cloned trees and then run (or re-run) `reinit`.
