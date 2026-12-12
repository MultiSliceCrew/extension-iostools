#import "IOSToolsInternal.h"
#include <mach/mach.h>

extern "C" bool SDL_SetHint(const char *name, const char *value);

static int iostools_gestures_current_mode = -1;

static void iostools_gestures_refresh(void)
{
	iostools_main(^{
		UIViewController *controller = iostools_key_window().rootViewController;
		if (controller == nil)
			return;
		if (@available(iOS 11.0, *))
		{
			[controller setNeedsUpdateOfHomeIndicatorAutoHidden];
			[controller setNeedsUpdateOfScreenEdgesDeferringSystemGestures];
		}
	});
}

void iostools_gestures_set_mode(int mode)
{
	if (mode < 0 || mode > 2)
		mode = 0;
	iostools_gestures_current_mode = mode;
	const char *value = mode == 1 ? "1" : (mode == 2 ? "2" : "0");
	SDL_SetHint("SDL_IOS_HIDE_HOME_INDICATOR", value);
	iostools_gestures_refresh();
}

int iostools_gestures_mode(void)
{
	return iostools_gestures_current_mode;
}

bool iostools_gestures_has_home_indicator(void)
{
	__block bool result = false;
	void (^check)(void) = ^{
		UIWindow *window = iostools_key_window();
		if (window != nil)
			result = window.safeAreaInsets.bottom > 0;
	};
	if ([NSThread isMainThread])
		check();
	else
		dispatch_sync(dispatch_get_main_queue(), check);
	return result;
}

bool iostools_gestures_home_indicator_hidden(void)
{
	__block bool result = false;
	void (^check)(void) = ^{
		UIViewController *controller = iostools_key_window().rootViewController;
		if (controller != nil)
			result = controller.prefersHomeIndicatorAutoHidden;
	};
	if ([NSThread isMainThread])
		check();
	else
		dispatch_sync(dispatch_get_main_queue(), check);
	return result;
}

double iostools_performance_cpu_usage(void)
{
	thread_array_t threads = NULL;
	mach_msg_type_number_t count = 0;
	if (task_threads(mach_task_self(), &threads, &count) != KERN_SUCCESS)
		return -1;
	double total = 0;
	for (mach_msg_type_number_t i = 0; i < count; i++)
	{
		thread_basic_info_data_t info;
		mach_msg_type_number_t infoCount = THREAD_BASIC_INFO_COUNT;
		if (thread_info(threads[i], THREAD_BASIC_INFO, (thread_info_t)&info, &infoCount) == KERN_SUCCESS && (info.flags & TH_FLAGS_IDLE) == 0)
			total += (double)info.cpu_usage / (double)TH_USAGE_SCALE * 100.0;
		mach_port_deallocate(mach_task_self(), threads[i]);
	}
	vm_deallocate(mach_task_self(), (vm_address_t)threads, count * sizeof(thread_t));
	return total;
}

int iostools_performance_thread_count(void)
{
	thread_array_t threads = NULL;
	mach_msg_type_number_t count = 0;
	if (task_threads(mach_task_self(), &threads, &count) != KERN_SUCCESS)
		return -1;
	for (mach_msg_type_number_t i = 0; i < count; i++)
		mach_port_deallocate(mach_task_self(), threads[i]);
	vm_deallocate(mach_task_self(), (vm_address_t)threads, count * sizeof(thread_t));
	return (int)count;
}
