#!/usr/bin/env bash
# Build kernel release N for the Fairphone 5 and lay it out as phonewave's
# devices/fp5/boot/build-boot.sh expects it. Needs clang, lld and bc.
# usage: PERPETUA=linux-perpetua-checkout PERPETUA_BUILD=folder tools/kernel-release.sh N
set -euo pipefail
export ARCH=arm64 LLVM=1
N=${1:?usage: kernel-release.sh N} K=$(realpath "${PERPETUA:?}") B=$(realpath -m "${PERPETUA_BUILD:?}")
O=${KERNEL_OBJECTS:-$B/objects} R=$B/releases/devices-$N-fp5
[ ! -e "$R" ] || { echo "$R exists: take a new number" >&2; exit 1; }
cd "$K"; mkdir -p "$O"
devices/config fp5 "$O"
make O="$O" LOCALVERSION="-devices$N-fp5" -j"$(nproc)" Image modules dtbs
mkdir -p "$R/artifacts"
make -s O="$O" LOCALVERSION="-devices$N-fp5" INSTALL_MOD_PATH="$R/modules-root" INSTALL_MOD_STRIP=1 modules_install
cp "$O/arch/arm64/boot/Image" "$O/System.map" "$R/artifacts/"
cp "$O/.config" "$R/artifacts/kernel.config"
cp "$O/arch/arm64/boot/dts/qcom/qcm6490-fairphone-fp5.dtb" "$R/artifacts/fp5.dtb"
printf '{"release": "%s"}\n' "$(cat "$O/include/config/kernel.release")" > "$R/manifest.json"
(cd "$R" && find artifacts manifest.json -type f | LC_ALL=C sort | xargs sha256sum > SHA256SUMS)
cat "$R/manifest.json"
