/*
 * core7resize -- grow a mounted ext4 filesystem to fill its partition.
 *
 * The installer writes the small, prebuilt CORE7_SYS image into a partition
 * that is usually much larger.  EXT4_IOC_RESIZE_FS lets the kernel grow the
 * mounted filesystem in place, so the installed system can use the whole
 * disk without carrying mke2fs or resize2fs in the installer ramdisk.
 *
 * Copyright (c) 2026 core7 OS Project.
 * SPDX-License-Identifier: BSD-2-Clause
 */

#define _GNU_SOURCE

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/sysmacros.h>
#include <unistd.h>

/* Defined here so the tool builds without the kernel UAPI headers. */
#define CORE7_EXT4_IOC_RESIZE_FS	_IOW('f', 16, unsigned long long)

static void
usage(const char *prog)
{
	fprintf(stderr, "usage: %s [-n] MOUNTPOINT\n", prog);
}

/*
 * Return the size of the block device backing MOUNTPOINT in 512-byte
 * sectors.  The mount's st_dev points at the partition device, and sysfs
 * exposes its size without needing the device node to be present.
 */
static int
backing_sectors(const char *mnt, unsigned long long *sectors)
{
	char path[PATH_MAX];
	char buf[64];
	struct stat st;
	FILE *fp;
	unsigned int maj, min;
	char *end;

	if (stat(mnt, &st) < 0) {
		fprintf(stderr, "core7resize: stat %s: %s\n", mnt,
		    strerror(errno));
		return -1;
	}
	maj = major(st.st_dev);
	min = minor(st.st_dev);
	snprintf(path, sizeof(path), "/sys/dev/block/%u:%u/size", maj, min);
	fp = fopen(path, "r");
	if (fp == NULL) {
		fprintf(stderr, "core7resize: open %s: %s\n", path,
		    strerror(errno));
		return -1;
	}
	if (fgets(buf, sizeof(buf), fp) == NULL) {
		fprintf(stderr, "core7resize: read %s: %s\n", path,
		    strerror(errno));
		fclose(fp);
		return -1;
	}
	fclose(fp);
	errno = 0;
	*sectors = strtoull(buf, &end, 10);
	if (errno != 0 || end == buf) {
		fprintf(stderr, "core7resize: invalid size in %s\n", path);
		return -1;
	}
	return 0;
}

int
main(int argc, char **argv)
{
	unsigned long long sectors, block_size, new_blocks, old_blocks;
	struct statvfs vfs;
	const char *mnt;
	int dry_run, fd;

	dry_run = 0;
	if (argc == 3 && strcmp(argv[1], "-n") == 0) {
		dry_run = 1;
		mnt = argv[2];
	} else if (argc == 2) {
		mnt = argv[1];
	} else {
		usage(argv[0]);
		return 2;
	}

	if (statvfs(mnt, &vfs) < 0) {
		fprintf(stderr, "core7resize: statvfs %s: %s\n", mnt,
		    strerror(errno));
		return 1;
	}
	block_size = vfs.f_frsize ? vfs.f_frsize : vfs.f_bsize;
	if (block_size == 0) {
		fprintf(stderr, "core7resize: %s reports a zero block size\n",
		    mnt);
		return 1;
	}
	old_blocks = vfs.f_blocks;

	if (backing_sectors(mnt, &sectors) < 0)
		return 1;
	new_blocks = (sectors * 512ULL) / block_size;
	if (new_blocks <= old_blocks) {
		printf("core7resize: %s already uses %llu blocks\n", mnt,
		    old_blocks);
		return 0;
	}

	printf("core7resize: %s: %llu -> %llu blocks (%llu byte blocks)\n",
	    mnt, old_blocks, new_blocks, block_size);
	if (dry_run)
		return 0;

	fd = open(mnt, O_RDONLY);
	if (fd < 0) {
		fprintf(stderr, "core7resize: open %s: %s\n", mnt,
		    strerror(errno));
		return 1;
	}
	if (ioctl(fd, CORE7_EXT4_IOC_RESIZE_FS, &new_blocks) < 0) {
		fprintf(stderr, "core7resize: resize %s: %s\n", mnt,
		    strerror(errno));
		close(fd);
		return 1;
	}
	close(fd);

	if (statvfs(mnt, &vfs) == 0)
		printf("core7resize: %s now has %llu blocks\n", mnt,
		    (unsigned long long)vfs.f_blocks);
	return 0;
}
