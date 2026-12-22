package objects;

import flixel.FlxG;
import flixel.addons.display.FlxBackdrop;
import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;

/**
 * Niebla sin shaders: una textura de ruido repetible que se desplaza.
 * Es más ligera en móvil y no puede fallar al compilar en la GPU.
 */
class FogOverlay extends FlxBackdrop
{
	static inline var SIZE:Int = 256;
	static inline var KEY:String = 'kb_fog_noise';

	public function new()
	{
		super(makeGraphicFog());
		scale.set(4, 4);
		updateHitbox();
		scrollFactor.set();
		antialiasing = true; // suaviza la textura al agrandarla
		velocity.set(30, 6);
	}

	static function makeGraphicFog():FlxGraphic
	{
		var cached:FlxGraphic = FlxG.bitmap.get(KEY);
		if (cached != null && cached.bitmap != null)
			return cached;

		// Cada capa usa una cuadrícula que se repite, así no se ven cortes entre copias
		var grids:Array<Array<Float>> = [];
		var sizes:Array<Int> = [4, 8, 16];
		for (n in sizes)
			grids.push([for (i in 0...n * n) Math.random()]);

		var bmp = new BitmapData(SIZE, SIZE, true, 0);
		bmp.lock();
		for (y in 0...SIZE)
		{
			for (x in 0...SIZE)
			{
				var v:Float = sample(grids[0], sizes[0], x, y) * 0.57
					+ sample(grids[1], sizes[1], x, y) * 0.29
					+ sample(grids[2], sizes[2], x, y) * 0.14;
				var a:Int = Std.int(Math.max(0, Math.min(1, (v - 0.2) * 1.5)) * 200);
				bmp.setPixel32(x, y, (a << 24) | 0xD1D6E0);
			}
		}
		bmp.unlock();
		return FlxG.bitmap.add(bmp, false, KEY);
	}

	static function sample(grid:Array<Float>, n:Int, x:Int, y:Int):Float
	{
		var fx:Float = x * n / SIZE;
		var fy:Float = y * n / SIZE;
		var x0:Int = Std.int(fx);
		var y0:Int = Std.int(fy);
		var tx:Float = fx - x0;
		var ty:Float = fy - y0;
		tx = tx * tx * (3 - 2 * tx);
		ty = ty * ty * (3 - 2 * ty);
		var x1:Int = (x0 + 1) % n;
		var y1:Int = (y0 + 1) % n;
		var top:Float = grid[y0 * n + x0] * (1 - tx) + grid[y0 * n + x1] * tx;
		var bottom:Float = grid[y1 * n + x0] * (1 - tx) + grid[y1 * n + x1] * tx;
		return top * (1 - ty) + bottom * ty;
	}
}
