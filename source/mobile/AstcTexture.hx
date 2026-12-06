package mobile;

#if ASTC
import flixel.FlxG;
import flixel.graphics.FlxGraphic;
import haxe.io.Bytes;
import lime.app.Application;
import lime.graphics.opengl.GL;
import lime.utils.UInt8Array;
import openfl.display.BitmapData;
import openfl.display3D.Context3DTextureFormat;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;

/**
 * Carrega texturas .astc (geradas só no build do APK pelo GitHub Actions) direto na GPU.
 *
 * Como funciona: Paths.image() chama ensure(caminhoDoPng). Se existir o .astc ao lado, a textura
 * é enviada à GPU comprimida e colocada no cache do Flixel com a MESMA chave do PNG; quando o jogo
 * pede o PNG, o Flixel já encontra a textura pronta. Nada mais no jogo precisa mudar.
 *
 * Se a GPU não suporta ASTC, ou qualquer passo falha, nada é carregado aqui e o jogo usa o PNG
 * normalmente (quando o PNG está no APK). status() diz o que está acontecendo (aparece em
 * Options > Mobile Settings > ASTC Textures).
 */
class AstcTexture
{
	static inline var MAGIC:Int = 0x5CA1AB13;

	static var checked:Bool = false;
	static var gpuOk:Bool = false;
	static var disabled:Bool = false;
	static var live:Map<String, String> = new Map(); // chave do cache -> arquivo .astc
	static var failed:Map<String, Bool> = new Map();
	static var loadedCount:Int = 0;
	static var failCount:Int = 0;
	static var seenAstc:Int = 0;
	static var lastError:String = '';

	public static function toAstc(pngPath:String):String
	{
		if (StringTools.endsWith(pngPath.toLowerCase(), '.png'))
			return pngPath.substr(0, pngPath.length - 4) + '.astc';
		return pngPath + '.astc';
	}

	/** Existe uma versão .astc dessa imagem no APK? */
	public static function has(pngPath:String):Bool
	{
		try
		{
			return OpenFlAssets.exists(toAstc(pngPath));
		}
		catch (e:Dynamic)
		{
			return false;
		}
	}

	/** Texto curto de diagnóstico (mostrado no menu Mobile Settings). */
	public static function status():String
	{
		if (!MobileSettings.useAstc)
			return 'off (PNG)';
		if (checked && !gpuOk)
			return 'GPU has no ASTC (PNG)';
		if (disabled)
			return 'off after errors: ' + lastError;
		if (seenAstc == 0)
			return 'no .astc used yet (play a song first)';
		return 'ON, ' + loadedCount + ' textures' + (failCount > 0 ? ', ' + failCount + ' failed: ' + lastError : '');
	}

	static function fail(why:String):BitmapData
	{
		lastError = why.length > 60 ? why.substr(0, 60) : why;
		failCount++;
		if (failCount >= 4 && loadedCount == 0)
			disabled = true; // 4 falhas seguidas sem nenhum sucesso: desiste nesta sessão e usa PNG
		trace('ASTC: ' + why);
		return null;
	}

	static function supported():Bool
	{
		if (disabled)
			return false;
		if (!checked)
		{
			if (FlxG.stage == null || FlxG.stage.context3D == null)
				return false; // ainda sem contexto de GPU: tenta de novo depois
			checked = true;
			try
			{
				var ext:Array<String> = GL.getSupportedExtensions();
				gpuOk = false;
				if (ext != null)
					for (e in ext)
						if (e.indexOf('texture_compression_astc') >= 0)
							gpuOk = true;
			}
			catch (e:Dynamic)
			{
				gpuOk = false;
				lastError = 'extension query: ' + e;
			}
			trace('ASTC suportado pela GPU: ' + gpuOk);
			if (gpuOk)
				hookRestore();
		}
		return gpuOk;
	}

	/** Chamado por Paths.image(): garante a textura ASTC no cache do Flixel, se houver. */
	public static function ensure(pngPath:String):Void
	{
		if (pngPath == null || disabled || FlxG.bitmap.get(pngPath) != null)
			return;
		var astcPath:String = toAstc(pngPath);
		if (!OpenFlAssets.exists(astcPath))
			return;
		seenAstc++;
		if (failed.exists(pngPath))
			return;
		// ASTC desligado nas opções e o PNG existe: usa o PNG
		if (!MobileSettings.useAstc && OpenFlAssets.exists(pngPath, AssetType.IMAGE))
			return;
		if (!supported())
			return;

		var bmd:BitmapData = load(astcPath);
		if (bmd == null)
		{
			failed.set(pngPath, true);
			return;
		}
		var g:FlxGraphic = FlxGraphic.fromBitmapData(bmd, false, pngPath, true);
		if (g != null)
		{
			live.set(pngPath, astcPath);
			loadedCount++;
		}
	}

	/** Tamanho do bloco ASTC -> constante GL_COMPRESSED_RGBA_ASTC_WxH_KHR (0 = não suportado). */
	static function formatFor(bx:Int, by:Int):Int
	{
		var dims:Array<Array<Int>> = [
			[4, 4], [5, 4], [5, 5], [6, 5], [6, 6], [8, 5], [8, 6], [8, 8], [10, 5], [10, 6], [10, 8], [10, 10], [12, 10], [12, 12]
		];
		for (i in 0...dims.length)
			if (dims[i][0] == bx && dims[i][1] == by)
				return 0x93B0 + i;
		return 0;
	}

	static function load(astcPath:String):BitmapData
	{
		try
		{
			var bytes:Bytes = OpenFlAssets.getBytes(astcPath);
			if (bytes == null)
				return fail('could not read ' + astcPath);
			if (bytes.length <= 16 || bytes.getInt32(0) != MAGIC)
				return fail('bad .astc header');

			var bx:Int = bytes.get(4);
			var by:Int = bytes.get(5);
			if (bytes.get(6) != 1)
				return fail('3D .astc not supported');
			var w:Int = bytes.get(7) | (bytes.get(8) << 8) | (bytes.get(9) << 16);
			var h:Int = bytes.get(10) | (bytes.get(11) << 8) | (bytes.get(12) << 16);
			var fmt:Int = formatFor(bx, by);
			if (fmt == 0 || w <= 0 || h <= 0)
				return fail('block ' + bx + 'x' + by + ' not supported');

			var size:Int = Math.ceil(w / bx) * Math.ceil(h / by) * 16;
			if (bytes.length - 16 < size)
				return fail('truncated .astc');

			var ctx = FlxG.stage.context3D;
			if (ctx == null)
				return fail('no GPU context yet');

			// Cria a textura pelo OpenFL (ele acompanha o estado do GL) e troca o conteúdo por dados comprimidos.
			var tex = ctx.createRectangleTexture(w, h, Context3DTextureFormat.BGRA, false);
			var id:Dynamic = Reflect.field(tex, '__textureID');
			if (id == null)
			{
				tex.dispose();
				return fail('OpenFL texture id not found');
			}
			var bind:Dynamic = Reflect.field(ctx, '__bindGLTexture2D');

			// limpa erros de GL antigos para só enxergarmos os nossos
			var guard:Int = 0;
			while (GL.getError() != 0 && guard < 16)
				guard++;

			if (bind != null)
				Reflect.callMethod(ctx, bind, [id]);
			else
				GL.bindTexture(GL.TEXTURE_2D, id);

			GL.compressedTexImage2D(GL.TEXTURE_2D, 0, fmt, w, h, 0, UInt8Array.fromBytes(bytes, 16, size));
			var err:Int = GL.getError();
			if (err == 0)
			{
				GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_MIN_FILTER, GL.LINEAR);
				GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_MAG_FILTER, GL.LINEAR);
				GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_WRAP_S, GL.CLAMP_TO_EDGE);
				GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_WRAP_T, GL.CLAMP_TO_EDGE);
				err = GL.getError();
			}

			if (bind != null)
				Reflect.callMethod(ctx, bind, [null]);
			else
				GL.bindTexture(GL.TEXTURE_2D, null);

			if (err != 0)
			{
				tex.dispose();
				return fail('GL error ' + err + ' (' + bx + 'x' + by + ', ' + w + 'x' + h + ')');
			}
			return BitmapData.fromTexture(tex);
		}
		catch (e:Dynamic)
		{
			return fail('exception: ' + e);
		}
	}

	/** Se o Android perder o contexto de GPU (app em segundo plano), envia as texturas de novo. */
	static function hookRestore():Void
	{
		try
		{
			var win:Dynamic = Application.current.window;
			var ev:Dynamic = Reflect.field(win, 'onRenderContextRestored');
			if (ev != null)
				ev.add(function(_:Dynamic) restoreAll());
		}
		catch (e:Dynamic) {}
	}

	static function restoreAll():Void
	{
		var keys:Array<String> = [for (k in live.keys()) k];
		for (key in keys)
		{
			var g:FlxGraphic = FlxG.bitmap.get(key);
			if (g == null)
			{
				live.remove(key);
				continue;
			}
			var bmd:BitmapData = load(live.get(key));
			if (bmd != null)
				g.bitmap = bmd;
		}
	}
}
#end
