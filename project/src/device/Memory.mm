#import "IOSToolsInternal.h"

#include <mach/mach.h>
#include <os/proc.h>

double iostools_memory_available(void)
{
	if (@available(iOS 13.0, tvOS 13.0, *))
		return (double)os_proc_available_memory();
	return -1;
}

double iostools_memory_footprint(void)
{
	task_vm_info_data_t info;
	mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
	if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) != KERN_SUCCESS)
		return -1;
	return (double)info.phys_footprint;
}

double iostools_memory_resident(void)
{
	mach_task_basic_info_data_t info;
	mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
	if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info, &count) != KERN_SUCCESS)
		return -1;
	return (double)info.resident_size;
}

double iostools_memory_peak_resident(void)
{
	mach_task_basic_info_data_t info;
	mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
	if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info, &count) != KERN_SUCCESS)
		return -1;
	return (double)info.resident_size_max;
}
