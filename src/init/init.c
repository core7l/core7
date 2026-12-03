#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

static volatile sig_atomic_t child_event;

static void
on_sigchld(int signo)
{
	(void)signo;
	child_event = 1;
}

static void
reap_children(void)
{
	int status;

	while (waitpid(-1, &status, WNOHANG) > 0)
		;
	child_event = 0;
}

static int
mount_fs(const char *source, const char *target, const char *type,
	unsigned long flags, const char *data)
{
	if (mkdir(target, 0755) < 0 && errno != EEXIST) {
		perror(target);
		return -1;
	}
	if (mount(source, target, type, flags, data) < 0 && errno != EBUSY) {
		perror(target);
		return -1;
	}
	return 0;
}

static void
setup_filesystems(void)
{
	(void)mount_fs("proc", "/proc", "proc",
	    MS_NOSUID | MS_NODEV | MS_NOEXEC, NULL);
	(void)mount_fs("sysfs", "/sys", "sysfs",
	    MS_NOSUID | MS_NODEV | MS_NOEXEC, NULL);
	(void)mount_fs("devtmpfs", "/dev", "devtmpfs", MS_NOSUID, NULL);
	(void)mount_fs("devpts", "/dev/pts", "devpts",
	    MS_NOSUID | MS_NOEXEC, "gid=5,mode=0620,ptmxmode=0666");
	(void)mount_fs("tmpfs", "/dev/shm", "tmpfs",
	    MS_NOSUID | MS_NODEV, NULL);
	(void)mount_fs("tmpfs", "/run", "tmpfs",
	    MS_NOSUID | MS_NODEV, NULL);
	(void)mount_fs("tmpfs", "/tmp", "tmpfs",
	    MS_NOSUID | MS_NODEV, NULL);

	(void)unlink("/dev/ptmx");
	(void)symlink("/dev/pts/ptmx", "/dev/ptmx");
	(void)symlink("/proc/self/fd", "/dev/fd");
	(void)symlink("/proc/self/fd/0", "/dev/stdin");
	(void)symlink("/proc/self/fd/1", "/dev/stdout");
	(void)symlink("/proc/self/fd/2", "/dev/stderr");
}

static void
attach_console(void)
{
	int fd;

	fd = open("/dev/console", O_RDWR | O_CLOEXEC);
	if (fd < 0)
		fd = open("/dev/ttyS0", O_RDWR | O_CLOEXEC);
	if (fd < 0)
		return;
	(void)ioctl(fd, TIOCSCTTY, 0);
	(void)dup2(fd, STDIN_FILENO);
	(void)dup2(fd, STDOUT_FILENO);
	(void)dup2(fd, STDERR_FILENO);
	if (fd > STDERR_FILENO)
		(void)close(fd);
}

static pid_t
spawn(const char *path, char *const argv[])
{
	pid_t pid;

	pid = fork();
	if (pid < 0)
		return -1;
	if (pid == 0) {
		(void)setsid();
		attach_console();
		execv(path, argv);
		perror(path);
		_exit(127);
	}
	return pid;
}

static int
wait_for(pid_t pid)
{
	int status;

	while (waitpid(pid, &status, 0) < 0) {
		if (errno != EINTR)
			return -1;
		reap_children();
	}
	reap_children();
	return status;
}

static void
poweroff(void)
{
	sync();
	(void)reboot(RB_POWER_OFF);
	for (;;)
		pause();
}

static int
cmdline_has(const char *option)
{
	char line[4096];
	FILE *file;
	char *match;
	size_t length;

	file = fopen("/proc/cmdline", "r");
	if (file == NULL || fgets(line, sizeof(line), file) == NULL) {
		if (file != NULL)
			(void)fclose(file);
		return 0;
	}
	(void)fclose(file);

	length = strlen(option);
	for (match = line; (match = strstr(match, option)) != NULL;
	    match += length) {
		if ((match == line || match[-1] == ' ') &&
		    (match[length] == '\0' || match[length] == ' ' ||
		    match[length] == '\n' || match[length] == '\t'))
			return 1;
	}
	return 0;
}

static int
run_installer(void)
{
	char *argv[] = { "/bin/sh", "/sbin/core7-installer", NULL };
	pid_t pid;

	if (access("/sbin/core7-installer", X_OK) != 0)
		return 0;
	pid = spawn("/bin/sh", argv);
	if (pid < 0) {
		perror("core7: installer");
		return -1;
	}
	return wait_for(pid);
}

static void
run_rc(void)
{
	char *argv[] = { "/bin/sh", "/etc/rc", NULL };
	pid_t pid;

	if (access("/etc/rc", X_OK) != 0)
		return;
	pid = spawn("/bin/sh", argv);
	if (pid < 0)
		perror("core7: /etc/rc");
	else
		(void)wait_for(pid);
}

static void
supervise_shell(void)
{
	char *argv[] = { "/bin/sh", "-l", NULL };
	pid_t pid;

	for (;;) {
		pid = spawn("/bin/sh", argv);
		if (pid < 0) {
			perror("core7: fork");
			sleep(1);
			continue;
		}
		(void)wait_for(pid);
		if (child_event)
			reap_children();
	}
}

int
main(void)
{
	struct sigaction sa;

	umask(022);
	memset(&sa, 0, sizeof(sa));
	sa.sa_handler = on_sigchld;
	sigemptyset(&sa.sa_mask);
	(void)sigaction(SIGCHLD, &sa, NULL);

	setup_filesystems();
	(void)sethostname("core7", 5);
	(void)setenv("PATH", "/bin:/sbin:/usr/bin:/usr/sbin", 1);
	(void)setenv("HOME", "/root", 1);
	(void)setenv("TERM", "vt100", 1);

	if (access("/bin/sh", X_OK) != 0) {
		fprintf(stderr, "core7: /bin/sh is unavailable; powering off\n");
		poweroff();
	}

	if (cmdline_has("core7.install=1")) {
		int status = run_installer();

		if (WIFEXITED(status) && WEXITSTATUS(status) == 10) {
			sync();
			(void)reboot(RB_AUTOBOOT);
			for (;;)
				pause();
		}
		if (WIFEXITED(status) && WEXITSTATUS(status) == 11)
			poweroff();
	}

	run_rc();
	supervise_shell();
	return 0;
}
