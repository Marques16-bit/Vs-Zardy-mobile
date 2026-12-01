package mobile;

import haxe.io.Path;
#if sys
import sys.FileSystem;
#end

/**
 * Pasta de dados do app. Usa o armazenamento INTERNO do aplicativo:
 * não precisa de nenhuma permissão e não aparece pedido de "acesso a arquivos".
 * O jogo faz Sys.setCwd() para essa pasta, então caminhos como "assets/data/..."
 * funcionam igual ao PC.
 */
class StorageUtil
{
	static var cached:String = null;

	public static function getStorageDirectory():String
	{
		if (cached != null)
			return cached;

		var dir:String = '';
		try
		{
			dir = lime.system.System.applicationStorageDirectory;
		}
		catch (e:Dynamic) {}

		#if sys
		if (dir == null || dir.length == 0)
			dir = Sys.getCwd();
		try
		{
			if (!FileSystem.exists(dir))
				FileSystem.createDirectory(dir);
		}
		catch (e:Dynamic) {}
		#end

		cached = Path.addTrailingSlash(dir);
		return cached;
	}
}
