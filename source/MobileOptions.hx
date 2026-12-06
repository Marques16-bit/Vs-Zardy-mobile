package;

import Options.Option;
import flixel.FlxG;
import mobile.MobileSettings;

/**
 * Opções da categoria "Mobile Settings" (menu de opções do Kade).
 * Tocar na linha selecionada = muda o valor. Deslizar para os lados também funciona.
 */
class ControlModeOption extends Option
{
	static var lastToggle:Float = 0;

	public function new(desc:String)
	{
		super();
		description = desc;
		// sem esquerda/direita: um deslize sem querer não pode trocar o modo de controle
	}

	/** Um toque = troca (Classic <-> Modern). Ignora disparo duplo em menos de 0,4 s. */
	public override function press():Bool
	{
		var now:Float = haxe.Timer.stamp();
		if (now - lastToggle < 0.4)
			return true;
		// proteção: ignora toque fantasma logo ao abrir a tela ou logo depois do botão voltar
		if (mobile.TouchInput.sinceReset() < 0.8 || mobile.TouchInput.sinceEscape() < 0.6)
			return true;
		lastToggle = now;
		MobileSettings.controlMode = MobileSettings.isModern ? 'Classic' : 'Modern';
		display = updateDisplay();
		return true;
	}

	private override function updateDisplay():String
		return "Control Mode " + MobileSettings.controlMode;
}

class HitboxOpacityOption extends Option
{
	public function new(desc:String)
	{
		super();
		description = desc;
		acceptValues = true;
	}

	function step(d:Float):Void
	{
		var v:Float = MobileSettings.hitboxAlpha + d;
		if (v > 1.001)
			v = 0.1;
		if (v < 0.099)
			v = 1;
		MobileSettings.hitboxAlpha = Math.round(v * 10) / 10;
	}

	public override function press():Bool
	{
		step(0.1);
		display = updateDisplay();
		return true;
	}

	public override function right():Bool
	{
		step(0.1);
		display = updateDisplay();
		return true;
	}

	public override function left():Bool
	{
		step(-0.1);
		display = updateDisplay();
		return true;
	}

	private override function updateDisplay():String
		return "Hitbox Opacity " + Math.round(MobileSettings.hitboxAlpha * 100);

	public override function getValue():String
		return "Classic hitbox opacity: " + Math.round(MobileSettings.hitboxAlpha * 100) + "%";
}

class PauseOpacityOption extends Option
{
	public function new(desc:String)
	{
		super();
		description = desc;
		acceptValues = true;
	}

	function step(d:Float):Void
	{
		var v:Float = MobileSettings.pauseAlpha + d;
		if (v > 1.001)
			v = 0.2;
		if (v < 0.199)
			v = 1;
		MobileSettings.pauseAlpha = Math.round(v * 10) / 10;
	}

	public override function press():Bool
	{
		step(0.2);
		display = updateDisplay();
		return true;
	}

	public override function right():Bool
	{
		step(0.2);
		display = updateDisplay();
		return true;
	}

	public override function left():Bool
	{
		step(-0.2);
		display = updateDisplay();
		return true;
	}

	private override function updateDisplay():String
		return "Pause Button Opacity " + Math.round(MobileSettings.pauseAlpha * 100);

	public override function getValue():String
		return "Pause button opacity: " + Math.round(MobileSettings.pauseAlpha * 100) + "%";
}

class VibrationOption extends Option
{
	public function new(desc:String)
	{
		super();
		description = desc;
		acceptValues = true;
	}

	public override function press():Bool
	{
		MobileSettings.vibration = !MobileSettings.vibration;
		display = updateDisplay();
		return true;
	}

	public override function left():Bool
	{
		MobileSettings.vibration = false;
		display = updateDisplay();
		return true;
	}

	public override function right():Bool
	{
		MobileSettings.vibration = true;
		display = updateDisplay();
		return true;
	}

	private override function updateDisplay():String
		return MobileSettings.vibration ? "Vibration On" : "Vibration Off";

	public override function getValue():String
		return "Vibration: " + (MobileSettings.vibration ? "On" : "Off");
}

class TextureModeOption extends Option
{
	public function new(desc:String)
	{
		super();
		description = desc;
		acceptValues = true; // para o texto de status (getValue) aparecer embaixo da tela
	}

	public override function press():Bool
	{
		MobileSettings.useAstc = !MobileSettings.useAstc;
		display = updateDisplay();
		return true;
	}

	public override function left():Bool
	{
		MobileSettings.useAstc = false;
		display = updateDisplay();
		return true;
	}

	public override function right():Bool
	{
		MobileSettings.useAstc = true;
		display = updateDisplay();
		return true;
	}

	private override function updateDisplay():String
		return MobileSettings.useAstc ? "ASTC Textures On" : "ASTC Textures Off";

	public override function getValue():String
	{
		#if ASTC
		return "ASTC: " + mobile.AstcTexture.status();
		#else
		return "ASTC: not in this build" + fallbackReason();
		#end
	}

	#if !ASTC
	/** Se o build teve que ser refeito sem ASTC, o CI deixa o motivo num arquivo; mostramos aqui. */
	function fallbackReason():String
	{
		try
		{
			var t:String = openfl.utils.Assets.getText('assets/astc_status.txt');
			if (t != null && StringTools.trim(t).length > 0)
			{
				t = StringTools.trim(t).split('\n')[0];
				return " (" + (t.length > 140 ? t.substr(0, 140) : t) + ")";
			}
		}
		catch (e:Dynamic) {}
		return "";
	}
	#end
}
