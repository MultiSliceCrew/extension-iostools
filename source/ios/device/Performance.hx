package ios.device;

#if ios
import ios.internal.Native;

/**
 * How much CPU the game uses on the device.
 */
class Performance
{
	/**
	 * CPU used by the game, added across cores, so 250 means two and a half cores are busy.
	 */
	public static var cpuUsageTotal(get, never):Float;

	/**
	 * Share of the whole processor the game uses, 0 to 100.
	 */
	public static var cpuUsage(get, never):Float;

	public static var threadCount(get, never):Int;

	static function get_cpuUsageTotal():Float
		return Native.performanceCpuUsage();

	static function get_cpuUsage():Float
	{
		final total:Float = Native.performanceCpuUsage();
		if (total < 0)
			return -1;
		final cores:Int = Native.deviceActiveProcessorCount();
		return cores <= 0 ? total : Math.min(100, total / cores);
	}

	static function get_threadCount():Int
		return Native.performanceThreadCount();
}
#end
