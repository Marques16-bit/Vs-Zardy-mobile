package mobile;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.math.FlxPoint;
#if FLX_TOUCH
import flixel.input.touch.FlxTouch;
#end
import openfl.events.KeyboardEvent;
import openfl.system.Capabilities;

private class Track
{
	public var sx:Float;
	public var sy:Float;
	public var lastY:Float;
	public var maxDist:Float = 0;
	public var time:Float = 0;
	public var steps:Int = 0;
	public var anchorY:Float;
	public var onButton:Bool = false;

	public function new(x:Float, y:Float, onButton:Bool)
	{
		sx = x;
		sy = y;
		lastY = y;
		anchorY = y;
		this.onButton = onButton;
	}
}

/**
 * Camada de toque do port. A ideia: transformar gestos em TECLAS SINTÉTICAS
 * (setas, ENTER, ESC). Assim todos os menus do Kade (que usam controls.* ou
 * FlxG.keys.*) funcionam no toque sem reescrever cada menu.
 *
 *  - arrastar na vertical  -> CIMA / BAIXO (rolar a lista)
 *  - deslizar na horizontal -> ESQUERDA / DIREITA
 *  - toque rápido           -> ENTER (aceitar)
 *  - botão voltar           -> ESC
 *
 * Durante a música o toque NÃO vira navegação (quem cuida é a Hitbox).
 */
class TouchInput
{
	public static inline var K_LEFT:Int = 37;
	public static inline var K_UP:Int = 38;
	public static inline var K_RIGHT:Int = 39;
	public static inline var K_DOWN:Int = 40;
	public static inline var K_ENTER:Int = 13;
	public static inline var K_ESCAPE:Int = 27;

	// distâncias em milímetros (convertidas para pixels do jogo)
	static inline var TAP_MM:Float = 4.0;
	static inline var SWIPE_MM:Float = 8.0;
	static inline var SCROLL_STEP_MM:Float = 10.0;

	/** Se true, toques fora de itens também aceitam (ENTER). Menus de lista desligam isso consumindo o toque. */
	public static var tapAccepts:Bool = true;

	public static var tapPending(default, null):Bool = false;
	public static var tapX(default, null):Float = 0;
	public static var tapY(default, null):Float = 0;

	static var tapAge:Int = 0;
	static var blockUntil:Float = 0;
	static var lastReset:Float = 0;
	static var lastEscape:Float = -100;
	static var lastStamp:Float = -1;
	static var tracks:Map<Int, Track> = new Map();
	static var held:Array<{code:Int, frames:Int}> = [];

	// ---------- API pública ----------

	/** Câmera de referência para ler o dedo: a última da lista (a do botão voltar / da hitbox), sempre com zoom 1. */
	public static function refCamera():FlxCamera
	{
		var list:Array<FlxCamera> = FlxG.cameras.list;
		return list.length > 0 ? list[list.length - 1] : FlxG.camera;
	}

	#if FLX_TOUCH
	/**
	 * Posição do dedo em coordenadas do JOGO (1280x720), em relação à câmera dada.
	 * NÃO use touch.screenX: ele é relativo à câmera principal do jogo, e o zoom dela desloca o toque.
	 * O ponto devolvido é do pool: chame put() depois de usar.
	 */
	public static function touchPos(touch:FlxTouch, ?camera:FlxCamera):FlxPoint
	{
		if (camera == null)
			camera = refCamera();
		return touch.getScreenPosition(camera);
	}
	#end

	public static function mmToPx(mm:Float):Float
	{
		var dpi:Float = Capabilities.screenDPI;
		if (dpi <= 0 || Math.isNaN(dpi))
			dpi = 320;
		var px:Float = mm / 25.4 * dpi; // pixels reais do aparelho
		var scale:Float = (FlxG.stage != null && FlxG.stage.stageWidth > 0) ? FlxG.stage.stageWidth / FlxG.width : 1;
		if (FlxG.scaleMode != null && FlxG.scaleMode.scale != null && FlxG.scaleMode.scale.x > 0)
			scale = FlxG.scaleMode.scale.x;
		return px / scale;
	}

	/** True durante a música (PlayState rodando e sem menu de pausa aberto). */
	public static function inGameplay():Bool
	{
		var st = FlxG.state;
		if (st == null)
			return false;
		return Std.isOfType(st, PlayState) && st.subState == null;
	}

	public static function consumeTap():Void
	{
		tapPending = false;
	}

	/**
	 * Chamado a cada tela nova (e a cada menu de pausa): descarta toque pendente, solta teclas
	 * sintéticas e ignora toques por ~0,3 s. Evita que um toque "vaze" da tela anterior e
	 * acione algo na tela seguinte (ex.: mudar uma opção sem querer).
	 */
	public static function reset():Void
	{
		tapPending = false;
		tapAge = 0;
		tracks = new Map();
		for (h in held)
			keyUp(h.code);
		held = [];
		lastReset = haxe.Timer.stamp();
		blockUntil = lastReset + 0.30;
	}

	/** Segundos desde que a tela atual foi aberta. */
	public static function sinceReset():Float
		return haxe.Timer.stamp() - lastReset;

	/** Segundos desde o último ESC / botão voltar. */
	public static function sinceEscape():Float
		return haxe.Timer.stamp() - lastEscape;

	/** Pressiona e solta uma tecla sintética (fica apertada por 2 frames para o Flixel enxergar). */
	public static function tapKey(code:Int):Void
	{
		if (code == K_ESCAPE)
			lastEscape = haxe.Timer.stamp();
		keyDown(code);
		held.push({code: code, frames: 2});
	}

	public static function keyDown(code:Int):Void
	{
		if (FlxG.stage == null)
			return;
		FlxG.stage.dispatchEvent(new KeyboardEvent(KeyboardEvent.KEY_DOWN, true, false, 0, code));
	}

	public static function keyUp(code:Int):Void
	{
		if (FlxG.stage == null)
			return;
		FlxG.stage.dispatchEvent(new KeyboardEvent(KeyboardEvent.KEY_UP, true, false, 0, code));
	}

	/**
	 * Para menus de lista. Retorna o índice do item tocado.
	 *  - Se tocou em um item NÃO selecionado: o toque é consumido (só seleciona) e o índice volta.
	 *  - Se tocou no item já selecionado: o toque NÃO é consumido -> vira ENTER (aceita).
	 *  - Se tocou fora de qualquer item: o toque é consumido e volta -1 (evita aceitar sem querer).
	 * rowMode = true: ignora o X (a linha inteira conta). Use em listas de Alphabet.
	 */
	public static function tappedIndex(items:Array<Dynamic>, selected:Int, ?camera:FlxCamera, rowMode:Bool = false, activate:Bool = false):Int
	{
		#if FLX_TOUCH
		if (!tapPending || items == null)
			return -1;
		if (camera == null)
			camera = FlxG.camera;

		if (rowMode)
		{
			// listas de linhas: vale a linha mais próxima do toque (sem "zonas mortas" entre as linhas)
			var best:Int = -1;
			var bestD:Float = 1e9;
			for (i in 0...items.length)
			{
				var r:FlxObject = cast items[i];
				if (r == null || !r.alive || !r.exists)
					continue;
				var rp = r.getScreenPosition(null, camera);
				var cy:Float = rp.y + Math.min(Math.max(r.height, 80), 100) / 2;
				rp.put();
				var d:Float = Math.abs(tapY - cy);
				if (d < bestD)
				{
					bestD = d;
					best = i;
				}
			}
			if (best >= 0 && activate)
			{
				// toque que ACIONA: precisa estar em cima do texto da linha (com uma folga), não só perto
				var ro:FlxObject = cast items[best];
				var rq = ro.getScreenPosition(null, camera);
				var onRow:Bool = tapX >= rq.x - 30 && tapX <= rq.x + ro.width + 30 && tapY >= rq.y - 14 && tapY <= rq.y + Math.max(ro.height, 80) + 14;
				rq.put();
				if (!onRow)
				{
					consumeTap();
					return -1;
				}
			}
			if (best >= 0 && bestD <= 90)
			{
				// activate = true: o mesmo toque seleciona E aciona a linha (não consome o toque)
				if (best != selected && !activate)
					consumeTap();
				return best;
			}
			consumeTap();
			return -1;
		}

		for (i in 0...items.length)
		{
			var o:FlxObject = cast items[i];
			if (o == null || !o.alive || !o.exists)
				continue;
			if (hit(o, tapX, tapY, camera, rowMode))
			{
				if (i != selected)
					consumeTap();
				return i;
			}
		}
		consumeTap();
		#end
		return -1;
	}

	public static function hit(o:FlxObject, px:Float, py:Float, camera:FlxCamera, rowMode:Bool = false):Bool
	{
		var pos = o.getScreenPosition(null, camera);
		var w:Float = o.width;
		var h:Float = o.height;
		if (h < 80)
			h = 80;
		var inY:Bool = py >= pos.y - 8 && py <= pos.y + h;
		var inX:Bool = rowMode || (px >= pos.x && px <= pos.x + w);
		pos.put();
		return inX && inY;
	}

	// ---------- atualização (chamada por MusicBeatState / MusicBeatSubstate) ----------

	public static function update():Void
	{
		#if FLX_TOUCH
		if (FlxG.game == null || FlxG.touches == null)
			return;
		// só roda uma vez por quadro (MusicBeatState e MusicBeatSubstate chamam no mesmo quadro)
		var now:Float = haxe.Timer.stamp();
		if (now - lastStamp < 0.002)
			return;
		lastStamp = now;

		// solta teclas sintéticas que já ficaram tempo suficiente
		var i:Int = held.length;
		while (i-- > 0)
		{
			var h = held[i];
			h.frames--;
			if (h.frames <= 0)
			{
				keyUp(h.code);
				held.splice(i, 1);
			}
		}

		// toque pendente -> ENTER (depois de dar uma chance para o menu consumir)
		if (tapPending)
		{
			if (tapAge >= 1)
			{
				tapPending = false;
				if (tapAccepts && !inGameplay() && haxe.Timer.stamp() >= blockUntil)
				{
					tapKey(K_ENTER);
					Haptics.menu();
				}
			}
			else
				tapAge++;
		}

		if (inGameplay())
		{
			tracks = new Map();
			return;
		}

		var dt:Float = FlxG.elapsed;
		for (touch in FlxG.touches.list)
		{
			var id:Int = touch.touchPointID;
			var tp:FlxPoint = touchPos(touch);
			var x:Float = tp.x;
			var y:Float = tp.y;
			tp.put();

			if (touch.justPressed)
				tracks.set(id, new Track(x, y, MobileButton.isOverAny(x, y)));

			var t:Track = tracks.get(id);
			if (t == null)
				continue;

			if (touch.pressed)
			{
				t.time += dt;
				var d:Float = Math.sqrt((x - t.sx) * (x - t.sx) + (y - t.sy) * (y - t.sy));
				if (d > t.maxDist)
					t.maxDist = d;

				// rolagem contínua na vertical
				if (!t.onButton)
				{
					var stepPx:Float = mmToPx(SCROLL_STEP_MM);
					var dy:Float = y - t.anchorY;
					if (Math.abs(dy) > mmToPx(TAP_MM) * 1.5 && Math.abs(dy) > Math.abs(x - t.sx))
					{
						while (Math.abs(y - t.anchorY) >= stepPx)
						{
							// dedo subindo = próximo item (BAIXO), dedo descendo = item anterior (CIMA)
							var up:Bool = (y - t.anchorY) > 0;
							tapKey(up ? K_UP : K_DOWN);
							Haptics.menu();
							t.anchorY += up ? stepPx : -stepPx;
							t.steps++;
						}
					}
				}
			}

			if (touch.justReleased)
			{
				tracks.remove(id);
				if (t.onButton)
					continue;

				var dx:Float = x - t.sx;
				var dy2:Float = y - t.sy;
				var swipe:Float = mmToPx(SWIPE_MM);

				if (t.maxDist <= mmToPx(TAP_MM) && t.time < 1.0)
				{
					if (haxe.Timer.stamp() < blockUntil)
						continue;
					tapPending = true;
					tapAge = 0;
					tapX = x;
					tapY = y;
				}
				else if (t.steps == 0 && Math.abs(dx) >= swipe && Math.abs(dx) > Math.abs(dy2) * 1.4)
				{
					tapKey(dx > 0 ? K_RIGHT : K_LEFT);
					Haptics.menu();
				}
				else if (t.steps == 0 && Math.abs(dy2) >= swipe && Math.abs(dy2) > Math.abs(dx) * 1.4)
				{
					tapKey(dy2 > 0 ? K_UP : K_DOWN);
					Haptics.menu();
				}
			}
		}
		#end
	}
}
