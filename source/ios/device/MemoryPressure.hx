package ios.device;

enum abstract MemoryPressure(Int) from Int to Int
{
	var UNKNOWN = -1;
	var NORMAL = 0;
	var ELEVATED = 1;
	var HIGH = 2;
	var CRITICAL = 3;

	public function toString():String
	{
		return switch (this)
		{
			case NORMAL: "normal";
			case ELEVATED: "elevated";
			case HIGH: "high";
			case CRITICAL: "critical";
			default: "unknown";
		}
	}
}
