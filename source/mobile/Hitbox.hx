package mobile;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;

/**
 * Hitbox feita 100% por código (nenhum asset externo).
 *
 *  Classic: 4 faixas coloridas na tela inteira (esquerda, baixo, cima, direita).
 *  Modern : 4 zonas invisíveis alinhadas com as setas do jogador (estilo FNF oficial).
 *
 * Em vez de mexer no sistema de notas do Kade, a Hitbox gera teclas sintéticas
 * (setas). O PlayState enxerga como se fosse teclado: acertos, segurar notas,
 * animações das setas e replays funcionam sem nenhuma alteração.
 */
class Hitbox extends FlxTypedGroup<FlxSprite>
{
	static final laneKeys:Array<Int> = [TouchInput.K_LEFT, TouchInput.K_DOWN, TouchInput.K_UP, TouchInput.K_RIGHT];
	static final laneColors:Array<Int> = [0xC24B99, 0x00FFFF, 0x12FA05, 0xF9393F]; // roxo, ciano, verde, vermelho

	public var enabled:Bool = true;
	public var modern(default, null):Bool;

	/** Limites X entre as 4 faixas (3 valores, em coordenadas do jogo). */
	var bounds:Array<Float> = [320, 640, 960];

	var lanes:Array<FlxSprite> = [];
	var down:Array<Bool> = [false, false, false, false];
	var baseAlpha:Float;

	public function new(modern:Bool)
	{
		super();
		this.modern = modern;
		baseAlpha = MobileSettings.hitboxAlpha;
		if (!modern)
			buildClassicVisuals();
	}

	function buildClassicVisuals():Void
	{
		var w:Int = Std.int(FlxG.width / 4);
		var h:Int = FlxG.height;
		for (i in 0...4)
		{
			var lane:FlxSprite = new FlxSprite(i * w, 0);
			lane.loadGraphic(makeLane(w, h, laneColors[i]));
			lane.scrollFactor.set();
			lane.alpha = idleAlpha();
			lanes.push(lane);
			add(lane);
		}
	}

	/** Desenha uma faixa com fundo translúcido e borda sólida, pixel a pixel via BitmapData. */
	static function makeLane(w:Int, h:Int, rgb:Int):BitmapData
	{
		var bd:BitmapData = new BitmapData(w, h, true, 0x00000000);
		var fill:Int = (0x50 << 24) | rgb;
		var edge:Int = (0xFF << 24) | rgb;
		var t:Int = 6;
		bd.fillRect(new Rectangle(0, 0, w, h), fill);
		bd.fillRect(new Rectangle(0, 0, w, t), edge);
		bd.fillRect(new Rectangle(0, h - t, w, t), edge);
		bd.fillRect(new Rectangle(0, 0, t, h), edge);
		bd.fillRect(new Rectangle(w - t, 0, t, h), edge);
		return bd;
	}

	inline function idleAlpha():Float
		return baseAlpha * 0.35;

	inline function pressedAlpha():Float
		return Math.min(1, baseAlpha * 1.3);

	/** Modern: define onde ficam as divisas usando o centro X das 4 setas do jogador. */
	public function setCenters(c:Array<Float>):Void
	{
		if (c == null || c.length < 4)
			return;
		bounds = [(c[0] + c[1]) / 2, (c[1] + c[2]) / 2, (c[2] + c[3]) / 2];
	}

	public function laneAt(x:Float):Int
	{
		if (modern)
		{
			if (x < bounds[0])
				return 0;
			if (x < bounds[1])
				return 1;
			if (x < bounds[2])
				return 2;
			return 3;
		}
		// Classic: divide o espaço total da tela em 4 partes iguais
		var q:Float = FlxG.width / 4;
		if (x < q)
			return 0;
		if (x < q * 2)
			return 1;
		if (x < q * 3)
			return 2;
		return 3;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		var now:Array<Bool> = [false, false, false, false];
		#if FLX_TOUCH
		if (enabled)
		{
			for (touch in FlxG.touches.list)
			{
				if (!touch.pressed)
					continue;
				if (MobileButton.isOverAny(touch.screenX, touch.screenY))
					continue;
				now[laneAt(touch.screenX)] = true;
			}
		}
		#end

		for (i in 0...4)
		{
			if (now[i] && !down[i])
			{
				down[i] = true;
				TouchInput.keyDown(laneKeys[i]);
				Haptics.note();
			}
			else if (!now[i] && down[i])
			{
				down[i] = false;
				TouchInput.keyUp(laneKeys[i]);
			}

			if (lanes.length > i)
				lanes[i].alpha = down[i] ? pressedAlpha() : idleAlpha();
		}
	}

	/** Solta todas as teclas sintéticas (usar ao pausar / sair da música). */
	public function clearInput():Void
	{
		for (i in 0...4)
		{
			if (down[i])
			{
				down[i] = false;
				TouchInput.keyUp(laneKeys[i]);
			}
			if (lanes.length > i)
				lanes[i].alpha = idleAlpha();
		}
	}

	override function destroy()
	{
		clearInput();
		super.destroy();
	}
}
