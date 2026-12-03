#include <limits.h>
#include <stdio.h>

#include <bsd_compat.h>

int
fmt_scaled(long long number, char *result)
{
	static const char suffix[] = " KMGTPE";
	long double value;
	unsigned int unit;

	value = number;
	unit = 0;
	while ((value <= -1024.0L || value >= 1024.0L) &&
	    unit < sizeof(suffix) - 2) {
		value /= 1024.0L;
		unit++;
	}
	if (unit == 0)
		return snprintf(result, FMT_SCALED_STRSIZE, "%lld", number) < 0;
	if (value <= -100.0L || value >= 100.0L)
		return snprintf(result, FMT_SCALED_STRSIZE, "%.0Lf%c", value,
		    suffix[unit]) < 0;
	if (value <= -10.0L || value >= 10.0L)
		return snprintf(result, FMT_SCALED_STRSIZE, "%.1Lf%c", value,
		    suffix[unit]) < 0;
	return snprintf(result, FMT_SCALED_STRSIZE, "%.2Lf%c", value,
	    suffix[unit]) < 0;
}
