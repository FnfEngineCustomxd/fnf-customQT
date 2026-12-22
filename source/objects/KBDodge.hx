package objects;

import flixel.FlxBasic;
import backend.ClientPrefs;
import flixel.FlxSprite;
import flixel.util.FlxTimer;
import flixel.graphics.FlxGraphic;



/**
 * Mecánica "KB" (alertas + sierra + esquive con SPACE), portada del script KB_Dodge.lua.
 *
 * PlayState la crea solo si la opción `kbDodge` está activa
 * y el chart contiene al menos un evento que empiece por "KB_".
 */
class KBDodge extends FlxBasic
{
	static final ALERT_ANIMS:Array<String> = ['alert', 'alertDOUBLE', 'alertTRIPLE', 'alertQUAD'];
	static final ALERT_SOUNDS:Array<String> = ['hazard/alert', 'hazard/alertDouble', 'hazard/alertTriple', 'hazard/alertQuadruple'];
	static final ATTACK_SOUNDS:Array<String> = ['hazard/attack', 'hazard/attack-double', 'hazard/attack-triple', 'hazard/attack-quadruple'];

	public var dodgeDuration:Float = 0.22;
	public var dodging:Bool = false;
	public var instaKill:Bool = false;
	/** true si el último golpe de sierra fue el que mató a BF (por si lo quieres usar en el Game Over). */
	public var sawGameOver:Bool = false;

	var game:PlayState;
	var input:KBTouchDodge;

	/** true si la canción obliga al instakill (el menú no lo puede cambiar). */
	var forcedInstaKill:Bool = false;

	var bar:KBHealthBar;
	var hitLimit:Int = 4;

	public var canDodge:Bool = true;
	/** Espera tras un esquive que sí paró una sierra. */
	public var dodgeCooldown:Float = 0.1;
	/** Espera tras un esquive al aire (castiga el spam). */
	static inline var MISS_COOLDOWN:Float = 0.3;
	var blockedSaw:Bool = false;
	var cooldownTimer:FlxTimer;

	var alert:FlxSprite;
	var saw:FlxSprite;
	var vignette:FlxSprite;

	var dodgeTimer:FlxTimer;
	var hitTimer:FlxTimer;

	/** ¿El chart actual usa algún evento KB_*? */
	public static function chartHasKBEvents():Bool
	{
		if (PlayState.instance == null || PlayState.instance.eventNotes == null)
			return false;
		for (e in PlayState.instance.eventNotes)
			if (e.event != null && e.event.indexOf('KB_') == 0)
				return true;
		return false;
	}

	public static function isKBEvent(name:String):Bool
	{
		switch (name)
		{
			case 'KB_Alert' | 'KB_AlertDouble' | 'KB_AttackPrepare' | 'KB_AttackFire' | 'KB_AttackFireDOUBLE':
				return true;
		}
		return false;
	}

	public function new(game:PlayState)
	{
		super();
		this.game = game;
		visible = false; // no dibuja nada, solo se actualiza

		forcedInstaKill = Paths.formatToSongPath(PlayState.SONG.song) == 'termination-classic';
		instaKill = forcedInstaKill;
		var aa:Bool = ClientPrefs.data.antialiasing;

		bar = new KBHealthBar(game);

		// --- Alerta ---
		alert = new FlxSprite(FlxG.width - 700, 205);
		alert.frames = Paths.getSparrowAtlas('hazard/qt-port/attack_alert_NEW');
		if (alert.frames != null)
		{
			alert.scale.set(1.5, 1.5);
			alert.antialiasing = aa;
			alert.animation.addByPrefix('alert', 'kb_attack_animation_alert-single', 24, false);
			alert.animation.addByPrefix('alertDOUBLE', 'kb_attack_animation_alert-double', 24, false);
			alert.animation.addByPrefix('alertTRIPLE', 'kb_attack_animation_alert-triple', 24, false);
			alert.animation.addByPrefix('alertQUAD', 'kb_attack_animation_alert-quad', 24, false);
		}
		alert.cameras = ClientPrefs.data.kbAlertVisible ? [game.camHUD] : [];
		alert.alpha = 0.001;
		alert.visible = false; // no se dibuja hasta usarse

		// --- Sierra ---
		saw = new FlxSprite(-860, 630);
		// La hoja de la sierra mide 4096x4096: solo se carga si se va a ver
		if (ClientPrefs.data.kbSawVisible)
			saw.frames = Paths.getSparrowAtlas('hazard/qt-port/attackv6');
		if (ClientPrefs.data.kbSawVisible && saw.frames != null)
		{
			saw.scale.set(1.15, 1.15);
			saw.antialiasing = aa;
			saw.animation.addByPrefix('fire', 'kb_attack_animation_fire', 24, false);
			saw.animation.addByPrefix('prepare', 'kb_attack_animation_prepare', 24, false);
		}
		saw.alpha = 0.001;
		saw.visible = false;

		// --- Viñeta (solo con luces intermitentes activadas) ---
		if (ClientPrefs.data.flashing)
		{
			var vigGraphic:FlxGraphic = Paths.image('hazard/inhuman-port/alert-vignette');
			if (vigGraphic != null)
			{
				vignette = new FlxSprite().loadGraphic(vigGraphic);
				vignette.antialiasing = aa;
				vignette.cameras = [game.camOther];
				vignette.alpha = 0.001;
			}
		}

		// Precarga: así no hay tirones la primera vez que suena cada efecto.
		for (snd in ALERT_SOUNDS.concat(ATTACK_SOUNDS))
			Paths.sound(snd);
		Paths.sound('bonk');

		input = new KBTouchDodge(game);
		game.add(this);
		game.add(alert);
		if (!ClientPrefs.data.kbSawVisible)
			saw.cameras = [];
		game.add(saw);
		if (vignette != null)
			game.add(vignette);
	}

	/**
	 * Límite de golpes elegido en el menú "Sawblade Hits Limit".
	 * 8 = el doble de golpes que el valor base, 4 = valor base, 0 = instakill.
	 */
	public function setHitLimit(limit:Int):Void
	{
		if (limit <= 0)
		{
			instaKill = true;
			return;
		}
		instaKill = forcedInstaKill;
		hitLimit = limit;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (input.update(true, canDodge && !dodging))
			bfDodge();

		if (vignette != null && vignette.alpha > 0)
			vignette.alpha = Math.max(0, vignette.alpha - (1.2 * elapsed));

		bar.update();
	}

	// ----------------------------------------------------------------------
	//  Esquive
	// ----------------------------------------------------------------------
	function bfDodge():Void
	{
		disableNotes();
		playBFAnim('dodge');
		dodging = true;
		canDodge = false;
		blockedSaw = false;
		if (dodgeTimer == null)
			dodgeTimer = new FlxTimer();
		dodgeTimer.start(dodgeDuration, onDodgeEnd); // start() reinicia si ya estaba activo
	}

	function onDodgeEnd(_:FlxTimer):Void
	{
		if (game.boyfriend != null)
		{
			game.boyfriend.specialAnim = false;
			game.boyfriend.dance();
		}
		dodging = false;

		var wait:Float = blockedSaw ? dodgeCooldown : Math.max(dodgeCooldown, MISS_COOLDOWN);
		if (cooldownTimer == null)
			cooldownTimer = new FlxTimer();
		cooldownTimer.start(wait, function(_) canDodge = true);
	}

	/** Las notas cercanas no deben pisar la animación de esquive. */
	function disableNotes():Void
	{
		if (game.notes == null)
			return;
		for (note in game.notes)
		{
			if (note.mustPress && note.strumTime - Conductor.songPosition <= dodgeDuration * 1005)
				note.noAnimation = true;
		}
	}

	function playBFAnim(name:String):Void
	{
		var bf = game.boyfriend;
		if (bf == null || bf.animation.getByName(name) == null)
			return;
		bf.playAnim(name, true);
		bf.specialAnim = true;
	}

	// ----------------------------------------------------------------------
	//  Eventos
	// ----------------------------------------------------------------------
	public function onEvent(name:String, value1:String, value2:String):Void
	{
		switch (name)
		{
			case 'KB_Alert':
				alertSequence(parseType(value1), true);
			case 'KB_AlertDouble':
				alertSequence(2, true);
			case 'KB_AttackPrepare':
				enableDodgeWindow();
				alertSequence(1, true);
				sawAnim('prepare');
			case 'KB_AttackFire':
				attack(parseType(value1), true);
			case 'KB_AttackFireDOUBLE':
				if (value1 == '1')
					enableDodgeWindow();
				else
					attack(2, true);
		}
	}

	/** El chart avisa de un ataque: se anula la espera para que se pueda esquivar. */
	function enableDodgeWindow():Void
	{
		if (cooldownTimer != null)
			cooldownTimer.cancel();
		canDodge = true;
	}

	function parseType(v:String):Int
	{
		var t:Null<Int> = (v == null || v == '') ? 1 : Std.parseInt(v);
		if (t == null)
			t = 1;
		return Std.int(Math.max(1, Math.min(4, t)));
	}

	// ----------------------------------------------------------------------
	//  Alerta
	// ----------------------------------------------------------------------
	function alertSequence(type:Int, sound:Bool):Void
	{
		if (sound)
			FlxG.sound.play(Paths.sound(ALERT_SOUNDS[type - 1]), ClientPrefs.data.kbAlertVolume);
		alertAnim(ALERT_ANIMS[type - 1]);
	}

	function alertAnim(anim:String):Void
	{
		var flashAlpha:Float = 0.5;
		var ox:Float = 0;
		var oy:Float = 0;

		switch (anim)
		{
			case 'alertQUAD':
				ox = 152;
				oy = 38;
				flashAlpha = 0.6;
			case 'alertTRIPLE':
				ox = 150;
				oy = 56;
				flashAlpha = 0.5875;
			case 'alertDOUBLE':
				ox = 70;
				oy = 5;
		}

		if (alert.frames != null)
		{
			alert.visible = true;
			alert.alpha = 1;
			alert.offset.set(ox, oy);
			alert.animation.play(anim, true);
		}

		if (vignette != null)
			vignette.alpha = flashAlpha;
	}

	// ----------------------------------------------------------------------
	//  Ataque
	// ----------------------------------------------------------------------
	function sawAnim(anim:String):Void
	{
		if (!ClientPrefs.data.kbSawVisible || saw.frames == null)
			return;
		saw.visible = true;
		saw.alpha = 1;
		saw.offset.set(anim == 'fire' ? 1600 : (anim == 'prepare' ? -333 : 0), 0);
		saw.animation.play(anim, true);
	}

	function attack(type:Int, sound:Bool):Void
	{
		game.camGame.shake(0.001675, 0.5);
		game.camHUD.shake(0.001675, 0.5);

		if (sound)
			FlxG.sound.play(Paths.sound(ATTACK_SOUNDS[type - 1]), 0.765 * ClientPrefs.data.kbSawVolume);

		sawAnim('fire');

		if (hitTimer == null)
			hitTimer = new FlxTimer();
		hitTimer.start(0.1, onHitTimer);

		if (game.cpuControlled)
			bfDodge();
	}

	function onHitTimer(_:FlxTimer):Void
		checkHit();

	function checkHit():Void
	{
		if (dodging)
			blockedSaw = true;
		if (dodging || game.cpuControlled || game.isDead)
			return;

		playBFAnim('hurt');

		if (instaKill)
		{
			game.boyfriend.stunned = true;
			game.health = -0.045;
			sawGameOver = true;
			return;
		}

		if (bar.hit(hitLimit))
			FlxG.sound.play(Paths.sound('bonk'), ClientPrefs.data.kbSawVolume);
		else
			sawGameOver = true;
	}

	override function destroy()
	{
		if (dodgeTimer != null)
			dodgeTimer.cancel();
		if (cooldownTimer != null)
			cooldownTimer.cancel();
		if (hitTimer != null)
			hitTimer.cancel();
		super.destroy();
	}
}
