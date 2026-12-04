#ifndef _CORE7_BSD_COMPAT_H_
#define _CORE7_BSD_COMPAT_H_

#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

/*
 * core7 BSD compatibility layer.
 *
 * This header is force-included (`-include bsd_compat.h`) into every
 * ported OpenBSD source file.  It provides the OpenBSD typedefs, macros
 * and function declarations that musl does not ship.  The actual
 * implementations live in compat/src and are linked through
 * build/libbsdcompat.a.
 */

#include <sys/types.h>
#include <sys/param.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <stdint.h>
#include <stddef.h>
#include <signal.h>
#include <stdio.h>
#include <time.h>

/*
 * Some musl headers use `__unused` as a struct member name.  Parse them
 * before <sys/cdefs.h> defines the attribute macro.
 */
#include <mqueue.h>
#include <netinet/ip_icmp.h>
#include <sys/msg.h>
#include <sys/shm.h>
#include <utmpx.h>

#include <sys/cdefs.h>

/* OpenBSD BSD/4.4BSD typedefs. */
typedef unsigned char	u_char;
typedef unsigned short	u_short;
typedef unsigned int	u_int;
typedef unsigned long	u_long;
typedef uint8_t		u_int8_t;
typedef uint16_t	u_int16_t;
typedef uint32_t	u_int32_t;
typedef uint64_t	u_int64_t;

#ifndef ALIGNBYTES
#define ALIGNBYTES	(sizeof(long) - 1)
#endif
#ifndef ALIGN
#define ALIGN(p)	(((uintptr_t)(p) + ALIGNBYTES) & ~ALIGNBYTES)
#endif

#ifndef DEFFILEMODE
#define DEFFILEMODE	0666
#endif
#ifndef ACCESSPERMS
#define ACCESSPERMS	(S_IRWXU | S_IRWXG | S_IRWXO)
#endif
#ifndef S_ISTXT
#define S_ISTXT	01000
#endif

#ifndef nitems
#define nitems(_a)	(sizeof((_a)) / sizeof((_a)[0]))
#endif
#ifndef __arraycount
#define __arraycount(_a)	nitems(_a)
#endif

/* BSD time macros. */
#ifndef timespecclear
#define timespecclear(tvp)	((tvp)->tv_sec = (tvp)->tv_nsec = 0)
#endif
#ifndef timespecisset
#define timespecisset(tvp)	((tvp)->tv_sec || (tvp)->tv_nsec)
#endif
#ifndef timespeccmp
#define timespeccmp(tvp, uvp, cmp)					\
	(((tvp)->tv_sec == (uvp)->tv_sec) ?				\
	    ((tvp)->tv_nsec cmp (uvp)->tv_nsec) :			\
	    ((tvp)->tv_sec cmp (uvp)->tv_sec))
#endif
#ifndef timespecadd
#define timespecadd(tsp, usp, vsp)					\
	do {								\
		(vsp)->tv_sec = (tsp)->tv_sec + (usp)->tv_sec;		\
		(vsp)->tv_nsec = (tsp)->tv_nsec + (usp)->tv_nsec;	\
		if ((vsp)->tv_nsec >= 1000000000L) {			\
			(vsp)->tv_sec++;				\
			(vsp)->tv_nsec -= 1000000000L;			\
		}							\
	} while (0)
#endif
#ifndef timespecsub
#define timespecsub(tsp, usp, vsp)					\
	do {								\
		(vsp)->tv_sec = (tsp)->tv_sec - (usp)->tv_sec;		\
		(vsp)->tv_nsec = (tsp)->tv_nsec - (usp)->tv_nsec;	\
		if ((vsp)->tv_nsec < 0) {				\
			(vsp)->tv_sec--;				\
			(vsp)->tv_nsec += 1000000000L;			\
		}							\
	} while (0)
#endif
#ifndef TIMEVAL_TO_TIMESPEC
#define TIMEVAL_TO_TIMESPEC(tv, ts)					\
	do {								\
		(ts)->tv_sec = (tv)->tv_sec;				\
		(ts)->tv_nsec = (tv)->tv_usec * 1000;			\
	} while (0)
#endif
#ifndef TIMESPEC_TO_TIMEVAL
#define TIMESPEC_TO_TIMEVAL(tv, ts)					\
	do {								\
		(tv)->tv_sec = (ts)->tv_sec;				\
		(tv)->tv_usec = (ts)->tv_nsec / 1000;			\
	} while (0)
#endif

__BEGIN_DECLS

/* stdlib.h */
void	*recallocarray(void *, size_t, size_t, size_t);
uint32_t arc4random(void);
void	arc4random_buf(void *, size_t);
uint32_t arc4random_uniform(uint32_t);
long long strtonum(const char *, long long, long long, const char **);
int	mergesort(void *, size_t, size_t,
	    int (*)(const void *, const void *));
int	heapsort(void *, size_t, size_t,
	    int (*)(const void *, const void *));

/* string.h */
void	strmode(mode_t, char *);
int	timingsafe_bcmp(const void *, const void *, size_t);
int	timingsafe_memcmp(const void *, const void *, size_t);

/* stdio.h */
char	*fparseln(FILE *, size_t *, size_t *, const char *, int);
int	 fpurge(FILE *);
FILE	*funopen(const void *, int (*)(void *, char *, int),
	    int (*)(void *, const char *, int), off_t (*)(void *, off_t, int),
	    int (*)(void *));

/* libutil fparseln flags */
#ifndef FPARSELN_UNESCESC
#define FPARSELN_UNESCESC	0x01
#define FPARSELN_UNESCCONT	0x02
#define FPARSELN_UNESCCOMM	0x04
#define FPARSELN_UNESCREST	0x08
#define FPARSELN_UNESCALL	0x0f
#endif

/* termios / readpassphrase bits missing on Linux. */
#ifndef TCSASOFT
#define TCSASOFT	0
#endif
#ifndef CCEQ
#define CCEQ(val, c)	((c) == (val) && (val) != _POSIX_VDISABLE)
#endif
#ifndef ALTWERASE
#define ALTWERASE	0
#endif
#ifndef VSTATUS
#define VSTATUS		18
#endif
#ifndef TIOCSTAT
#define TIOCSTAT	0
#endif
#ifndef _PASSWORD_LEN
#define _PASSWORD_LEN	128
#endif

/* OpenBSD pwcache buffer sizes. */
#ifndef _PW_BUF_LEN
#define _PW_BUF_LEN	1024
#endif
#ifndef _GR_BUF_LEN
#define _GR_BUF_LEN	1024
#endif
#ifndef _PATH_DEVDB
#define _PATH_DEVDB	"/etc/termcap"
#endif
#ifndef _PATH_CSHELL
#define _PATH_CSHELL	"/bin/csh"
#endif

/* unistd.h */
void	*setmode(const char *);
mode_t	 getmode(const void *, mode_t);
const char *getprogname(void);
void	setprogname(const char *);
void	setproctitle(const char *, ...);
int	pledge(const char *, const char *);
int	unveil(const char *, const char *);
void	closefrom(int);

/* pwd.h / grp.h */
const char *user_from_uid(uid_t, int);
const char *group_from_gid(gid_t, int);
int	uid_from_user(const char *, uid_t *);
int	gid_from_group(const char *, gid_t *);

/* util.h */
char	*getbsize(int *, long *);
#ifndef FMT_SCALED_STRSIZE
#define FMT_SCALED_STRSIZE 8
#endif
int	fmt_scaled(long long, char *);

/* err(3) extensions used by OpenBSD utilities. */
void	warnc(int, const char *, ...);
__dead void errc(int, int, const char *, ...);

/* OpenBSD's signal-name table, used by kill(1). */
extern const char *sys_signame[];
extern const char *sys_siglist[];

__END_DECLS

#endif /* _CORE7_BSD_COMPAT_H_ */
