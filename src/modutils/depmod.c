/*
 * Minimal depmod(8) for Core7.
 *
 * Scans /lib/modules/<release> for *.ko files, reads the modinfo depends=
 * strings and writes a text modules.dep.  The format is the one consumed by
 * our modprobe.
 */
#define _GNU_SOURCE
#define _POSIX_C_SOURCE 200809L

#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/utsname.h>
#include <unistd.h>

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif
#ifndef NAME_MAX
#define NAME_MAX 255
#endif

struct module {
	char rel[PATH_MAX];
	char name[NAME_MAX + 1];
	char deps[1024];
};

static struct module *modules;
static size_t nmodules;
static size_t amodules;
static char module_root[PATH_MAX];

static void *
xrealloc(void *ptr, size_t size)
{
	void *next;

	next = realloc(ptr, size);
	if (next == NULL) {
		perror("depmod: realloc");
		exit(1);
	}
	return next;
}

static int
has_suffix(const char *name, const char *suffix)
{
	size_t nlen, slen;

	nlen = strlen(name);
	slen = strlen(suffix);
	return nlen > slen && strcmp(name + nlen - slen, suffix) == 0;
}

static void
module_name(const char *rel, char *out, size_t size)
{
	const char *base;
	size_t length;

	base = strrchr(rel, '/');
	base = base != NULL ? base + 1 : rel;
	(void)snprintf(out, size, "%s", base);
	length = strlen(out);
	if (length > 3 && strcmp(out + length - 3, ".ko") == 0)
		out[length - 3] = '\0';
}

static void
normalize(const char *src, char *dst, size_t size)
{
	size_t i;

	for (i = 0; src[i] != '\0' && i + 1 < size; i++)
		dst[i] = src[i] == '-' ? '_' : src[i];
	dst[i] = '\0';
}

static char *
read_file(const char *path, size_t *lengthp)
{
	FILE *fp;
	long length;
	char *data;

	fp = fopen(path, "rb");
	if (fp == NULL)
		return NULL;
	if (fseek(fp, 0, SEEK_END) < 0) {
		(void)fclose(fp);
		return NULL;
	}
	length = ftell(fp);
	if (length < 0) {
		(void)fclose(fp);
		return NULL;
	}
	rewind(fp);
	data = malloc((size_t)length + 1);
	if (data == NULL) {
		(void)fclose(fp);
		return NULL;
	}
	if (fread(data, 1, (size_t)length, fp) != (size_t)length) {
		free(data);
		(void)fclose(fp);
		return NULL;
	}
	(void)fclose(fp);
	data[length] = '\0';
	*lengthp = (size_t)length;
	return data;
}

static char *
find_key(const char *data, size_t length, const char *key)
{
	size_t keylen, i;

	keylen = strlen(key);
	for (i = 0; i + keylen < length; i++) {
		if (data[i] != key[0])
			continue;
		if (memcmp(data + i, key, keylen) == 0 &&
		    (i == 0 || data[i - 1] == '\0'))
			return (char *)(data + i + keylen);
	}
	return NULL;
}

static void
add_module(const char *rel)
{
	char path[PATH_MAX];
	char *data;
	char *depends;
	size_t length, remaining, i;
	struct module *module;

	(void)snprintf(path, sizeof(path), "%s/%s", module_root, rel);
	data = read_file(path, &length);
	if (data == NULL)
		return;

	if (nmodules == amodules) {
		amodules = amodules == 0 ? 64 : amodules * 2;
		modules = xrealloc(modules, amodules * sizeof(*modules));
	}
	module = &modules[nmodules];
	memset(module, 0, sizeof(*module));
	(void)snprintf(module->rel, sizeof(module->rel), "%s", rel);
	module_name(rel, module->name, sizeof(module->name));

	depends = find_key(data, length, "depends=");
	if (depends != NULL) {
		remaining = length - (size_t)(depends - data);
		for (i = 0; i + 1 < sizeof(module->deps) && i < remaining &&
		    depends[i] != '\0'; i++)
			module->deps[i] = depends[i];
		module->deps[i] = '\0';
	}
	free(data);
	nmodules++;
}

static void
scan_dir(const char *rel)
{
	char dir[PATH_MAX];
	char path[PATH_MAX];
	char child[PATH_MAX];
	DIR *dp;
	struct dirent *de;
	struct stat st;

	if (rel[0] == '\0')
		(void)snprintf(dir, sizeof(dir), "%s", module_root);
	else
		(void)snprintf(dir, sizeof(dir), "%s/%s", module_root, rel);
	dp = opendir(dir);
	if (dp == NULL)
		return;
	while ((de = readdir(dp)) != NULL) {
		if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0)
			continue;
		if (rel[0] == '\0')
			(void)snprintf(child, sizeof(child), "%s", de->d_name);
		else
			(void)snprintf(child, sizeof(child), "%s/%s", rel, de->d_name);
		(void)snprintf(path, sizeof(path), "%s/%s", module_root, child);
		if (lstat(path, &st) < 0)
			continue;
		if (S_ISDIR(st.st_mode))
			scan_dir(child);
		else if (S_ISREG(st.st_mode) && has_suffix(de->d_name, ".ko"))
			add_module(child);
	}
	(void)closedir(dp);
}

static int
compare_module(const void *left, const void *right)
{
	const struct module *a = left;
	const struct module *b = right;

	return strcmp(a->rel, b->rel);
}

static int
find_by_name(const char *name)
{
	char norm[PATH_MAX];
	char candidate[PATH_MAX];
	size_t i;

	normalize(name, norm, sizeof(norm));
	for (i = 0; i < nmodules; i++) {
		normalize(modules[i].name, candidate, sizeof(candidate));
		if (strcmp(candidate, norm) == 0)
			return (int)i;
	}
	return -1;
}

static int
write_modules_dep(void)
{
	char final[PATH_MAX];
	char temp[PATH_MAX];
	char deps[sizeof(modules[0].deps)];
	char *dep, *save;
	FILE *fp;
	size_t i;
	int index;

	(void)snprintf(final, sizeof(final), "%s/modules.dep", module_root);
	(void)snprintf(temp, sizeof(temp), "%s.tmp.%ld", final, (long)getpid());
	fp = fopen(temp, "w");
	if (fp == NULL) {
		perror("depmod: modules.dep");
		return -1;
	}
	for (i = 0; i < nmodules; i++) {
		fprintf(fp, "%s:", modules[i].rel);
		(void)snprintf(deps, sizeof(deps), "%s", modules[i].deps);
		for (dep = strtok_r(deps, ", \t\n", &save); dep != NULL;
		    dep = strtok_r(NULL, ", \t\n", &save)) {
			index = find_by_name(dep);
			if (index >= 0)
				fprintf(fp, " %s", modules[index].rel);
		}
		fprintf(fp, "\n");
	}
	if (fclose(fp) != 0) {
		perror("depmod: fclose");
		(void)unlink(temp);
		return -1;
	}
	if (rename(temp, final) < 0) {
		perror("depmod: rename");
		(void)unlink(temp);
		return -1;
	}
	return 0;
}

static void
usage(void)
{
	fprintf(stderr, "usage: depmod [-ab] [-b BASEDIR] [VERSION]\n");
	exit(2);
}

int
main(int argc, char *argv[])
{
	struct utsname uts;
	const char *basedir;
	const char *version;
	int ch;

	basedir = "";
	while ((ch = getopt(argc, argv, "ab:V")) != -1) {
		switch (ch) {
		case 'a':
			break;
		case 'b':
			basedir = optarg;
			break;
		case 'V':
			printf("depmod (core7) 1.0\n");
			return 0;
		default:
			usage();
		}
	}
	argc -= optind;
	argv += optind;
	if (argc > 1)
		usage();
	if (argc == 1) {
		version = argv[0];
	} else {
		if (uname(&uts) < 0) {
			perror("depmod: uname");
			return 1;
		}
		version = uts.release;
	}

	(void)snprintf(module_root, sizeof(module_root), "%s/lib/modules/%s",
	    basedir, version);
	scan_dir("");
	if (nmodules > 1)
		qsort(modules, nmodules, sizeof(*modules), compare_module);
	if (write_modules_dep() < 0)
		return 1;
	printf("depmod: wrote %zu modules to %s/modules.dep\n",
	    nmodules, module_root);
	return 0;
}
