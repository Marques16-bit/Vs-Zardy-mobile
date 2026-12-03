package mobile;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.math.FlxPoint;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;

/**
 * Botão de toque (voltar / pausa). Usa os atlas em assets/shared/images/mobile/.
 * Se o atlas não existir, desenha um botão simples por código (nunca quebra).
 *
 *  triggerOnPress = false: clica ao SOLTAR o dedo em cima do botão (menus).
 *  triggerOnPress = true : clica NA HORA em que o dedo encosta (pausa durante a música).
 *
 * A posição do dedo é lida em relação à câmera onde o botão é desenhado (zoom 1),
 * então o zoom da câmera do jogo não desloca a área de toque.
 */
class MobileButton extends FlxSprite
{
	static var all:Array<MobileButton> = [];

	public var onClick:Void->Void = null;
	public var idleAlpha:Float = 0.7;
	public var triggerOnPress:Bool = false;

	var animated:Bool = false;
	var prefix:String;
	var touchId:Int = -1;
	var pressedNow:Bool = false;
	var scaleBase:Float = 1;

	public function new(x:Float, y:Float, image:String, prefix:String, targetHeight:Float = 100)
	{
		super(x, y);
		this.prefix = prefix;
		scrollFactor.set();

		var path:String = Paths.image('mobile/' + image, 'shared');
		var xmlPath:String = Paths.file('images/mobile/' + image + '.xml', 'shared');
		var hasAtlas:Bool = false;
		try
		{
			hasAtlas = OpenFlAssets.exists(path, AssetType.IMAGE) && OpenFlAssets.exists(xmlPath);
		}
		catch (e:Dynamic) {}

		if (hasAtlas && prefix != null)
		{
			frames = FlxAtlasFrames.fromSparrow(path, xmlPath);
			animation.addByPrefix('idle', prefix + '0000', 24, false);
			animation.addByPrefix('press', prefix, 24, false);
			animation.play('idle');
			animated = true;
		}
		else
		{
			makeGraphic(120, 120, 0xAA202020);
		}

		antialiasing = true;
		setGraphicSize(0, Std.int(targetHeight));
		updateHitbox();
		scaleBase = scale.x;
		alpha = idleAlpha;
		all.push(this);
	}

	public static function isOverAny(x:Float, y:Float):Bool
	{
		for (b in all)
			if (b != null && b.exists && b.visible && b.alive && b.contains(x, y))
				return true;
		return false;
	}

	public function contains(px:Float, py:Float):Bool
	{
		// área de toque maior que o desenho (mais fácil de acertar com o dedo)
		var pad:Float = 26;
		return px >= x - pad && px <= x + width + pad && py >= y - pad && py <= y + height + pad;
	}

	function fire():Void
	{
		if (animated)
			animation.play('press', true);
		Haptics.menu();
		if (onClick != null)
			onClick();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		#if FLX_TOUCH
		pressedNow = false;
		var cam:FlxCamera = (cameras != null && cameras.length > 0) ? cameras[0] : TouchInput.refCamera();
		for (touch in FlxG.touches.list)
		{
			var p:FlxPoint = touch.getScreenPosition(cam);
			var over:Bool = visible && contains(p.x, p.y);
			p.put();

			if (triggerOnPress)
			{
				if (touch.pressed && over)
					pressedNow = true;
				if (touch.justPressed && over)
					fire();
				continue;
			}

			if (touch.justPressed && over)
				touchId = touch.touchPointID;

			if (touch.touchPointID == touchId)
			{
				if (touch.pressed && over)
					pressedNow = true;
				if (touch.justReleased)
				{
					touchId = -1;
					if (over)
						fire();
				}
			}
		}
		if (animated && animation.curAnim != null && animation.curAnim.name == 'press' && animation.curAnim.finished)
			animation.play('idle');
		#end
		scale.set(pressedNow ? 0.92 * scaleBase : scaleBase, pressedNow ? 0.92 * scaleBase : scaleBase);
	}

	override function destroy()
	{
		all.remove(this);
		super.destroy();
	}
}
