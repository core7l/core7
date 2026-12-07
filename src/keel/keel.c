/*
 * Keel - the Core7 init system.
 *
 * Keel runs as PID 1 from the initramfs, mounts the pseudo filesystems, loads
 * the storage modules needed to find CORE7_SYS, pivots into the persistent
 * root, and then supervises the service script and console gettys.
 */
#include <errno.h>
#include <dirent.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdint.h>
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

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif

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

/*
 * Load the storage and HID modules that are shipped in the initramfs.  They
 * are needed before the persistent root can be found on NVMe, USB or virtio
 * media.  Missing modules are harmless: the kernel may have them built in.
 */
static void
load_boot_modules(void)
{
	static const char *modules[] = {
		"nvme", "usb-storage", "uas", "virtio_blk",
		"hid", "hid-generic", "usbhid", NULL
	};
	char *argv[16];
	int i, n;

	if (access("/sbin/modprobe", X_OK) != 0)
		return;
	argv[0] = "/sbin/modprobe";
	argv[1] = "-q";
	argv[2] = "-a";
	for (i = 0, n = 3; modules[i] != NULL && n < 15; i++)
		argv[n++] = (char *)modules[i];
	argv[n] = NULL;
	(void)wait_for(spawn("/sbin/modprobe", argv));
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
cmdline_value(const char *key, char *value, size_t value_size)
{
	char line[4096];
	FILE *file;
	char *start, *end;
	size_t key_length, length;

	if (value_size == 0)
		return 0;
	file = fopen("/proc/cmdline", "r");
	if (file == NULL || fgets(line, sizeof(line), file) == NULL) {
		if (file != NULL)
			(void)fclose(file);
		return 0;
	}
	(void)fclose(file);

	key_length = strlen(key);
	for (start = line; (start = strstr(start, key)) != NULL;
	    start += key_length) {
		if (start != line && start[-1] != ' ' && start[-1] != '\n' &&
		    start[-1] != '\t')
			continue;
		end = start + key_length;
		while (*end != '\0' && *end != ' ' && *end != '\n' &&
		    *end != '\t')
			end++;
		length = (size_t)(end - (start + key_length));
		if (length >= value_size)
			length = value_size - 1;
		memcpy(value, start + key_length, length);
		value[length] = '\0';
		return 1;
	}
	return 0;
}

static int
is_core7_root(const char *device)
{
	unsigned char superblock[136];
	uint16_t magic;
	int fd;

	fd = open(device, O_RDONLY | O_CLOEXEC);
	if (fd < 0)
		return 0;
	if (pread(fd, superblock, sizeof(superblock), 1024) !=
	    (ssize_t)sizeof(superblock)) {
		(void)close(fd);
		return 0;
	}
	(void)close(fd);

	magic = (uint16_t)superblock[56] | ((uint16_t)superblock[57] << 8);
	return magic == 0xef53 && memcmp(superblock + 120, "CORE7_SYS", 9) == 0;
}

static int
find_root_device(const char *spec, char *device, size_t device_size)
{
	DIR *directory;
	struct dirent *entry;
	char candidate[PATH_MAX];
	size_t length;

	if (strncmp(spec, "/dev/", 5) == 0) {
		if (access(spec, R_OK) == 0) {
			(void)snprintf(device, device_size, "%s", spec);
			return 0;
		}
		return -1;
	}
	if (strncmp(spec, "LABEL=", 6) != 0 ||
	    strcmp(spec + 6, "CORE7_SYS") != 0)
		return -1;

	directory = opendir("/dev");
	if (directory == NULL)
		return -1;
	while ((entry = readdir(directory)) != NULL) {
		length = strlen(entry->d_name);
		/* The standard Core7 layout puts the root filesystem in partition 3.
		 * Checking the ext4 superblock and label prevents mounting an unrelated
		 * partition with the same number. */
		if (length == 0 || entry->d_name[length - 1] != '3')
			continue;
		if (snprintf(candidate, sizeof(candidate), "/dev/%s",
		    entry->d_name) >= (int)sizeof(candidate))
			continue;
		if (is_core7_root(candidate)) {
			(void)snprintf(device, device_size, "%s", candidate);
			(void)closedir(directory);
			return 0;
		}
	}
	(void)closedir(directory);
	return -1;
}

static int
pivot_to_root(void)
{
	char spec[PATH_MAX];
	char device[PATH_MAX];
	const char *mounts[] = { "/proc", "/sys", "/dev", "/run", "/tmp" };
	size_t i;

	if (!cmdline_value("core7.root=", spec, sizeof(spec)))
		return 0;
	if (find_root_device(spec, device, sizeof(device)) < 0) {
		fprintf(stderr, "keel: persistent root %s was not found\n", spec);
		return -1;
	}
	if (mkdir("/newroot", 0755) < 0 && errno != EEXIST) {
		perror("keel: /newroot");
		return -1;
	}
	if (mount(device, "/newroot", "ext4", 0, NULL) < 0) {
		perror("keel: mount persistent root");
		return -1;
	}
	for (i = 0; i < sizeof(mounts) / sizeof(mounts[0]); i++) {
		char target[PATH_MAX];

		(void)snprintf(target, sizeof(target), "/newroot%s", mounts[i]);
		(void)mkdir(target, 0755);
		if (mount(mounts[i], target, NULL, MS_MOVE, NULL) < 0 &&
		    errno != EINVAL && errno != ENOENT)
			perror(target);
	}
	if (chdir("/newroot") < 0 || chroot(".") < 0) {
		perror("keel: chroot persistent root");
		return -1;
	}
	(void)setenv("CORE7_PIVOTED", "1", 1);
	{
		char *argv[] = { "/init", NULL };
		execv(argv[0], argv);
	}
	perror("keel: /init after root pivot");
	return -1;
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
		perror("keel: installer");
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
		perror("keel: /etc/rc");
	else
		(void)wait_for(pid);
}

static pid_t
spawn_raw(const char *path, char *const argv[])
{
	pid_t pid;

	pid = fork();
	if (pid < 0)
		return -1;
	if (pid == 0) {
		(void)setsid();
		execv(path, argv);
		perror(path);
		_exit(127);
	}
	return pid;
}

static void
supervise_shell(void)
{
	char *argv[] = { "/bin/sh", "-l", NULL };
	pid_t pid;

	for (;;) {
		pid = spawn("/bin/sh", argv);
		if (pid < 0) {
			perror("keel: fork");
			sleep(1);
			continue;
		}
		(void)wait_for(pid);
		if (child_event)
			reap_children();
	}
}

static pid_t
spawn_getty(const char *tty, const char *baud, const char *term)
{
	char *argv[] = {
		"/bin/getty", "-L", (char *)baud, (char *)tty, (char *)term, NULL
	};

	return spawn_raw("/bin/getty", argv);
}

static void
supervise_getty(void)
{
	pid_t tty1_pid = -1;
	pid_t ttyS0_pid = -1;
	int has_tty1 = access("/dev/tty1", R_OK | W_OK) == 0;
	int has_ttyS0 = access("/dev/ttyS0", R_OK | W_OK) == 0;

	if (!has_tty1 && !has_ttyS0) {
		supervise_shell();
		return;
	}

	for (;;) {
		int status;
		pid_t exited;

		if (has_tty1 && tty1_pid <= 0)
			tty1_pid = spawn_getty("tty1", "38400", "linux");
		if (has_ttyS0 && ttyS0_pid <= 0)
			ttyS0_pid = spawn_getty("ttyS0", "115200", "vt100");

		exited = waitpid(-1, &status, 0);
		if (exited < 0) {
			if (errno == EINTR)
				continue;
			sleep(1);
			continue;
		}
		if (exited == tty1_pid)
			tty1_pid = -1;
		else if (exited == ttyS0_pid)
			ttyS0_pid = -1;
	}
}

int
main(void)
{
	struct sigaction sa;
	int pivoted;

	umask(022);
	memset(&sa, 0, sizeof(sa));
	sa.sa_handler = on_sigchld;
	sigemptyset(&sa.sa_mask);
	(void)sigaction(SIGCHLD, &sa, NULL);

	pivoted = getenv("CORE7_PIVOTED") != NULL;
	if (!pivoted) {
		setup_filesystems();
		load_boot_modules();
	}
	if (!pivoted && pivot_to_root() < 0 && cmdline_has("core7.root="))
		fprintf(stderr, "keel: continuing in installer/rescue environment\n");
	(void)sethostname("core7", 5);
	(void)setenv("PATH", "/bin:/sbin:/usr/bin:/usr/sbin", 1);
	(void)setenv("HOME", "/root", 1);
	(void)setenv("TERM", "vt100", 1);

	if (access("/bin/sh", X_OK) != 0) {
		fprintf(stderr, "keel: /bin/sh is unavailable; powering off\n");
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
	if (!cmdline_has("core7.autologin=1") &&
	    access("/bin/getty", X_OK) == 0)
		supervise_getty();
	else
		supervise_shell();
	return 0;
}
