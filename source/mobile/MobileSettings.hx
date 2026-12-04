package mobile;

import flixel.FlxG;
import flixel.util.FlxSave;

/**
 * Configurações do port mobile.
 *
 * Ficam num save PRÓPRIO (vszardy_mobile), separado do save do Kade, e são gravadas na hora
 * em que mudam. Assim nada do Kade (reset de opções, novo bind do save, crash) mexe nelas.
 * O modo de controle só muda por duas ações do jogador: tocar em "Control Mode" no Options
 * ou escolher "Controls" no menu de pausa.
 */
class MobileSettings
{
	public static final controlModes:Array<String> = ['Classic', 'Modern'];

	static var store:FlxSave = null;

	static function open():Void
	{
		if (store != null)
			return;
		store = new FlxSave();
		store.bind('vszardy_mobile', 'vszardy');
	}

	static function save():Void
	{
		try
		{
			store.flush();
		}
		catch (e:Dynamic) {}
	}

	public static function init():Void
	{
		open();
		if (store.data.controlMode == null || controlModes.indexOf(store.data.controlMode) == -1)
			store.data.controlMode = 'Classic';
		if (store.data.hitboxAlpha == null)
			store.data.hitboxAlpha = 0.6;
		if (store.data.pauseAlpha == null)
			store.data.pauseAlpha = 0.7;
		if (store.data.vibration == null)
			store.data.vibration = true;
		if (store.data.useAstc == null)
			store.data.useAstc = true;
		save();

		// Opções de desktop que não funcionam no celular
		FlxG.save.data.cacheImages = false;
		FlxG.save.data.fps = false;
	}

	public static var controlMode(get, set):String;

	static function get_controlMode():String
	{
		open();
		var v:String = store.data.controlMode;
		return (v == null || controlModes.indexOf(v) == -1) ? 'Classic' : v;
	}

	static function set_controlMode(v:String):String
	{
		open();
		store.data.controlMode = v;
		save();
		return v;
	}

	public static var isModern(get, never):Bool;

	static function get_isModern():Bool
		return controlMode == 'Modern';

	public static var hitboxAlpha(get, set):Float;

	static function get_hitboxAlpha():Float
	{
		open();
		return store.data.hitboxAlpha == null ? 0.6 : store.data.hitboxAlpha;
	}

	static function set_hitboxAlpha(v:Float):Float
	{
		open();
		store.data.hitboxAlpha = v;
		save();
		return v;
	}

	public static var pauseAlpha(get, set):Float;

	static function get_pauseAlpha():Float
	{
		open();
		return store.data.pauseAlpha == null ? 0.7 : store.data.pauseAlpha;
	}

	static function set_pauseAlpha(v:Float):Float
	{
		open();
		store.data.pauseAlpha = v;
		save();
		return v;
	}

	public static var vibration(get, set):Bool;

	static function get_vibration():Bool
	{
		open();
		return store.data.vibration == null ? true : store.data.vibration;
	}

	static function set_vibration(v:Bool):Bool
	{
		open();
		store.data.vibration = v;
		save();
		return v;
	}

	/** Usar texturas ASTC (se o APK tiver). Desligar volta para os PNG, quando eles estão no APK. */
	public static var useAstc(get, set):Bool;

	static function get_useAstc():Bool
	{
		open();
		return store.data.useAstc == null ? true : store.data.useAstc;
	}

	static function set_useAstc(v:Bool):Bool
	{
		open();
		store.data.useAstc = v;
		save();
		return v;
	}
}
