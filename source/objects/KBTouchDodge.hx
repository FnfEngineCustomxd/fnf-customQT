package objects;

import flixel.FlxSprite;
import backend.ClientPrefs;

/**
 * Entrada de esquive (SPACE + táctil con buffer), portada de KB_Dodge.lua.
 * La comparten KBDodge y KBDodge2.
 */
class KBTouchDodge
{
	static inline var KEY_BUFFER:Float = 0.22;
	static inline var TOUCH_BUFFER:Float = 0.34;
	static inline var ZONE_HEIGHT:Int = 260;

	/** false = vale tocar en cualquier parte (como el Lua). true = solo en la franja de abajo. */
	static inline var ONLY_ZONE:Bool = false;

	var game:PlayState;
	var buffer:Float = 0;
	var zone:FlxSprite;

	public function new(game:PlayState)
	{
		this.game = game;
		#if TOUCH_CONTROLS_ALLOWED
		// Con el layout extra el botón ya es visible: no hace falta la franja.
		if (usesExtraButtons())
			return;
		zone = new FlxSprite(0, FlxG.height - ZONE_HEIGHT).makeGraphic(FlxG.width, ZONE_HEIGHT, 0xFFFFFFFF);
		zone.cameras = [game.camHUD];
		zone.alpha = 0.07;
		game.add(zone);
		#end
	}

	/** Llamar en cada update. Devuelve true si hay que esquivar ahora. */
	public function update(elapsed:Float, enabled:Bool, ready:Bool):Bool
	{
		if (buffer > 0)
			buffer -= elapsed;

		if (zone != null)
			zone.alpha = (enabled && ready) ? 0.22 : 0.07;

		if (!enabled || game.isDead || game.cpuControlled)
		{
			buffer = 0;
			return false;
		}

		var key:Bool = FlxG.keys.justPressed.SPACE;
		var tapped:Bool = false;
		var held:Bool = false;

		#if TOUCH_CONTROLS_ALLOWED
		if (usesExtraButtons())
		{
			// Sin crear un arreglo en cada frame
			var first = game.hitbox.buttonExtra;
			tapped = first.justPressed;
			held = first.pressed;
			if (ClientPrefs.data.extraHints == "DOUBLE")
			{
				var second = game.hitbox.buttonExtra2;
				if (second.justPressed)
					tapped = true;
				if (second.pressed)
					held = true;
			}
		}
		else for (touch in FlxG.touches.list)
		{
			if (!validTouch(touch))
				continue;
			if (touch.justPressed)
				tapped = true;
			if (touch.pressed)
				held = true;
		}
		#end

		// Dedo mantenido: vuelve a esquivar en cuanto se puede (igual que el Lua).
		if (ready && (key || tapped || held))
		{
			buffer = 0;
			return true;
		}

		if (tapped)
			buffer = TOUCH_BUFFER;
		else if (key)
			buffer = KEY_BUFFER;
		return false;
	}

	/** Al comprobar el golpe: true si había una pulsación guardada (y la gasta). */
	public function consumeBuffer():Bool
	{
		var saved:Bool = buffer > 0;
		buffer = 0;
		return saved;
	}

	#if TOUCH_CONTROLS_ALLOWED
	function usesExtraButtons():Bool
	{
		var mode:String = ClientPrefs.data.extraHints;
		return game.hitbox != null && (mode == "SINGLE" || mode == "DOUBLE");
	}

	function validTouch(touch:flixel.input.touch.FlxTouch):Bool
	{
		// El botón de pausa no cuenta como esquive.
		var pause = game.touchPad?.buttonP;
		if (pause != null && touch.overlaps(pause, pause.camera))
			return false;
		return !ONLY_ZONE || touch.getViewPosition(game.camHUD).y >= FlxG.height - ZONE_HEIGHT;
	}
	#end
}
