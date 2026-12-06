/*
 * core7bios -- write a GRUB BIOS boot chain into a Core7 GPT disk.
 *
 * The build produces a raw boot.img and a core.img with the Core7 GRUB
 * configuration embedded.  This tool patches the kernel-sector pointer in
 * boot.img and the diskboot blocklist in core.img for the actual location
 * of the BIOS Boot partition, then writes both to the target disk.  Only
 * the first 446 bytes of boot.img are written, so the protective MBR that
 * core7part created is preserved.
 *
 * Copyright (c) 2026 core7 OS Project.
 * SPDX-License-Identifier: BSD-2-Clause
 */

#define _GNU_SOURCE

#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define SECTOR_SIZE		512
#define BOOT_SECTOR_OFF		0x5c	/* kernel sector in GRUB boot.img */
#define BOOT_CODE_SIZE		446	/* bytes before the MBR table */
#define LIST_OFFSET		(SECTOR_SIZE - 12)
#define LIST_TERMINATOR		(LIST_OFFSET - 12)
#define LIST_SIZE		12
#define DEFAULT_SEGMENT		0x820

static uint16_t
get_le16(const unsigned char *p)
{
	return (uint16_t)p[0] | ((uint16_t)p[1] << 8);
}

static void
put_le16(unsigned char *p, uint16_t v)
{
	p[0] = (unsigned char)(v & 0xff);
	p[1] = (unsigned char)((v >> 8) & 0xff);
}

static void
put_le64(unsigned char *p, uint64_t v)
{
	int i;

	for (i = 0; i < 8; i++)
		p[i] = (unsigned char)((v >> (i * 8)) & 0xff);
}

static int
read_file(const char *path, unsigned char **buf, size_t *len)
{
	FILE *fp;
	long size;
	unsigned char *data;

	fp = fopen(path, "rb");
	if (fp == NULL) {
		fprintf(stderr, "core7bios: open %s: %s\n", path,
		    strerror(errno));
		return -1;
	}
	if (fseek(fp, 0, SEEK_END) != 0 || (size = ftell(fp)) < 0 ||
	    fseek(fp, 0, SEEK_SET) != 0) {
		fprintf(stderr, "core7bios: seek %s: %s\n", path,
		    strerror(errno));
		fclose(fp);
		return -1;
	}
	data = malloc((size_t)size);
	if (data == NULL) {
		fprintf(stderr, "core7bios: out of memory\n");
		fclose(fp);
		return -1;
	}
	if (fread(data, 1, (size_t)size, fp) != (size_t)size) {
		fprintf(stderr, "core7bios: read %s: %s\n", path,
		    strerror(errno));
		free(data);
		fclose(fp);
		return -1;
	}
	fclose(fp);
	*buf = data;
	*len = (size_t)size;
	return 0;
}

static void
usage(const char *prog)
{
	fprintf(stderr,
	    "usage: %s DISK BIOS_START BOOT_IMG CORE_IMG [MAX_SECTORS]\n",
	    prog);
}

int
main(int argc, char **argv)
{
	unsigned char *boot, *core;
	size_t boot_len, core_len, core_bytes;
	unsigned long long start, max_sectors, nsec;
	unsigned long long offset;
	unsigned int segment;
	const char *disk;
	int fd;

	if (argc != 5 && argc != 6) {
		usage(argv[0]);
		return 2;
	}
	disk = argv[1];
	start = strtoull(argv[2], NULL, 0);
	max_sectors = argc == 6 ? strtoull(argv[5], NULL, 0) : 2048;

	if (read_file(argv[3], &boot, &boot_len) < 0)
		return 1;
	if (read_file(argv[4], &core, &core_len) < 0) {
		free(boot);
		return 1;
	}
	if (boot_len != SECTOR_SIZE) {
		fprintf(stderr, "core7bios: %s is not a 512-byte boot image\n",
		    argv[3]);
		free(boot);
		free(core);
		return 1;
	}
	if (core_len < SECTOR_SIZE) {
		fprintf(stderr, "core7bios: %s is too small\n", argv[4]);
		free(boot);
		free(core);
		return 1;
	}
	nsec = (core_len + SECTOR_SIZE - 1) / SECTOR_SIZE;
	if (nsec > max_sectors) {
		fprintf(stderr, "core7bios: core image uses %llu sectors, "
		    "limit is %llu\n", nsec, max_sectors);
		free(boot);
		free(core);
		return 1;
	}
	if (start < 34) {
		fprintf(stderr, "core7bios: BIOS partition starts too early "
		    "(%llu)\n", start);
		free(boot);
		free(core);
		return 1;
	}

	put_le64(boot + BOOT_SECTOR_OFF, start);

	segment = get_le16(core + LIST_OFFSET + 10);
	if (segment == 0)
		segment = DEFAULT_SEGMENT;

	memset(core + LIST_TERMINATOR, 0, LIST_SIZE * 2);
	put_le64(core + LIST_OFFSET, start + 1);
	put_le16(core + LIST_OFFSET + 8, (uint16_t)(nsec - 1));
	put_le16(core + LIST_OFFSET + 10, (uint16_t)segment);

	core_bytes = (size_t)(nsec * SECTOR_SIZE);
	core = realloc(core, core_bytes);
	if (core == NULL) {
		fprintf(stderr, "core7bios: out of memory\n");
		free(boot);
		return 1;
	}
	memset(core + core_len, 0, core_bytes - core_len);

	fd = open(disk, O_RDWR);
	if (fd < 0) {
		fprintf(stderr, "core7bios: open %s: %s\n", disk,
		    strerror(errno));
		free(boot);
		free(core);
		return 1;
	}
	if (pwrite(fd, boot, BOOT_CODE_SIZE, 0) != BOOT_CODE_SIZE) {
		fprintf(stderr, "core7bios: write boot code: %s\n",
		    strerror(errno));
		close(fd);
		free(boot);
		free(core);
		return 1;
	}
	offset = start * SECTOR_SIZE;
	if (pwrite(fd, core, core_bytes, (off_t)offset) != (ssize_t)core_bytes) {
		fprintf(stderr, "core7bios: write core image: %s\n",
		    strerror(errno));
		close(fd);
		free(boot);
		free(core);
		return 1;
	}
	if (fsync(fd) < 0) {
		fprintf(stderr, "core7bios: fsync %s: %s\n", disk,
		    strerror(errno));
		close(fd);
		free(boot);
		free(core);
		return 1;
	}
	close(fd);
	free(boot);
	free(core);

	printf("core7bios: installed %llu-sector core image at LBA %llu\n",
	    nsec, start);
	return 0;
}
