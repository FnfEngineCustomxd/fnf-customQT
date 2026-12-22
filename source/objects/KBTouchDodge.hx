package objects;

import backend.ClientPrefs;

/**
 * Entrada de esquive: SPACE o el botón extra del layout.
 * Solo cuenta el momento de pulsar (mantener no repite) y no guarda pulsaciones.
 * La comparten KBDodge y KBDodge2.
 */
class KBTouchDodge
{
	var game:PlayState;

	public function new(game:PlayState)
		this.game = game;

	/** Llamar en cada update. Devuelve true si hay que esquivar ahora. */
	public function update(enabled:Bool, ready:Bool):Bool
	{
		if (!enabled || !ready || game.isDead || game.cpuControlled)
			return false;

		var pressed:Bool = FlxG.keys.justPressed.SPACE;
		#if TOUCH_CONTROLS_ALLOWED
		if (game.hitbox != null)
		{
			if (game.hitbox.buttonExtra.justPressed)
				pressed = true;
			if (ClientPrefs.data.extraHints == "DOUBLE" && game.hitbox.buttonExtra2.justPressed)
				pressed = true;
		}
		#end
		return pressed;
	}
}
