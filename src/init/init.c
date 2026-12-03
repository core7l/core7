#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/ioctl.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

static void
xmount(const char *src, const char *dst, const char *type,
       unsigned long flags, const char *data)
{
	mkdir(dst, 0755);
	if (mount(src, dst, type, flags, data) < 0 && errno != EBUSY)
		perror(dst);
}

static void
setup_dev(void)
{
	xmount("devtmpfs", "/dev", "devtmpfs", MS_NOSUID, NULL);
	mkdir("/dev/pts", 0755);
	xmount("devpts", "/dev/pts", "devpts", MS_NOSUID | MS_NOEXEC,
	       "gid=5,mode=0620,ptmxmode=0666");
	mkdir("/dev/shm", 01777);
	xmount("tmpfs", "/dev/shm", "tmpfs", MS_NOSUID | MS_NODEV, NULL);

	unlink("/dev/ptmx");
	symlink("/dev/pts/ptmx", "/dev/ptmx");
	symlink("/proc/self/fd", "/dev/fd");
	symlink("/proc/self/fd/0", "/dev/stdin");
	symlink("/proc/self/fd/1", "/dev/stdout");
	symlink("/proc/self/fd/2", "/dev/stderr");
}

static void
run_shell(void)
{
	pid_t pid;

	pid = fork();
	if (pid < 0) {
		perror("fork");
		return;
	}
	if (pid == 0) {
		int fd;
		char *argv[] = { "/bin/sh", "-l", NULL };

		setsid();
		fd = open("/dev/console", O_RDWR);
		if (fd >= 0) {
			ioctl(fd, TIOCSCTTY, 0);
			dup2(fd, 0);
			dup2(fd, 1);
			dup2(fd, 2);
			if (fd > 2)
				close(fd);
		}
		execv("/bin/sh", argv);
		perror("execv /bin/sh");
		_exit(127);
	}
	while (waitpid(-1, NULL, 0) != pid)
		;
}

int
main(void)
{
	char c;

	umask(022);
	xmount("proc", "/proc", "proc", MS_NOSUID | MS_NODEV | MS_NOEXEC, NULL);
	xmount("sysfs", "/sys", "sysfs", MS_NOSUID | MS_NODEV | MS_NOEXEC, NULL);
	setup_dev();
	xmount("tmpfs", "/run", "tmpfs", MS_NOSUID | MS_NODEV, NULL);
	xmount("tmpfs", "/tmp", "tmpfs", MS_NOSUID | MS_NODEV, NULL);

	sethostname("core7", 5);
	setenv("PATH", "/bin:/sbin:/usr/bin:/usr/sbin", 1);
	setenv("HOME", "/root", 1);
	setenv("TERM", "vt100", 1);

	if (access("/bin/sh", X_OK) == 0) {
		for (;;)
			run_shell();
	}

	printf("core7: booted (no /bin/sh yet). Press Enter to power off.\n");
	fflush(stdout);
	(void)read(0, &c, 1);
	sync();
	reboot(RB_POWER_OFF);
	return 0;
}
