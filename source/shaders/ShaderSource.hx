package shaders;

import openfl.utils.Assets;

/** Lee un .frag del juego sin crashear si no viene en la APK. */
class ShaderSource
{
	/** Devuelve el código, o el respaldo (null = se dibuja sin efecto). */
	public static function get(name:String, ?fallback:String):String
	{
		var path:String = Paths.getPath('shaders/$name.frag', TEXT, null, false);
		if (Assets.exists(path, TEXT))
			return Assets.getText(path);
		trace('Falta el shader $path: se usa el respaldo');
		return fallback;
	}
}
