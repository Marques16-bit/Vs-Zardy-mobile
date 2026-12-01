package mobile;

import haxe.Timer;

/** Vibração simples via lime. Nunca derruba o jogo se o aparelho não suportar. */
class Haptics
{
	static var last:Float = 0;

	public static inline function note():Void
		vibrate(12);

	public static inline function menu():Void
		vibrate(8);

	public static function vibrate(ms:Int):Void
	{
		#if mobile
		if (!MobileSettings.vibration)
			return;
		var now:Float = Timer.stamp();
		if (now - last < 0.035)
			return;
		last = now;
		try
		{
			lime.ui.Haptic.vibrate(0, ms);
		}
		catch (e:Dynamic) {}
		#end
	}
}
