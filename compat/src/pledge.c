/*
 * pledge(2) and unveil(2) are OpenBSD sandboxing primitives.  Linux has
 * no direct equivalent; core7 starts with permissive stubs so that
 * ported code links and runs.  Real enforcement will be layered on top
 * of seccomp-bpf and mount namespaces in M9.
 */

int
pledge(const char *promises, const char *execpromises)
{
	(void)promises;
	(void)execpromises;
	return 0;
}

int
unveil(const char *path, const char *permissions)
{
	(void)path;
	(void)permissions;
	return 0;
}
