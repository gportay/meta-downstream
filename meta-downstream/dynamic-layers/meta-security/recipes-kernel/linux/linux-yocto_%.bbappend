FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI += "file://dm-init;type=kmeta;destsuffix=dm-init"

KERNEL_FEATURES:append = " features/device-mapper/dm-init.scc"
