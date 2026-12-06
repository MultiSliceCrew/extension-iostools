package ios.device;

#if ios
import ios.events.Callback;
import ios.events.Signal;
import ios.events.Signal0;
import ios.internal.Native;

class Memory
{
	public static var available(get, never):Float;
	public static var footprint(get, never):Float;
	public static var resident(get, never):Float;
	public static var peakResident(get, never):Float;
	public static var limit(get, never):Float;
	public static var usage(get, never):Float;
	public static var pressure(get, never):MemoryPressure;
	public static var warnings(default, null):Int = 0;
	public static var lastWarningFootprint(default, null):Float = 0;

	public static var onWarning(default, null):Signal0 = new Signal0();
	public static var onPressureChange(default, null):Signal<MemoryPressure> = new Signal<MemoryPressure>();

	static var listening:Bool = false;
	static var lastPressure:MemoryPressure = UNKNOWN;

	public static function startMonitoring():Void
	{
		if (listening)
			return;
		listening = true;
		Callback.addListener(function(event:String, data:Dynamic):Void
		{
			if (event != "memory_warning")
				return;
			warnings++;
			lastWarningFootprint = footprint;
			onWarning.dispatch();
			check();
		});
		Native.deviceStartMonitoring();
	}

	public static function check():MemoryPressure
	{
		var current:MemoryPressure = pressure;
		if (current != lastPressure)
		{
			lastPressure = current;
			onPressureChange.dispatch(current);
		}
		return current;
	}

	public static function canAllocate(bytes:Float, keepFree:Float = 64 * 1024 * 1024):Bool
	{
		var free:Float = available;
		if (free < 0)
			return true;
		return free - bytes >= keepFree;
	}

	public static function report():String
	{
		return 'memory: footprint ${mb(footprint)}MB of ${mb(limit)}MB, available ${mb(available)}MB, ${Math.round(usage * 100)}% (${pressure.toString()}), resident ${mb(resident)}MB peak ${mb(peakResident)}MB, $warnings warnings';
	}

	static inline function mb(value:Float):Float
		return value < 0 ? -1 : Math.round(value / 104857.6) / 10;

	static function get_available():Float
		return Native.memoryAvailable();

	static function get_footprint():Float
		return Native.memoryFootprint();

	static function get_resident():Float
		return Native.memoryResident();

	static function get_peakResident():Float
		return Native.memoryPeakResident();

	static function get_limit():Float
	{
		var free:Float = available;
		var used:Float = footprint;
		if (free < 0 || used < 0)
			return -1;
		return free + used;
	}

	static function get_usage():Float
	{
		var total:Float = limit;
		return total > 0 ? footprint / total : 0;
	}

	static function get_pressure():MemoryPressure
	{
		var total:Float = limit;
		if (total <= 0)
			return UNKNOWN;
		var used:Float = usage;
		if (used >= 0.9)
			return CRITICAL;
		if (used >= 0.75)
			return HIGH;
		if (used >= 0.6)
			return ELEVATED;
		return NORMAL;
	}
}
#end
