package mobile;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxPoint;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;

/**
 * Hitbox feita 100% por código (nenhum asset externo).
 *
 *  Classic: 4 faixas na tela inteira, invisíveis até serem tocadas (aí acendem na cor da seta).
 *           A faixa INTEIRA (de cima a baixo) aciona aquela seta.
 *  Modern : só funciona tocando EM CIMA das setas do jogador. Arrastar o dedo de uma seta para a
 *           vizinha solta a primeira e aciona a segunda (dá para "varrer" setas seguidas).
 *
 * Em vez de mexer no sistema de notas do Kade, a Hitbox gera teclas sintéticas
 * (setas). O PlayState enxerga como se fosse teclado: acertos, segurar notas,
 * animações das setas e replays funcionam sem nenhuma alteração.
 *
 * IMPORTANTE: a posição do dedo é lida em relação à câmera da própria hitbox (zoom 1), nunca à
 * câmera do jogo — senão o zoom da câmera do jogo desloca a área de toque.
 */
class Hitbox extends FlxTypedGroup<FlxSprite>
{
	static final laneKeys:Array<Int> = [TouchInput.K_LEFT, TouchInput.K_DOWN, TouchInput.K_UP, TouchInput.K_RIGHT];
	static final laneColors:Array<Int> = [0xC24B99, 0x00FFFF, 0x12FA05, 0xF9393F]; // roxo, ciano, verde, vermelho

	public var enabled:Bool = true;
	public var modern(default, null):Bool;

	/** Modern: uma área [x0, y0, x1, y1] por seta (esquerda, baixo, cima, direita), em coordenadas do jogo. */
	var zones:Array<Array<Float>> = [];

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

	/** Sem toque: faixa totalmente invisível (sem "dica" na tela). */
	inline function idleAlpha():Float
		return 0;

	/** Com o dedo na faixa: ela aparece com a opacidade escolhida em Mobile Settings. */
	inline function pressedAlpha():Float
		return baseAlpha;

	/** Modern: define a área de toque de cada seta (4 retângulos [x0, y0, x1, y1]). */
	public function setZones(z:Array<Array<Float>>):Void
	{
		zones = z;
	}

	/** Qual seta está nesse ponto? (-1 = nenhuma) */
	public function laneAt(x:Float, y:Float):Int
	{
		if (modern && zones.length == 4)
		{
			for (i in 0...4)
			{
				var z:Array<Float> = zones[i];
				if (x >= z[0] && x <= z[2] && y >= z[1] && y <= z[3])
					return i;
			}
			return -1;
		}
		// Classic: a tela do jogo é dividida em 4 colunas iguais (as mesmas faixas coloridas que aparecem)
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
			var cam:FlxCamera = (cameras != null && cameras.length > 0) ? cameras[0] : TouchInput.refCamera();
			for (touch in FlxG.touches.list)
			{
				if (!touch.pressed)
					continue;
				var p:FlxPoint = touch.getScreenPosition(cam);
				var tx:Float = p.x;
				var ty:Float = p.y;
				p.put();
				if (MobileButton.isOverAny(tx, ty))
					continue;
				var lane:Int = laneAt(tx, ty);
				if (lane >= 0)
					now[lane] = true;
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
