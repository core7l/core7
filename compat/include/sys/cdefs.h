#ifndef _CORE7_SYS_CDEFS_H_
#define _CORE7_SYS_CDEFS_H_

/*
 * Minimal <sys/cdefs.h> for core7.
 *
 * musl does not ship this header.  OpenBSD userland expects the BSD
 * macros below; only the subset used by the ported code is defined.
 */

#ifndef __BEGIN_DECLS
#ifdef __cplusplus
#define __BEGIN_DECLS	extern "C" {
#define __END_DECLS	}
#else
#define __BEGIN_DECLS
#define __END_DECLS
#endif
#endif

#ifndef __dead
#define __dead		__attribute__((__noreturn__))
#endif
#ifndef __pure
#define __pure		__attribute__((__pure__))
#endif
#ifndef __unused
#define __unused	__attribute__((__unused__))
#endif
#ifndef __inline
#define __inline	inline
#endif
#ifndef __packed
#define __packed	__attribute__((__packed__))
#endif
#ifndef __aligned
#define __aligned(x)	__attribute__((__aligned__(x)))
#endif
#ifndef __section
#define __section(x)	__attribute__((__section__(x)))
#endif
#ifndef __weak
#define __weak		__attribute__((__weak__))
#endif
#ifndef __predict_true
#define __predict_true(x)	__builtin_expect(!!(x), 1)
#endif
#ifndef __predict_false
#define __predict_false(x)	__builtin_expect(!!(x), 0)
#endif

#ifndef __RCSID
#define __RCSID(x)
#endif
#ifndef __COPYRIGHT
#define __COPYRIGHT(x)
#endif
#ifndef __FBSDID
#define __FBSDID(x)
#endif

/*
 * Weak aliases are used by libc to provide ABI-compatible names.  The
 * compat library exports the canonical symbols directly, so DEF_WEAK is
 * intentionally a no-op.
 */
#ifndef DEF_WEAK
#define DEF_WEAK(x)
#endif
#ifndef __weak_alias
#define __weak_alias(sym, alias)
#endif
#ifndef __weak_reference
#define __weak_reference(sym, alias)
#endif

#ifndef __CONCAT
#define __CONCAT(x, y)	x ## y
#endif
#ifndef __STRING
#define __STRING(x)	#x
#endif

#endif /* _CORE7_SYS_CDEFS_H_ */
