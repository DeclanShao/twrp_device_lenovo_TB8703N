# Device Tree for Lenovo Tab3 8 plus (TB8703N)

## Spec Sheet

| Feature                 | Specification                   |
| :---------------------- | :------------------------------ |
| CPU                     | Octa-core 2.0 GHz Cortex-A53    |
| Chipset                 | Qualcomm MSM8953 Snapdragon 625 |
| GPU                     | Adreno 506                      |
| Memory                  | 3 GB                            |
| Shipped Android Version | 6.0                             |
| Storage                 | 16 GB                           |
| MicroSD                 | Up to 256 GB                    |
| Battery                 | 4250 mAh (non-removable)        |
| Dimensions              | 210 x 125 x 8.9 mm              |
| Display                 | 1920 x 1200 pixels (~283 ppi)   |
| Rear Camera             | 8 MP                            |
| Front Camera            | 5 MP                            |
| Announced Date          | Mar 2017                        |

## Device Picture

![Lenovo Tab3 8 plus](https://i.pinimg.com/originals/2e/a5/20/2ea5202f613a8c2a3832cd307b6d900a.jpg "Lenovo Tab3 8 plus")

## Boot signature

The Lenovo bootloader checks the signature block appended to the boot
partition. A boot image that was not signed with Lenovo's key leaves the
tablet stuck at the logo screen, so the stock signature has to be written
back after flashing a custom boot image or ROM.

From TWRP there are two ways to run it:

- **Advanced → Sign Boot**, the swipe-to-confirm entry this tree adds to the
  TWRP theme.
- TWRP terminal: `sh /system/bin/fix_boot_sign.sh`

The script lives in `system/bin`, not `sbin`: `mkbootfs` runs `fs_config()`
on the ramdisk and only gives executable mode to `bin/*`, `system/bin/*`
and `vendor/bin/*`. A script under `sbin/` is packed as `0644`, so running
it from the theme or terminal fails with `Permission denied` (exit 126).

The script reads the boot image header, then copies `/boot.sig` back to the
boot partition. The write offset is computed from kernel, ramdisk, second
stage and dtb sizes, so an image carrying a dtb is not corrupted.

It only needs toybox (`od`, `dd`, `sed`), so busybox is not required.

### Sign Boot button

`recovery/root/twres/portrait.xml` is a copy of TWRP's own
`gui/theme/common/portrait.xml` for android-12.1 with a single extra
`listitem` added to the Advanced page. Only this file is overridden, so the
rest of the UI (fonts, images, layout variables) still comes from the TWRP
build. When the TWRP theme changes, refresh this copy and re-add the item.

Ported from [HighwayStar/android_device_lenovo_TB8703](https://github.com/HighwayStar/android_device_lenovo_TB8703) (original by
puppet13th@xda and highwaystar_ru@xda).

## Copyright

```
#
# Copyright (C) 2021 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#
```
