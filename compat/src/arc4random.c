#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdlib.h>
#include <unistd.h>

/*
 * arc4random(3) on top of getentropy(2).  getentropy reads at most 256
 * bytes per call; larger requests are split.  The fallback reads
 * /dev/urandom for kernels without getentropy.
 */

static void
random_bytes(void *buf, size_t n)
{
	unsigned char *p = buf;
	size_t chunk;
	int fd;

	while (n != 0) {
		chunk = n > 256 ? 256 : n;
		if (getentropy(p, chunk) == 0) {
			p += chunk;
			n -= chunk;
			continue;
		}
		fd = open("/dev/urandom", O_RDONLY | O_CLOEXEC);
		if (fd == -1)
			abort();
		while (chunk != 0) {
			ssize_t r = read(fd, p, chunk);
			if (r <= 0) {
				close(fd);
				abort();
			}
			p += r;
			chunk -= (size_t)r;
			n -= (size_t)r;
		}
		close(fd);
	}
}

void
arc4random_buf(void *buf, size_t n)
{
	random_bytes(buf, n);
}

uint32_t
arc4random(void)
{
	uint32_t v;

	arc4random_buf(&v, sizeof(v));
	return v;
}

uint32_t
arc4random_uniform(uint32_t upper_bound)
{
	uint32_t r, min;

	if (upper_bound < 2)
		return 0;

	min = (uint32_t)-upper_bound % upper_bound;
	do {
		arc4random_buf(&r, sizeof(r));
	} while (r < min);

	return r % upper_bound;
}
