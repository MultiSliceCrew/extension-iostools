package ios.net;

#if ios
import haxe.Json;
import ios.internal.Native;
import ios.internal.Util;

typedef LocalAddress =
{
	var address:String;
	var iface:String;
	var ipv6:Bool;
	var linkLocal:Bool;
	var wifi:Bool;
	var hotspot:Bool;
	var cellular:Bool;
}

/**
 * Local network details for LAN play: the device's address on Wi-Fi, the broadcast address and every interface.
 *
 * iOS 14 and newer ask the player before an app may talk to devices on the local network. `requestAccess`
 * sends a tiny packet to the local network so that prompt shows at a good moment, like opening the online menu.
 * The app needs `NSLocalNetworkUsageDescription` in its Info.plist for the prompt, and UDP broadcast discovery
 * also needs Apple's multicast networking entitlement.
 */
class LocalNetwork
{
	/**
	 * The IPv4 address on Wi-Fi, or empty when not on a local network.
	 */
	public static var address(get, never):String;

	public static var broadcastAddress(get, never):String;

	/**
	 * Whether the Info.plist explains local network use, which iOS needs to show the permission prompt.
	 */
	public static var hasUsageDescription(get, never):Bool;

	public static var requested(default, null):Bool = false;

	public static function addresses():Array<LocalAddress>
	{
		final raw:String = Util.str(Native.localAddresses());
		final list:Array<Dynamic> = try Json.parse(raw) catch (e:Dynamic) [];
		return [
			for (item in list)
				{
					address: Util.field(item, "address", ""),
					iface: Util.field(item, "iface", ""),
					ipv6: Util.field(item, "ipv6", false),
					linkLocal: Util.field(item, "linkLocal", false),
					wifi: Util.field(item, "wifi", false),
					hotspot: Util.field(item, "hotspot", false),
					cellular: Util.field(item, "cellular", false)
				}
		];
	}

	/**
	 * Makes iOS show the local network prompt now, if it has not been answered yet. Returns false when the device
	 * is not on a local network. iOS gives no way to read the answer.
	 */
	public static function requestAccess(port:Int = 9):Bool
	{
		final sent:Bool = Native.localNetworkRequest(port);
		if (sent)
			requested = true;
		return sent;
	}

	/**
	 * Whether this device is sharing its connection, so others may join a game hosted here.
	 */
	public static function isHotspot():Bool
	{
		for (entry in addresses())
			if (entry.hotspot && !entry.ipv6)
				return true;
		return false;
	}

	public static function describe():String
	{
		final local:String = address;
		if (local.length == 0)
			return isHotspot() ? "sharing a hotspot" : "not on a local network";
		return 'Wi-Fi $local, broadcast $broadcastAddress';
	}

	static function get_address():String
		return Util.str(Native.localAddress());

	static function get_broadcastAddress():String
		return Util.str(Native.localBroadcast());

	static function get_hasUsageDescription():Bool
		return Native.localHasUsageDescription();
}
#end
