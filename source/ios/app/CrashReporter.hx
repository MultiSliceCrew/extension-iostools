package ios.app;

#if ios
import ios.internal.Native;
import ios.internal.Util;

class CrashReporter
{
	public static var installed(get, never):Bool;
	public static var directory(get, never):String;

	public static function install():Bool
		return Native.crashInstall();

	public static function setContext(context:Null<String>):Void
		Native.crashSetContext(Util.safe(context));

	public static function pending():Null<String>
	{
		var text:String = Util.str(Native.crashPending());
		return text.length == 0 ? null : text;
	}

	public static function archive():Null<String>
	{
		var path:String = Util.str(Native.crashArchive());
		return path.length == 0 ? null : path;
	}

	public static function collect():Null<{text:String, path:Null<String>}>
	{
		var text:Null<String> = pending();
		if (text == null)
			return null;
		return {text: text, path: archive()};
	}

	public static function test(objectiveC:Bool = false):Void
		Native.crashTest(objectiveC ? 1 : 0);

	static function get_installed():Bool
		return Native.crashInstalled();

	static function get_directory():String
		return Util.str(Native.crashDirectory());
}
#end
