/*
 * Minimal modprobe(8) for Core7.
 *
 * The kernel interface is finit_module(2).  Dependencies come from
 * modules.dep written by depmod; when that file is absent the module tree is
 * scanned directly.
 */
#define _GNU_SOURCE
#define _POSIX_C_SOURCE 200809L

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/utsname.h>
#include <unistd.h>

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif

#define MAX_VISITED 1024
#define MAX_DEPTH 16

static char module_root[PATH_MAX];
static int quiet;
static int dryrun;
static char visited[MAX_VISITED][PATH_MAX];
static size_t visited_count;

static void
notice(const char *fmt, ...)
{
	va_list ap;

	if (quiet)
		return;
	va_start(ap, fmt);
	vfprintf(stderr, fmt, ap);
	va_end(ap);
}

static void
normalize(const char *src, char *dst, size_t size)
{
	size_t i;

	for (i = 0; src[i] != '\0' && i + 1 < size; i++)
		dst[i] = src[i] == '-' ? '_' : src[i];
	dst[i] = '\0';
}

static void
strip_suffix(const char *base, char *out, size_t size)
{
	static const char *suffixes[] = { ".ko", ".ko.gz", ".ko.xz", ".ko.zst" };
	size_t i, length;

	(void)snprintf(out, size, "%s", base);
	length = strlen(out);
	for (i = 0; i < sizeof(suffixes) / sizeof(suffixes[0]); i++) {
		size_t slen = strlen(suffixes[i]);

		if (length > slen && strcmp(out + length - slen, suffixes[i]) == 0) {
			out[length - slen] = '\0';
			return;
		}
	}
}

static int
name_matches(const char *base, const char *name)
{
	char stripped[PATH_MAX];
	char left[PATH_MAX];
	char right[PATH_MAX];

	strip_suffix(base, stripped, sizeof(stripped));
	normalize(stripped, left, sizeof(left));
	normalize(name, right, sizeof(right));
	return strcmp(left, right) == 0;
}

static int
seen(const char *path)
{
	size_t i;

	for (i = 0; i < visited_count; i++) {
		if (strcmp(visited[i], path) == 0)
			return 1;
	}
	if (visited_count < MAX_VISITED)
		(void)snprintf(visited[visited_count++], PATH_MAX, "%s", path);
	return 0;
}

static int
load_file(const char *path, const char *options, int depth)
{
	char full[PATH_MAX];
	int fd, rc;

	if (depth > MAX_DEPTH) {
		notice("modprobe: dependency loop at %s\n", path);
		return -1;
	}
	if (path[0] == '/')
		(void)snprintf(full, sizeof(full), "%s", path);
	else
		(void)snprintf(full, sizeof(full), "%s/%s", module_root, path);
	if (seen(full))
		return 0;
	if (dryrun) {
		printf("insmod %s\n", full);
		return 0;
	}
	fd = open(full, O_RDONLY | O_CLOEXEC);
	if (fd < 0) {
		notice("modprobe: cannot open %s: %s\n", full, strerror(errno));
		return -1;
	}
	rc = (int)syscall(SYS_finit_module, fd, options != NULL ? options : "", 0);
	if (rc < 0 && errno != EEXIST) {
		notice("modprobe: cannot load %s: %s\n", full, strerror(errno));
		(void)close(fd);
		return -1;
	}
	(void)close(fd);
	return 0;
}

static int
find_module(const char *dir, const char *name, char *result, size_t size)
{
	DIR *dp;
	struct dirent *de;
	char path[PATH_MAX];
	struct stat st;

	dp = opendir(dir);
	if (dp == NULL)
		return -1;
	while ((de = readdir(dp)) != NULL) {
		if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0)
			continue;
		(void)snprintf(path, sizeof(path), "%s/%s", dir, de->d_name);
		if (lstat(path, &st) < 0)
			continue;
		if (S_ISDIR(st.st_mode)) {
			if (find_module(path, name, result, size) == 0) {
				(void)closedir(dp);
				return 0;
			}
		} else if (S_ISREG(st.st_mode) &&
		    name_matches(de->d_name, name)) {
			(void)snprintf(result, size, "%s", path);
			(void)closedir(dp);
			return 0;
		}
	}
	(void)closedir(dp);
	return -1;
}

/*
 * Load the module at the modules.dep-relative path `wanted`, after all of its
 * dependencies.  Dependencies are themselves paths, so recurse through this
 * function rather than load_file(); otherwise only the first dependency level
 * is loaded and chains such as snd-usb-audio -> snd-usbmidi-lib -> snd-rawmidi
 * are emitted out of order.
 */
static int
load_path(const char *wanted, const char *options, int depth)
{
	char depfile[PATH_MAX];
	char line[PATH_MAX * 2];
	char *colon, *dep, *save;
	FILE *fp;
	int found;

	if (depth > MAX_DEPTH) {
		notice("modprobe: dependency loop at %s\n", wanted);
		return -1;
	}
	found = 0;
	(void)snprintf(depfile, sizeof(depfile), "%s/modules.dep", module_root);
	fp = fopen(depfile, "r");
	if (fp != NULL) {
		while (fgets(line, sizeof(line), fp) != NULL) {
			colon = strchr(line, ':');
			if (colon == NULL)
				continue;
			*colon = '\0';
			if (strcmp(line, wanted) != 0)
				continue;
			found = 1;
			/*
			 * A missing modules.dep entry for a dependency is not
			 * fatal; load_file() still reports a real open error.
			 */
			for (dep = strtok_r(colon + 1, " \t\n", &save);
			    dep != NULL;
			    dep = strtok_r(NULL, " \t\n", &save))
				if (load_path(dep, NULL, depth + 1) < 0)
					(void)load_file(dep, NULL, depth + 1);
			(void)load_file(wanted, options, depth);
			break;
		}
		(void)fclose(fp);
	}
	if (found)
		return 0;
	return load_file(wanted, options, depth);
}

static int
load_name(const char *name, const char *options, int depth)
{
	char depfile[PATH_MAX];
	char line[PATH_MAX * 2];
	char full[PATH_MAX];
	char *colon, *base;
	FILE *fp;

	if (strchr(name, '/') != NULL)
		return load_path(name, options, depth);

	(void)snprintf(depfile, sizeof(depfile), "%s/modules.dep", module_root);
	fp = fopen(depfile, "r");
	if (fp != NULL) {
		while (fgets(line, sizeof(line), fp) != NULL) {
			colon = strchr(line, ':');
			if (colon == NULL)
				continue;
			*colon = '\0';
			base = strrchr(line, '/');
			base = base != NULL ? base + 1 : line;
			if (!name_matches(base, name))
				continue;
			(void)fclose(fp);
			return load_path(line, options, depth);
		}
		(void)fclose(fp);
	}
	if (find_module(module_root, name, full, sizeof(full)) == 0)
		return load_path(full, options, depth);
	notice("modprobe: module %s not found in %s\n", name, module_root);
	return -1;
}

static int
remove_name(const char *name)
{
	char base[PATH_MAX];
	char normalized[PATH_MAX];
	char *dot;
	const char *slash;

	slash = strrchr(name, '/');
	(void)snprintf(base, sizeof(base), "%s", slash != NULL ? slash + 1 : name);
	dot = strstr(base, ".ko");
	if (dot != NULL)
		*dot = '\0';
	normalize(base, normalized, sizeof(normalized));
	if (dryrun) {
		printf("rmmod %s\n", normalized);
		return 0;
	}
	if (syscall(SYS_delete_module, normalized, 0) < 0 && errno != ENOENT) {
		notice("modprobe: cannot remove %s: %s\n", normalized,
		    strerror(errno));
		return -1;
	}
	return 0;
}

static void
usage(void)
{
	fprintf(stderr,
	    "usage: modprobe [-qrnv] [-d DIR] MODULE [OPTION...]\n"
	    "       modprobe -a [-qrnv] [-d DIR] MODULE...\n");
	exit(2);
}

int
main(int argc, char *argv[])
{
	struct utsname uts;
	const char *dir;
	const char *options;
	int all, remove, ch, i, status;

	all = 0;
	remove = 0;
	dir = NULL;
	options = NULL;
	while ((ch = getopt(argc, argv, "ad:nqrsvV")) != -1) {
		switch (ch) {
		case 'a':
			all = 1;
			break;
		case 'd':
			dir = optarg;
			break;
		case 'n':
			dryrun = 1;
			break;
		case 'q':
			quiet = 1;
			break;
		case 'r':
			remove = 1;
			break;
		case 's':
		case 'v':
			break;
		case 'V':
			printf("modprobe (core7) 1.0\n");
			return 0;
		default:
			usage();
		}
	}
	argc -= optind;
	argv += optind;
	if (argc == 0)
		usage();

	if (dir != NULL) {
		(void)snprintf(module_root, sizeof(module_root), "%s", dir);
	} else {
		if (uname(&uts) < 0) {
			perror("modprobe: uname");
			return 1;
		}
		(void)snprintf(module_root, sizeof(module_root),
		    "/lib/modules/%s", uts.release);
	}

	if (!all && argc > 1) {
		options = argv[1];
		argc = 1;
	}

	status = 0;
	for (i = 0; i < argc; i++) {
		if (remove) {
			if (remove_name(argv[i]) < 0)
				status = 1;
		} else {
			if (load_name(argv[i], options, 0) < 0)
				status = 1;
		}
	}
	return status;
}
