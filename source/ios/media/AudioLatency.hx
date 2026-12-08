package ios.media;

#if ios
import haxe.Json;
import ios.events.Callback;
import ios.events.Signal;
import ios.internal.Native;
import ios.internal.Util;

typedef LatencyInfo =
{
	var route:String;
	var routeName:String;
	var bluetooth:Bool;
	var wired:Bool;
	var speaker:Bool;
	var usb:Bool;
	var airplay:Bool;
	var sampleRate:Float;
	var outputLatencyMs:Float;
	var inputLatencyMs:Float;
	var bufferMs:Float;
	var estimatedMs:Float;
	var outputChannels:Int;
}

/**
 * How late sound reaches the player's ears on the current output, from AVAudioSession.
 * Rhythm games can use `estimatedMs` as a starting audio offset and redo it when `onRouteChange` fires,
 * like when Bluetooth headphones connect.
 */
class AudioLatency
{
	public static var info(get, never):Null<LatencyInfo>;

	/**
	 * Output latency plus the audio buffer, in milliseconds.
	 */
	public static var estimatedMs(get, never):Float;

	public static var route(get, never):String;

	public static var bluetooth(get, never):Bool;

	public static var onRouteChange(default, null):Signal<LatencyInfo> = new Signal<LatencyInfo>();

	static var watching:Bool = false;

	public static function startWatching():Void
	{
		if (watching)
			return;
		watching = true;
		Callback.init();
		Callback.addListener(function(event:String, data:Dynamic):Void
		{
			if (event != "audio_route")
				return;
			final current:Null<LatencyInfo> = info;
			if (current != null)
				onRouteChange.dispatch(current);
		});
		Native.audioStartMonitoring();
	}

	/**
	 * Asks for a smaller or larger audio buffer. Smaller lowers latency but costs more battery.
	 */
	public static function setPreferredBuffer(milliseconds:Float):Bool
		return Native.audioSetPreferredBuffer(milliseconds / 1000);

	public static function setPreferredSampleRate(rate:Float):Bool
		return Native.audioSetPreferredSampleRate(rate);

	public static function describe():String
	{
		final data:Null<LatencyInfo> = info;
		if (data == null)
			return "unknown";
		final name:String = data.routeName.length > 0 ? ' (${data.routeName})' : '';
		return '${data.route}$name ~${Math.round(data.estimatedMs)} ms';
	}

	static function get_info():Null<LatencyInfo>
	{
		final raw:String = Util.str(Native.audioLatencyInfo());
		return try Json.parse(raw) catch (e:Dynamic) null;
	}

	static function get_estimatedMs():Float
	{
		final data:Null<LatencyInfo> = info;
		return data != null ? data.estimatedMs : 0;
	}

	static function get_route():String
	{
		final data:Null<LatencyInfo> = info;
		return data != null ? data.route : "unknown";
	}

	static function get_bluetooth():Bool
	{
		final data:Null<LatencyInfo> = info;
		return data != null && data.bluetooth;
	}
}
#end
