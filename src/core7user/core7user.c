/*
 * core7user -- account management for Core7 without shadow-utils.
 *
 * The target has musl's crypt(3) and POSIX passwd/group files.  This helper
 * edits those files directly so the installer and first boot can create the
 * root password and ordinary users on a mounted target root.
 */
#define _GNU_SOURCE
#define _POSIX_C_SOURCE 200809L

#include <sys/stat.h>
#include <sys/types.h>

#include <ctype.h>
#include <crypt.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <pwd.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif

static const char *root_dir = "";

static void
usage(void)
{
	fputs("usage: core7user [--root DIR] add USER\n"
	    "       core7user [--root DIR] passwd [USER]\n"
	    "       core7user [--root DIR] del USER\n"
	    "       core7user [--root DIR] list\n", stderr);
	exit(2);
}

static void
die(const char *what)
{
	perror(what);
	exit(1);
}

static void
path_join(char *out, size_t size, const char *name)
{
	int n;

	n = snprintf(out, size, "%s/%s", root_dir, name);
	if (n < 0 || (size_t)n >= size) {
		fprintf(stderr, "core7user: path too long: %s\n", name);
		exit(1);
	}
}

static char *
read_file(const char *path, size_t *lenp)
{
	FILE *f;
	char *buf = NULL;
	size_t cap = 0, len = 0;

	f = fopen(path, "r");
	if (f == NULL) {
		if (errno == ENOENT) {
			if (lenp != NULL)
				*lenp = 0;
			return NULL;
		}
		die(path);
	}
	for (;;) {
		if (len + 4096 + 1 > cap) {
			char *next;

			cap = cap == 0 ? 8192 : cap * 2;
			next = realloc(buf, cap);
			if (next == NULL)
				die("realloc");
			buf = next;
		}
		if (fgets(buf + len, (int)(cap - len), f) == NULL)
			break;
		len += strlen(buf + len);
	}
	if (ferror(f))
		die(path);
	fclose(f);
	if (buf == NULL) {
		buf = strdup("");
		if (buf == NULL)
			die("strdup");
	}
	if (lenp != NULL)
		*lenp = len;
	return buf;
}

static int
write_file(const char *path, const char *buf, size_t len, mode_t mode)
{
	char tmp[PATH_MAX];
	int fd;
	size_t off;

	if (snprintf(tmp, sizeof(tmp), "%s.tmp.%ld", path, (long)getpid()) >=
	    (int)sizeof(tmp)) {
		fprintf(stderr, "core7user: path too long: %s\n", path);
		return -1;
	}
	fd = open(tmp, O_WRONLY | O_CREAT | O_TRUNC, mode);
	if (fd < 0) {
		perror(tmp);
		return -1;
	}
	for (off = 0; off < len; ) {
		ssize_t n = write(fd, buf + off, len - off);

		if (n < 0) {
			if (errno == EINTR)
				continue;
			perror(tmp);
			close(fd);
			unlink(tmp);
			return -1;
		}
		off += (size_t)n;
	}
	if (fsync(fd) < 0)
		perror(tmp);
	if (close(fd) < 0) {
		perror(tmp);
		unlink(tmp);
		return -1;
	}
	if (rename(tmp, path) < 0) {
		perror(path);
		unlink(tmp);
		return -1;
	}
	return 0;
}

static int
line_matches(const char *line, const char *user)
{
	size_t n = strlen(user);

	return strncmp(line, user, n) == 0 && line[n] == ':';
}

static char *
set_field(const char *line, int field, const char *value)
{
	const char *p = line;
	const char *start;
	size_t prefix, suffix;
	char *out;

	while (field-- > 0) {
		p = strchr(p, ':');
		if (p == NULL)
			return NULL;
		p++;
	}
	start = p;
	p = strchr(p, ':');
	if (p == NULL)
		return NULL;
	prefix = (size_t)(start - line);
	suffix = strlen(p);
	out = malloc(prefix + strlen(value) + suffix + 1);
	if (out == NULL)
		die("malloc");
	memcpy(out, line, prefix);
	strcpy(out + prefix, value);
	strcpy(out + prefix + strlen(value), p);
	return out;
}

static int
valid_user(const char *user)
{
	const unsigned char *p = (const unsigned char *)user;

	if (*p == '\0' || strlen(user) > 31)
		return 0;
	if (!isalpha(*p) && *p != '_')
		return 0;
	for (p++; *p != '\0'; p++)
		if (!isalnum(*p) && *p != '_' && *p != '-' && *p != '.')
			return 0;
	return 1;
}

static unsigned long
next_id(const char *path)
{
	FILE *f;
	char line[1024];
	unsigned long max = 999;

	f = fopen(path, "r");
	if (f == NULL)
		return 1000;
	while (fgets(line, sizeof(line), f) != NULL) {
		char *end;
		char *p;
		unsigned long id;

		if (line[0] == '#' || line[0] == '\n')
			continue;
		p = strchr(line, ':');
		if (p == NULL)
			continue;
		p = strchr(p + 1, ':');
		if (p == NULL)
			continue;
		p++;
		id = strtoul(p, &end, 10);
		if (end == p || *end != ':')
			continue;
		if (id > max)
			max = id;
	}
	fclose(f);
	return max + 1;
}

static int
copy_file(const char *src, const char *dst, mode_t mode)
{
	FILE *in, *out;
	char buf[8192];
	size_t n;

	in = fopen(src, "rb");
	if (in == NULL)
		return 0;
	out = fopen(dst, "wb");
	if (out == NULL) {
		fclose(in);
		die(dst);
	}
	while ((n = fread(buf, 1, sizeof(buf), in)) != 0)
		if (fwrite(buf, 1, n, out) != n)
			die(dst);
	fclose(in);
	if (fclose(out) != 0)
		die(dst);
	(void)chmod(dst, mode);
	return 1;
}

static int
mkdir_p(const char *path, mode_t mode)
{
	char tmp[PATH_MAX];
	char *p;

	if (strlen(path) >= sizeof(tmp))
		return -1;
	strcpy(tmp, path);
	for (p = tmp + 1; *p != '\0'; p++) {
		if (*p != '/')
			continue;
		*p = '\0';
		if (mkdir(tmp, mode) < 0 && errno != EEXIST)
			return -1;
		*p = '/';
	}
	if (mkdir(tmp, mode) < 0 && errno != EEXIST)
		return -1;
	return 0;
}

static void
copy_skeleton(const char *home)
{
	char src[PATH_MAX], dst[PATH_MAX], skel[PATH_MAX];
	DIR *dir;
	struct dirent *de;

	path_join(skel, sizeof(skel), "etc/skel");
	dir = opendir(skel);
	if (dir == NULL)
		return;
	while ((de = readdir(dir)) != NULL) {
		struct stat st;

		if (strcmp(de->d_name, ".") == 0 ||
		    strcmp(de->d_name, "..") == 0)
			continue;
		if (snprintf(src, sizeof(src), "%s/%s", skel, de->d_name) >=
		    (int)sizeof(src) ||
		    snprintf(dst, sizeof(dst), "%s/%s", home, de->d_name) >=
		    (int)sizeof(dst))
			continue;
		if (lstat(src, &st) < 0 || !S_ISREG(st.st_mode))
			continue;
		if (copy_file(src, dst, st.st_mode & 0777))
			continue;
	}
	closedir(dir);
}

static char *
make_salt(void)
{
	static const char alphabet[] =
	    "./0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
	unsigned char raw[16];
	char *salt;
	size_t i;
	int fd;

	fd = open("/dev/urandom", O_RDONLY);
	if (fd < 0 || read(fd, raw, sizeof(raw)) != (ssize_t)sizeof(raw)) {
		if (fd >= 0)
			close(fd);
		srand((unsigned)time(NULL) ^ (unsigned)getpid());
		for (i = 0; i < sizeof(raw); i++)
			raw[i] = (unsigned char)rand();
	} else {
		close(fd);
	}
	salt = malloc(4 + sizeof(raw) + 2);
	if (salt == NULL)
		die("malloc");
	memcpy(salt, "$6$", 3);
	for (i = 0; i < sizeof(raw); i++)
		salt[3 + i] = alphabet[raw[i] % (sizeof(alphabet) - 1)];
	salt[3 + sizeof(raw)] = '$';
	salt[4 + sizeof(raw)] = '\0';
	return salt;
}

static int
change_password(const char *user)
{
	char path[PATH_MAX], *data, *line, *next, *hash, *salt;
	char *first, *second;
	const char *envpass;
	size_t len, outlen = 0, outcap;
	char *out;
	int found = 0;

	path_join(path, sizeof(path), "etc/shadow");
	data = read_file(path, &len);
	if (data == NULL) {
		path_join(path, sizeof(path), "etc/passwd");
		data = read_file(path, &len);
	}
	if (data == NULL) {
		fprintf(stderr, "core7user: no passwd database\n");
		return 1;
	}

	envpass = getenv("CORE7_PASSWORD");
	if (envpass != NULL && *envpass != '\0') {
		first = strdup(envpass);
		if (first == NULL)
			die("strdup");
		second = first;
	} else {
		first = getpass("New password: ");
		if (first == NULL)
			return 1;
		first = strdup(first);
		second = getpass("Retype new password: ");
		if (second == NULL || strcmp(first, second) != 0) {
			fprintf(stderr, "core7user: passwords do not match\n");
			return 1;
		}
	}
	if (*first == '\0') {
		fprintf(stderr, "core7user: empty password refused\n");
		return 1;
	}
	salt = make_salt();
	hash = crypt(first, salt);
	if (hash == NULL || hash[0] == '\0') {
		fprintf(stderr, "core7user: crypt failed\n");
		return 1;
	}

	outcap = len + strlen(hash) + 64;
	out = malloc(outcap);
	if (out == NULL)
		die("malloc");
	for (line = data; line != NULL && *line != '\0'; line = next) {
		char *nl = strchr(line, '\n');
		size_t linelen = nl != NULL ? (size_t)(nl - line) + 1 : strlen(line);
		char *copy = strndup(line, linelen);

		next = nl != NULL ? nl + 1 : NULL;
		if (copy == NULL)
			die("strndup");
		if (line_matches(copy, user)) {
			char *updated = set_field(copy, 1, hash);

			if (updated == NULL) {
				fprintf(stderr, "core7user: malformed entry for %s\n", user);
				return 1;
			}
			free(copy);
			copy = updated;
			linelen = strlen(copy);
			found = 1;
		}
		if (outlen + linelen + 1 > outcap) {
			outcap = (outlen + linelen + 1) * 2;
			out = realloc(out, outcap);
			if (out == NULL)
				die("realloc");
		}
		memcpy(out + outlen, copy, linelen);
		outlen += linelen;
		free(copy);
	}
	if (!found) {
		fprintf(stderr, "core7user: no such user: %s\n", user);
		return 1;
	}
	out[outlen] = '\0';
	return write_file(path, out, outlen, 0600);
}

static int
add_user(const char *user)
{
	char passwd[PATH_MAX], shadow[PATH_MAX], group[PATH_MAX];
	char *pdata, *sdata, *gdata;
	char *newp, *news, *newg;
	char home[PATH_MAX];
	char gecos[64];
	size_t plen, slen, glen;
	unsigned long uid, gid;

	if (!valid_user(user)) {
		fprintf(stderr, "core7user: invalid user name\n");
		return 1;
	}
	path_join(passwd, sizeof(passwd), "etc/passwd");
	path_join(shadow, sizeof(shadow), "etc/shadow");
	path_join(group, sizeof(group), "etc/group");

	pdata = read_file(passwd, &plen);
	if (pdata == NULL || strstr(pdata, user) != NULL) {
		FILE *f;
		char line[1024];
		int exists = 0;

		f = fopen(passwd, "r");
		if (f != NULL) {
			while (fgets(line, sizeof(line), f) != NULL)
				if (line_matches(line, user))
					exists = 1;
			fclose(f);
		}
		if (exists) {
			fprintf(stderr, "core7user: user already exists: %s\n", user);
			return 1;
		}
	}
	sdata = read_file(shadow, &slen);
	gdata = read_file(group, &glen);

	uid = next_id(passwd);
	gid = uid;

	snprintf(home, sizeof(home), "/home/%s", user);
	snprintf(gecos, sizeof(gecos), "%s", user);

	if (asprintf(&newp, "%s%s:x:%lu:%lu:%s:%s:/bin/sh\n",
	    pdata ? pdata : "", user, uid, gid, gecos, home) < 0)
		die("asprintf");
	if (asprintf(&news, "%s%s:!:%ld:0:99999:7:::\n",
	    sdata ? sdata : "", user, (long)(time(NULL) / 86400)) < 0)
		die("asprintf");
	if (asprintf(&newg, "%s%s:x:%lu:\n", gdata ? gdata : "",
	    user, gid) < 0)
		die("asprintf");

	if (write_file(passwd, newp, strlen(newp), 0644) < 0 ||
	    write_file(shadow, news, strlen(news), 0600) < 0 ||
	    write_file(group, newg, strlen(newg), 0644) < 0)
		return 1;

	{
		char fullhome[PATH_MAX];

		path_join(fullhome, sizeof(fullhome), home + 1);
		if (mkdir_p(fullhome, 0755) < 0) {
			perror(fullhome);
			return 1;
		}
		(void)chown(fullhome, (uid_t)uid, (gid_t)gid);
		copy_skeleton(fullhome);
	}
	printf("created user %s (uid %lu, home %s)\n", user, uid, home);
	return 0;
}

static int
del_user(const char *user, int remove_home)
{
	char path[PATH_MAX], *data, *out;
	char *line, *next;
	size_t len, outlen = 0, outcap;
	int found = 0;

	if (!valid_user(user) || strcmp(user, "root") == 0) {
		fprintf(stderr, "core7user: refusing to remove %s\n", user);
		return 1;
	}
	path_join(path, sizeof(path), "etc/passwd");
	data = read_file(path, &len);
	if (data == NULL) {
		fprintf(stderr, "core7user: no passwd database\n");
		return 1;
	}
	outcap = len + 1;
	out = malloc(outcap);
	if (out == NULL)
		die("malloc");
	for (line = data; line != NULL && *line != '\0'; line = next) {
		char *nl = strchr(line, '\n');
		size_t linelen = nl != NULL ? (size_t)(nl - line) + 1 : strlen(line);

		next = nl != NULL ? nl + 1 : NULL;
		if (line_matches(line, user)) {
			found = 1;
			continue;
		}
		memcpy(out + outlen, line, linelen);
		outlen += linelen;
	}
	out[outlen] = '\0';
	if (!found) {
		fprintf(stderr, "core7user: no such user: %s\n", user);
		return 1;
	}
	if (write_file(path, out, outlen, 0644) < 0)
		return 1;
	free(data);
	free(out);

	path_join(path, sizeof(path), "etc/shadow");
	data = read_file(path, &len);
	if (data != NULL) {
		outcap = len + 1;
		out = malloc(outcap);
		if (out == NULL)
			die("malloc");
		outlen = 0;
		for (line = data; line != NULL && *line != '\0'; line = next) {
			char *nl = strchr(line, '\n');
			size_t linelen = nl != NULL ?
			    (size_t)(nl - line) + 1 : strlen(line);

			next = nl != NULL ? nl + 1 : NULL;
			if (line_matches(line, user))
				continue;
			memcpy(out + outlen, line, linelen);
			outlen += linelen;
		}
		out[outlen] = '\0';
		(void)write_file(path, out, outlen, 0600);
		free(data);
		free(out);
	}

	path_join(path, sizeof(path), "etc/group");
	data = read_file(path, &len);
	if (data != NULL) {
		outcap = len + 1;
		out = malloc(outcap);
		if (out == NULL)
			die("malloc");
		outlen = 0;
		for (line = data; line != NULL && *line != '\0'; line = next) {
			char *nl = strchr(line, '\n');
			size_t linelen = nl != NULL ?
			    (size_t)(nl - line) + 1 : strlen(line);

			next = nl != NULL ? nl + 1 : NULL;
			if (line_matches(line, user))
				continue;
			memcpy(out + outlen, line, linelen);
			outlen += linelen;
		}
		out[outlen] = '\0';
		(void)write_file(path, out, outlen, 0644);
		free(data);
		free(out);
	}

	if (remove_home) {
		char home[PATH_MAX];
		char cmd[PATH_MAX + 32];

		snprintf(home, sizeof(home), "/home/%s", user);
		snprintf(cmd, sizeof(cmd), "rm -rf -- '%s'", home);
		(void)system(cmd);
	}
	printf("removed user %s\n", user);
	return 0;
}

static int
list_users(void)
{
	char path[PATH_MAX];
	char *data;

	path_join(path, sizeof(path), "etc/passwd");
	data = read_file(path, NULL);
	if (data == NULL)
		return 1;
	fputs(data, stdout);
	free(data);
	return 0;
}

int
main(int argc, char **argv)
{
	const char *cmd, *user;
	int i = 1, remove_home = 0;

	if (argc > 2 && strcmp(argv[i], "--root") == 0) {
		root_dir = argv[++i];
		i++;
	}
	if (i >= argc)
		usage();
	cmd = argv[i++];

	if (strcmp(cmd, "add") == 0) {
		if (i >= argc)
			usage();
		return add_user(argv[i]);
	}
	if (strcmp(cmd, "del") == 0) {
		int j;

		if (i >= argc)
			usage();
		user = argv[i++];
		for (j = i; j < argc; j++)
			if (strcmp(argv[j], "--remove-home") == 0)
				remove_home = 1;
		return del_user(user, remove_home);
	}
	if (strcmp(cmd, "passwd") == 0) {
		user = i < argc ? argv[i] : "root";
		return change_password(user);
	}
	if (strcmp(cmd, "list") == 0)
		return list_users();
	usage();
	return 2;
}
