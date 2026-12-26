# Denial Mobile on the Fairphone 5

An unofficial port of [Denial Mobile](https://denialwm.org/) (Arch Linux ARM with the Denial shell) to the Fairphone 5 (`fp5`, QCM6490). It runs on the [Perpetua kernel](https://github.com/denialwm/linux-perpetua) with a set of patches, plus a device folder for [phonewave](https://github.com/denialwm/phonewave) and a few files on the phone.

> **Experimental.** See [Known problems](#known-problems). **Calls have never been tried, emergency calls included: do not rely on this phone for them.** There is no one-step installer. You need an unlocked bootloader, a way back to a working system, and to be comfortable with `fastboot`. Installing erases your data. This is not made or supported by the Denial project or by Fairphone.

Everything below was seen on one phone, coming from the stock release `FP5.VT34.C.120.20261029` (Android 15), on kernel 7.4.0.

## What works

| Feature | Status | Notes |
| --- | --- | --- |
| Display, touch, GPU | Works | 24 starts in a row without a display error |
| Wi-Fi, Bluetooth | Works | Bluetooth: scanning only was tried |
| Mobile data (4G) | Partly tested | Registers and the data session comes up; traffic was not measured |
| Calls, VoLTE, SMS | Not tested | The audio routes and the VoLTE settings are there |
| Speakers, microphones | Works | |
| Cameras (main, ultrawide, front) | Works | Photos. Colours need a calibration that is not included, see below. No optical stabilisation: it has no driver |
| Fingerprint | Works | Enrol in Settings, unlock from the lock screen. The PIN is needed first after a restart |
| Video decoding | Works | H.264, HEVC and VP9, frames equal to software decoding |
| Video encoding, screen recording | Works | Without `kernel-patches/0030`-`0032`, starting an encode resets the phone |
| Android apps | Works | Through Droidloom |
| Sensors | Found | Accelerometer, gyroscope, magnetometer, light, proximity. Rotation and proximity not checked in use |
| Vibration | Not confirmed | The motor takes commands |
| Sleep, battery life | Not tested | |
| NFC, GPS, video over USB-C | Not tested | |

## Known problems

- **The firmware of the video chip reported an error** twice while an Android app played a video. The cause is unknown. `kernel-patches/0029` fixes what it led to, a kernel fault that hung the next restart; the error did not come back in later tests, so that path has not been run again.
- **HEVC recordings are coded at the padded height** (1088 lines for 1080).
- **`HW configuration is not supported`** from the rear cameras in the kernel log at boot is harmless: the driver is waiting for the lens motor.
- **Denial's packages do not know this phone yet.** The files under `files/` are laid beside them by hand. If a later package brings its own `focaltech-worker` or Fairphone 5 audio profile, `pacman` reports a file conflict: remove the ones from here first.
- **`pacman` never updates the kernel.** It is in the `boot` partition.

Found and fixed on the way:

- **Black screen in the boot userspace.** The display block was reset and the panel held in reset while the driver was still waiting (`0007`, `0008`).
- **Freeze as the display driver starts** (10 starts of 11). A late reset of the display block, which no command-mode panel on this chip had gone through before (`0009`).
- **No picture in about 1 start of 14.** The driver answered an error left by the bootloader with a controller reset, in the middle of starting up (`0011`).
- **Nearly black main camera.** The driver stopped the gain at 1.06x (`0022`).
- **A click from the ultrawide's lens** each time it opened (`0023`), and a knock when its focus sweep reached the stop (the focus range in `imx858.toml`).

## What is in here

| Path | Contents |
| --- | --- |
| `kernel-patches/` | 33 patches for linux-perpetua, branch `perpetua/v7.4` at `0b5702555`. Apply in order: sound (`0001`-`0003`), boot and device (`0004`-`0006`), display (`0007`-`0012`), cameras (`0013`-`0023`), fingerprint (`0024`-`0028`), video (`0029`-`0033`) |
| `phonewave-patches/` | 4 patches for phonewave `main` at `193ee39`: audio profile, camera sensors, fingerprint, device folder with the boot image's build script |
| `files/` | What goes on the installed system until Denial's packages have it |
| `tools/kernel-release.sh` | Builds the kernel and lays it out for the boot image script |

## What you have to supply

The firmware is proprietary and is **not** included. Take it from Fairphone's factory package for your phone. `phonewave-patches/0004` says where each file goes, in `devices/fp5/README.md`. The boot image needs:

- `stock/boot.img`, as the template of the header, with a `SHA256SUMS` beside it;
- `firmware/tail/`, with its own `SHA256SUMS`: `qca/msbtfw11.mbn`, `qca/msbtfw11.tlv`, `qca/msnv11.bin`, `qcom/a660_gmu.bin`, `qcom/a660_sqe.fw`, and in `qcom/qcm6490/fairphone5/` `a660_zap.mbn`, `aw88261_acf.bin`, `ipa_fws.mbn` and `venus.mbn`;
- `firmware/wlan/`, with its own `SHA256SUMS`: `bdwlan.e*` and `regdb.bin` from the modem partition's `image/qca6750`.

The modem, DSP and fingerprint firmware is read from the phone's own modem partition. Its hashes are those of `FP5.VT34.C.120.20261029`: with another stock release, make `stock-firmware.sha256` again.

The camera colour calibration is missing too, because it was worked out from Fairphone's own tuning files. The cameras run without it, with less accurate colours.

## Building

Kernel, from a linux-perpetua checkout at the commit above:

```sh
git am /path/to/denial-fairphone5/kernel-patches/*.patch
PERPETUA=. PERPETUA_BUILD=../perpetua-build /path/to/denial-fairphone5/tools/kernel-release.sh 1
```

Boot image, from a phonewave checkout at the commit above. `INIT_BOOT` is an `init_boot` image published by Denial, and the vault is the folder that holds `fp5/stock` and `fp5/firmware`:

```sh
git am /path/to/denial-fairphone5/phonewave-patches/*.patch
PERPETUA_BUILD=../perpetua-build PHONEWAVE_KERNEL=../linux-perpetua PHONEWAVE_VAULT=../vault \
    devices/fp5/boot/build-boot.sh 1 INIT_BOOT
```

The fingerprint reader needs `focaltech-worker` and a libfprint that knows the sensor. Both come out of phonewave's own recipe, `image/recipes/fingerprint-phonewave`, with these patches applied. Put them where the files here look for them: `/usr/lib/phonewave-fingerprint/focaltech-worker` and `/usr/local/lib/fp5/libfprint-2.so.2`.

## Installing

These are working notes, not a tested guide.

**Never do these on this phone:**

- Never lock the bootloader again with anything but Fairphone's own system, at least as new as the one the phone last ran. Its rollback protection can lock the phone for good.
- Never write the partition table, `vbmeta`, `dtbo`, `vendor_boot`, the bootloader, the firmware partitions or the other slot. Only `boot` of the slot in use and `userdata`.
- Never switch slots with `qbootctl`. `fastboot --set-active` is the way.
- Never let the fingerprint app's storage key be programmed (RPMB). It can be done once only. Denial's storage service refuses it: leave it so.

1. Back up your data. Unlock the bootloader the official way. This erases the phone.
2. See which slot is in use: `fastboot getvar current-slot`. Keep the stock `boot.img` as the way back.
3. Write the boot image to that slot, for example `fastboot flash boot_b boot-1.img`. The bootloader gives a new image seven starts to prove itself. If they run out, the phone stays in fastboot: `fastboot --set-active=b` gives them back.
4. From the boot userspace's fastboot, write `userdata.img` from Denial's official mobile image to `userdata`. This erases the phone.
5. Finish the setup on the phone, then copy the contents of `files/` to `/`, turn on `focaltech-resident.service` and restart.

If you try this, please open an issue with what happened.

## Credits

- The [Denial project](https://github.com/denialwm): the shell, Perpetua and phonewave.
- [Luca Weiss](https://github.com/z3ntu) and the [sc7280-mainline](https://github.com/sc7280-mainline/linux) developers: the Fairphone 5 in mainline Linux, the rear camera drivers and the audio codec. Bhushan Shah: the voice call nodes.
- [Marcus Ramberg](https://github.com/marcusramberg): how the fingerprint sensor's secure app is talked to ([fp5-fingerprint-tools](https://github.com/marcusramberg/fp5-fingerprint-tools), [libfprint](https://github.com/marcusramberg/libfprint)).
- [LuCiLuna](https://github.com/LuCiLuna): why a video encode resets the phone, found on the [OnePlus 9 Pro](https://github.com/LuCiLuna/oneplus9pro-arch/issues/4), and `kernel-patches/0033`.
- Each imported patch keeps its author.
- Developed by [OrangeXarot](https://github.com/OrangeXarot) with Claude Code.

## Licence

The kernel patches are GPL-2.0. The phonewave patches and `files/` follow phonewave's licence, MIT, except where a file names its own: the fingerprint worker is LGPL-2.1-or-later. The script in `tools/` is MIT.
