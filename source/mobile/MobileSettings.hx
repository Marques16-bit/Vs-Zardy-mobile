package mobile;

import flixel.FlxG;

/**
 * Configurações do port mobile. Tudo fica salvo em FlxG.save.data.
 * Para adicionar uma opção nova: crie o campo aqui + uma classe em MobileOptions.hx.
 */
class MobileSettings
{
	public static final controlModes:Array<String> = ['Classic', 'Modern'];

	public static function init():Void
	{
		if (FlxG.save.data.mobileControlMode == null || controlModes.indexOf(FlxG.save.data.mobileControlMode) == -1)
			FlxG.save.data.mobileControlMode = 'Classic';
		if (FlxG.save.data.mobileHitboxAlpha == null)
			FlxG.save.data.mobileHitboxAlpha = 0.6;
		if (FlxG.save.data.mobilePauseAlpha == null)
			FlxG.save.data.mobilePauseAlpha = 0.7;
		if (FlxG.save.data.mobileVibration == null)
			FlxG.save.data.mobileVibration = true;

		// Opções de desktop que não funcionam no celular
		FlxG.save.data.cacheImages = false;
		FlxG.save.data.fps = false;
	}

	public static var controlMode(get, set):String;

	static function get_controlMode():String
		return FlxG.save.data.mobileControlMode == null ? 'Classic' : FlxG.save.data.mobileControlMode;

	static function set_controlMode(v:String):String
	{
		FlxG.save.data.mobileControlMode = v;
		return v;
	}

	public static var isModern(get, never):Bool;

	static function get_isModern():Bool
		return controlMode == 'Modern';

	public static var hitboxAlpha(get, set):Float;

	static function get_hitboxAlpha():Float
		return FlxG.save.data.mobileHitboxAlpha == null ? 0.6 : FlxG.save.data.mobileHitboxAlpha;

	static function set_hitboxAlpha(v:Float):Float
	{
		FlxG.save.data.mobileHitboxAlpha = v;
		return v;
	}

	public static var pauseAlpha(get, set):Float;

	static function get_pauseAlpha():Float
		return FlxG.save.data.mobilePauseAlpha == null ? 0.7 : FlxG.save.data.mobilePauseAlpha;

	static function set_pauseAlpha(v:Float):Float
	{
		FlxG.save.data.mobilePauseAlpha = v;
		return v;
	}

	public static var vibration(get, set):Bool;

	static function get_vibration():Bool
		return FlxG.save.data.mobileVibration == null ? true : FlxG.save.data.mobileVibration;

	static function set_vibration(v:Bool):Bool
	{
		FlxG.save.data.mobileVibration = v;
		return v;
	}
}
