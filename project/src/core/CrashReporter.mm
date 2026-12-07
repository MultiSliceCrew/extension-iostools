#import "IOSToolsInternal.h"

#include <execinfo.h>
#include <fcntl.h>
#include <signal.h>
#include <string.h>
#include <unistd.h>

static char iostools_crash_file[2048] = {0};
static char iostools_crash_context[1024] = {0};
static BOOL iostools_crash_installed = NO;
static NSUncaughtExceptionHandler *iostools_previous_exception_handler = NULL;
static struct sigaction iostools_previous_actions[32];
static const int iostools_crash_signals[] = {SIGABRT, SIGBUS, SIGFPE, SIGILL, SIGSEGV, SIGTRAP, SIGSYS};
static const int iostools_crash_signal_count = sizeof(iostools_crash_signals) / sizeof(int);

static NSString *iostools_crash_directory(void)
{
	NSString *documents = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
	return [documents stringByAppendingPathComponent:@"crashes"];
}

static void iostools_crash_write(int fd, const char *text)
{
	if (text == NULL)
		return;
	size_t length = strlen(text);
	while (length > 0)
	{
		ssize_t written = write(fd, text, length);
		if (written <= 0)
			return;
		text += written;
		length -= (size_t)written;
	}
}

static const char *iostools_signal_name(int signal)
{
	switch (signal)
	{
		case SIGABRT: return "SIGABRT";
		case SIGBUS: return "SIGBUS";
		case SIGFPE: return "SIGFPE";
		case SIGILL: return "SIGILL";
		case SIGSEGV: return "SIGSEGV";
		case SIGTRAP: return "SIGTRAP";
		case SIGSYS: return "SIGSYS";
		default: return "SIGNAL";
	}
}

static void iostools_crash_signal_handler(int signal, siginfo_t *info, void *context)
{
	int fd = open(iostools_crash_file, O_WRONLY | O_CREAT | O_TRUNC, 0644);
	if (fd >= 0)
	{
		iostools_crash_write(fd, "Native crash: ");
		iostools_crash_write(fd, iostools_signal_name(signal));
		iostools_crash_write(fd, "\n");
		if (iostools_crash_context[0] != 0)
		{
			iostools_crash_write(fd, "Context: ");
			iostools_crash_write(fd, iostools_crash_context);
			iostools_crash_write(fd, "\n");
		}
		iostools_crash_write(fd, "\nBacktrace:\n");
		void *frames[128];
		int count = backtrace(frames, 128);
		backtrace_symbols_fd(frames, count, fd);
		close(fd);
	}

	for (int i = 0; i < iostools_crash_signal_count; i++)
	{
		int current = iostools_crash_signals[i];
		sigaction(current, &iostools_previous_actions[current], NULL);
	}
	raise(signal);
}

static void iostools_crash_exception_handler(NSException *exception)
{
	NSMutableString *text = [NSMutableString string];
	[text appendFormat:@"Objective-C exception: %@\nReason: %@\n", exception.name, exception.reason ?: @""];
	if (iostools_crash_context[0] != 0)
		[text appendFormat:@"Context: %s\n", iostools_crash_context];
	[text appendString:@"\nBacktrace:\n"];
	for (NSString *line in exception.callStackSymbols)
		[text appendFormat:@"%@\n", line];
	[text writeToFile:[NSString stringWithUTF8String:iostools_crash_file] atomically:NO encoding:NSUTF8StringEncoding error:nil];

	for (int i = 0; i < iostools_crash_signal_count; i++)
	{
		int current = iostools_crash_signals[i];
		sigaction(current, &iostools_previous_actions[current], NULL);
	}

	if (iostools_previous_exception_handler != NULL)
		iostools_previous_exception_handler(exception);
}

bool iostools_crash_install(void)
{
	if (iostools_crash_installed)
		return true;

	@autoreleasepool
	{
		NSString *directory = iostools_crash_directory();
		[[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:nil];
		NSString *path = [directory stringByAppendingPathComponent:@"pending-crash.log"];
		strlcpy(iostools_crash_file, [path fileSystemRepresentation], sizeof(iostools_crash_file));
	}

	iostools_previous_exception_handler = NSGetUncaughtExceptionHandler();
	NSSetUncaughtExceptionHandler(&iostools_crash_exception_handler);

	for (int i = 0; i < iostools_crash_signal_count; i++)
	{
		int current = iostools_crash_signals[i];
		struct sigaction action;
		memset(&action, 0, sizeof(action));
		action.sa_sigaction = iostools_crash_signal_handler;
		action.sa_flags = SA_SIGINFO | SA_ONSTACK;
		sigemptyset(&action.sa_mask);
		sigaction(current, &action, &iostools_previous_actions[current]);
	}

	iostools_crash_installed = true;
	return true;
}

bool iostools_crash_installed_state(void)
{
	return iostools_crash_installed;
}

void iostools_crash_set_context(const char *context)
{
	if (context == NULL)
	{
		iostools_crash_context[0] = 0;
		return;
	}
	strlcpy(iostools_crash_context, context, sizeof(iostools_crash_context));
}

char *iostools_crash_pending(void)
{
	@autoreleasepool
	{
		NSString *path = [iostools_crash_directory() stringByAppendingPathComponent:@"pending-crash.log"];
		NSString *text = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
		if (text == nil)
		{
			NSData *data = [NSData dataWithContentsOfFile:path];
			if (data != nil)
				text = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
		}
		return text == nil ? NULL : iostools_copy(text);
	}
}

char *iostools_crash_archive(void)
{
	@autoreleasepool
	{
		NSString *directory = iostools_crash_directory();
		NSString *path = [directory stringByAppendingPathComponent:@"pending-crash.log"];
		NSFileManager *manager = [NSFileManager defaultManager];
		if (![manager fileExistsAtPath:path])
			return NULL;
		NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
		formatter.dateFormat = @"yyyy-MM-dd-HH-mm-ss";
		NSString *target = [directory stringByAppendingPathComponent:[NSString stringWithFormat:@"crash-%@.log", [formatter stringFromDate:[NSDate date]]]];
		[manager removeItemAtPath:target error:nil];
		if (![manager moveItemAtPath:path toPath:target error:nil])
			return NULL;
		return iostools_copy(target);
	}
}

char *iostools_crash_directory_path(void)
{
	@autoreleasepool
	{
		return iostools_copy(iostools_crash_directory());
	}
}

void iostools_crash_test(int kind)
{
	if (kind == 1)
		[NSException raise:@"IOSToolsTest" format:@"Test exception from CrashReporter"];
	else
		raise(SIGTRAP);
}
