package substates;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import flixel.math.FlxPoint;

/**
 * Menú "Sawblade Hits Limit" (portado de MenuCantidad.lua).
 *
 * PlayState lo abre justo antes de la cuenta regresiva cuando hay un KB Dodge activo
 * (KBDodge o KBDodge2) y, al confirmar, aplica el límite elegido a ese esquive y arranca la cuenta.
 *
 * Opciones: 8 golpes | 4 golpes | 0 (instakill). Se recuerda la última elección (ClientPrefs.data.kbHitLimit).
 * Controles: izquierda/derecha (o A/D) para elegir, ENTER/SPACE para confirmar,
 * o tocar las flechas verdes y luego tocar la sierra seleccionada.
 */
class KBLimitMenuSubState extends MusicBeatSubstate
{
	static final OPTIONS:Array<Int> = [8, 4, 0];

	static inline var COL_SPACING:Float = 0.26; // separación entre sierras (fracción del ancho)
	static inline var ARROW_GAP:Float = 125; // distancia de las flechas al centro de la 1.ª y 3.ª sierra
	static inline var ARROW_SIZE:Int = 60;
	static inline var ARROW_Y_OFF:Float = 48;

	var onChoose:Int->Void;
	var index:Int = 0;
	var menuTime:Float = 0;
	var confirmed:Bool = false;

	var saws:Array<FlxSprite> = [];
	var nums:Array<FlxText> = [];
	var arrowL:FlxText;
	var arrowR:FlxText;

	public function new(onChoose:Int->Void)
	{
		super();
		this.onChoose = onChoose;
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

		// Un instante después, para no arrancar la cuenta regresiva dentro del update del substate.
		var cb:Int->Void = onChoose;
		new FlxTimer().start(0.1, function(_) cb(n));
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

		if (controls.UI_LEFT_P)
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

		var w:Float = FlxG.width;
		var h:Float = FlxG.height;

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

		// Tocar la sierra ya seleccionada confirma (tocar otra no hace nada)
		if (my > h / 2 - 160 && my < h / 2 + 170)
		{
			var col:Int = 0;
			if (mx > w * (0.5 + COL_SPACING / 2))
				col = 2;
			else if (mx > w * (0.5 - COL_SPACING / 2))
				col = 1;
			if (col == index)
				confirm();
		}
	}
}
