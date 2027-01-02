# SPDX-License-Identifier: LGPL-2.1-only
# SPDX-FileCopyrightText: Copyright 2027 Gaël PORTAY
#
# The variables devtype, devnum and distro_bootpart are set by the bootmeth
# script of U-Boot; the root filesystem is the second partition.

echo "Running U-Boot script"

part uuid ${devtype} ${devnum}:2 uuid
setenv bootargs "root=PARTUUID=${uuid} rootwait console=${consoledev},${baudrate}"

if test -e ${devtype} ${devnum}:${distro_bootpart} fitImage; then
	load ${devtype} ${devnum}:${distro_bootpart} ${kernel_addr_r} fitImage && bootm ${kernel_addr_r}
else
	load ${devtype} ${devnum}:${distro_bootpart} ${kernel_addr_r} bzImage && zboot ${kernel_addr_r} ${filesize}
fi
