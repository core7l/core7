/*
 * core7 closefrom(3) compatibility shim.
 *
 * musl does not expose closefrom(3); the BSD interface is implemented by
 * closing every descriptor up to _SC_OPEN_MAX.
 */

#include <unistd.h>

void
closefrom(int lowfd)
{
	long fd, maxfd;

	if (lowfd < 0)
		lowfd = 0;
	maxfd = sysconf(_SC_OPEN_MAX);
	if (maxfd < 0)
		maxfd = 256;
	for (fd = lowfd; fd < maxfd; fd++)
		(void)close((int)fd);
}
