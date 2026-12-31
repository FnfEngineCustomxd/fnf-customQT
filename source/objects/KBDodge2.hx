package objects;

import flixel.FlxBasic;
import backend.ClientPrefs;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.util.FlxTimer;
import flixel.graphics.FlxGraphic;



/**
 * Mecánica "KB" versión 2 (alertas + sierra + esquive con SPACE), portada del script KB_Dodge2.lua.
 *
 * Diferencias con KBDodge (versión 1):
 *  - Hay que activar el esquive con el evento "EnableDodge" (como en el Lua original).
 *  - Esquive sin cooldown (igual que KBDodge) y duraciones configurables por evento.
 *  - Usa la misma barra de vida de KB que la versión 1 (KBHealthBar).
 *  - Capa de glitch ("layer") que se vuelve más opaca con cada golpe.
 *  - Alertas quíntuple y séxtuple, y la sierra sigue al boyfriend.
 *
 * Usa las mismas rutas de imágenes y sonidos que KBDodge (carpeta "hazard/").
 * PlayState la crea solo si la opción `kbDodge2` está activa (y `kbDodge` apagada)
 * y el chart contiene al menos un evento que empiece por "KB_".
 *
 * CREDITOS DEL SCRIPT ORIGINAL
 * - TKS Luci: Creador del Script original de la Mecanica de Dodge de QT en LUA
 * - zRamírez: Pulir y Adaptar el Script para funcionar en este Engine
 * - Vortex: Sistema de Offsets Automáticos para el Sprite de la Sierra
 * - Edwhak_KillBot: Sistema de Attacks Quintuples y Sixtuples
 * - Glowsoony: Customizable Dodge Key
 */
class KBDodge2 extends FlxBasic
{
	// Mismos nombres de carpeta/archivo que KBDodge (los de 5 y 6 siguen el mismo patrón).
	static final ALERT_ANIMS:Array<String> = ['alert', 'alertDOUBLE', 'alertTRIPLE', 'alertQUAD', 'alertQUINT', 'alertSIX', 'alert-CARELESS'];
	static final ALERT_SOUNDS:Array<String> = [
		'hazard/alert', 'hazard/alertDouble', 'hazard/alertTriple', 'hazard/alertQuadruple', 'hazard/alertQuintuple', 'hazard/alertSixtuple'
	];
	static final ATTACK_SOUNDS:Array<String> = [
		'hazard/attack', 'hazard/attack-double', 'hazard/attack-triple', 'hazard/attack-quadruple', 'hazard/attack-quintuple', 'hazard/attack-sixtuple'
	];

	/** Solo suena si la opción `kbDodgeSound` está activa. */
	static final DODGE_SOUND:String = 'dodge';

	/** Espera mínima tras un esquive al aire (castiga el spam). */
	static inline var MISS_COOLDOWN:Float = 0.3;

	public var dodging:Bool = false;
	public var canDodge:Bool = true;
	public var dodgeEnabled:Bool = false;
	public var dodgeDuration:Float = 0.222;
	public var dodgeCooldown:Float = 0.102;

	var game:PlayState;
	var sfx:KBSounds = new KBSounds();
	var assist:KBDodgeAssist = new KBDodgeAssist();
	var input:KBTouchDodge;

	// Golpes recibidos hasta ahora.
	var hits:Int = 0;
	var bar:KBHealthBar;
	var blockedSaw:Bool = false;
	// Límite elegido en el menú "Sawblade Hits Limit": el golpe nº hitLimit mata (4 = el sistema original de 3 oportunidades).
	var hitLimit:Int = 4;

	var alert:FlxSprite;
	var alert5:FlxSprite;
	var alert6:FlxSprite;
	var saw:FlxSprite;
	var vignette:FlxSprite;
	var fx:KBEffects;
	var layer:FlxSprite;
	var troll:FlxSprite;

	var dodgeTimer:FlxTimer;
	var cooldownTimer:FlxTimer;
	var hitTimer:FlxTimer;
	var hurtTimer:FlxTimer;

	var autoPrepareBeats:Array<Float> = [];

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

	/** Devuelve la escala guardada para el nivel de alerta dado (1..6). */
	function getAlertScale(level:Int):Float
	{
		var prefs = ClientPrefs.data;
		return switch (Std.int(Math.max(1, Math.min(6, level))))
		{
			case 1: prefs.kbAlertScale1;
			case 2: prefs.kbAlertScale2;
			case 3: prefs.kbAlertScale3;
			case 4: prefs.kbAlertScale4;
			case 5: prefs.kbAlertScale5;
			default: prefs.kbAlertScale6;
		};
	}
	var alertHide:FlxTimer = new FlxTimer();
	var sawHide:FlxTimer = new FlxTimer();

	var isCessation:Bool = false;
	var hazardRandom:Int = 0;

	/** ¿El chart actual usa algún evento KB_*? (igual que KBDodge) */
	public static function chartHasKBEvents():Bool
	{
		return KBDodge.chartHasKBEvents();
	}

	public static function isKBEvent(name:String):Bool
	{
		switch (name)
		{
			case 'KB_Alert' | 'Careless_Alert' | 'KB_AlertDouble' | 'KB_AttackPrepare' | 'KB_AttackFire' | 'KB_AttackFireDOUBLE':
				return true;
			case 'newDodgeDuration' | 'newDodgeCooldown' | 'EnableDodge' | 'CessationTroll':
				return true;
		}
		return false;
	}

	public function new(game:PlayState)
	{
		super();
		this.game = game;
		visible = false; // no dibuja nada, solo se actualiza

		var song:String = Paths.formatToSongPath(PlayState.SONG.song);
		isCessation = song == 'cessation';
		hazardRandom = FlxG.random.int(1, 5);

		if ((song == 'termination' && Difficulty.getString().toLowerCase() == 'classic') || song == 'termination-classic')
		{
			dodgeDuration = 0.2301;
			dodgeCooldown = 0.1135;
		}
		dodgeDuration /= game.playbackRate;
		dodgeCooldown /= game.playbackRate;

		var aa:Bool = ClientPrefs.data.antialiasing;

		// --- Alerta (simple/doble/triple/cuádruple/careless) ---
		alert = new FlxSprite(FlxG.width - 770 + ClientPrefs.data.kbAlertX, 205 + ClientPrefs.data.kbAlertY);
		customAlert = KBSkins.load(KBSkins.ALERT);
		alert.frames = customAlert != null ? customAlert : Paths.getSparrowAtlas('hazard/qt-port/attack_alert_NEW');
		if (customAlert != null)
		{
			freeAlert = !KBSkins.isOriginalLayout(customAlert, KBSkins.ALERT);
			alert.antialiasing = aa;
			KBSkins.addAlertAnims(alert, customAlert, ALERT_ANIMS);
			// "careless" usa los mismos frames que la alerta simple
			alert.animation.add('alert-CARELESS', alert.animation.getByName('alert').frames.copy(), 17, false);
			if (freeAlert)
			{
				KBSkins.fit(alert, 450);
				KBSkins.placeAlert(alert);
			}
			else
			{
				var scale1:Float = getAlertScale(1);
				alert.scale.set(scale1, scale1);
			}
		}
		else if (alert.frames != null)
		{
			var scale1:Float = getAlertScale(1);
			alert.scale.set(scale1, scale1);
			alert.antialiasing = aa;
			alert.animation.addByPrefix('alert', 'kb_attack_animation_alert-single', 24, false);
			alert.animation.addByPrefix('alert-CARELESS', 'kb_attack_animation_alert-single', 17, false);
			alert.animation.addByPrefix('alertDOUBLE', 'kb_attack_animation_alert-double', 24, false);
			alert.animation.addByPrefix('alertTRIPLE', 'kb_attack_animation_alert-triple', 24, false);
			alert.animation.addByPrefix('alertQUAD', 'kb_attack_animation_alert-quad', 24, false);
		}
		alert.cameras = ClientPrefs.data.kbAlertVisible ? [game.camHUD] : [];
		alert.alpha = 0.001;
		alert.visible = false;

		// --- Alerta quíntuple ---
		alert5 = new FlxSprite(FlxG.width - 770 + ClientPrefs.data.kbAlertX, 205 + ClientPrefs.data.kbAlertY);
		alert5.frames = Paths.getSparrowAtlas(KBDodge.pickImage('hazard/qt-port/Attack_alert_QUINTU', 'hazard/qt-port/attack_alert_QUINTUPLE'));
		if (alert5.frames != null)
		{
			var scale5:Float = getAlertScale(5);
			alert5.scale.set(scale5, scale5);
			alert5.updateHitbox();
			alert5.antialiasing = aa;
			alert5.animation.addByPrefix('alertQUINT', 'Attack_alert-QN', 24, false);
		}
		alert5.cameras = ClientPrefs.data.kbAlertVisible ? [game.camHUD] : [];
		alert5.alpha = 0.001;
		alert5.visible = false;

		// --- Alerta séxtuple ---
		alert6 = new FlxSprite(FlxG.width - 770 + ClientPrefs.data.kbAlertX, 205 + ClientPrefs.data.kbAlertY);
		alert6.frames = Paths.getSparrowAtlas(KBDodge.pickImage('hazard/qt-port/Attack_alert_SEXT', 'hazard/qt-port/attack_alert_SIXTUPLE'));
		if (alert6.frames != null)
		{
			var scale6:Float = getAlertScale(6);
			alert6.scale.set(scale6, scale6);
			alert6.updateHitbox();
			alert6.antialiasing = aa;
			alert6.animation.addByPrefix('alertSIX', 'Attack_alert-DS', 24, false);
		}
		alert6.cameras = ClientPrefs.data.kbAlertVisible ? [game.camHUD] : [];
		alert6.alpha = 0.001;
		alert6.visible = false;

		// --- Sierra ---
		saw = new FlxSprite(-860, 630);
		// La hoja de la sierra mide 4096x4096: solo se carga si se va a ver
		if (ClientPrefs.data.kbSawVisible)
			customSaw = KBSkins.load(KBSkins.SAW);
		if (customSaw != null)
			saw.frames = customSaw;
		else if (ClientPrefs.data.kbSawVisible)
			saw.frames = Paths.getSparrowAtlas('hazard/qt-port/attackv6');
		if (ClientPrefs.data.kbSawVisible && saw.frames != null)
		{
			saw.scale.set(1.15, 1.15);
			saw.antialiasing = aa;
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
		saw.alpha = 0.001;
		saw.visible = false;

		// --- Viñeta (solo con luces intermitentes activadas) ---
		if (ClientPrefs.data.flashing)
		{
			vignette = KBEffects.makeVignette(game.camOther);
		}

		// --- Capa de glitch que sube con cada golpe (no existe en KBDodge: conserva su ruta original) ---
		var layerFrames = Paths.getSparrowAtlas('layer');
		if (layerFrames != null)
		{
			layer = new FlxSprite();
			layer.frames = layerFrames;
			layer.animation.addByPrefix('idle', 'glitch0', 24, true);
			layer.setGraphicSize(FlxG.width, FlxG.height);
			layer.updateHitbox();
			layer.cameras = [game.camOther];
			layer.alpha = 0.001;
			layer.visible = false; // capa a pantalla completa: solo tras un golpe
			layer.animation.play('idle', true);
		}

		// --- Troll de Cessation (rutas originales del Lua: no existen en KBDodge) ---
		if (isCessation)
		{
			var trollGraphic:FlxGraphic = Paths.image('hazard/qt-port/hola/justkidding');
			if (trollGraphic != null)
			{
				troll = new FlxSprite().loadGraphic(trollGraphic);
				troll.scale.set(0.75, 0.75);
				troll.updateHitbox();
				troll.antialiasing = aa;
				troll.cameras = [game.camHUD];
				troll.screenCenter();
				troll.visible = false;
			}
		}

		// Precarga: así no hay tirones la primera vez que suena cada efecto.
		sfx.preload(ALERT_SOUNDS.concat(ATTACK_SOUNDS));
		sfx.preload(['bonk']);
		if (ClientPrefs.data.kbDodgeSound)
			sfx.preload([DODGE_SOUND]);

		if (ClientPrefs.data.kbSawVisible)
			Paths.image('hazard/qt-port/sawkillanimation2');

		bar = new KBHealthBar(game);
		input = new KBTouchDodge(game);
		fx = new KBEffects(game);
		fx.warmUp([alert, alert5, alert6]);

		game.add(this);
		game.add(alert);
		game.add(alert5);
		game.add(alert6);
		if (!ClientPrefs.data.kbSawVisible)
			saw.cameras = [];
		game.add(saw);
		if (vignette != null)
			game.add(vignette);
		if (layer != null)
			game.add(layer);
		if (troll != null)
			game.add(troll);
	}

	// ----------------------------------------------------------------------
	//  Update
	// ----------------------------------------------------------------------
	override function update(elapsed:Float)
	{
		super.update(elapsed);
		assist.tick();

		if (game.endingSong)
			dodgeEnabled = false;

		// Siempre se puede esquivar, igual que en KBDodge
		if (input.update(true, !dodging))
			bfDodge();

		if (autoPrepareBeats.length > 0)
		{
			var currentBeat:Float = Conductor.songPosition / ((60 / Conductor.bpm) * 1000);
			var i:Int = autoPrepareBeats.length - 1;
			while (i >= 0)
			{
				if (currentBeat >= autoPrepareBeats[i])
				{
					enableDodgeWindow();
					sawAnim('prepare');
					autoPrepareBeats.splice(i, 1);
				}
				i--;
			}
		}

		if (vignette != null && vignette.alpha > 0)
			vignette.alpha = Math.max(0, vignette.alpha - (1.2 * elapsed));

		if (sawFollow)
		{
			updateSawPosition();
			if (saw.animation.curAnim != null && saw.animation.curAnim.finished)
				sawFollow = false;
		}

		bar.update();
		fx.update(elapsed);
	}

	/** Otros scripts / eventos pueden pedir un "prepare" automático en un beat concreto. */
	public function setAutoPrepareBeat(beat:Float):Void
	{
		autoPrepareBeats.push(beat);
	}

	/** Límite de golpes del menú "Sawblade Hits Limit": 8, 4 (original) o 0 (instakill). */
	public function setHitLimit(limit:Int):Void
	{
		hitLimit = Std.int(Math.max(0, limit));
	}

	/** PlayState lo llama al morir (equivale a onGameOver del Lua). */
	public function onGameOver():Void
	{
		dodgeEnabled = false;
		hitLayer(0);
	}

	function enableDodgeWindow():Void
	{
		if (cooldownTimer != null)
			cooldownTimer.cancel();
		canDodge = true;
	}

	// ----------------------------------------------------------------------
	//  Esquive
	// ----------------------------------------------------------------------
	function dodgeLength():Float
	{
		// El auto-esquive dura lo mismo que uno normal (dodgeDuration ya incluye playbackRate)
		return game.sawImmune ? dodgeDuration : assist.duration(dodgeDuration);
	}

	function bfDodge():Void
	{
		if (dodging && !game.sawImmune)
			return;

		if (hurtTimer != null)
			hurtTimer.cancel();
		playBFAnim('dodge');
		if (ClientPrefs.data.kbDodgeSound)
			playSnd(DODGE_SOUND);

		dodging = true;
		assist.dodged();
		canDodge = false;
		blockedSaw = false;
		if (dodgeTimer == null)
			dodgeTimer = new FlxTimer();
		dodgeTimer.start(dodgeLength(), onDodgeEnd);
	}

	function onDodgeEnd(_:FlxTimer):Void
	{
		if (game.boyfriend != null && game.boyfriend.getAnimationName() == 'dodge')
		{
			game.boyfriend.specialAnim = false;
			game.boyfriend.dance();
		}
		dodging = false;
	}

	function onCooldownEnd(_:FlxTimer):Void
	{
		canDodge = true;
	}

	function playBFAnim(name:String):Void
	{
		var bf = game.boyfriend;
		if (bf == null || bf.animation.getByName(name) == null)
			return;
		bf.playAnim(name, true);
		bf.specialAnim = true;
	}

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

	// ----------------------------------------------------------------------
	//  Eventos
	// ----------------------------------------------------------------------
	public function onEvent(name:String, value1:String, value2:String):Void
	{
		if (value1 == null)
			value1 = '';
		if (value2 == null)
			value2 = '';

		switch (name)
		{
			case 'KB_Alert':
				var type:Int = clampType(parseNum(value1, 1));
				if (value2 == '')
					kbAlert(type, true);
				else
				{
					if (KBSounds.exists('hazard/' + value2))
						playSnd('hazard/' + value2);
					else
						playSnd(ALERT_SOUNDS[type - 1]);
					alertAnim(ALERT_ANIMS[type - 1]);
				}
			case 'Careless_Alert':
				kbAlert(7, false);
			case 'KB_AlertDouble':
				kbAlert(2, true);
			case 'KB_AttackPrepare':
				if (value1 != '0')
					kbAlert(1, true);
				sawAnim('prepare');
				enableDodgeWindow();
			case 'KB_AttackFire':
				var t:Int = attackType(value1);
				if (t > 0)
					kbAttack(t);
			case 'KB_AttackFireDOUBLE':
				if (value1 == '1')
					enableDodgeWindow();
				else
					kbAttack(2);
			case 'newDodgeDuration':
				var d:Float = Std.parseFloat(value1);
				if (!Math.isNaN(d))
					dodgeDuration = d / game.playbackRate;
			case 'newDodgeCooldown':
				var c:Float = Std.parseFloat(value1);
				if (!Math.isNaN(c))
					dodgeCooldown = c / game.playbackRate;
			case 'EnableDodge':
				dodgeEnabled = true;
			case 'CessationTroll':
				cessationTroll(parseNum(value1, 0), parseNum(value2, 0));
		}
	}

	function parseNum(v:String, def:Int):Int
	{
		if (v == null || v == '')
			return def;
		var n:Null<Int> = Std.parseInt(v);
		return n == null ? def : n;
	}

	function clampType(t:Int):Int
	{
		return Std.int(Math.max(1, Math.min(6, t)));
	}

	/** 1..6 según el valor del evento, 0 si no es válido. */
	function attackType(v:String):Int
	{
		switch (~/^\s+|\s+$/g.replace(v, '').toLowerCase())
		{
			case '1' | 'single' | '':
				return 1;
			case '2' | 'double':
				return 2;
			case '3' | 'triple':
				return 3;
			case '4' | 'quadruple' | 'quad':
				return 4;
			case '5' | 'quintuple' | 'quint':
				return 5;
			case '6' | 'sixtuple' | 'six':
				return 6;
		}
		return 0;
	}

	function cessationTroll(value:Int, force:Int):Void
	{
		if (!isCessation)
			return;
		if (hazardRandom != 5 && force != 1)
			return;

		switch (value)
		{
			case 0:
				kbAlert(1, true);
				sawAnim('prepare');
				dodgeEnabled = true;
			case 1:
				kbAlert(1, true);
			case 2:
				playSnd('mechanics/bruh', 0.75);
				if (troll != null)
					troll.visible = true;
			case 3:
				if (troll != null)
					troll.visible = false;
				saw.alpha = 0;
				dodgeEnabled = false;
				#if ACHIEVEMENTS_ALLOWED
				if (Achievements.exists('cessation_troll'))
					Achievements.unlock('cessation_troll');
				#end
		}
	}

	// ----------------------------------------------------------------------
	//  Alerta
	// ----------------------------------------------------------------------
	/** type: 1..6 normal, 7 = careless (sin sonido). */
	function kbAlert(type:Int, sound:Bool):Void
	{
		if (sound)
			playSnd(ALERT_SOUNDS[Std.int(Math.max(1, Math.min(6, type))) - 1]);
		alertAnim(ALERT_ANIMS[type - 1]);
	}

	function alertAnim(anim:String):Void
	{
		var flashAlpha:Float = 0.5;
		var ox:Float = 0;
		var oy:Float = 0;
		var level:Int = 1;
		var target:FlxSprite = alert;

		switch (anim)
		{
			case 'alertQUAD':
				ox = 152;
				oy = 38;
				flashAlpha = 0.6;
				level = 4;
			case 'alertTRIPLE':
				ox = 150;
				oy = 56;
				flashAlpha = 0.5875;
				level = 3;
			case 'alertDOUBLE':
				ox = 70;
				oy = 5;
				flashAlpha = 0.5105;
				level = 2;
			case 'alertQUINT':
				target = alert5;
				flashAlpha = 0.63543;
				level = 5;
			case 'alertSIX':
				target = alert6;
				flashAlpha = 0.688943;
				level = 6;
			case 'alert-CARELESS':
				flashAlpha = 0.10785;
				level = 1;
			default: // 'alert'
				level = 1;
		}

		if (customAlert != null)
			target = alert; // la skin propia trae todos los niveles

		// Igual que KBDodge: el offset va al sprite que se muestra
		if (!freeAlert)
		{
			var scale:Float = getAlertScale(level);
			target.scale.set(scale, scale);
			target.updateHitbox();
			// El offset va DESPUÉS de updateHitbox(): si no, updateHitbox() lo borra
			// y cada nivel de alerta queda en una posición distinta
			target.offset.set(ox, oy);
		}

		// Solo una alerta en pantalla: se ocultan las demás antes de mostrar la nueva
		alert.visible = alert5.visible = alert6.visible = false;
		if (customAlert != null)
			alertHide.cancel();

		if (target.frames != null)
		{
			target.visible = true;
			target.alpha = (anim == 'alert-CARELESS') ? 0.25 : 1;
			target.animation.play(anim, true);
			if (customAlert != null)
				alertHide.start(KBSkins.showTime(target, 0.6) / game.playbackRate, function(_) target.visible = false);
		}

		if (vignette != null)
			vignette.alpha = flashAlpha;
		fx.matchColor(vignette, target);
		fx.pulse(0.7);
	}

	// ----------------------------------------------------------------------
	//  Ataque
	// ----------------------------------------------------------------------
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
		var px:Float = 0;
		var py:Float = 0;
		var ox:Float = 1600;
		var oy:Float = 0;
		if (sawState == 'prepare')
		{
			px = -78;
			py = 20;
			ox = -333;
		}
		saw.x = sawAnchorX + px + ClientPrefs.data.kbSawX / game.defaultCamZoom;
		saw.y = sawAnchorY + py + ClientPrefs.data.kbSawY / game.defaultCamZoom;
		saw.offset.set(ox, oy + 30);
	}

	function sawAnim(anim:String):Void
	{
		if (!ClientPrefs.data.kbSawVisible || saw.frames == null)
			return;
		sawFollow = true;
		sawState = anim;
		captureSawAnchor();
		updateSawPosition();
		saw.visible = true;
		saw.alpha = 1;
		saw.animation.play(anim, true);
		sawHide.cancel();
		if (customSaw != null && anim == 'fire')
			sawHide.start(KBSkins.showTime(saw, 0.45) / game.playbackRate, function(_) saw.visible = false);
	}

	function kbAttack(type:Int):Void
	{
		fx.pulse(1, 1);
		game.camGame.shake(0.001675, 0.5);
		game.camHUD.shake(0.001675, 0.5);

		playSnd(ATTACK_SOUNDS[type - 1], 0.65);
		sawAnim('fire');

		if (hitTimer == null)
			hitTimer = new FlxTimer();
		hitTimer.start(assist.attack(0.1) / game.playbackRate, onHitTimer);

		if (game.sawImmune)
			bfDodge();
	}

	function onHitTimer(_:FlxTimer):Void
	{
		if (dodging)
			blockedSaw = true;
		if (dodging || assist.forgives() || game.sawImmune || game.isDead)
			return;

		if (hurtTimer != null)
			hurtTimer.cancel();

		if (hitLimit <= 0)
		{
			// Golpe mortal
			playSnd('bonk', 0.765);
			game.health = -0.5;
			game.deathReason = KBDeathScreen.SAW;
			return;
		}

		hits++;
		var alive:Bool = bar.hit(hitLimit);
		doHurtsBF();
		hitLayer(hits);
		if (!alive && hits >= hitLimit && !game.practiceMode)
			game.health = -0.5;
		if (!alive && !game.practiceMode)
			game.deathReason = KBDeathScreen.SAW;
	}

	function doHurtsBF():Void
	{
		playSnd('bonk');
		playBFAnim('hurt');
		if (hurtTimer == null)
			hurtTimer = new FlxTimer();
		hurtTimer.start(0.75 / game.playbackRate, onHurtEnd);
	}

	function onHurtEnd(_:FlxTimer):Void
	{
		if (game.boyfriend != null && !dodging && game.boyfriend.getAnimationName() == 'hurt')
		{
			game.boyfriend.specialAnim = false;
			game.boyfriend.dance();
		}
	}

	function hitLayer(count:Int):Void
	{
		if (layer == null)
			return;
		layer.visible = true;
		// 0 = game over | golpe mortal = 0.9 | el resto sube de forma proporcional (con límite 4: 0.25 / 0.5 / 0.75)
		if (count <= 0)
			layer.alpha = 0.15;
		else if (count >= hitLimit)
			layer.alpha = 0.9;
		else
			layer.alpha = count / hitLimit;
	}

	override function destroy()
	{
		if (fx != null)
			fx.destroy();
		if (dodgeTimer != null)
			dodgeTimer.cancel();
		if (cooldownTimer != null)
			cooldownTimer.cancel();
		if (hitTimer != null)
			hitTimer.cancel();
		if (hurtTimer != null)
			hurtTimer.cancel();
		alertHide.cancel();
		sawHide.cancel();
		sfx.destroy();
		super.destroy();
	}
}
