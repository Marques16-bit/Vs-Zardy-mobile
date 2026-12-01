package mobile;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import haxe.io.Bytes;
import haxe.io.Path;
import lime.utils.AssetLibrary;
import lime.utils.Assets as LimeAssets;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

using StringTools;

/**
 * Primeira tela do app. O Kade lê vários arquivos direto do disco
 * (charts .json, modcharts .lua, pastas de replay...). Dentro do APK eles
 * ficam "empacotados", então aqui copiamos só os arquivos de DADOS (pequenos)
 * para a pasta do app. Imagens e sons continuam sendo lidos de dentro do APK.
 *
 * A cópia é refeita sozinha quando um arquivo muda (cada atualização do APK).
 */
class CopyState extends FlxState
{
	static inline var FILES_PER_FRAME:Int = 20;

	var queue:Array<{lib:AssetLibrary, id:String}> = [];
	var total:Int = 0;
	var processed:Int = 0;
	var copied:Int = 0;

	var label:FlxText;
	var barBG:FlxSprite;
	var bar:FlxSprite;

	/** Quais arquivos precisam existir de verdade no disco. */
	static function shouldCopy(id:String):Bool
	{
		if (id.startsWith('assets/data/') || id.startsWith('assets/sm/'))
			return true;
		return false;
	}

	override function create()
	{
		super.create();
		FlxG.mouse.visible = false;
		bgColor = FlxColor.BLACK;

		#if sys
		try
		{
			var libs:Map<String, AssetLibrary> = @:privateAccess LimeAssets.libraries;
			var seen:Map<String, Bool> = new Map();
			for (lib in libs)
			{
				if (lib == null)
					continue;
				var ids:Array<String> = lib.list(null);
				if (ids == null)
					continue;
				for (id in ids)
				{
					if (seen.exists(id) || !shouldCopy(id))
						continue;
					seen.set(id, true);
					queue.push({lib: lib, id: id});
				}
			}
		}
		catch (e:Dynamic)
		{
			trace('CopyState: erro listando assets: ' + e);
		}
		#end

		total = queue.length;

		label = new FlxText(0, FlxG.height * 0.5 - 60, FlxG.width, 'Preparando arquivos...', 32);
		label.setFormat(null, 32, FlxColor.WHITE, FlxTextAlign.CENTER);
		add(label);

		barBG = new FlxSprite(140, FlxG.height * 0.5 + 10).makeGraphic(FlxG.width - 280, 24, 0xFF333333);
		add(barBG);
		bar = new FlxSprite(barBG.x, barBG.y).makeGraphic(FlxG.width - 280, 24, FlxColor.WHITE);
		bar.origin.set(0, 0);
		bar.scale.x = 0;
		add(bar);

		if (total == 0)
			finish();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (total == 0)
			return;

		var n:Int = 0;
		while (queue.length > 0 && n < FILES_PER_FRAME)
		{
			copyOne(queue.shift());
			n++;
		}

		label.text = 'Preparando arquivos... $processed/$total';
		bar.scale.x = processed / total;

		if (queue.length == 0)
			finish();
	}

	function copyOne(e:{lib:AssetLibrary, id:String}):Void
	{
		processed++;
		#if sys
		try
		{
			var bytes:Bytes = e.lib.getBytes(e.id);
			if (bytes == null)
				return;

			var dir:String = Path.directory(e.id);
			if (dir.length > 0 && !FileSystem.exists(dir))
				FileSystem.createDirectory(dir);

			if (FileSystem.exists(e.id))
			{
				var old:Bytes = File.getBytes(e.id);
				if (old.length == bytes.length && old.compare(bytes) == 0)
					return; // já está igual
			}
			File.saveBytes(e.id, bytes);
			copied++;
		}
		catch (err:Dynamic)
		{
			trace('CopyState: falhou ' + e.id + ' -> ' + err);
		}
		#end
	}

	var finished:Bool = false;

	function finish():Void
	{
		if (finished)
			return;
		finished = true;
		total = 0;
		#if sys
		try
		{
			if (!FileSystem.exists('assets/replays'))
				FileSystem.createDirectory('assets/replays');
		}
		catch (e:Dynamic) {}
		#end
		FlxG.switchState(new Caching());
	}
}
