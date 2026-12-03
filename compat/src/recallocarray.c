#include <errno.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

void *
recallocarray(void *ptr, size_t oldnmemb, size_t nmemb, size_t size)
{
	size_t oldsize, newsize;
	void *newptr;

	if (size == 0) {
		free(ptr);
		return NULL;
	}
	if (nmemb > SIZE_MAX / size || oldnmemb > SIZE_MAX / size) {
		errno = ENOMEM;
		return NULL;
	}
	newsize = nmemb * size;
	oldsize = oldnmemb * size;

	newptr = realloc(ptr, newsize);
	if (newptr != NULL && newsize > oldsize)
		memset((char *)newptr + oldsize, 0, newsize - oldsize);
	return newptr;
}
