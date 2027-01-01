package objects;

import objects.Note.EventNote;
import backend.ClientPrefs;
import flixel.FlxBasic;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxTimer;
import openfl.utils.AssetType;

/**
 * Mecánica "KB", port de KB_Dodge.lua con el límite de golpes del menú "Sawblade Hits Limit".
 *
 * PlayState la crea solo si la opción `kbDodge` está activa
 * y el chart contiene al menos un evento que empiece por "KB_".
 */
class KBDodge extends FlxBasic
{
	// Índice = nivel - 1
	static final ALERT_SOUNDS:Array<String> = [
		'hazard/alert', 'hazard/alertDouble', 'hazard/alertTriple', 'hazard/alertQuadruple', 'hazard/alertQuintuple', 'hazard/alertSixtuple'
	];
	static final ATTACK_SOUNDS:Array<String> = [
		'hazard/attack', 'hazard/attack-double', 'hazard/attack-triple', 'hazard/attack-quadruple', 'hazard/attack-quintuple', 'hazard/attack-sixtuple'
	];
	public static final ALERT_OFFSETS:Array<Array<Float>> = [[0, 0], [70, 5], [150, 56], [152, 38], [0, 0], [0, 0]];

	public var dodgeDuration:Float = 0.222;
	public var dodging:Bool = false;
	public var instaKill:Bool = false;

	var game:PlayState;
	var sfx:KBSounds = new KBSounds();
	var assist:KBDodgeAssist = new KBDodgeAssist();
	var input:KBTouchDodge;
	var bar:KBHealthBar;
	var hitLimit:Int = 4;
	var forcedInstaKill:Bool = false;
	var gfDodging:Bool = false;

	var alert:FlxSprite;
	var alert5:FlxSprite;
	var alert6:FlxSprite;
	var saw:FlxSprite;
	var vignette:FlxSprite;
	var fx:KBEffects;

	// La sierra sigue al boyfriend mientras dura su animación.
	var sawFollow:Bool = false;
	var sawState:String = 'fire';
	var sawAnchorX:Float = 0;
	var sawAnchorY:Float = 0;

	// Skins propias
	var customAlert:FlxAtlasFrames;
	var customSaw:FlxAtlasFrames;
	/** La sierra propia usa nombres distintos: se centra en el boyfriend. */
	var freeSaw:Bool = false;
	var freeAlert:Bool = false;
	var freeAlertScale:Float = 1;
	var alertHide:FlxTimer = new FlxTimer();
	var sawHide:FlxTimer = new FlxTimer();

	var dodgeTimer:FlxTimer = new FlxTimer();
	var gfTimer:FlxTimer = new FlxTimer();
	var hitTimer:FlxTimer = new FlxTimer();

	/** ¿El chart actual usa algún evento KB_*? */
	public static function chartHasKBEvents():Bool
	{
		if (PlayState.instance == null || PlayState.instance.eventNotes == null)
			return false;
		var eventNotes:Array<EventNote> = PlayState.instance.eventNotes;
		for (i in PlayState.instance.eventHead...eventNotes.length)
		{
			var e:EventNote = eventNotes[i];
			if (e.event != null && e.event.indexOf('KB_') == 0)
				return true;
		}
		return false;
	}

	public static function isKBEvent(name:String):Bool
	{
		return switch (name)
		{
			case 'KB_Alert' | 'KB_AlertDouble' | 'KB_AttackPrepare' | 'KB_AttackFire' | 'KB_AttackFireDOUBLE': true;
			default: false;
		}
	}

	public function new(game:PlayState)
	{
		super();
		this.game = game;
		visible = false; // no dibuja nada, solo se actualiza

		forcedInstaKill = Paths.formatToSongPath(PlayState.SONG.song) == 'termination-classic';
		instaKill = forcedInstaKill;

		bar = new KBHealthBar(game);
		input = new KBTouchDodge(game);
		fx = new KBEffects(game);

		customAlert = KBSkins.load(KBSkins.ALERT);
		alert = makeAlert('hazard/qt-port/attack_alert_NEW', customAlert);
		if (customAlert != null)
		{
			freeAlert = !KBSkins.isOriginalLayout(customAlert, KBSkins.ALERT);
			KBSkins.addAlertAnims(alert, customAlert, ['1', '2', '3', '4', '5', '6']);
			if (freeAlert)
			{
				KBSkins.fit(alert, 450);
				freeAlertScale = alert.scale.x;
				KBSkins.placeAlert(alert);
			}
		}
		else if (alert.frames != null)
		{
			alert.animation.addByPrefix('1', 'kb_attack_animation_alert-single', 24, false);
			alert.animation.addByPrefix('2', 'kb_attack_animation_alert-double', 24, false);
			alert.animation.addByPrefix('3', 'kb_attack_animation_alert-triple', 24, false);
			alert.animation.addByPrefix('4', 'kb_attack_animation_alert-quad', 24, false);
		}

		alert5 = makeAlert(pickImage('hazard/qt-port/Attack_alert_QUINTU', 'hazard/qt-port/attack_alert_QUINTUPLE'));
		if (alert5.frames != null)
			alert5.animation.addByPrefix('5', 'Attack_alert-QN', 24, false);

		alert6 = makeAlert(pickImage('hazard/qt-port/Attack_alert_SEXT', 'hazard/qt-port/attack_alert_SIXTUPLE'));
		if (alert6.frames != null)
			alert6.animation.addByPrefix('6', 'Attack_alert-DS', 24, false);

		saw = new FlxSprite(-860, 630);
		if (ClientPrefs.data.kbSawVisible)
			customSaw = KBSkins.load(KBSkins.SAW);
		if (customSaw != null)
			saw.frames = customSaw;
		else if (ClientPrefs.data.kbSawVisible)
		{
			var zramirez:Bool = game.dad != null && game.dad.curCharacter == 'zramirez-kb';
			saw.frames = Paths.getSparrowAtlas(zramirez ? 'hazard/qt-port/attackv6_zramirez' : 'hazard/qt-port/attackv6');
		}
		if (saw.frames != null)
		{
			saw.scale.set(1.15, 1.15);
			saw.antialiasing = ClientPrefs.data.antialiasing;
			if (customSaw != null)
			{
				KBSkins.addSawAnims(saw, customSaw);
				freeSaw = !KBSkins.isOriginalLayout(customSaw, KBSkins.SAW);
				if (freeSaw)
					KBSkins.fit(saw, 700);
			}
			else
			{
				saw.animation.addByPrefix('fire', 'kb_attack_animation_fire', 24, false);
				saw.animation.addByPrefix('prepare', 'kb_attack_animation_prepare', 24, false);
			}
		}
		saw.visible = false;

		if (ClientPrefs.data.flashing)
		{
			vignette = KBEffects.makeVignette(game.camOther);
		}

		// Precarga para evitar tirones
		sfx.preload(ALERT_SOUNDS.concat(ATTACK_SOUNDS));
		sfx.preload(['bonk']);
		if (ClientPrefs.data.kbDodgeSound)
			sfx.preload(['dodge']);

		if (ClientPrefs.data.kbSawVisible)
			Paths.image('hazard/qt-port/sawkillanimation2');

		fx.warmUp([alert, alert5, alert6]);

		game.add(this);
		game.add(alert);
		game.add(alert5);
		game.add(alert6);
		game.add(saw);
		if (vignette != null)
			game.add(vignette);
	}

	public static function alertSize(level:Int):Float
	{
		var value:Dynamic = Reflect.field(ClientPrefs.data, 'kbAlertSize$level');
		return value == null ? 1 : value;
	}

	/**
	 * Cambia el tamaño sin mover el centro de la alerta.
	 * Llamar después de animation.play(). Con tamaño 1 queda igual que el original.
	 */
	public static function resizeAlert(spr:FlxSprite, level:Int, ox:Float, oy:Float):Void
	{
		var scale:Float = 1.5 * alertSize(level);
		spr.scale.set(scale, scale);
		spr.offset.set(ox + (spr.frameWidth * 0.5 - spr.origin.x) * (scale - 1.5),
			oy + (spr.frameHeight * 0.5 - spr.origin.y) * (scale - 1.5));
	}

	/** Ajuste propio de un nivel; axis es 'X' o 'Y'. */
	public static function levelOffset(axis:String, level:Int):Float
	{
		var value:Dynamic = Reflect.field(ClientPrefs.data, 'kbAlertLevel$axis$level');
		return value == null ? 0 : value;
	}

	/** Coloca la alerta de un nivel. Con la opción apagada usa la posición común. */
	public static function placeLevel(spr:FlxSprite, level:Int, free:Bool):Void
	{
		if (free)
			KBSkins.placeAlert(spr);
		else
			spr.setPosition(FlxG.width - 770 + ClientPrefs.data.kbAlertX, 205 + ClientPrefs.data.kbAlertY);
		if (ClientPrefs.data.kbAlertSeparate)
		{
			spr.x += levelOffset('X', level);
			spr.y += levelOffset('Y', level);
		}
	}

	function makeAlert(path:String, ?custom:FlxAtlasFrames):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite(FlxG.width - 770 + ClientPrefs.data.kbAlertX, 205 + ClientPrefs.data.kbAlertY);
		spr.frames = custom != null ? custom : Paths.getSparrowAtlas(path);
		if (spr.frames != null)
		{
			spr.scale.set(1.5, 1.5);
			spr.updateHitbox();
			spr.antialiasing = ClientPrefs.data.antialiasing;
		}
		spr.cameras = [game.camHUD];
		spr.visible = false;
		return spr;
	}

	// Usa la ruta del Lua y, si no existe, la que usa KBDodge2
	@:allow(objects.KBDodge2)
	@:allow(substates.KBPositionSubState)
	static function pickImage(main:String, fallback:String):String
		return Paths.fileExists('images/$main.png', AssetType.IMAGE) ? main : fallback;

	function playSnd(path:String, volume:Float = 1):Void
	{
		var isAttack:Bool = ATTACK_SOUNDS.indexOf(path) != -1;
		// Los sonidos propios de alerta también viven en hazard/ (ej. hazard/miAlerta).
		var isAlert:Bool = ALERT_SOUNDS.indexOf(path) != -1 || (path.indexOf('hazard/') == 0 && !isAttack);
		if (isAlert)
			volume *= ClientPrefs.data.kbAlertVolume;
		else if (isAttack || path == 'bonk')
			volume *= ClientPrefs.data.kbSawVolume;

		var category:String = isAlert ? KBSounds.CAT_ALERT : (isAttack ? KBSounds.CAT_ATTACK : '');
		sfx.play(path, volume, game.playbackRate, category);
	}

	/** 8, 4 (base) o 0 (instakill). */
	public function setHitLimit(limit:Int):Void
	{
		instaKill = forcedInstaKill || limit <= 0;
		if (limit > 0)
			hitLimit = limit;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		assist.tick();

		if (input.update(true, !dodging))
			dodge();

		if (vignette != null && vignette.alpha > 0)
			vignette.alpha = Math.max(0, vignette.alpha - 1.2 * elapsed);

		if (sawFollow)
		{
			updateSawPosition();
			if (saw.animation.curAnim != null && saw.animation.curAnim.finished)
				sawFollow = false;
		}

		bar.update();
		fx.update(elapsed);
	}

	// ------------------------------------------------------------------
	//  Esquive
	// ------------------------------------------------------------------
	function dodge():Void
	{
		dodgeBF();
		dodgeGF();
	}

	function dodgeBF():Void
	{
		if (dodging && !game.sawImmune)
			return;
		dodging = true;
		assist.dodged();
		if (ClientPrefs.data.kbDodgeSound)
			playSnd('dodge');

		// El auto-esquive dura lo mismo que uno normal: se lanza justo al disparar la sierra
		var length:Float = (game.sawImmune ? dodgeDuration : assist.duration(dodgeDuration)) / game.playbackRate;

		playAnim(game.boyfriend, 'dodge');
		dodgeTimer.start(length, function(_)
		{
			dodging = false;
			release(game.boyfriend);
		});
	}

	function dodgeGF():Void
	{
		if ((gfDodging && !game.sawImmune) || game.gf == null)
			return;
		gfDodging = true;
		playAnim(game.gf, 'dodge');
		gfTimer.start(dodgeDuration / game.playbackRate, function(_)
		{
			gfDodging = false;
			release(game.gf);
		});
	}

	function playAnim(char:Character, name:String):Void
	{
		if (char == null || !char.hasAnimation(name))
			return;
		char.playAnim(name, true);
		char.specialAnim = true;
	}

	function release(char:Character):Void
	{
		// Si ya está en otra animación (cantando, herido) no se corta
		if (char == null || char.getAnimationName() != 'dodge')
			return;
		char.specialAnim = false;
		char.dance();
	}

	// ------------------------------------------------------------------
	//  Eventos
	// ------------------------------------------------------------------
	public function onEvent(name:String, value1:String, value2:String):Void
	{
		if (value1 == null)
			value1 = '';
		if (value2 == null)
			value2 = '';

		switch (name)
		{
			case 'KB_Alert':
				var level:Null<Int> = Std.parseInt(value1);
				showAlert(level == null ? 1 : level, value2);
			case 'KB_AlertDouble':
				showAlert(2);
			case 'KB_AttackPrepare':
				if (value1 != '0')
					showAlert(1);
				sawAnim('prepare');
			case 'KB_AttackFire':
				var type:Int = attackType(value1);
				if (type > 0)
					attack(type);
			case 'KB_AttackFireDOUBLE':
				if (value1 != '1')
					attack(2);
		}
	}

	/** 1..6 según el valor del evento, 0 si no es válido. */
	function attackType(value:String):Int
	{
		return switch (~/^\s+|\s+$/g.replace(value, '').toLowerCase())
		{
			case '1' | 'single' | '': 1;
			case '2' | 'double': 2;
			case '3' | 'triple': 3;
			case '4' | 'quadruple' | 'quad': 4;
			case '5' | 'quintuple' | 'quint': 5;
			case '6' | 'sixtuple' | 'six': 6;
			default: 0;
		}
	}

	function showAlert(level:Int, customSound:String = ''):Void
	{
		level = Std.int(Math.max(1, Math.min(6, level)));
		alert.visible = alert5.visible = alert6.visible = false;
		if (customSound != '' && KBSounds.exists('hazard/' + customSound))
			playSnd('hazard/' + customSound);
		else
			playSnd(ALERT_SOUNDS[level - 1]);

		var target:FlxSprite = customAlert != null ? alert : (level == 5 ? alert5 : (level == 6 ? alert6 : alert));
		if (ClientPrefs.data.kbAlertVisible && target.frames != null)
		{
			target.visible = true;
			target.animation.play(Std.string(level), true);
			if (freeAlert)
				target.scale.set(freeAlertScale * alertSize(level), freeAlertScale * alertSize(level));
			else
				resizeAlert(target, level, ALERT_OFFSETS[level - 1][0], ALERT_OFFSETS[level - 1][1]);
			placeLevel(target, level, freeAlert);
			if (customAlert != null)
				alertHide.start(KBSkins.showTime(target, 0.6) / game.playbackRate, function(_) target.visible = false);
		}

		if (vignette != null)
			vignette.alpha = level >= 5 ? 0.75 : 0.5;
		fx.matchColor(vignette, target);
		fx.pulse(0.7);
	}

	// ------------------------------------------------------------------
	//  Ataque
	// ------------------------------------------------------------------
	function captureSawAnchor():Void
	{
		var bf = game.boyfriend;
		if (bf == null)
			return;
		sawAnchorX = bf.x + (bf.width * 0.5) - 1900;
		sawAnchorY = bf.y + (bf.height * 0.4) + 18;
	}

	function updateSawPosition():Void
	{
		if (freeSaw)
		{
			var bf = game.boyfriend;
			if (bf != null)
				saw.setPosition(bf.x + (bf.width - saw.width) / 2 + ClientPrefs.data.kbSawX / game.defaultCamZoom,
					bf.y + (bf.height - saw.height) / 2 + ClientPrefs.data.kbSawY / game.defaultCamZoom);
			return;
		}
		var preparing:Bool = sawState == 'prepare';
		// El ajuste del jugador está en píxeles de pantalla: se pasa a unidades del escenario
		saw.x = sawAnchorX + (preparing ? -78 : 0) + ClientPrefs.data.kbSawX / game.defaultCamZoom;
		saw.y = sawAnchorY + (preparing ? 20 : 0) + ClientPrefs.data.kbSawY / game.defaultCamZoom;
		saw.offset.set(preparing ? -333 : 1600, 30);
	}

	function sawAnim(name:String):Void
	{
		if (!ClientPrefs.data.kbSawVisible || saw.frames == null)
			return;
		sawFollow = true;
		sawState = name;
		captureSawAnchor();
		updateSawPosition();
		saw.visible = true;
		saw.animation.play(name, true);
		sawHide.cancel();
		if (customSaw != null && name == 'fire')
			sawHide.start(KBSkins.showTime(saw, 0.45) / game.playbackRate, function(_) saw.visible = false);
	}

	function attack(type:Int):Void
	{
		fx.pulse(1, 1);
		game.camGame.shake(0.001675, 0.5);
		game.camHUD.shake(0.001675, 0.5);
		playSnd(ATTACK_SOUNDS[type - 1], 0.65);
		sawAnim('fire');
		hitTimer.start(assist.attack(0.1) / game.playbackRate, function(_) checkHit());

		if (game.sawImmune)
			dodge();
	}

	function checkHit():Void
	{
		if (dodging || assist.forgives() || game.sawImmune || game.isDead)
			return;

		playAnim(game.boyfriend, 'hurt');
		playAnim(game.gf, 'shocked');

		if (instaKill)
		{
			playSnd('bonk', 0.765);
			game.health = -0.5;
			game.deathReason = KBDeathScreen.SAW;
			return;
		}

		var alive:Bool = bar.hit(hitLimit);
		playSnd('bonk');
		if (!alive && !game.practiceMode)
			game.deathReason = KBDeathScreen.SAW;
	}

	override function destroy()
	{
		if (fx != null)
			fx.destroy();
		dodgeTimer.cancel();
		gfTimer.cancel();
		hitTimer.cancel();
		alertHide.cancel();
		sawHide.cancel();
		sfx.destroy();
		super.destroy();
	}
}
