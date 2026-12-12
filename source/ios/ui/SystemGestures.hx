package ios.ui;

#if ios
import ios.internal.Native;

/**
 * Controls the home indicator and the system swipes from the screen edges.
 * `DEFERRED` makes a swipe from the bottom or top edge need a second swipe to leave the game or open Control Center,
 * which stops rhythm games from being closed by accident.
 */
class SystemGestures
{
	public static var mode(get, set):GestureMode;

	public static var hasHomeIndicator(get, never):Bool;

	public static var homeIndicatorHidden(get, never):Bool;

	static var saved:Array<GestureMode> = [];

	/**
	 * Applies `value` and remembers the previous mode for `pop()`.
	 */
	public static function push(value:GestureMode):Void
	{
		saved.push(mode);
		mode = value;
	}

	public static function pop():Void
	{
		mode = saved.length > 0 ? saved.pop() : SHOWN;
	}

	public static inline function defer():Void
		mode = DEFERRED;

	public static inline function hideHomeIndicator():Void
		mode = HIDDEN;

	public static inline function reset():Void
		mode = SHOWN;

	static function get_mode():GestureMode
	{
		final value:Int = Native.gesturesMode();
		return value < 0 ? SHOWN : value;
	}

	static function set_mode(value:GestureMode):GestureMode
	{
		Native.gesturesSetMode(value);
		return value;
	}

	static function get_hasHomeIndicator():Bool
		return Native.gesturesHasHomeIndicator();

	static function get_homeIndicatorHidden():Bool
		return Native.gesturesHomeIndicatorHidden();
}
#end
