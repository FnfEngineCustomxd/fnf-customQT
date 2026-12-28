package backend;

/** Cheats secretos. Solo cuentan si ya se desbloquearon con el código 404. */
class Cheats
{
	public static inline var CODE:String = '404';

	static function on():Bool
		return ClientPrefs.data.cheatsUnlocked;

	public static function autoDodge():Bool
		return on() && ClientPrefs.data.cheatAutoDodge;

	public static function infiniteHealth():Bool
		return on() && ClientPrefs.data.cheatInfiniteHealth;

	public static function botplay():Bool
		return on() && ClientPrefs.data.cheatBotplay;

	public static function speed():Float
		return on() ? ClientPrefs.data.cheatSpeed : 1;

	/** Con cualquier cheat puesto no se guardan puntuaciones ni logros. */
	public static function active():Bool
		return autoDodge() || infiniteHealth() || botplay() || speed() != 1;
}
