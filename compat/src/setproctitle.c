#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include <sys/prctl.h>

/*
 * Linux exposes only a 16-byte comm name.  This is a best-effort
 * implementation: tools that inspect /proc/self/comm or ps(1) see the
 * formatted title, while argv[] is left untouched.
 */
void
setproctitle(const char *fmt, ...)
{
	char buf[256];
	va_list ap;

	va_start(ap, fmt);
	vsnprintf(buf, sizeof(buf), fmt, ap);
	va_end(ap);
	(void)prctl(PR_SET_NAME, buf, 0, 0, 0);
}
