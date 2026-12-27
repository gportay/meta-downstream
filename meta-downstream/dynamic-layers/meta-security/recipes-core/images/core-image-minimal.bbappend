ROOT ??= "root=/dev/dm-0"
DM_MOD_CREATE_VERITY_DATA_DEVICE ??= "/dev/sda1"
DM_MOD_CREATE_VERITY_HASH_DEVICE ??= "${@bb.utils.contains('DM_VERITY_SEPARATE_HASH', '1', '/dev/sda2', '/dev/sda1', d)}"

# Source the .env file and generate the module parameter dm-mod.create= to
# create device-mapper through the kernel boot command line argument. It avoids
# to build an initial ramdisk to configure the root device.
generate_dm_mod_create() {
    . "${STAGING_VERITY_DIR}/${DM_VERITY_IMAGE}.$TYPE.verity.env"

    DEV=${DM_MOD_CREATE_VERITY_DATA_DEVICE}
    HASH_DEV=${DM_MOD_CREATE_VERITY_HASH_DEVICE}
    NUM_SECTORS=$(expr $DATA_BLOCKS \* $DATA_BLOCK_SIZE / 512)
    HASH_START_BLOCK=$(expr $DATA_SIZE / $HASH_BLOCK_SIZE)
    if [ "$SEPARATE_HASH" = "1" ]; then
        HASH_START_BLOCK=0
    fi
    HASH_START_BLOCK=$(expr $HASH_START_BLOCK + 1)

    echo "dm-mod.create=\"rootfs,,,ro,0 $NUM_SECTORS verity 1 $DEV $HASH_DEV $DATA_BLOCK_SIZE $HASH_BLOCK_SIZE $DATA_BLOCKS $HASH_START_BLOCK $HASH_ALGORITHM $ROOT_HASH $SALT\"" >"${STAGING_VERITY_DIR}/${DM_VERITY_IMAGE}.$TYPE.verity.kargs"
}

verity_setup:append() {
    generate_dm_mod_create
}

python do_rootfs_wicenv:prepend() {
    import os

    verity_staging = d.getVar('STAGING_VERITY_DIR')
    verity_image = d.getVar('DM_VERITY_IMAGE')
    verity_type = d.getVar('DM_VERITY_IMAGE_TYPE')

    if not d.getVar('INITRAMFS_IMAGE'):
        filename = verity_image + "." + verity_type + ".verity.kargs"
        filename = os.path.join(verity_staging, filename)
        with open(filename, 'r') as f:
            d.appendVar('APPEND', ' %s' % f.read().strip())

    flags = d.getVarFlags("build_syslinux_cfg")
    if flags and flags.get("func"):
        bb.build.exec_func("build_syslinux_cfg", d)
    flags = d.getVarFlags("build_efi_cfg")
    if flags and flags.get("func"):
        bb.build.exec_func("build_efi_cfg", d)
    bb.build.exec_func('build_initrd', d)
}

INITRDDIR = "${S}/initrd"

populate_initrd() {
	# initrd is made of concatenation of multiple filesystem images
	if [ -n "${INITRD}" ]; then
		dest=$1
		install -d $dest

		rm -f $dest/initrd
		for fs in ${INITRD}
		do
			if [ -s "$fs" ]; then
				cat $fs >> $dest/initrd
			else
				bbfatal "$fs is invalid. initrd image creation failed."
			fi
		done
		chmod 0644 $dest/initrd
	fi
}

build_initrd() {
	populate_initrd ${INITRDDIR}
}

python __anonymous() {
    initramfs_image = d.getVar('INITRAMFS_IMAGE')
    verity_image = d.getVar('DM_VERITY_IMAGE')
    verity_type = d.getVar('DM_VERITY_IMAGE_TYPE')
    image_fstypes = d.getVar('IMAGE_FSTYPES')
    pn = d.getVar('PN')

    if not verity_image or not verity_type:
        bb.warn('dm-verity-img class inherited but not used')
        return

    if len(verity_type.split()) != 1:
        bb.fatal('DM_VERITY_IMAGE_TYPE must contain exactly one type')

    if initramfs_image:
        dep = ' %s:do_image_complete' % initramfs_image
        d.appendVarFlag('do_rootfs_wicenv', 'depends', dep)

    if 'wic' in image_fstypes:
        dep = ' %s:do_image_%s' % (pn, verity_type.replace("-", "_"))
        d.appendVarFlag('do_rootfs_wicenv', 'depends', dep)

        if bb.data.inherits_class('qemuboot', d):
            deps = d.getVarFlag('do_image', 'deps', False) or []
            d.setVarFlag('do_image', 'deps', [t for t in deps if t != 'do_write_qemuboot_conf'])
            bb.build.addtask('do_write_qemuboot_conf', 'do_image_complete', 'do_image_wic', d)
}
