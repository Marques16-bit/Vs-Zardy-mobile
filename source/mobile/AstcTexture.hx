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
 * normalmente (quando o PNG está no APK).
 */
class AstcTexture
{
	static inline var MAGIC:Int = 0x5CA1AB13;

	static var checked:Bool = false;
	static var gpuOk:Bool = false;
	static var live:Map<String, String> = new Map(); // chave do cache -> arquivo .astc
	static var failed:Map<String, Bool> = new Map();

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

	static function supported():Bool
	{
		if (!checked)
		{
			if (FlxG.stage == null || FlxG.stage.context3D == null)
				return false; // ainda sem contexto de GPU: tenta de novo depois
			checked = true;
			try
			{
				var ext:Array<String> = GL.getSupportedExtensions();
				gpuOk = ext != null && ext.indexOf('GL_KHR_texture_compression_astc_ldr') >= 0;
			}
			catch (e:Dynamic)
			{
				gpuOk = false;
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
		if (pngPath == null || FlxG.bitmap.get(pngPath) != null)
			return;
		var astcPath:String = toAstc(pngPath);
		if (!OpenFlAssets.exists(astcPath) || failed.exists(pngPath))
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
			live.set(pngPath, astcPath);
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
			if (bytes == null || bytes.length <= 16 || bytes.getInt32(0) != MAGIC)
				return null;

			var bx:Int = bytes.get(4);
			var by:Int = bytes.get(5);
			if (bytes.get(6) != 1)
				return null; // só 2D
			var w:Int = bytes.get(7) | (bytes.get(8) << 8) | (bytes.get(9) << 16);
			var h:Int = bytes.get(10) | (bytes.get(11) << 8) | (bytes.get(12) << 16);
			var fmt:Int = formatFor(bx, by);
			if (fmt == 0 || w <= 0 || h <= 0)
				return null;

			var size:Int = Math.ceil(w / bx) * Math.ceil(h / by) * 16;
			if (bytes.length - 16 < size)
				return null;

			var ctx = FlxG.stage.context3D;
			if (ctx == null)
				return null;

			// Cria a textura pelo OpenFL (ele acompanha o estado do GL) e troca o conteúdo por dados comprimidos.
			var tex = ctx.createRectangleTexture(w, h, Context3DTextureFormat.BGRA, false);
			var id:Dynamic = Reflect.field(tex, '__textureID');
			var bind:Dynamic = Reflect.field(ctx, '__bindGLTexture2D');
			if (id == null || bind == null)
			{
				tex.dispose();
				return null;
			}

			Reflect.callMethod(ctx, bind, [id]);
			GL.compressedTexImage2D(GL.TEXTURE_2D, 0, fmt, w, h, 0, UInt8Array.fromBytes(bytes, 16, size));
			GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_MIN_FILTER, GL.LINEAR);
			GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_MAG_FILTER, GL.LINEAR);
			GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_WRAP_S, GL.CLAMP_TO_EDGE);
			GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_WRAP_T, GL.CLAMP_TO_EDGE);
			var err:Int = GL.getError();
			Reflect.callMethod(ctx, bind, [null]);

			if (err != 0)
			{
				trace('ASTC: erro de GL ' + err + ' em ' + astcPath);
				tex.dispose();
				return null;
			}
			return BitmapData.fromTexture(tex);
		}
		catch (e:Dynamic)
		{
			trace('ASTC: falhou ao carregar ' + astcPath + ' -> ' + e);
			return null;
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
		for (key in live.keys())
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
