package substates;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import flixel.math.FlxPoint;
import backend.Song;

/**
 * Menú "Sawblade Hits Limit". Se abre desde Freeplay, antes de cargar la canción.
 * La elección queda en ClientPrefs.data.kbHitLimit y PlayState la lee al crear el esquive.
 */
class KBLimitMenuSubState extends MusicBeatSubstate
{
	static final OPTIONS:Array<Int> = [8, 4, 0];

	static inline var COL_SPACING:Float = 0.26; // separación entre sierras (fracción del ancho)
	static inline var ARROW_GAP:Float = 125; // distancia de las flechas al centro de la 1.ª y 3.ª sierra
	static inline var ARROW_SIZE:Int = 60;
	static inline var ARROW_Y_OFF:Float = 48;

	var onChoose:Void->Void;
	var onBack:Void->Void;
	var backButton:FlxSprite;
	var index:Int = 0;
	var menuTime:Float = 0;
	var confirmed:Bool = false;
	var mouseWasVisible:Bool = false;

	var saws:Array<FlxSprite> = [];
	var nums:Array<FlxText> = [];
	var arrowL:FlxText;
	var arrowR:FlxText;

	/** Abre el menú si la canción usa sierras; si no, continúa directo. */
	public static function openIfNeeded(parent:flixel.FlxState, songFolder:String, chartName:String, onDone:Void->Void, onCancel:Void->Void):Void
	{
		if ((ClientPrefs.data.kbDodge || ClientPrefs.data.kbDodge2) && songHasKB(songFolder, chartName))
		{
			var wasUpdating:Bool = parent.persistentUpdate;
			parent.persistentUpdate = false;
			parent.openSubState(new KBLimitMenuSubState(onDone, function()
			{
				parent.persistentUpdate = wasUpdating;
				onCancel();
			}));
		}
		else
			onDone();
	}

	static var kbCache:Map<String, Bool> = [];

	static function songHasKB(songFolder:String, chartName:String):Bool
	{
		var key:String = '${Mods.currentModDirectory}/$songFolder/$chartName';
		var found:Null<Bool> = kbCache.get(key);
		if (found == null)
		{
			found = scanForKB(songFolder, chartName);
			kbCache.set(key, found);
		}
		return found;
	}

	static function scanForKB(songFolder:String, chartName:String):Bool
	{
		for (file in [chartName, 'events', 'saws-events', 'cam-events'])
		{
			var chart = null;
			try
			{
				chart = Song.getChart(file, songFolder);
			}
			catch (e:Dynamic)
			{
			}
			if (chart == null || chart.events == null)
				continue;
			for (event in chart.events)
			{
				var list:Array<Dynamic> = event[1];
				for (data in list)
					if (Std.string(data[0]).indexOf('KB_') == 0)
						return true;
			}
		}
		return false;
	}

	public function new(onChoose:Void->Void, onBack:Void->Void)
	{
		super();
		this.onChoose = onChoose;
		this.onBack = onBack;
	}

	function colX(i:Int):Float
	{
		return FlxG.width * (0.5 + (i - 1) * COL_SPACING);
	}

	function makeText(x:Float, y:Float, width:Float, text:String, size:Int):FlxText
	{
		var t:FlxText = new FlxText(x, y, width, text, size);
		t.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		t.borderSize = 2;
		t.scrollFactor.set();
		return t;
	}

	override function create()
	{
		super.create();

		mouseWasVisible = FlxG.mouse.visible;
		FlxG.mouse.visible = true;

		var w:Float = FlxG.width;
		var h:Float = FlxG.height;

		// Recuerda la última opción elegida
		index = OPTIONS.indexOf(ClientPrefs.data.kbHitLimit);
		if (index < 0)
			index = 0;

		var bg:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		bg.scale.set(w, h);
		bg.updateHitbox();
		bg.alpha = 0.8;
		bg.scrollFactor.set();
		add(bg);

		// Botón para volver (arriba a la izquierda)
		backButton = new FlxSprite(20, 20).makeGraphic(170, 60, 0xFFB02020);
		backButton.scrollFactor.set();
		add(backButton);
		add(makeText(20, 34, 170, '< BACK', 28));

		add(makeText(0, h / 2 - 210, w, 'Sawblade Hits Limit:', 44));
		add(makeText(0, h / 2 + 190, w, '< >  /  tap arrows: choose     ENTER  /  tap saw: confirm', 22));

		for (i in 0...3)
		{
			var n:Int = OPTIONS[i];
			var cx:Float = colX(i);

			// 8 golpes = Sawblade_8_Hits | 4 golpes = Sawblade_4_Hits | 0 = Sawblade_0_Hits (misma carpeta "hazard/")
			var saw:FlxSprite = new FlxSprite();
			var g = Paths.image('hazard/Sawblade_' + n + '_Hits');
			if (g != null)
				saw.loadGraphic(g);
			else
				saw.makeGraphic(120, 120, FlxColor.GRAY);
			// Tamaño fijo, para que un PNG grande no tape los textos
			saw.setGraphicSize(180, 180);
			saw.updateHitbox();
			saw.antialiasing = ClientPrefs.data.antialiasing;
			saw.scrollFactor.set();
			saw.x = cx - saw.width / 2;
			saw.y = h / 2 - saw.height / 2 - 30;
			saws.push(saw);
			add(saw);

			var num:FlxText = makeText(cx - 150, h / 2 + 80, 300, Std.string(n), 60);
			nums.push(num);
			add(num);
		}

		// Flechas verdes a los costados del 8 (izquierda) y del 0 (derecha)
		var arrowY:Float = h / 2 + ARROW_Y_OFF;
		arrowL = makeText(colX(0) - ARROW_GAP - 50, arrowY, 100, '<', ARROW_SIZE);
		arrowR = makeText(colX(2) + ARROW_GAP - 50, arrowY, 100, '>', ARROW_SIZE);
		for (a in [arrowL, arrowR])
		{
			a.color = 0xFF00FF00;
			a.borderSize = 3;
			add(a);
		}

		refresh();
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
	}

	/** Sin giro ni cambio de tamaño: solo se resalta la opción elegida con la opacidad. */
	function refresh():Void
	{
		for (i in 0...3)
		{
			var a:Float = (i == index) ? 1 : 0.4;
			saws[i].alpha = a;
			nums[i].alpha = a;
		}
		arrowL.alpha = index > 0 ? 1 : 0.3;
		arrowR.alpha = index < 2 ? 1 : 0.3;
	}

	function move(dir:Int):Void
	{
		var n:Int = Std.int(Math.max(0, Math.min(2, index + dir)));
		if (n == index)
			return;
		index = n;
		FlxG.sound.play(Paths.sound('scrollMenu'));
		refresh();
	}

	function confirm():Void
	{
		if (confirmed)
			return;
		confirmed = true;

		var n:Int = OPTIONS[index];
		ClientPrefs.data.kbHitLimit = n;
		ClientPrefs.saveSettings();

		FlxG.sound.play(Paths.sound('confirmMenu'));
		close();

		// No se llama close(): el cambio de estado se encarga de cerrar el menú
		onChoose();
	}

	function goBack():Void
	{
		if (confirmed)
			return;
		confirmed = true;

		FlxG.sound.play(Paths.sound('cancelMenu'));
		close();
		onBack();
	}

	override function destroy()
	{
		FlxG.mouse.visible = mouseWasVisible;
		super.destroy();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (confirmed)
			return;

		// Evita que el toque/tecla que abrió la canción confirme el menú sin querer.
		menuTime += elapsed;
		if (menuTime <= 0.3)
			return;

		if (controls.BACK)
			goBack();
		else if (controls.UI_LEFT_P)
			move(-1);
		else if (controls.UI_RIGHT_P)
			move(1);
		else if (controls.ACCEPT)
			confirm();
		else if (pointerJustPressed())
			handlePointer();
	}

	function pointerJustPressed():Bool
	{
		#if FLX_TOUCH
		for (t in FlxG.touches.list)
			if (t.justPressed)
				return true;
		#end
		return FlxG.mouse.justPressed;
	}

	function pointerPos():FlxPoint
	{
		#if FLX_TOUCH
		for (t in FlxG.touches.list)
			if (t.justPressed)
				return t.getScreenPosition(camera);
		#end
		return FlxG.mouse.getScreenPosition(camera);
	}

	function handlePointer():Void
	{
		var p:FlxPoint = pointerPos();
		var mx:Float = p.x;
		var my:Float = p.y;
		p.put();

		var h:Float = FlxG.height;

		if (mx >= backButton.x && mx <= backButton.x + backButton.width && my >= backButton.y && my <= backButton.y + backButton.height)
		{
			goBack();
			return;
		}

		// Flechas verdes: cambian la opción (zona de toque generosa)
		var arrowCY:Float = h / 2 + ARROW_Y_OFF + ARROW_SIZE * 0.6;
		if (my > arrowCY - 70 && my < arrowCY + 70)
		{
			if (Math.abs(mx - (colX(0) - ARROW_GAP)) < 70)
			{
				move(-1);
				return;
			}
			else if (Math.abs(mx - (colX(2) + ARROW_GAP)) < 70)
			{
				move(1);
				return;
			}
		}

		// Tocar una sierra o su número la selecciona; tocarla otra vez confirma
		for (i in 0...3)
		{
			var saw:FlxSprite = saws[i];
			if (mx >= saw.x && mx <= saw.x + saw.width && my >= saw.y && my <= nums[i].y + nums[i].height)
			{
				if (i == index)
					confirm();
				else
					move(i - index);
				return;
			}
		}
	}
}
