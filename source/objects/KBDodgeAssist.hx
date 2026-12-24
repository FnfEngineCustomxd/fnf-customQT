package objects;

/**
 * Buff de esquive (opción "Dodge Buff"): más margen, perdón si pulsas un
 * poco tarde y perdón si hubo un tirón de lag. Apagado no cambia nada.
 */
class KBDodgeAssist
{
	static inline var EXTRA_DURATION:Float = 0.07; // el esquive dura más
	static inline var EXTRA_GRACE:Float = 0.06; // puedes pulsar un poco tarde
	static inline var LAG_FRAME:Float = 0.1; // un frame así de largo es un tirón

	var lastTick:Float = -1;
	var average:Float = 1 / 60;
	var lastLag:Float = -100;
	var lastDodge:Float = -100;
	var attackAt:Float = 0;

	public function new() {}

	public var enabled(get, never):Bool;

	function get_enabled():Bool
		return ClientPrefs.data.kbDodgeBuff;

	static inline function now():Float
		return haxe.Timer.stamp();

	/** Llamar en cada update. */
	public function tick():Void
	{
		var time:Float = now();
		if (lastTick >= 0)
		{
			var dt:Float = time - lastTick;
			// Más de 1 s es una pausa, no lag
			if (dt < 1)
			{
				if (dt > LAG_FRAME && dt > average * 2)
					lastLag = time;
				average += (dt - average) * 0.05;
			}
		}
		lastTick = time;
	}

	/** Duración del esquive según "Dodge Timing" y, encima, el Dodge Buff. */
	public function duration(base:Float):Float
	{
		var scaled:Float = base * switch (ClientPrefs.data.kbDodgeTiming)
		{
			case 'Easy': 1.6;
			case 'Hard': 0.7;
			default: 1.0;
		}
		return enabled ? scaled + EXTRA_DURATION : scaled;
	}

	public function dodged():Void
		lastDodge = now();

	/** Empieza un ataque: devuelve cuánto esperar antes de comprobar el golpe. */
	public function attack(base:Float):Float
	{
		attackAt = now();
		return enabled ? base + EXTRA_GRACE : base;
	}

	/** true si este golpe no debe contar. */
	public function forgives():Bool
	{
		if (!enabled)
			return false;
		// El timer puede saltar antes del update: revisa también el frame actual
		var frozen:Bool = lastTick >= 0 && now() - lastTick > LAG_FRAME && now() - lastTick < 1;
		return frozen || lastLag >= attackAt - 0.2 || lastDodge >= attackAt - 0.29;
	}
}
