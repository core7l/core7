/*
 * core7 funopen(3) compatibility shim.
 *
 * musl provides fopencookie(3); this wrapper adapts the BSD funopen(3)
 * interface to it.  No upstream source is included.
 */

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>

struct funopen_cookie {
	void		*cookie;
	int		(*readfn)(void *, char *, int);
	int		(*writefn)(void *, const char *, int);
	off_t		(*seekfn)(void *, off_t, int);
	int		(*closefn)(void *);
};

static ssize_t
funopen_read(void *arg, char *buf, size_t size)
{
	struct funopen_cookie *fc = arg;

	if (fc->readfn == NULL) {
		errno = EBADF;
		return -1;
	}
	return fc->readfn(fc->cookie, buf, (int)size);
}

static ssize_t
funopen_write(void *arg, const char *buf, size_t size)
{
	struct funopen_cookie *fc = arg;

	if (fc->writefn == NULL) {
		errno = EBADF;
		return -1;
	}
	return fc->writefn(fc->cookie, buf, (int)size);
}

static int
funopen_seek(void *arg, off_t *offset, int whence)
{
	struct funopen_cookie *fc = arg;
	off_t result;

	if (fc->seekfn == NULL) {
		errno = ESPIPE;
		return -1;
	}
	result = fc->seekfn(fc->cookie, *offset, whence);
	if (result == (off_t)-1)
		return -1;
	*offset = result;
	return 0;
}

static int
funopen_close(void *arg)
{
	struct funopen_cookie *fc = arg;
	int error = 0;

	if (fc->closefn != NULL)
		error = fc->closefn(fc->cookie);
	free(fc);
	return error;
}

FILE *
funopen(const void *cookie, int (*readfn)(void *, char *, int),
    int (*writefn)(void *, const char *, int),
    off_t (*seekfn)(void *, off_t, int), int (*closefn)(void *))
{
	cookie_io_functions_t io;
	struct funopen_cookie *fc;

	if ((fc = calloc(1, sizeof(*fc))) == NULL)
		return NULL;
	fc->cookie = (void *)cookie;
	fc->readfn = readfn;
	fc->writefn = writefn;
	fc->seekfn = seekfn;
	fc->closefn = closefn;

	io.read = readfn != NULL ? funopen_read : NULL;
	io.write = writefn != NULL ? funopen_write : NULL;
	io.seek = seekfn != NULL ? funopen_seek : NULL;
	io.close = funopen_close;

	return fopencookie(fc, readfn != NULL && writefn != NULL ? "r+" :
	    readfn != NULL ? "r" : "w", io);
}
