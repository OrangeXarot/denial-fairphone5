# Denial Mobile on the Fairphone 5

An unofficial port of [Denial Mobile](https://denialwm.org/) (Arch Linux ARM with the Denial shell) to the Fairphone 5 (`fp5`, QCM6490). It runs on the [Perpetua kernel](https://github.com/denialwm/linux-perpetua) with a set of patches, plus a device folder for [phonewave](https://github.com/denialwm/phonewave) and a few files on the phone.

> **Experimental.** See [Known problems](#known-problems). **Emergency calls have never been tried: do not rely on this phone for them.** There is no one-step installer. You need an unlocked bootloader, a way back to a working system, and to be comfortable with `fastboot`. Installing erases your data. This is not made or supported by the Denial project or by Fairphone.

Everything below was seen on one phone, coming from the stock release `FP5.VT34.C.120.20261029` (Android 15), on kernel 7.4.0.

## What works

| Feature | Status | Notes |
| --- | --- | --- |
| Display, touch, GPU | Works | 24 starts in a row without a display error |
| Wi-Fi, Bluetooth | Works | Bluetooth tried with headphones, for music and calls |
| Mobile data (4G) | Partly tested | Registers and the data session comes up; traffic was not measured |
| SMS | Works | Sent to the phone's own number and received |
| VoLTE | Works | Registers by itself after a restart, with `phonewave-patches/0005`-`0008`. Tried with one carrier |
| Calls | Works | Incoming and outgoing. Outgoing over VoLTE and over 3G. Loudspeaker, mute and switching to the earpiece follow |
| Calls on a Bluetooth headset | Works | Speech both ways, confirmed in a real call with one headset. A headset that connects or goes during a call is followed. Needs `kernel-patches/0049` and `0050` and the patched `callaudio`. Delay and echo were not measured |
| Speakers, microphones | Works | |
| Cameras (main, ultrawide, front) | Works | Photos. Colours need a calibration that is not included, see below. No optical stabilisation: it has no driver |
| Fingerprint | Works | Enrol in Settings, unlock from the lock screen. The PIN is needed first after a restart |
| Video decoding | Works | H.264, HEVC and VP9, frames equal to software decoding. Seeking, replaying and closing halfway need `kernel-patches/0034` and `0035` |
| Video encoding, screen recording | Works | Without `kernel-patches/0030`-`0032`, starting an encode resets the phone |
| Android apps | Works | Through Droidloom |
| Sensors | Found | Accelerometer, gyroscope, magnetometer, light, proximity. Rotation and proximity not checked in use |
| Vibration | Not confirmed | The motor takes commands |
| Sleep | Partly tested | Off by default, see [Sleep](#sleep). With the hook in `files/`, 138 of 140 sleeps through `systemctl suspend` were good, 2 were refused without harm, and the phone did not restart. The alarm clock wakes it. An incoming call woke it and rang, tried before the hook was there. Waking for an SMS is not proven, and a whole night has not been measured |
| Battery life | Partly tested | About 77 mA with the screen off and awake, over 6.5 hours. About 46 mA asleep, in short tests only. The chip does not reach its deepest state |
| NFC | Partly tested | The chip starts, polls, and survives being turned off and on. No card or tag was held to it yet. Off by default, see below. Android apps cannot use it: Droidloom has no NFC |
| GPS, video over USB-C | Not tested | |

## Known problems

- **The phone can restart as it goes to sleep while a Bluetooth device is linked.** Seen five times on kernel 7.4.0 with a watch, about once in 30 sleeps, with no message in the log. It did not happen in 240 sleeps with Bluetooth off, nor in 150 with Bluetooth on and nothing linked. The cause is not proven. `files/usr/lib/systemd/system-sleep/fp5-bt-sleep` works around it: it switches Bluetooth off for the time of a sleep, so a watch gets no notices while the phone sleeps.
- **A seek in the instant after a video changes resolution** can still fail that one video. The video chip itself goes on working.
- **Denial's `dmail` package does not have the VoLTE patches yet.** While `dmail.service.d/50-fp5-volte.conf` is there, the phone runs the patched copy and updates of the package have no effect. Delete that file to go back.
- **Denial's `callaudio` package does not know Bluetooth headsets yet.** The same holds for it and `callaudio.service.d/50-fp5-headset.conf`.
- **HEVC recordings are coded at the padded height** (1088 lines for 1080).
- **`HW configuration is not supported`** from the rear cameras in the kernel log at boot is harmless: the driver is waiting for the lens motor.
- **Denial's packages do not know this phone yet.** The files under `files/` are laid beside them by hand. If a later package brings its own `focaltech-worker` or Fairphone 5 audio profile, `pacman` reports a file conflict: remove the ones from here first.
- **`pacman` never updates the kernel.** It is in the `boot` partition.

Found and fixed on the way:

- **Calls ignored a Bluetooth headset.** The headset is on the processor's side and the DSP cannot reach it. The DSP now hands the received speech to the processor and mixes the headset's microphone into the sent speech (`0049`, `0050`, `phonewave-patches/0010`). Two traps: the DSP sends only silence while no microphone of the phone runs, so one stays on at -84 dB (`phonewave-patches/0012`), and PipeWire sent the headset only silence while the sound card's node drove the graph (`phonewave-patches/0011`).
- **The amplifiers went to full volume after a call.** The driver lost their volume when the profile changed while they were off (`0051`).
- **The phone overheated after a video** (processor at 87 °C). Seeking, replaying or closing a video halfway crashed the video chip's firmware, and Android's video service then looped on four cores (`0034`-`0036`). `0029` fixes a kernel fault that the same error led to.
- **The memory ran at full speed all the time.** The crypto engine has no driver in this kernel, and while it was missing no bus dropped its boot-time request. A second unused crypto block kept the main crystal on in sleep (`0037`, `0038`).
- **VoLTE never registered.** The modem starts with its VoLTE switch off and without a profile for the `ims` APN, and reads both only as the radio turns on. Android sets them up; now `dmail` does (`phonewave-patches/0005`-`0008`).
- **Black screen in the boot userspace.** The display block was reset and the panel held in reset while the driver was still waiting (`0007`, `0008`).
- **Freeze as the display driver starts** (10 starts of 11). A late reset of the display block, which no command-mode panel on this chip had gone through before (`0009`).
- **No picture in about 1 start of 14.** The driver answered an error left by the bootloader with a controller reset, in the middle of starting up (`0011`).
- **Nearly black main camera.** The driver stopped the gain at 1.06x (`0022`).
- **A click from the ultrawide's lens** each time it opened (`0023`), and a knock when its focus sweep reached the stop (the focus range in `imx858.toml`).

## What is in here

| Path | Contents |
| --- | --- |
| `kernel-patches/` | 51 patches for linux-perpetua, branch `perpetua/v7.4` at `0b5702555`. Apply in order: sound (`0001`-`0003`), boot and device (`0004`-`0006`), display (`0007`-`0012`), cameras (`0013`-`0023`), fingerprint (`0024`-`0028`), video (`0029`-`0036`), power (`0037`-`0038`), waking from sleep (`0039`-`0043`), NFC (`0044`-`0048`), calls on a Bluetooth headset (`0049`-`0050`), amplifier volume (`0051`) |
| `phonewave-patches/` | 13 patches for phonewave `main` at `193ee39`: audio profile, camera sensors, fingerprint, device folder with the boot image's build script (`0001`-`0004`), VoLTE (`0005`-`0008`), call audio (`0009`-`0013`) |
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

VoLTE needs `dmail` built with the patches above. From the phonewave checkout, with the Rust target `aarch64-unknown-linux-gnu` and an `aarch64-linux-gnu-gcc`:

```sh
cd services/modem/dmail
CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc \
    cargo build --release --locked --target aarch64-unknown-linux-gnu
```

Put `target/aarch64-unknown-linux-gnu/release/dmail` on the phone as `/usr/local/lib/dmail-fp5/dmail`. Without it, leave `files/etc/systemd/system/dmail.service.d` out: the modem service would not start.

Calls on a Bluetooth headset need `callaudio` built the same way in `services/audio/callaudio`, with the arm64 headers and libraries of alsa-lib and PipeWire. Put it on the phone as `/usr/local/lib/callaudio-fp5/callaudio`. Without it, leave `files/etc/systemd/user/callaudio.service.d` out: the call audio service would not start.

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

### Sleep

Denial keeps sleep off by default. To try it, copy the hook first (it is part of `files/`), then create `/etc/systemd/sleep.conf.d/80-fp5-sleep.conf`:

```ini
[Sleep]
AllowSuspend=yes
MemorySleepMode=s2idle
AllowHibernation=no
AllowSuspendThenHibernate=no
AllowHybridSleep=no
```

If the phone restarts while it sleeps, it waits for its PIN and takes no calls until then. Delete the file to turn sleep off again. The phone does not sleep while a computer is connected over USB.

### NFC

It is off by default, because nothing in Denial uses it yet and the chip would keep polling. `files/etc/neard/main.conf` replaces the one of the `neard` package to do that. To turn it on until the next restart:

```sh
busctl --system set-property org.neard /org/neard/nfc0 org.neard.Adapter Powered b true
```

If you try this, please open an issue with what happened.

## Credits

- The [Denial project](https://github.com/denialwm): the shell, Perpetua and phonewave.
- [Luca Weiss](https://github.com/z3ntu) and the [sc7280-mainline](https://github.com/sc7280-mainline/linux) developers: the Fairphone 5 in mainline Linux, the rear camera drivers and the audio codec. Bhushan Shah: the voice call nodes.
- [Marcus Ramberg](https://github.com/marcusramberg): how the fingerprint sensor's secure app is talked to ([fp5-fingerprint-tools](https://github.com/marcusramberg/fp5-fingerprint-tools), [libfprint](https://github.com/marcusramberg/libfprint)).
- [LuCiLuna](https://github.com/LuCiLuna): why a video encode resets the phone, found on the [OnePlus 9 Pro](https://github.com/LuCiLuna/oneplus9pro-arch/issues/4), and `kernel-patches/0033`.
- Vahiru and Akisaira, in [gaokun3-dev/linux-patches](https://github.com/gaokun3-dev/linux-patches): the video seek and close fixes, `kernel-patches/0034` and `0035`.
- [Tesget](https://github.com/Tesget512): finding the IMS profile by its APN, `phonewave-patches/0006`, from [phonewave#143](https://github.com/denialwm/phonewave/pull/143).
- Vladyslav Tymoshchuk and Filippo Falezza: waking for a charger, a cable, a call or an SMS, `kernel-patches/0039`-`0043`, from [linux-perpetua#250](https://github.com/denialwm/linux-perpetua/pull/250). The udev rule comes from [phonewave#93](https://github.com/denialwm/phonewave/pull/93).
- Bronson Mathews: the ST54J NFC driver, `kernel-patches/0044` and `0045`.
- Each imported patch keeps its author.
- Developed by [OrangeXarot](https://github.com/OrangeXarot) with Claude Code.

## Licence

The kernel patches are GPL-2.0. The phonewave patches and `files/` follow phonewave's licence, MIT, except where a file names its own: the fingerprint worker is LGPL-2.1-or-later. The script in `tools/` is MIT.
