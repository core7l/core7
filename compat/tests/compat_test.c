#include <sys/types.h>
#include <sys/stat.h>
#include <sys/socket.h>

#include <errno.h>
#include <fcntl.h>
#include <fts.h>
#include <pwd.h>
#include <grp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <vis.h>

#include <sys/queue.h>
#include <sys/tree.h>

static int failures;

#define CHECK(cond) do {						\
	if (!(cond)) {							\
		fprintf(stderr, "FAIL %s:%d: %s\n",			\
		    __FILE__, __LINE__, #cond);				\
		failures++;						\
	}								\
} while (0)

static void
test_strtonum(void)
{
	const char *err;
	long long v;

	err = NULL;
	v = strtonum("42", 0, 100, &err);
	CHECK(v == 42 && err == NULL);

	err = NULL;
	v = strtonum("-1", 0, 100, &err);
	CHECK(err != NULL && strcmp(err, "too small") == 0);

	err = NULL;
	v = strtonum("101", 0, 100, &err);
	CHECK(err != NULL && strcmp(err, "too large") == 0);

	err = NULL;
	v = strtonum("nope", 0, 100, &err);
	CHECK(err != NULL && strcmp(err, "invalid") == 0);
}

static void
test_random(void)
{
	unsigned char buf[32];
	uint32_t i;
	int nonzero = 0;

	for (i = 0; i < 1000; i++)
		CHECK(arc4random_uniform(10) < 10);
	arc4random_buf(buf, sizeof(buf));
	for (i = 0; i < sizeof(buf); i++)
		nonzero |= buf[i];
	CHECK(nonzero != 0);
}

static void
test_strmode(void)
{
	char mode[12];

	strmode(S_IFREG | 0644, mode);
	CHECK(strcmp(mode, "-rw-r--r-- ") == 0);
	strmode(S_IFDIR | 0755, mode);
	CHECK(strcmp(mode, "drwxr-xr-x ") == 0);
}

static void
test_recallocarray(void)
{
	int *p;
	size_t i;

	p = calloc(4, sizeof(int));
	CHECK(p != NULL);
	for (i = 0; i < 4; i++)
		p[i] = (int)i + 1;
	p = recallocarray(p, 4, 8, sizeof(int));
	CHECK(p != NULL);
	for (i = 0; i < 4; i++)
		CHECK(p[i] == (int)i + 1);
	for (i = 4; i < 8; i++)
		CHECK(p[i] == 0);
	free(p);

	CHECK(recallocarray(NULL, 0, SIZE_MAX, 2) == NULL);
	CHECK(recallocarray(NULL, 0, 1, 0) == NULL);
}

static void
test_timingsafe(void)
{
	CHECK(timingsafe_bcmp("abc", "abc", 3) == 0);
	CHECK(timingsafe_bcmp("abc", "abd", 3) != 0);
	CHECK(timingsafe_memcmp("abc", "abc", 3) == 0);
	CHECK(timingsafe_memcmp("abc", "abd", 3) != 0);
}

static void
test_fparseln(void)
{
	FILE *fp;
	char *line;
	size_t len, lineno = 0;
	int n = 0;

	fp = tmpfile();
	CHECK(fp != NULL);
	fputs("line1\nline2\\\ncont\n#comment\nlast\n", fp);
	rewind(fp);
	while ((line = fparseln(fp, &len, &lineno, NULL, 0)) != NULL) {
		switch (n) {
		case 0:
			CHECK(len == 5 && memcmp(line, "line1", 5) == 0);
			break;
		case 1:
			CHECK(len == 9 && memcmp(line, "line2cont", 9) == 0);
			break;
		case 2:
			CHECK(len == 4 && memcmp(line, "last", 4) == 0);
			break;
		}
		n++;
	}
	CHECK(n == 3);
	fclose(fp);
}

static void
test_setmode(void)
{
	void *bbox;
	mode_t mode;

	bbox = setmode("u=rwx,g=rx,o=");
	CHECK(bbox != NULL);
	mode = getmode(bbox, 0);
	CHECK(mode == 0750);
	free(bbox);
}

struct qitem {
	int value;
	LIST_ENTRY(qitem) entries;
};
LIST_HEAD(qhead, qitem);

struct titem {
	int value;
	TAILQ_ENTRY(titem) entries;
};
TAILQ_HEAD(thead, titem);

static void
test_queue(void)
{
	struct qhead qh = LIST_HEAD_INITIALIZER(qh);
	struct thead th = TAILQ_HEAD_INITIALIZER(th);
	struct qitem qa = { .value = 1 }, qb = { .value = 2 };
	struct titem ta = { .value = 1 }, tb = { .value = 2 };
	struct qitem *qi;
	struct titem *ti;
	int n = 0;

	LIST_INSERT_HEAD(&qh, &qa, entries);
	LIST_INSERT_HEAD(&qh, &qb, entries);
	LIST_FOREACH(qi, &qh, entries)
		n++;
	CHECK(n == 2);

	n = 0;
	TAILQ_INSERT_TAIL(&th, &ta, entries);
	TAILQ_INSERT_TAIL(&th, &tb, entries);
	TAILQ_FOREACH(ti, &th, entries)
		n++;
	CHECK(n == 2);
}

struct rbnode {
	int key;
	RB_ENTRY(rbnode) entry;
};
RB_HEAD(rbtree, rbnode);
static int rbnode_cmp(struct rbnode *, struct rbnode *);
RB_GENERATE(rbtree, rbnode, entry, rbnode_cmp);

static int
rbnode_cmp(struct rbnode *a, struct rbnode *b)
{
	return (a->key - b->key);
}

static void
test_tree(void)
{
	struct rbtree tree = RB_INITIALIZER(&tree);
	struct rbnode nodes[3] = { { .key = 3 }, { .key = 1 }, { .key = 2 } };
	struct rbnode key = { .key = 2 };
	int i;

	for (i = 0; i < 3; i++)
		CHECK(RB_INSERT(rbtree, &tree, &nodes[i]) == NULL);
	CHECK(RB_FIND(rbtree, &tree, &key) != NULL);
	CHECK(RB_MIN(rbtree, &tree)->key == 1);
	CHECK(RB_MAX(rbtree, &tree)->key == 3);
}

static void
test_vis(void)
{
	char enc[64], dec[64];

	strvis(enc, "a\tb\nc", VIS_TAB | VIS_NL | VIS_CSTYLE);
	CHECK(strcmp(enc, "a\\tb\\nc") == 0);
	CHECK(strunvis(dec, enc) == 5);
	CHECK(strcmp(dec, "a\tb\nc") == 0);
}

static void
test_fts(void)
{
	char tmpl[] = "/tmp/core7-compat-XXXXXX";
	char path[256];
	char *paths[2];
	FTS *fts;
	FTSENT *ent;
	FILE *fp;
	int count = 0;

	CHECK(mkdtemp(tmpl) != NULL);
	snprintf(path, sizeof(path), "%s/a", tmpl);
	fp = fopen(path, "w");
	CHECK(fp != NULL);
	fputs("a\n", fp);
	fclose(fp);
	snprintf(path, sizeof(path), "%s/b", tmpl);
	fp = fopen(path, "w");
	CHECK(fp != NULL);
	fputs("b\n", fp);
	fclose(fp);

	paths[0] = tmpl;
	paths[1] = NULL;
	fts = fts_open(paths, FTS_PHYSICAL, NULL);
	CHECK(fts != NULL);
	while ((ent = fts_read(fts)) != NULL)
		count++;
	fts_close(fts);
	CHECK(count >= 4);

	snprintf(path, sizeof(path), "%s/a", tmpl);
	unlink(path);
	snprintf(path, sizeof(path), "%s/b", tmpl);
	unlink(path);
	rmdir(tmpl);
}

static int
intcmp(const void *a, const void *b)
{
	return (*(const int *)a - *(const int *)b);
}

static void
test_sort(void)
{
	int a[5] = { 5, 4, 3, 2, 1 };
	int b[5] = { 5, 4, 3, 2, 1 };
	int i;

	CHECK(mergesort(a, nitems(a), sizeof(a[0]), intcmp) == 0);
	for (i = 0; i < (int)nitems(a); i++)
		CHECK(a[i] == i + 1);

	CHECK(heapsort(b, nitems(b), sizeof(b[0]), intcmp) == 0);
	for (i = 0; i < (int)nitems(b); i++)
		CHECK(b[i] == i + 1);
}

static void
test_misc(void)
{
	char *s;
	int hdr;
	long blk;

	CHECK(user_from_uid(getuid(), 0) != NULL);
	CHECK(group_from_gid(getgid(), 0) != NULL);
	CHECK(getprogname() != NULL && getprogname()[0] != '\0');
	CHECK(pledge("stdio rpath", NULL) == 0);
	CHECK(unveil("/tmp", "rw") == 0);
	errno = 0;
	CHECK(fork() == -1 && errno == EPERM);
	errno = 0;
	CHECK(kill(getpid(), 0) == -1 && errno == EPERM);
	errno = 0;
	CHECK(socket(AF_INET, SOCK_DGRAM, 0) == -1 && errno == EPERM);
	errno = 0;
	CHECK(open("/tmp/core7-pledge-test", O_WRONLY | O_CREAT, 0600) == -1 &&
	    errno == EPERM);
	s = getbsize(&hdr, &blk);
	CHECK(s != NULL && hdr > 0 && blk > 0);
}

int
main(void)
{
	test_strtonum();
	test_random();
	test_strmode();
	test_recallocarray();
	test_timingsafe();
	test_fparseln();
	test_setmode();
	test_queue();
	test_tree();
	test_vis();
	test_fts();
	test_sort();
	test_misc();

	if (failures != 0) {
		fprintf(stderr, "%d compat test(s) failed\n", failures);
		return 1;
	}
	printf("compat: all tests passed\n");
	return 0;
}
