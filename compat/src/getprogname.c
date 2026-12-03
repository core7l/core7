#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static char progname[64];

void
setprogname(const char *name)
{
	const char *slash;

	slash = strrchr(name, '/');
	snprintf(progname, sizeof(progname), "%s",
	    slash != NULL ? slash + 1 : name);
}

const char *
getprogname(void)
{
	char buf[256];
	ssize_t n;
	int fd;

	if (progname[0] != '\0')
		return progname;

	fd = open("/proc/self/cmdline", O_RDONLY);
	if (fd == -1)
		return "?";
	n = read(fd, buf, sizeof(buf) - 1);
	close(fd);
	if (n <= 0)
		return "?";
	buf[n] = '\0';
	setprogname(buf);
	return progname[0] != '\0' ? progname : "?";
}
