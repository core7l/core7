#include <signal.h>

const char *sys_signame[NSIG] = {
	[0] = "0",
	[1] = "HUP", [2] = "INT", [3] = "QUIT", [4] = "ILL",
	[5] = "TRAP", [6] = "ABRT", [7] = "BUS", [8] = "FPE",
	[9] = "KILL", [10] = "USR1", [11] = "SEGV", [12] = "USR2",
	[13] = "PIPE", [14] = "ALRM", [15] = "TERM", [16] = "STKFLT",
	[17] = "CHLD", [18] = "CONT", [19] = "STOP", [20] = "TSTP",
	[21] = "TTIN", [22] = "TTOU", [23] = "URG", [24] = "XCPU",
	[25] = "XFSZ", [26] = "VTALRM", [27] = "PROF", [28] = "WINCH",
	[29] = "IO", [30] = "PWR", [31] = "SYS", [32] = "CANCEL",
	[33] = "SETXID", [34] = "RTMIN", [35] = "RTMIN+1",
	[36] = "RTMIN+2", [37] = "RTMIN+3", [38] = "RTMIN+4",
	[39] = "RTMIN+5", [40] = "RTMIN+6", [41] = "RTMIN+7",
	[42] = "RTMIN+8", [43] = "RTMIN+9", [44] = "RTMIN+10",
	[45] = "RTMIN+11", [46] = "RTMIN+12", [47] = "RTMIN+13",
	[48] = "RTMIN+14", [49] = "RTMIN+15", [50] = "RTMIN+16",
	[51] = "RTMIN+17", [52] = "RTMIN+18", [53] = "RTMIN+19",
	[54] = "RTMIN+20", [55] = "RTMIN+21", [56] = "RTMIN+22",
	[57] = "RTMIN+23", [58] = "RTMIN+24", [59] = "RTMIN+25",
	[60] = "RTMIN+26", [61] = "RTMIN+27", [62] = "RTMIN+28",
	[63] = "RTMIN+29", [64] = "RTMAX"
};

const char *sys_siglist[NSIG] = {
	[0] = "Signal 0",
	[1] = "Hangup", [2] = "Interrupt", [3] = "Quit",
	[4] = "Illegal instruction", [5] = "Trace/breakpoint trap",
	[6] = "Aborted", [7] = "Bus error", [8] = "Floating point exception",
	[9] = "Killed", [10] = "User defined signal 1",
	[11] = "Segmentation fault", [12] = "User defined signal 2",
	[13] = "Broken pipe", [14] = "Alarm clock", [15] = "Terminated",
	[16] = "Stack fault", [17] = "Child exited", [18] = "Continued",
	[19] = "Stopped (signal)", [20] = "Stopped",
	[21] = "Stopped (tty input)", [22] = "Stopped (tty output)",
	[23] = "Urgent I/O condition",
	[24] = "CPU time limit exceeded", [25] = "File size limit exceeded",
	[26] = "Virtual timer expired", [27] = "Profiling timer expired",
	[28] = "Window changed", [29] = "I/O possible", [30] = "Power failure",
	[31] = "Bad system call"
};
