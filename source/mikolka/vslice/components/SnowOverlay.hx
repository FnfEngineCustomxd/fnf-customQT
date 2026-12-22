package mikolka.vslice.components;

import flixel.FlxG;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;

private class Flake
{
	public var bmp:Bitmap;
	public var speed:Float;
	public var sway:Float;
	public var swaySpeed:Float;
	public var phase:Float;
	public var baseX:Float;

	public function new(bmp:Bitmap)
	{
		this.bmp = bmp;
	}
}

/**
 * Capa global de bolitas blancas estilo nieve.
 * Se agrega una sola vez en Main.hx y se muestra en todos los menus.
 * Se activa/desactiva con ClientPrefs.data.menuSnow
 */
class SnowOverlay extends Sprite
{
	/** true = las bolitas suben desde abajo, false = caen desde arriba */
	static inline var RISE:Bool = false;

	static inline var COUNT:Int = #if mobile 35 #else 100 #end;

	var flakes:Array<Flake> = [];
	var lastTime:Float;

	public function new()
	{
		super();
		mouseEnabled = false;
		mouseChildren = false;

		// Un solo circulo compartido por todas las particulas
		var shape = new Shape();
		shape.graphics.beginFill(0xFFFFFF);
		shape.graphics.drawCircle(8, 8, 8);
		shape.graphics.endFill();
		var dot = new BitmapData(16, 16, true, 0x00000000);
		dot.draw(shape);

		for (i in 0...COUNT)
		{
			var bmp = new Bitmap(dot, AUTO, true);
			var f = new Flake(bmp);
			var size = 0.3 + Math.random() * 0.6; // diametro de ~5 a ~14 px
			bmp.scaleX = bmp.scaleY = size;
			bmp.alpha = 0.4 + Math.random() * 0.5;
			f.speed = 30 + size * 90; // las grandes van mas rapido
			f.sway = 10 + Math.random() * 30;
			f.swaySpeed = 0.5 + Math.random() * 1.5;
			f.phase = Math.random() * Math.PI * 2;
			f.baseX = Math.random() * FlxG.width;
			bmp.y = Math.random() * FlxG.height; // ya empieza repartida por la pantalla
			addChild(bmp);
			flakes.push(f);
		}

		visible = false;
		lastTime = haxe.Timer.stamp();
		addEventListener(Event.ENTER_FRAME, onFrame);
	}

	/** Oculta la nieve solo durante el gameplay (la pausa si la muestra) */
	static function inGameplay():Bool
	{
		var s = FlxG.state;
		return s != null && Std.isOfType(s, states.PlayState) && s.subState == null;
	}

	function onFrame(_:Event):Void
	{
		var now = haxe.Timer.stamp();
		var dt = Math.min(now - lastTime, 0.1);
		lastTime = now;

		var show = ClientPrefs.data.menuSnow && !inGameplay();
		if (visible != show)
			visible = show;
		if (!show)
			return;

		// FlxG.game no escala a sus hijos: hay que aplicar la escala de la ventana
		scaleX = FlxG.scaleMode.scale.x;
		scaleY = FlxG.scaleMode.scale.y;

		var w:Float = FlxG.width;
		var h:Float = FlxG.height;

		for (f in flakes)
		{
			var b = f.bmp;
			f.phase += dt * f.swaySpeed;
			b.x = f.baseX + Math.sin(f.phase) * f.sway;

			if (RISE)
			{
				b.y -= f.speed * dt;
				if (b.y < -b.height)
				{
					b.y = h + 2;
					f.baseX = Math.random() * w;
				}
			}
			else
			{
				b.y += f.speed * dt;
				if (b.y > h)
				{
					b.y = -b.height;
					f.baseX = Math.random() * w;
				}
			}
		}
	}
}
