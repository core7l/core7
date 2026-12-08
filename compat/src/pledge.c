/*
 * pledge(2) and unveil(2) for Linux.
 *
 * pledge() installs a seccomp-bpf filter that enforces the promises which
 * map onto a syscall number or a syscall argument: exec, process control,
 * id changes, file writes, path changes, chown/fattr, sockets by address
 * family, time changes and kernel/module operations.  Stateful promises
 * such as rpath, getpw and tty cannot be expressed with a syscall-number
 * filter alone and remain advisory.
 *
 * unveil() records paths and applies a Landlock ruleset when the caller
 * locks the veil with unveil(NULL, NULL).  Kernels without Landlock keep
 * the previous permissive behaviour so existing ports still run.
 */
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <sys/types.h>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>

#ifndef PR_SET_NO_NEW_PRIVS
#define PR_SET_NO_NEW_PRIVS	38
#endif

/*
 * Minimal cBPF and seccomp definitions.  The compat library is built before
 * the kernel headers are staged into the target sysroot, so it carries the
 * small ABI subset it needs instead of depending on linux/filter.h.
 */
struct c7_filter {
	unsigned short	code;
	unsigned char	jt;
	unsigned char	jf;
	unsigned int	k;
};

struct c7_fprog {
	unsigned short			len;
	struct c7_filter		*filter;
};

#define C7_BPF_LD		0x00
#define C7_BPF_W		0x00
#define C7_BPF_ABS		0x20
#define C7_BPF_JMP		0x05
#define C7_BPF_JEQ		0x10
#define C7_BPF_JSET		0x40
#define C7_BPF_ALU		0x04
#define C7_BPF_AND		0x50
#define C7_BPF_K		0x00
#define C7_BPF_RET		0x06

#define C7_SECCOMP_SET_MODE_FILTER	1
#define C7_SECCOMP_RET_ERRNO		0x00050000U
#define C7_SECCOMP_RET_ALLOW		0x7fff0000U
#define C7_SECCOMP_RET_DATA		0x0000ffffU
#define C7_AUDIT_ARCH_X86_64		0xc000003eU

#define C7_FILTER_MAX			512
#define C7_OFF_ARCH			4
#define C7_OFF_NR			0
#define C7_OFF_ARG(i)			(16 + 8 * (i))

#define C7_CLONE_THREAD			0x00010000

struct c7_builder {
	struct c7_filter	insn[C7_FILTER_MAX];
	size_t			len;
	int			overflow;
};

static void
emit(struct c7_builder *b, unsigned short code, unsigned char jt,
    unsigned char jf, unsigned int k)
{
	if (b->len >= C7_FILTER_MAX) {
		b->overflow = 1;
		return;
	}
	b->insn[b->len].code = code;
	b->insn[b->len].jt = jt;
	b->insn[b->len].jf = jf;
	b->insn[b->len].k = k;
	b->len++;
}

#define STMT(code, k)		emit(b, (code), 0, 0, (k))
#define JUMP(code, k, jt, jf)	emit(b, (code), (jt), (jf), (k))

/* Promise bits.  stdio is the implicit base and needs no bit. */
#define P_RPATH		(1UL << 0)
#define P_WPATH		(1UL << 1)
#define P_CPATH		(1UL << 2)
#define P_DPATH		(1UL << 3)
#define P_TMPPATH	(1UL << 4)
#define P_INET		(1UL << 5)
#define P_MCAST		(1UL << 6)
#define P_DNS		(1UL << 7)
#define P_UNIX		(1UL << 8)
#define P_ROUTE		(1UL << 9)
#define P_BPF		(1UL << 10)
#define P_EXEC		(1UL << 11)
#define P_PROC		(1UL << 12)
#define P_ID		(1UL << 13)
#define P_SETTIME	(1UL << 14)
#define P_CHOWN		(1UL << 15)
#define P_FATTR		(1UL << 16)
#define P_FLOCK		(1UL << 17)
#define P_AUDIO		(1UL << 18)
#define P_VIDEO		(1UL << 19)
#define P_DRM		(1UL << 20)
#define P_IOCTL		(1UL << 21)
#define P_UNVEIL	(1UL << 22)

static long
parse_promises(const char *promises)
{
	static const struct {
		const char	*name;
		unsigned long	bit;
	} known[] = {
		{ "rpath", P_RPATH },
		{ "wpath", P_WPATH },
		{ "cpath", P_CPATH },
		{ "dpath", P_DPATH },
		{ "tmppath", P_TMPPATH },
		{ "inet", P_INET },
		{ "mcast", P_MCAST },
		{ "dns", P_DNS },
		{ "unix", P_UNIX },
		{ "route", P_ROUTE },
		{ "wroute", P_ROUTE },
		{ "bpf", P_BPF },
		{ "exec", P_EXEC },
		{ "prot_exec", P_EXEC },
		{ "proc", P_PROC },
		{ "ps", P_PROC },
		{ "id", P_ID },
		{ "settime", P_SETTIME },
		{ "chown", P_CHOWN },
		{ "fattr", P_FATTR },
		{ "flock", P_FLOCK },
		{ "audio", P_AUDIO },
		{ "audioplay", P_AUDIO },
		{ "audiorecord", P_AUDIO },
		{ "video", P_VIDEO },
		{ "drm", P_DRM },
		{ "ioctl", P_IOCTL },
		{ "unveil", P_UNVEIL },
		{ "stdio", 0 },
		{ "getpw", 0 },
		{ "tty", 0 },
		{ "vminfo", 0 },
		{ "pf", 0 },
		{ "disklabel", 0 },
		{ "recvfd", 0 },
		{ "sendfd", 0 },
		{ "error", 0 },
	};
	unsigned long mask;
	const char *start;
	const char *p;
	size_t i, len;

	mask = 0;
	for (p = promises; *p != '\0';) {
		while (*p == ' ' || *p == '\t')
			p++;
		start = p;
		while (*p != '\0' && *p != ' ' && *p != '\t')
			p++;
		len = (size_t)(p - start);
		if (len == 0)
			break;
		for (i = 0; i < sizeof(known) / sizeof(known[0]); i++) {
			if (strlen(known[i].name) == len &&
			    memcmp(known[i].name, start, len) == 0)
				break;
		}
		if (i == sizeof(known) / sizeof(known[0]))
			return -1;
		mask |= known[i].bit;
	}
	return (long)mask;
}

static void
deny_nr(struct c7_builder *b, long nr)
{
	if (nr < 0)
		return;
	JUMP(C7_BPF_JMP | C7_BPF_JEQ | C7_BPF_K, (unsigned int)nr, 0, 1);
	STMT(C7_BPF_RET | C7_BPF_K,
	    C7_SECCOMP_RET_ERRNO | (EPERM & C7_SECCOMP_RET_DATA));
}

static void
deny_socket_family(struct c7_builder *b, long nr, unsigned int family)
{
	if (nr < 0)
		return;
	JUMP(C7_BPF_JMP | C7_BPF_JEQ | C7_BPF_K, (unsigned int)nr, 0, 3);
	STMT(C7_BPF_LD | C7_BPF_W | C7_BPF_ABS, C7_OFF_ARG(0));
	JUMP(C7_BPF_JMP | C7_BPF_JEQ | C7_BPF_K, family, 0, 1);
	STMT(C7_BPF_RET | C7_BPF_K,
	    C7_SECCOMP_RET_ERRNO | (EPERM & C7_SECCOMP_RET_DATA));
}

static void
deny_clone_without_proc(struct c7_builder *b)
{
#ifdef SYS_clone
	JUMP(C7_BPF_JMP | C7_BPF_JEQ | C7_BPF_K, SYS_clone, 0, 3);
	STMT(C7_BPF_LD | C7_BPF_W | C7_BPF_ABS, C7_OFF_ARG(0));
	JUMP(C7_BPF_JMP | C7_BPF_JSET | C7_BPF_K, C7_CLONE_THREAD, 1, 0);
	STMT(C7_BPF_RET | C7_BPF_K,
	    C7_SECCOMP_RET_ERRNO | (EPERM & C7_SECCOMP_RET_DATA));
#else
	(void)b;
#endif
}

static void
deny_open_mode(struct c7_builder *b, long nr, unsigned int arg)
{
	if (nr < 0)
		return;
	JUMP(C7_BPF_JMP | C7_BPF_JEQ | C7_BPF_K, (unsigned int)nr, 0, 4);
	STMT(C7_BPF_LD | C7_BPF_W | C7_BPF_ABS, C7_OFF_ARG(arg));
	STMT(C7_BPF_ALU | C7_BPF_AND | C7_BPF_K, O_ACCMODE);
	JUMP(C7_BPF_JMP | C7_BPF_JEQ | C7_BPF_K, O_RDONLY, 1, 0);
	STMT(C7_BPF_RET | C7_BPF_K,
	    C7_SECCOMP_RET_ERRNO | (EPERM & C7_SECCOMP_RET_DATA));
}

static void
deny_open_creat(struct c7_builder *b, long nr, unsigned int arg)
{
	if (nr < 0)
		return;
	JUMP(C7_BPF_JMP | C7_BPF_JEQ | C7_BPF_K, (unsigned int)nr, 0, 3);
	STMT(C7_BPF_LD | C7_BPF_W | C7_BPF_ABS, C7_OFF_ARG(arg));
	JUMP(C7_BPF_JMP | C7_BPF_JSET | C7_BPF_K, O_CREAT, 0, 1);
	STMT(C7_BPF_RET | C7_BPF_K,
	    C7_SECCOMP_RET_ERRNO | (EPERM & C7_SECCOMP_RET_DATA));
}

static void
build_filter(struct c7_builder *b, unsigned long mask)
{
	/* Reject cross-architecture syscall numbers. */
	STMT(C7_BPF_LD | C7_BPF_W | C7_BPF_ABS, C7_OFF_ARCH);
	JUMP(C7_BPF_JMP | C7_BPF_JEQ | C7_BPF_K, C7_AUDIT_ARCH_X86_64, 1, 0);
	STMT(C7_BPF_RET | C7_BPF_K,
	    C7_SECCOMP_RET_ERRNO | (EPERM & C7_SECCOMP_RET_DATA));
	STMT(C7_BPF_LD | C7_BPF_W | C7_BPF_ABS, C7_OFF_NR);

	/* Operations that no ordinary pledged program needs. */
#ifdef SYS_mount
	deny_nr(b, SYS_mount);
#endif
#ifdef SYS_umount2
	deny_nr(b, SYS_umount2);
#endif
#ifdef SYS_pivot_root
	deny_nr(b, SYS_pivot_root);
#endif
#ifdef SYS_chroot
	deny_nr(b, SYS_chroot);
#endif
#ifdef SYS_reboot
	deny_nr(b, SYS_reboot);
#endif
#ifdef SYS_kexec_load
	deny_nr(b, SYS_kexec_load);
#endif
#ifdef SYS_kexec_file_load
	deny_nr(b, SYS_kexec_file_load);
#endif
#ifdef SYS_init_module
	deny_nr(b, SYS_init_module);
#endif
#ifdef SYS_finit_module
	deny_nr(b, SYS_finit_module);
#endif
#ifdef SYS_delete_module
	deny_nr(b, SYS_delete_module);
#endif
#ifdef SYS_swapon
	deny_nr(b, SYS_swapon);
#endif
#ifdef SYS_swapoff
	deny_nr(b, SYS_swapoff);
#endif
#ifdef SYS_acct
	deny_nr(b, SYS_acct);
#endif
#ifdef SYS_quotactl
	deny_nr(b, SYS_quotactl);
#endif
#ifdef SYS_nfsservctl
	deny_nr(b, SYS_nfsservctl);
#endif
#ifdef SYS_perf_event_open
	deny_nr(b, SYS_perf_event_open);
#endif
#ifdef SYS_bpf
	deny_nr(b, SYS_bpf);
#endif
#ifdef SYS_userfaultfd
	deny_nr(b, SYS_userfaultfd);
#endif
#ifdef SYS_io_uring_setup
	deny_nr(b, SYS_io_uring_setup);
	deny_nr(b, SYS_io_uring_enter);
	deny_nr(b, SYS_io_uring_register);
#endif
#ifdef SYS_open_by_handle_at
	deny_nr(b, SYS_open_by_handle_at);
#endif
#ifdef SYS_name_to_handle_at
	deny_nr(b, SYS_name_to_handle_at);
#endif
#ifdef SYS_fanotify_init
	deny_nr(b, SYS_fanotify_init);
#endif
#ifdef SYS_keyctl
	deny_nr(b, SYS_keyctl);
	deny_nr(b, SYS_add_key);
	deny_nr(b, SYS_request_key);
#endif
#ifdef SYS_unshare
	deny_nr(b, SYS_unshare);
#endif
#ifdef SYS_setns
	deny_nr(b, SYS_setns);
#endif

	if (!(mask & P_SETTIME)) {
#ifdef SYS_settimeofday
		deny_nr(b, SYS_settimeofday);
#endif
#ifdef SYS_clock_settime
		deny_nr(b, SYS_clock_settime);
#endif
#ifdef SYS_clock_adjtime
		deny_nr(b, SYS_clock_adjtime);
#endif
#ifdef SYS_adjtimex
		deny_nr(b, SYS_adjtimex);
#endif
#ifdef SYS_sethostname
		deny_nr(b, SYS_sethostname);
#endif
#ifdef SYS_setdomainname
		deny_nr(b, SYS_setdomainname);
#endif
	}

	if (!(mask & P_EXEC)) {
#ifdef SYS_execve
		deny_nr(b, SYS_execve);
#endif
#ifdef SYS_execveat
		deny_nr(b, SYS_execveat);
#endif
	}

	if (!(mask & P_PROC)) {
#ifdef SYS_fork
		deny_nr(b, SYS_fork);
#endif
#ifdef SYS_vfork
		deny_nr(b, SYS_vfork);
#endif
		deny_clone_without_proc(b);
#ifdef SYS_kill
		deny_nr(b, SYS_kill);
#endif
#ifdef SYS_tkill
		deny_nr(b, SYS_tkill);
#endif
#ifdef SYS_ptrace
		deny_nr(b, SYS_ptrace);
#endif
#ifdef SYS_process_vm_readv
		deny_nr(b, SYS_process_vm_readv);
#endif
#ifdef SYS_process_vm_writev
		deny_nr(b, SYS_process_vm_writev);
#endif
#ifdef SYS_pidfd_open
		deny_nr(b, SYS_pidfd_open);
#endif
#ifdef SYS_pidfd_send_signal
		deny_nr(b, SYS_pidfd_send_signal);
#endif
#ifdef SYS_pidfd_getfd
		deny_nr(b, SYS_pidfd_getfd);
#endif
	}

	if (!(mask & P_ID)) {
#ifdef SYS_setuid
		deny_nr(b, SYS_setuid);
#endif
#ifdef SYS_setgid
		deny_nr(b, SYS_setgid);
#endif
#ifdef SYS_setreuid
		deny_nr(b, SYS_setreuid);
#endif
#ifdef SYS_setregid
		deny_nr(b, SYS_setregid);
#endif
#ifdef SYS_setresuid
		deny_nr(b, SYS_setresuid);
#endif
#ifdef SYS_setresgid
		deny_nr(b, SYS_setresgid);
#endif
#ifdef SYS_setgroups
		deny_nr(b, SYS_setgroups);
#endif
#ifdef SYS_setfsuid
		deny_nr(b, SYS_setfsuid);
#endif
#ifdef SYS_setfsgid
		deny_nr(b, SYS_setfsgid);
#endif
#ifdef SYS_capset
		deny_nr(b, SYS_capset);
#endif
	}

	if (!(mask & P_CHOWN)) {
#ifdef SYS_chown
		deny_nr(b, SYS_chown);
#endif
#ifdef SYS_fchown
		deny_nr(b, SYS_fchown);
#endif
#ifdef SYS_lchown
		deny_nr(b, SYS_lchown);
#endif
#ifdef SYS_fchownat
		deny_nr(b, SYS_fchownat);
#endif
	}

	if (!(mask & P_FATTR)) {
#ifdef SYS_chmod
		deny_nr(b, SYS_chmod);
#endif
#ifdef SYS_fchmod
		deny_nr(b, SYS_fchmod);
#endif
#ifdef SYS_fchmodat
		deny_nr(b, SYS_fchmodat);
#endif
#ifdef SYS_fchmodat2
		deny_nr(b, SYS_fchmodat2);
#endif
#ifdef SYS_utime
		deny_nr(b, SYS_utime);
#endif
#ifdef SYS_utimes
		deny_nr(b, SYS_utimes);
#endif
#ifdef SYS_futimesat
		deny_nr(b, SYS_futimesat);
#endif
#ifdef SYS_utimensat
		deny_nr(b, SYS_utimensat);
#endif
	}

	if (!(mask & P_WPATH)) {
#ifdef SYS_truncate
		deny_nr(b, SYS_truncate);
#endif
#ifdef SYS_ftruncate
		deny_nr(b, SYS_ftruncate);
#endif
	}

	if (!(mask & P_WPATH) && !(mask & P_CPATH)) {
#ifdef SYS_open
		deny_open_mode(b, SYS_open, 1);
#endif
#ifdef SYS_openat
		deny_open_mode(b, SYS_openat, 2);
#endif
	}

	if (!(mask & P_CPATH)) {
#ifdef SYS_open
		deny_open_creat(b, SYS_open, 1);
#endif
#ifdef SYS_openat
		deny_open_creat(b, SYS_openat, 2);
#endif
#ifdef SYS_creat
		deny_nr(b, SYS_creat);
#endif
#ifdef SYS_unlink
		deny_nr(b, SYS_unlink);
#endif
#ifdef SYS_unlinkat
		deny_nr(b, SYS_unlinkat);
#endif
#ifdef SYS_rmdir
		deny_nr(b, SYS_rmdir);
#endif
#ifdef SYS_mkdir
		deny_nr(b, SYS_mkdir);
#endif
#ifdef SYS_mkdirat
		deny_nr(b, SYS_mkdirat);
#endif
#ifdef SYS_rename
		deny_nr(b, SYS_rename);
#endif
#ifdef SYS_renameat
		deny_nr(b, SYS_renameat);
#endif
#ifdef SYS_renameat2
		deny_nr(b, SYS_renameat2);
#endif
#ifdef SYS_link
		deny_nr(b, SYS_link);
#endif
#ifdef SYS_linkat
		deny_nr(b, SYS_linkat);
#endif
#ifdef SYS_symlink
		deny_nr(b, SYS_symlink);
#endif
#ifdef SYS_symlinkat
		deny_nr(b, SYS_symlinkat);
#endif
#ifdef SYS_mknod
		deny_nr(b, SYS_mknod);
#endif
#ifdef SYS_mknodat
		deny_nr(b, SYS_mknodat);
#endif
	}

	if (!(mask & P_FLOCK)) {
#ifdef SYS_flock
		deny_nr(b, SYS_flock);
#endif
	}

	if (!(mask & (P_INET | P_DNS | P_MCAST))) {
#ifdef SYS_socket
		deny_socket_family(b, SYS_socket, AF_INET);
		deny_socket_family(b, SYS_socket, AF_INET6);
#endif
	}
	if (!(mask & P_UNIX)) {
#ifdef SYS_socket
		deny_socket_family(b, SYS_socket, AF_UNIX);
#endif
#ifdef SYS_socketpair
		deny_socket_family(b, SYS_socketpair, AF_UNIX);
#endif
	}
	if (!(mask & (P_ROUTE | P_INET | P_DNS))) {
#ifdef SYS_socket
		deny_socket_family(b, SYS_socket, AF_NETLINK);
#endif
	}
	if (!(mask & (P_BPF | P_INET))) {
#ifdef SYS_socket
		deny_socket_family(b, SYS_socket, AF_PACKET);
#endif
	}

	STMT(C7_BPF_RET | C7_BPF_K, C7_SECCOMP_RET_ALLOW);
}

static int
install_filter(unsigned long mask)
{
	struct c7_fprog prog;
	struct c7_builder b;

	if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) < 0)
		return -1;
	memset(&b, 0, sizeof(b));
	build_filter(&b, mask);
	if (b.overflow) {
		errno = ENOMEM;
		return -1;
	}
	prog.len = (unsigned short)b.len;
	prog.filter = b.insn;
	if (syscall(SYS_seccomp, C7_SECCOMP_SET_MODE_FILTER, 0, &prog) < 0)
		return -1;
	return 0;
}

int
pledge(const char *promises, const char *execpromises)
{
	long mask;

	/*
	 * A seccomp filter cannot be changed when the process execs, so the
	 * execpromises set is accepted but the current promises stay in
	 * force.  Callers that need a different post-exec policy should
	 * pledge again in the new image.
	 */
	(void)execpromises;
	if (promises == NULL)
		return 0;
	mask = parse_promises(promises);
	if (mask < 0) {
		errno = EINVAL;
		return -1;
	}
	return install_filter((unsigned long)mask);
}

/*
 * Landlock definitions.  ABI 1 covers the filesystem rights below; later
 * ABIs add REFER (2) and TRUNCATE (3).
 */
#define C7_LANDLOCK_CREATE_RULESET_VERSION	(1U << 0)
#define C7_LANDLOCK_RULE_PATH_BENEATH		1

#define C7_LL_EXECUTE		(1ULL << 0)
#define C7_LL_WRITE_FILE	(1ULL << 1)
#define C7_LL_READ_FILE		(1ULL << 2)
#define C7_LL_READ_DIR		(1ULL << 3)
#define C7_LL_REMOVE_DIR	(1ULL << 4)
#define C7_LL_REMOVE_FILE	(1ULL << 5)
#define C7_LL_MAKE_CHAR		(1ULL << 6)
#define C7_LL_MAKE_DIR		(1ULL << 7)
#define C7_LL_MAKE_REG		(1ULL << 8)
#define C7_LL_MAKE_SOCK		(1ULL << 9)
#define C7_LL_MAKE_FIFO		(1ULL << 10)
#define C7_LL_MAKE_BLOCK	(1ULL << 11)
#define C7_LL_MAKE_SYM		(1ULL << 12)
#define C7_LL_REFER		(1ULL << 13)
#define C7_LL_TRUNCATE		(1ULL << 14)

#define C7_LL_BASE							\
	(C7_LL_EXECUTE | C7_LL_WRITE_FILE | C7_LL_READ_FILE |		\
	 C7_LL_READ_DIR | C7_LL_REMOVE_DIR | C7_LL_REMOVE_FILE |	\
	 C7_LL_MAKE_CHAR | C7_LL_MAKE_DIR | C7_LL_MAKE_REG |		\
	 C7_LL_MAKE_SOCK | C7_LL_MAKE_FIFO | C7_LL_MAKE_BLOCK |		\
	 C7_LL_MAKE_SYM)

struct c7_ruleset_attr {
	uint64_t	handled_access_fs;
};

struct c7_path_beneath_attr {
	uint64_t	allowed_access;
	int32_t		parent_fd;
} __attribute__((packed));

#define C7_UNVEIL_MAX	64

struct c7_unveil {
	char		*path;
	uint64_t	access;
};

static struct c7_unveil	c7_unveils[C7_UNVEIL_MAX];
static size_t		c7_unveil_count;
static int		c7_unveil_locked;

static uint64_t
unveil_access(const char *permissions)
{
	uint64_t access;

	access = 0;
	if (permissions == NULL)
		return 0;
	for (; *permissions != '\0'; permissions++) {
		switch (*permissions) {
		case 'r':
			access |= C7_LL_READ_FILE | C7_LL_READ_DIR;
			break;
		case 'w':
			access |= C7_LL_WRITE_FILE | C7_LL_TRUNCATE;
			break;
		case 'x':
			access |= C7_LL_EXECUTE;
			break;
		case 'c':
			access |= C7_LL_MAKE_CHAR | C7_LL_MAKE_DIR |
			    C7_LL_MAKE_REG | C7_LL_MAKE_SOCK |
			    C7_LL_MAKE_FIFO | C7_LL_MAKE_BLOCK |
			    C7_LL_MAKE_SYM | C7_LL_REMOVE_DIR |
			    C7_LL_REMOVE_FILE | C7_LL_REFER;
			break;
		}
	}
	return access;
}

static int
apply_landlock(void)
{
	struct c7_path_beneath_attr beneath;
	struct c7_ruleset_attr attr;
	uint64_t handled;
	size_t i;
	int abi, fd, ruleset;

#if defined(SYS_landlock_create_ruleset) && \
    defined(SYS_landlock_add_rule) && defined(SYS_landlock_restrict_self)
	abi = (int)syscall(SYS_landlock_create_ruleset, NULL, 0,
	    C7_LANDLOCK_CREATE_RULESET_VERSION);
	if (abi < 1)
		return 0;
	handled = C7_LL_BASE;
	if (abi >= 2)
		handled |= C7_LL_REFER;
	if (abi >= 3)
		handled |= C7_LL_TRUNCATE;

	attr.handled_access_fs = handled;
	ruleset = (int)syscall(SYS_landlock_create_ruleset, &attr,
	    sizeof(attr), 0);
	if (ruleset < 0)
		return -1;

	for (i = 0; i < c7_unveil_count; i++) {
		beneath.allowed_access = c7_unveils[i].access & handled;
		if (beneath.allowed_access == 0)
			continue;
		fd = open(c7_unveils[i].path, O_PATH | O_CLOEXEC);
		if (fd < 0)
			continue;
		beneath.parent_fd = fd;
		if (syscall(SYS_landlock_add_rule, ruleset,
		    C7_LANDLOCK_RULE_PATH_BENEATH, &beneath, 0) < 0) {
			close(fd);
			close(ruleset);
			return -1;
		}
		close(fd);
	}

	if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) < 0) {
		close(ruleset);
		return -1;
	}
	if (syscall(SYS_landlock_restrict_self, ruleset, 0) < 0) {
		close(ruleset);
		return -1;
	}
	close(ruleset);
	return 0;
#else
	(void)handled;
	(void)attr;
	(void)beneath;
	(void)i;
	(void)abi;
	(void)fd;
	(void)ruleset;
	return 0;
#endif
}

int
unveil(const char *path, const char *permissions)
{
	char *copy;

	if (c7_unveil_locked) {
		errno = EPERM;
		return -1;
	}
	if (path == NULL) {
		c7_unveil_locked = 1;
		return apply_landlock();
	}
	if (c7_unveil_count >= C7_UNVEIL_MAX) {
		errno = ENOMEM;
		return -1;
	}
	copy = strdup(path);
	if (copy == NULL)
		return -1;
	c7_unveils[c7_unveil_count].path = copy;
	c7_unveils[c7_unveil_count].access = unveil_access(permissions);
	c7_unveil_count++;
	return 0;
}
