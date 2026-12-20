package backend.ui.md3;

import flixel.FlxSprite;
import flixel.util.FlxColor;
import openfl.display.CapsStyle;
import openfl.display.Graphics;
import openfl.display.JointStyle;
import openfl.display.LineScaleMode;
import openfl.display.Shape;

enum WavyProgressType
{
	CIRCULAR;
	LINEAR;
}

/**
 * Material-3 style wavy progress indicator (circular or linear).
 * - `indeterminate = true`: animated spinning/stretching wavy arc.
 * - `indeterminate = false`: shows `value` (0..1).
 * For CIRCULAR, `size` is the diameter. For LINEAR, `size` is the width.
 */
class MaterialWavyProgressIndicator extends FlxSprite
{
	public var indeterminate:Bool = false;
	public var value:Float = 0;
	public var progressColor:FlxColor = 0xFFB8C4FF;
	public var trackColor:FlxColor = 0x33FFFFFF;
	public var indicatorType(default, null):WavyProgressType;

	var extent:Float;
	var shape:Shape = new Shape();
	var time:Float = 0;

	static inline var WAVES:Int = 8;

	public function new(x:Float = 0, y:Float = 0, type:WavyProgressType = CIRCULAR, size:Float = 48)
	{
		super(x, y);
		indicatorType = type;
		extent = size;
		scrollFactor.set();

		var w:Int = Std.int(Math.max(8, size));
		var h:Int = switch (type)
		{
			case CIRCULAR: w;
			case LINEAR: Std.int(Math.max(12, size * 0.12));
		};
		makeGraphic(w, h, FlxColor.TRANSPARENT, true);
		redraw();
	}

	override function update(elapsed:Float):Void
	{
		time += elapsed;
		redraw();
		super.update(elapsed);
	}

	function redraw():Void
	{
		var g:Graphics = shape.graphics;
		g.clear();
		switch (indicatorType)
		{
			case CIRCULAR:
				drawCircular(g);
			case LINEAR:
				drawLinear(g);
		}
		pixels.fillRect(pixels.rect, 0x00000000);
		pixels.draw(shape, null, null, null, null, true);
		dirty = true;
	}

	inline function clamp01(v:Float):Float
		return v < 0 ? 0 : (v > 1 ? 1 : v);

	function styleTrack(g:Graphics, stroke:Float):Void
		g.lineStyle(stroke, trackColor.rgb, trackColor.alphaFloat, false, LineScaleMode.NORMAL, CapsStyle.ROUND, JointStyle.ROUND);

	function styleProgress(g:Graphics, stroke:Float):Void
		g.lineStyle(stroke, progressColor.rgb, progressColor.alphaFloat, false, LineScaleMode.NORMAL, CapsStyle.ROUND, JointStyle.ROUND);

	function drawCircular(g:Graphics):Void
	{
		var stroke:Float = Math.max(3, extent * 0.08);
		var amp:Float = stroke * 0.55;
		var c:Float = extent * 0.5;
		var radius:Float = c - stroke - amp - 1;
		if (radius <= 0)
			return;

		styleTrack(g, stroke);
		g.drawCircle(c, c, radius);

		var start:Float;
		var sweep:Float;
		if (indeterminate)
		{
			start = time * Math.PI * 2 * 0.6 - Math.PI * 0.5;
			sweep = Math.PI * 2 * (0.25 + 0.5 * (0.5 + 0.5 * Math.sin(time * Math.PI * 2 * 0.45)));
		}
		else
		{
			start = -Math.PI * 0.5;
			sweep = Math.PI * 2 * clamp01(value);
		}
		if (sweep < 0.001)
			return;

		styleProgress(g, stroke);
		var steps:Int = Std.int(Math.max(8, Math.ceil(sweep / (Math.PI * 2) * 160)));
		for (i in 0...steps + 1)
		{
			var a:Float = start + sweep * (i / steps);
			var r:Float = radius + amp * Math.sin(a * WAVES - time * Math.PI * 2 * 0.8);
			var px:Float = c + Math.cos(a) * r;
			var py:Float = c + Math.sin(a) * r;
			if (i == 0)
				g.moveTo(px, py);
			else
				g.lineTo(px, py);
		}
	}

	function drawLinear(g:Graphics):Void
	{
		var h:Float = height;
		var stroke:Float = Math.max(3, h * 0.3);
		var amp:Float = Math.max(1, (h - stroke) * 0.4);
		var x0:Float = stroke;
		var x1:Float = extent - stroke;
		var mid:Float = h * 0.5;
		if (x1 <= x0)
			return;

		styleTrack(g, stroke);
		g.moveTo(x0, mid);
		g.lineTo(x1, mid);

		var from:Float;
		var to:Float;
		if (indeterminate)
		{
			var t:Float = (time * 0.7) % 1.0;
			var len:Float = 0.35;
			from = (t * (1 + len)) - len;
			to = from + len;
			from = clamp01(from);
			to = clamp01(to);
		}
		else
		{
			from = 0;
			to = clamp01(value);
		}
		if (to - from < 0.001)
			return;

		styleProgress(g, stroke);
		var span:Float = x1 - x0;
		var steps:Int = Std.int(Math.max(8, Math.ceil((to - from) * span / 3)));
		for (i in 0...steps + 1)
		{
			var px:Float = x0 + span * (from + (to - from) * (i / steps));
			var py:Float = mid + amp * Math.sin(px * 0.35 - time * Math.PI * 2 * 0.8);
			if (i == 0)
				g.moveTo(px, py);
			else
				g.lineTo(px, py);
		}
	}

	override function destroy():Void
	{
		shape = null;
		super.destroy();
	}
}
