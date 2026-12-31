package substates;

import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import objects.Character;
import objects.KBSkins;
import objects.KBDodge;

/**
 * Editor de posición de las alertas O de las sierras KB.
 * Se arrastra desde cualquier parte de la pantalla, o se usan los botones / flechas.
 * SAVE (o ACCEPT) guarda; CANCEL (o BACK) deja la posición como estaba.
 * La sierra se ve como en partida (escenario por defecto, cámara en el boyfriend),
 * con los botones PREPARE y ATTACK.
 */
class KBPositionSubState extends MusicBeatSubstate
{
	var moveSaw:Bool;
	var preview:FlxSprite;
	var info:FlxText;
	var buttons:Array<{bg:FlxSprite, action:String}> = [];

	var startX:Float;
	var startY:Float;
	var freeAlert:Bool = false;
	var freeSaw:Bool = false;
	var dragging:Bool = false;
	var lastX:Float = 0;
	var lastY:Float = 0;
	var holdTime:Float = 0;
	var wait:Int = 5; // ignora el toque que abrió el menú
	// Para alertas: nivel actual en preview (1..6)
	var alertLevel:Int = 1;

	public function new(moveSaw:Bool)
	{
		super();
		this.moveSaw = moveSaw;
		startX = moveSaw ? ClientPrefs.data.kbSawX : ClientPrefs.data.kbAlertX;
		startY = moveSaw ? ClientPrefs.data.kbSawY : ClientPrefs.data.kbAlertY;
	}

	static inline var STAGE_ZOOM:Float = 0.9; // zoom del escenario por defecto

	var uiCam:flixel.FlxCamera;
	var stageCam:flixel.FlxCamera;
	var bf:Character;
	var sawState:String = 'prepare';
	var replayWait:Float = 0;
	var mouseWasVisible:Bool = false;

	override function create()
	{
		super.create();
		preview = new FlxSprite();
		if (moveSaw)
		{
			makeStage();
			makeSaw();
		}
		else
		{
			add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF101018));
			makeAlert();
		}
		add(preview);

		info = makeText(0, 30, FlxG.width, 28);
		info.setBorderStyle(OUTLINE, FlxColor.BLACK, 2);
		if (moveSaw)
		{
			makeButton(FlxG.width - 420, FlxG.height - 140, 0xFF7040A0, 'PREPARE');
			makeButton(FlxG.width - 210, FlxG.height - 140, 0xFFA04070, 'ATTACK');
		}
		else
		{
			// Selector de nivel de alerta (1..6)
			makeButton(FlxG.width - 420, FlxG.height - 140, 0xFF7040A0, 'LEVEL-');
			makeButton(FlxG.width - 210, FlxG.height - 140, 0xFF7040A0, 'LEVEL+');
		}

		makeButton(130, FlxG.height - 210, 0xFF2040A0, 'UP');
		makeButton(30, FlxG.height - 140, 0xFF2040A0, 'LEFT');
		makeButton(230, FlxG.height - 140, 0xFF2040A0, 'RIGHT');
		makeButton(130, FlxG.height - 70, 0xFF2040A0, 'DOWN');
		// Botones de escala (solo para alertas)
		if (!moveSaw)
		{
			makeButton(FlxG.width - 840, FlxG.height - 140, 0xFF4080A0, 'SIZE-');
			makeButton(FlxG.width - 840, FlxG.height - 70, 0xFF4080A0, 'SIZE+');
		}
		makeButton(FlxG.width - 630, FlxG.height - 70, 0xFFB02020, 'RESET');
		makeButton(FlxG.width - 420, FlxG.height - 70, 0xFF606060, 'CANCEL');
		makeButton(FlxG.width - 210, FlxG.height - 70, 0xFF208030, 'SAVE');

		refresh();
		// Cámara propia por encima de todo: Opciones oculta funnyCam al abrir submenús
		uiCam = new flixel.FlxCamera();
		uiCam.bgColor.alpha = 0;
		FlxG.cameras.add(uiCam, false);
		cameras = [uiCam];
		mouseWasVisible = FlxG.mouse.visible;
		#if desktop
		FlxG.mouse.visible = true;
		#end
		if (moveSaw)
			fitView();
	}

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

	function makeAlert():Void
	{
		var custom = KBSkins.load(KBSkins.ALERT);
		freeAlert = custom != null && !KBSkins.isOriginalLayout(custom, KBSkins.ALERT);
		preview.frames = custom != null ? custom : Paths.getSparrowAtlas('hazard/qt-port/attack_alert_NEW');
		if (freeAlert)
		{
			KBSkins.addAlertAnims(preview, custom, ['1', '2', '3', '4', '5', '6']);
			preview.animation.play(Std.string(alertLevel));
			preview.animation.pause();
			KBSkins.fit(preview, 450);
		}
		else if (preview.frames != null)
		{
			var scale:Float = getAlertScale(alertLevel);
			preview.scale.set(scale, scale);
			preview.updateHitbox();
			preview.offset.set(0, 0);
			// Animaciones por defecto para cada nivel
			preview.animation.addByPrefix('1', 'kb_attack_animation_alert-single', 24, false);
			preview.animation.addByPrefix('2', 'kb_attack_animation_alert-double', 24, false);
			preview.animation.addByPrefix('3', 'kb_attack_animation_alert-triple', 24, false);
			preview.animation.addByPrefix('4', 'kb_attack_animation_alert-quad', 24, false);
			preview.animation.addByPrefix('5', 'Attack_alert-QN', 24, false);
			preview.animation.addByPrefix('6', 'Attack_alert-DS', 24, false);
			preview.animation.play(Std.string(alertLevel));
			preview.animation.pause();
		}
		else
			preview.makeGraphic(250, 200, FlxColor.RED);
	}

	function makeStage():Void
	{
		stageCam = new flixel.FlxCamera();
		stageCam.bgColor = 0xFF101018;
		stageCam.zoom = STAGE_ZOOM;
		FlxG.cameras.add(stageCam, false); // antes que uiCam: queda debajo

		addBackground('stageback', -600, -200, 0.9, 1);
		addBackground('stagefront', -650, 600, 0.9, 1.1);

		bf = new Character(770, 100, 'bf', true);
		bf.x += bf.positionArray[0];
		bf.y += bf.positionArray[1];
		bf.cameras = [stageCam];
		add(bf);

		// Mismo encuadre que PlayState al enfocar al boyfriend
		var mid = bf.getMidpoint();
		var focusX:Float = mid.x - 100 - bf.cameraPosition[0];
		var focusY:Float = mid.y - 100 + bf.cameraPosition[1];
		stageCam.scroll.set(focusX - stageCam.width / 2, focusY - stageCam.height / 2);
		makeFrame(focusX, focusY);
		mid.put();
	}

	function addBackground(name:String, x:Float, y:Float, scroll:Float, scale:Float):Void
	{
		var graphic = Paths.image(name);
		if (graphic == null)
			return;
		var spr:FlxSprite = new FlxSprite(x, y).loadGraphic(graphic);
		spr.scrollFactor.set(scroll, scroll);
		spr.scale.set(scale, scale);
		spr.updateHitbox();
		spr.antialiasing = ClientPrefs.data.antialiasing;
		spr.cameras = [stageCam];
		add(spr);
	}

	function makeSaw():Void
	{
		var custom = KBSkins.load(KBSkins.SAW);
		preview.frames = custom != null ? custom : Paths.getSparrowAtlas('hazard/qt-port/attackv6');
		preview.cameras = [stageCam];
		preview.antialiasing = ClientPrefs.data.antialiasing;
		if (preview.frames == null)
		{
			preview.makeGraphic(180, 180, FlxColor.GRAY);
			return;
		}
		// Mismo tamaño que en KBDodge / KBDodge2
		preview.scale.set(1.15, 1.15);
		if (custom != null)
		{
			KBSkins.addSawAnims(preview, custom);
			freeSaw = !KBSkins.isOriginalLayout(custom, KBSkins.SAW);
			if (freeSaw)
				KBSkins.fit(preview, 700);
		}
		else
		{
			preview.animation.addByPrefix('fire', 'kb_attack_animation_fire', 24, false);
			preview.animation.addByPrefix('prepare', 'kb_attack_animation_prepare', 24, false);
		}
		preview.animation.play(sawState, true);
	}

	function showSaw(state:String):Void
	{
		sawState = state;
		replayWait = 0;
		preview.animation.play(state, true);
		refresh();
		fitView();
	}

	/** Aleja la cámara hasta que se vean completos la sierra (toda su animación) y BF. */
	function fitView():Void
	{
		var minX:Float = bf.x;
		var minY:Float = bf.y;
		var maxX:Float = bf.x + bf.width;
		var maxY:Float = bf.y + bf.height;

		var anim = preview.animation.curAnim;
		if (anim != null)
			for (index in anim.frames)
			{
				var frame = preview.frames.frames[index];
				var rotated:Bool = frame.angle != flixel.graphics.frames.FlxFrame.FlxFrameAngle.ANGLE_0;
				var w:Float = rotated ? frame.frame.height : frame.frame.width;
				var h:Float = rotated ? frame.frame.width : frame.frame.height;
				var left:Float = preview.x - preview.offset.x + preview.origin.x + (frame.offset.x - preview.origin.x) * preview.scale.x;
				var top:Float = preview.y - preview.offset.y + preview.origin.y + (frame.offset.y - preview.origin.y) * preview.scale.y;
				minX = Math.min(minX, left);
				minY = Math.min(minY, top);
				maxX = Math.max(maxX, left + w * preview.scale.x);
				maxY = Math.max(maxY, top + h * preview.scale.y);
			}

		// Deja libre arriba el texto y abajo los botones
		var zoom:Float = Math.min(FlxG.width * 0.94 / (maxX - minX), FlxG.height * 0.6 / (maxY - minY));
		stageCam.zoom = Math.min(zoom, STAGE_ZOOM);
		stageCam.scroll.set((minX + maxX) / 2 - stageCam.width / 2, (minY + maxY) / 2 - stageCam.height / 2);
	}

	/** Recuadro con lo que se ve de verdad en la partida. */
	function makeFrame(centerX:Float, centerY:Float):Void
	{
		var w:Int = Std.int(FlxG.width / STAGE_ZOOM);
		var h:Int = Std.int(FlxG.height / STAGE_ZOOM);
		var x:Float = centerX - w / 2;
		var y:Float = centerY - h / 2;
		for (side in [[x, y, w, 8], [x, y + h - 8, w, 8], [x, y, 8, h], [x + w - 8, y, 8, h]])
		{
			var line:FlxSprite = new FlxSprite(side[0], side[1]).makeGraphic(Std.int(side[2]), Std.int(side[3]), 0x99FFFFFF);
			line.cameras = [stageCam];
			add(line);
		}
	}

	/** Igual que updateSawPosition() de KBDodge. */
	function placeSaw(x:Float, y:Float):Void
	{
		var dx:Float = x / STAGE_ZOOM;
		var dy:Float = y / STAGE_ZOOM;
		if (freeSaw)
		{
			preview.setPosition(bf.x + (bf.width - preview.width) / 2 + dx, bf.y + (bf.height - preview.height) / 2 + dy);
			return;
		}
		var preparing:Bool = sawState == 'prepare';
		preview.x = bf.x + (bf.width * 0.5) - 1900 + (preparing ? -78 : 0) + dx;
		preview.y = bf.y + (bf.height * 0.4) + 18 + (preparing ? 20 : 0) + dy;
		preview.offset.set(preparing ? -333 : 1600, 30);
	}

	function makeText(x:Float, y:Float, width:Float, size:Int):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, '', size);
		text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER);
		add(text);
		return text;
	}

	function makeButton(x:Float, y:Float, color:FlxColor, label:String):Void
	{
		var bg:FlxSprite = new FlxSprite(x, y).makeGraphic(190, 60, color);
		add(bg);
		makeText(x, y + 17, 190, 24).text = label;
		buttons.push({bg: bg, action: label});
	}

	function refresh():Void
	{
		var x:Float = moveSaw ? ClientPrefs.data.kbSawX : ClientPrefs.data.kbAlertX;
		var y:Float = moveSaw ? ClientPrefs.data.kbSawY : ClientPrefs.data.kbAlertY;

		if (moveSaw)
			placeSaw(x, y);
		else if (freeAlert)
		{
			// Cambiar animación al nivel actual
			if (preview.animation.getByName(Std.string(alertLevel)) != null)
			{
				preview.animation.play(Std.string(alertLevel));
				preview.animation.pause();
			}
			KBSkins.placeAlert(preview);
		}
		else if (preview.frames != null)
		{
			// Cambiar animación y escala al nivel actual
			if (preview.animation.getByName(Std.string(alertLevel)) != null)
			{
				preview.animation.play(Std.string(alertLevel));
				preview.animation.pause();
			}
			var scale:Float = getAlertScale(alertLevel);
			preview.scale.set(scale, scale);
			preview.updateHitbox();
			// Mismo orden que KBDodge.showAlert(): el offset SIEMPRE después de updateHitbox(),
			// así la preview se ve exactamente como en la partida
			preview.offset.set(KBDodge.ALERT_OFFSETS[alertLevel - 1][0], KBDodge.ALERT_OFFSETS[alertLevel - 1][1]);
			preview.setPosition(FlxG.width - 770 + x, 205 + y);
		}

		var levelInfo:String = '';
		var scaleInfo:String = '';
		if (!moveSaw)
		{
			levelInfo = '\nLevel: ${alertLevel} (LEVEL+/- to change)';
			if (!freeAlert)
			{
				var scale:Float = getAlertScale(alertLevel);
				scaleInfo = '\nScale: ${scale} (SIZE+/- to change)';
			}
		}
		info.text = (moveSaw ? 'MOVE SAWBLADES - ' + (sawState == 'fire' ? 'ATTACK' : 'PREPARE') : 'MOVE ALERTS') + levelInfo + scaleInfo + '\nDrag anywhere or use the buttons.\nX: ${Std.int(x)}   Y: ${Std.int(y)}';
	}

	function setOffsets(x:Float, y:Float):Void
	{
		if (moveSaw)
		{
			ClientPrefs.data.kbSawX = x;
			ClientPrefs.data.kbSawY = y;
		}
		else
		{
			ClientPrefs.data.kbAlertX = x;
			ClientPrefs.data.kbAlertY = y;
		}
		refresh();
	}

	function move(dx:Float, dy:Float):Void
	{
		if (moveSaw)
			setOffsets(ClientPrefs.data.kbSawX + dx, ClientPrefs.data.kbSawY + dy);
		else
			setOffsets(ClientPrefs.data.kbAlertX + dx, ClientPrefs.data.kbAlertY + dy);
	}

	function exit(save:Bool):Void
	{
		if (!save)
			setOffsets(startX, startY);
		ClientPrefs.saveSettings();
		FlxG.sound.play(Paths.sound(save ? 'confirmMenu' : 'cancelMenu'));
		close();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		// Repite la animación con una pausa, para verla varias veces
		if (moveSaw && preview.animation.curAnim != null && preview.animation.curAnim.finished)
		{
			replayWait += elapsed;
			if (replayWait > 0.6)
			{
				replayWait = 0;
				preview.animation.play(sawState, true);
			}
		}
		if (wait > 0)
		{
			wait--;
			return;
		}

		if (controls.BACK)
		{
			exit(false);
			return;
		}
		if (controls.ACCEPT)
		{
			exit(true);
			return;
		}
		if (controls.UI_LEFT_P)
			move(-10, 0);
		if (controls.UI_RIGHT_P)
			move(10, 0);
		if (controls.UI_UP_P)
			move(0, -10);
		if (controls.UI_DOWN_P)
			move(0, 10);

		var justPressed:Bool = FlxG.mouse.justPressed;
		var pressed:Bool = FlxG.mouse.pressed;
		var p:FlxPoint = FlxG.mouse.getScreenPosition(camera);
		#if FLX_TOUCH
		for (touch in FlxG.touches.list)
			if (touch.pressed)
			{
				justPressed = touch.justPressed;
				pressed = true;
				touch.getScreenPosition(camera, p);
				break;
			}
		#end

		var action:String = null;
		if (pressed)
			for (button in buttons)
				if (p.x >= button.bg.x && p.x <= button.bg.x + button.bg.width && p.y >= button.bg.y && p.y <= button.bg.y + button.bg.height)
					action = button.action;

		if (!pressed)
		{
			if (dragging && moveSaw)
				fitView(); // reencuadra al soltar
			dragging = false;
			holdTime = 0;
		}
		else if (dragging)
		{
			// Con la cámara alejada, el dedo y la sierra siguen moviéndose juntos
			var factor:Float = moveSaw ? STAGE_ZOOM / stageCam.zoom : 1;
			move((p.x - lastX) * factor, (p.y - lastY) * factor);
			lastX = p.x;
			lastY = p.y;
		}
		else if (action != null)
		{
			// Un toque mueve 10 px; mantener pulsado repite
			holdTime += elapsed;
			var step:Float = justPressed ? 10 : (holdTime > 0.4 ? 300 * elapsed : 0);
			switch (action)
			{
				case 'LEFT': move(-step, 0);
				case 'RIGHT': move(step, 0);
				case 'UP': move(0, -step);
				case 'DOWN': move(0, step);
				case 'PREPARE': if (justPressed) showSaw('prepare');
				case 'ATTACK': if (justPressed) showSaw('fire');
				case 'LEVEL-':
					if (!moveSaw && justPressed)
					{
						alertLevel = Std.int(Math.max(1, alertLevel - 1));
						refresh();
					}
				case 'LEVEL+':
					if (!moveSaw && justPressed)
					{
						alertLevel = Std.int(Math.min(6, alertLevel + 1));
						refresh();
					}
				case 'SIZE-':
					if (!moveSaw && justPressed)
					{
						var field:String = 'kbAlertScale${alertLevel}';
						Reflect.setField(ClientPrefs.data, field, Math.max(0.1, Reflect.field(ClientPrefs.data, field) - 0.1));
						refresh();
					}
				case 'SIZE+':
					if (!moveSaw && justPressed)
					{
						var field:String = 'kbAlertScale${alertLevel}';
						Reflect.setField(ClientPrefs.data, field, Math.min(3.0, Reflect.field(ClientPrefs.data, field) + 0.1));
						refresh();
					}
				case 'RESET':
					if (justPressed)
					{
						setOffsets(0, 0);
						if (!moveSaw)
						{
							// Reset all alert scales to default
							for (i in 1...7)
								Reflect.setField(ClientPrefs.data, 'kbAlertScale${i}', 1.5);
							alertLevel = 1;
						}
						if (moveSaw)
							fitView();
						else
							refresh();
					}
				case 'CANCEL': if (justPressed) exit(false);
				case 'SAVE': if (justPressed) exit(true);
			}
		}
		else if (justPressed)
		{
			dragging = true;
			lastX = p.x;
			lastY = p.y;
		}
		p.put();
	}

	override function destroy()
	{
		super.destroy();
		if (uiCam != null)
		{
			FlxG.mouse.visible = mouseWasVisible;
			FlxG.cameras.remove(uiCam);
			uiCam = null;
		}
		if (stageCam != null)
		{
			FlxG.cameras.remove(stageCam);
			stageCam = null;
		}
	}
}
