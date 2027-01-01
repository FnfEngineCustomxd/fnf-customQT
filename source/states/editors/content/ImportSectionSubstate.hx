package states.editors.content;

import backend.Song;
#if sys
import sys.io.File;
#end

typedef ImportItem = {beat:Float, length:Float, data:Array<Dynamic>, lane:Int, side:Int}
typedef ImportClip = {notes:Array<ImportItem>, events:Array<ImportItem>, length:Float, useNotes:Bool, useEvents:Bool, side:Int, target:Int}
// Tu canción: notas [tiempo, carril, largo], inicio de cada sección (ms, más el final) y sus beats
typedef ImportTarget = {notes:Array<Array<Float>>, times:Array<Float>, beats:Array<Float>}

/** Ventana "Importar de otra canción": elegir archivo, elegir secciones, importar. */
class ImportSectionSubstate extends MusicBeatSubstate
{
	var chart:SwagSong; // de aquí salen secciones, BPM y notas
	var srcKeys:Int = 4; // keyCount del chart elegido (multi-key)
	var extraEvents:Array<Dynamic> = []; // events.json opcional
	var targetSec:Int;
	var onImport:(ImportClip, Bool)->Void;

	static inline var CELLS:Int = 12;
	static inline var GRID_X:Int = 730;
	static inline var GRID_X2:Int = 1005;
	static inline var GRID_Y:Int = 196;
	static inline var LANE:Int = 30;
	static inline var GRID_H:Int = 470;

	var mine:ImportTarget;
	// Tiempos de la otra canción: se calculan una vez al elegir el chart
	var srcBeats:Array<Float> = [];
	var srcTimes:Array<Float> = [];
	var srcCrochets:Array<Float> = [];
	var first:Int = 0;
	var last:Int = 0;
	var anchor:Int = -1; // primer toque de un rango
	var page:Int = 0;
	var viewSec:Int = 0;
	var side:Int = 0; // 0 ambos, 1 jugador, 2 oponente, 3 sin notas
	var swap:Bool = false;
	var useEvents:Bool = true;
	var replaceOld:Bool = false;

	var cam:FlxCamera;
	var buttons:Array<{back:FlxSprite, text:FlxText, click:Void->Void}> = [];
	var cells:Array<{back:FlxSprite, text:FlxText, click:Void->Void}> = [];
	var options:Array<{back:FlxSprite, text:FlxText, click:Void->Void}> = [];
	var dots:FlxTypedGroup<FlxSprite>;
	var info:FlxText;
	var preview:FlxText;
	var viewText:FlxText;
	var targetText:FlxText;
	var destText:FlxText;
	var fileDialog:FileDialogHandler = new FileDialogHandler();
	var picking:Bool = false;
	var forEvents:Bool = false;

	public function new(targetSec:Int, mine:ImportTarget, onImport:(ImportClip, Bool)->Void)
	{
		this.mine = mine;
		this.targetSec = targetSec;
		this.onImport = onImport;
		super();
	}

	override function create()
	{
		controls.isInSubstate = true;
		cam = new FlxCamera();
		cam.bgColor = 0xF5101018;
		FlxG.cameras.add(cam, false);
		cameras = [cam];

		label(30, 16, 'IMPORTAR DE OTRA CANCIÓN', 28);
		button(30, 60, 220, 50, 'Elegir chart (.json)', () -> browse(false));
		button(262, 60, 220, 50, 'Añadir events.json', () -> browse(true));
		button(530, 60, 160, 50, 'Cancelar', close);
		info = label(30, 118, 'Paso 1: elige el chart de la otra canción.', 16);

		for (i in 0...CELLS)
			cells.push(button(30 + (i % 6) * 111, 172 + Std.int(i / 6) * 76, 105, 70, '', () -> tapSection(page * CELLS + i)));

		button(30, 328, 105, 44, '<<', () -> turnPage(-1));
		button(141, 328, 105, 44, '>>', () -> turnPage(1));
		button(252, 328, 216, 44, 'Toda la canción', () -> setRange(0, 999999));

		options.push(button(30, 386, 185, 52, '', () -> { side = (side + 1) % 4; refresh(); }));
		options.push(button(221, 386, 165, 52, '', () -> { swap = !swap; refresh(); }));
		options.push(button(392, 386, 135, 52, '', () -> { useEvents = !useEvents; refresh(); }));
		options.push(button(533, 386, 157, 52, '', () -> { replaceOld = !replaceOld; refresh(); }));

		for (i => step in [-5, -1, 1, 5])
			button(30 + i * 76 + (i > 1 ? 260 : 0), 450, 70, 48, step > 0 ? '+$step' : '$step', () -> moveTarget(step));
		targetText = label(186, 456, '', 16);

		preview = label(30, 510, '', 17);
		button(30, 648, 660, 60, 'IMPORTAR', confirm);

		viewText = label(GRID_X, 20, '', 16);
		destText = label(GRID_X2, 20, '', 16);
		button(GRID_X, 134, 100, 48, '< sec', () -> turnView(-1));
		button(GRID_X2 + 8 * LANE - 100, 134, 100, 48, 'sec >', () -> turnView(1));
		for (gx in [GRID_X, GRID_X2])
		{
			for (i in 0...8)
				rect(gx + i * LANE, GRID_Y, LANE - 2, GRID_H, i < 4 ? 0xFF26344F : 0xFF4A2A3A);
			for (i in 1...4)
				rect(gx, GRID_Y + i * GRID_H / 4, 8 * LANE, 2, 0xFF707080);
			label(gx, GRID_Y + GRID_H + 6, 'JUGADOR', 14);
			label(gx + 4 * LANE, GRID_Y + GRID_H + 6, 'OPONENTE', 14);
		}
		dots = new FlxTypedGroup<FlxSprite>();
		add(dots);

		refresh();
		super.create();
	}

	function moveTarget(step:Int)
	{
		targetSec = Std.int(FlxMath.bound(targetSec + step, 0, mine.beats.length - 1));
		refresh();
	}

	static function clock(ms:Float):String
	{
		var total:Int = Std.int(Math.max(0, ms) / 1000);
		var secs:Int = total % 60;
		return Std.int(total / 60) + ':' + (secs < 10 ? '0' : '') + secs;
	}

	function label(x:Float, y:Float, text:String, size:Int):FlxText
	{
		var txt = new FlxText(x, y, 0, text, size);
		txt.cameras = [cam];
		add(txt);
		return txt;
	}

	function rect(x:Float, y:Float, width:Int, height:Int, color:FlxColor):FlxSprite
	{
		var spr = new FlxSprite(x, y).makeGraphic(width, height, color);
		spr.cameras = [cam];
		add(spr);
		return spr;
	}

	function button(x:Float, y:Float, width:Int, height:Int, text:String, click:Void->Void)
	{
		var back = rect(x, y, width, height, FlxColor.WHITE);
		back.color = 0xFF2A2D45;
		var txt = new FlxText(x, y + height / 2 - (height > 60 ? 22 : 11), width, text, 18);
		txt.alignment = CENTER;
		txt.cameras = [cam];
		add(txt);
		var item = {back: back, text: txt, click: click};
		buttons.push(item);
		return item;
	}

	function maxSec():Int
		return chart.notes.length - 1;

	function tapSection(i:Int)
	{
		if (chart == null || i > maxSec()) return;
		viewSec = i;
		if (anchor < 0)
		{
			anchor = i;
			setRange(i, i);
		}
		else
		{
			var start:Int = anchor;
			anchor = -1;
			setRange(Std.int(Math.min(start, i)), Std.int(Math.max(start, i)));
		}
	}

	function turnPage(dir:Int)
	{
		if (chart == null) return;
		page = Std.int(FlxMath.bound(page + dir, 0, Std.int(maxSec() / CELLS)));
		refresh();
	}

	function turnView(dir:Int)
	{
		if (chart == null) return;
		viewSec = Std.int(FlxMath.bound(viewSec + dir, 0, maxSec()));
		refresh();
	}

	function setRange(a:Int, b:Int)
	{
		if (chart == null) return;
		first = Std.int(FlxMath.bound(a, 0, maxSec()));
		last = Std.int(FlxMath.bound(b, first, maxSec()));
		if (first != last) anchor = -1;
		refresh();
	}

	function browse(events:Bool)
	{
		if (picking) return;
		if (events && chart == null)
		{
			info.text = 'Primero elige el chart.';
			return;
		}
		forEvents = events;
		#if android
		var open:Dynamic = lime.system.JNI.createStaticMethod('kb/picker/KBFilePicker', 'pickJson', '(Ljava/lang/String;)V');
		open(importFolder());
		picking = true;
		#else
		if (!fileDialog.completed) return;
		fileDialog.open(() -> load(fileDialog.data, haxe.io.Path.withoutDirectory(fileDialog.path.replace('\\', '/'))));
		#end
	}

	#if android
	function importFolder():String
		return haxe.io.Path.addTrailingSlash(lime.system.System.applicationStorageDirectory) + 'chart_import';
	#end

	function load(data:String, name:String)
	{
		try
		{
			var song:SwagSong = Song.parseJSON(data, name);
			var events:Array<Dynamic> = song.events != null ? song.events : [];
			if (forEvents)
			{
				extraEvents = events;
				info.text += '\n+ $name: ${events.length} eventos';
			}
			else
			{
				if (song.notes == null || song.notes.length == 0)
					throw 'no tiene secciones';
				chart = song;
				srcKeys = Song.getKeyCount(song);
				cacheSource();
				extraEvents = [];
				first = last = viewSec = Std.int(Math.min(targetSec, song.notes.length - 1));
				page = Std.int(first / CELLS);
				anchor = -1;
				info.text = '$name: ${song.notes.length} secciones, ${song.bpm} BPM';
			}
			refresh();
		}
		catch (e:Dynamic)
			info.text = 'No se pudo leer $name: $e';
	}

	// Beat, inicio (ms) y crochet de cada sección; beats y tiempos llevan además el final
	function cacheSource()
	{
		srcBeats = [0];
		srcTimes = [0];
		srcCrochets = [];
		var bpm:Float = chart.bpm;
		for (section in chart.notes)
		{
			if (section.changeBPM) bpm = section.bpm;
			var length:Float = section.sectionBeats > 0 ? section.sectionBeats : 4;
			var crochet:Float = Conductor.calculateCrochet(bpm);
			srcCrochets.push(crochet);
			srcBeats.push(srcBeats[srcBeats.length - 1] + length);
			srcTimes.push(srcTimes[srcTimes.length - 1] + length * crochet);
		}
	}

	function beatAt(t:Float):Float
	{
		var low:Int = 0;
		var high:Int = srcCrochets.length - 1;
		while (low < high)
		{
			var mid:Int = (low + high + 1) >> 1;
			if (srcTimes[mid] > t + 1) high = mid - 1;
			else low = mid;
		}
		return srcBeats[low] + (t - srcTimes[low]) / srcCrochets[low];
	}

	// Convierte las secciones elegidas a beats, para que cuadren con cualquier BPM
	function makeClip():ImportClip
	{
		var start:Float = srcBeats[first];
		var end:Float = srcBeats[last + 1];
		var clip:ImportClip = {notes: [], events: [], length: end - start, useNotes: side != 3, useEvents: useEvents,
			side: (swap && (side == 1 || side == 2)) ? 3 - side : side, target: targetSec};
		function inRange(at:Float):Bool
			return at >= start - 0.005 && at < end - 0.005;
		function add(list:Array<ImportItem>, data:Array<Dynamic>, sustain:Float, lane:Int = 0, noteSide:Int = 0)
		{
			var at:Float = beatAt(data[0]);
			if (!inRange(at)) return;
			var length:Float = sustain > 0 ? beatAt(data[0] + sustain) - at : 0;
			list.push({beat: Math.max(0, at - start), length: length, data: data, lane: lane, side: noteSide});
		}
		if (side != 3)
			for (section in chart.notes)
				for (note in section.sectionNotes)
				{
					var rawCol:Int = Std.int(note[1]);
					if (rawCol < 0) continue;
					var keyAtTime:Int = Song.getKeyCountAtTime(chart, note[0]);
					var lane:Int = rawCol % keyAtTime;
					if (lane < 0) lane += keyAtTime;
					var noteSide:Int = rawCol < keyAtTime ? 0 : 1;
					if ((side == 1 && noteSide != 0) || (side == 2 && noteSide != 1)) continue;
					if (!inRange(beatAt(note[0]))) continue;
					var data:Array<Dynamic> = note.copy();
					var outSide:Int = noteSide;
					if (swap) outSide = 1 - outSide;
					add(clip.notes, data, data[2], lane, outSide);
				}
		if (useEvents)
		{
			for (event in (chart.events != null ? chart.events : []))
				add(clip.events, cast event, 0);
			for (event in extraEvents)
				add(clip.events, event, 0);
		}
		return clip;
	}

	// Dónde cae en TU canción un beat contado desde la sección destino
	function targetTime(beat:Float):Float
	{
		var i:Int = targetSec;
		while (i < mine.beats.length - 1 && beat >= mine.beats[i] - 0.001)
			beat -= mine.beats[i++];
		return mine.times[i] + beat / mine.beats[i] * (mine.times[i + 1] - mine.times[i]);
	}

	function refresh()
	{
		options[0].text.text = 'Copiar: ' + ['AMBOS', 'JUGADOR', 'OPONENTE', 'SIN NOTAS'][side];
		options[1].text.text = 'Cambiar de lado: ' + (swap ? 'SÍ' : 'NO');
		options[2].text.text = 'Eventos: ' + (useEvents ? 'SÍ' : 'NO');
		options[3].text.text = 'Reemplazar: ' + (replaceOld ? 'SÍ' : 'NO');

		for (i => cell in cells)
		{
			var sec:Int = page * CELLS + i;
			var exists:Bool = chart != null && sec <= maxSec();
			cell.back.visible = cell.text.visible = exists;
			if (!exists) continue;
			cell.text.text = 'Sec ${sec + 1}\n${chart.notes[sec].sectionNotes.length} notas';
			cell.back.color = (sec >= first && sec <= last) ? 0xFF2E8B57 : 0xFF2A2D45;
		}

		for (dot in dots) dot.kill();
		var myCount:Int = mine.beats.length;
		var myLength:Float = mine.times[myCount];
		targetText.text = 'Pegar en TU sección ${targetSec + 1}\n(minuto ${clock(mine.times[targetSec])})';
		if (chart == null)
		{
			preview.text = 'Tu canción dura ${clock(myLength)}.';
			viewText.text = 'ORIGEN';
			destText.text = 'TU CANCIÓN';
			return;
		}

		var clip = makeClip();
		var times = srcTimes;

		// Qué notas entran de verdad y dónde terminan
		var room:Float = 0;
		for (i in targetSec...myCount) room += mine.beats[i];
		var fit = [for (item in clip.notes) if (item.beat < room - 0.001) item];
		fit.sort((a, b) -> a.beat < b.beat ? -1 : (a.beat > b.beat ? 1 : 0));
		var lost:Int = clip.notes.length - fit.length;

		var from:Float = mine.times[targetSec];
		var to:Float = targetTime(Math.min(clip.length, room));
		var existing:Int = 0;
		for (note in mine.notes)
			if (note[0] >= from - 1 && note[0] < to - 1 && affected(Std.int(note[1]), clip.side, note[0])) existing++;

		var text:String = 'La otra dura ${clock(times[times.length - 1])}. La tuya dura ${clock(myLength)}.\n'
			+ 'COPIAS: secciones ${first + 1} a ${last + 1} (${clock(times[first])} a ${clock(times[last + 1])})\n'
			+ 'CAEN EN: ${clock(from)} a ${clock(to)} de tu canción\n';
		if (fit.length > 0)
			text += 'Primera nota: ${clock(targetTime(fit[0].beat))}. Última: ${clock(targetTime(fit[fit.length - 1].beat))}. Total: ${fit.length}\n';
		else
			text += 'No entra ninguna nota.\n';
		text += existing == 0 ? 'Esa zona está vacía.' : (replaceOld ? 'OJO: se borrarán $existing notas tuyas.' : 'Ya tienes $existing notas ahí: se juntarán.');
		if (lost > 0) text += '\nNO CABEN $lost notas: tu canción se acaba antes.';
		preview.text = text;
		drawViews(clip, times);
	}

	function affected(rawCol:Int, destSide:Int, time:Float):Bool
	{
		// Lados segun el keyCount activo en TU cancion para ese tiempo
		var myKeys:Int = Song.getKeyCountAtTime(PlayState.SONG, time);
		return destSide == 0 || (rawCol < myKeys) == (destSide == 1);
	}

	// Izquierda: lo que copias. Derecha: cómo quedará tu canción (gris = ya estaba)
	function drawViews(clip:ImportClip, times:Array<Float>)
	{
		var length:Float = times[viewSec + 1] - times[viewSec];
		var chosen:Bool = viewSec >= first && viewSec <= last;
		viewText.text = 'ORIGEN: sección ${viewSec + 1}\n${clock(times[viewSec])} a ${clock(times[viewSec + 1])}\n'
			+ '${chart.notes[viewSec].sectionNotes.length} notas' + (chosen ? ' (elegida)' : ' (no elegida)');
		for (note in chart.notes[viewSec].sectionNotes)
			noteDot(GRID_X, Std.int(note[1]), (note[0] - times[viewSec]) / length, note[2] / length, false);

		var dest:Int = targetSec + viewSec - first;
		if (dest < 0 || dest >= mine.beats.length)
		{
			destText.text = 'TU CANCIÓN\nAquí ya no hay sección.';
			return;
		}

		var start:Float = mine.times[dest];
		var size:Float = mine.times[dest + 1] - start;
		var offset:Float = 0; // beats desde la sección destino
		if (dest >= targetSec)
			for (i in targetSec...dest) offset += mine.beats[i];
		else
			for (i in dest...targetSec) offset -= mine.beats[i];

		var incoming:Int = 0;
		var kept:Int = 0;
		for (note in mine.notes)
		{
			if (note[0] < start - 1 || note[0] >= start + size - 1) continue;
			var removed:Bool = replaceOld && clip.useNotes && offset >= -0.001 && offset < clip.length - 0.001 && affected(Std.int(note[1]), clip.side, note[0]);
			if (removed) continue;
			kept++;
			noteDot(GRID_X2, Std.int(note[1]), (note[0] - start) / size, note[2] / size, true);
		}
		for (item in clip.notes)
		{
			if (item.beat < offset - 0.001 || item.beat >= offset + mine.beats[dest] - 0.001) continue;
			incoming++;
			noteDot(GRID_X2, (item.lane % 4) + item.side * 4, (item.beat - offset) / mine.beats[dest], item.length / mine.beats[dest], false);
		}
		destText.text = 'TU CANCIÓN: sección ${dest + 1}\n${clock(start)} a ${clock(start + size)}\n$kept tuyas + $incoming nuevas';
	}

	function noteDot(gridX:Float, lane:Int, at:Float, sustain:Float, old:Bool)
	{
		if (lane < 0 || lane > 7) return;
		var x:Float = gridX + lane * LANE + 2;
		var y:Float = GRID_Y + FlxMath.bound(at, 0, 0.98) * GRID_H;
		var color:FlxColor = old ? 0xFF9A9AA8 : [0xFFC24B99, 0xFF00E5FF, 0xFF12FA05, 0xFFF9393F][lane % 4];
		if (sustain > 0)
			dot(x + 9, y, 6, Math.min(sustain * GRID_H, GRID_Y + GRID_H - y), color);
		dot(x, y, LANE - 6, 10, color);
	}

	function dot(x:Float, y:Float, width:Float, height:Float, color:FlxColor)
	{
		var spr = dots.recycle(FlxSprite, () -> new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE));
		spr.setPosition(x, y);
		spr.scale.set(width, Math.max(1, height));
		spr.updateHitbox();
		spr.color = color;
		spr.cameras = [cam];
	}

	function confirm()
	{
		if (chart == null)
		{
			info.text = 'Primero elige un chart.';
			return;
		}
		var clip = makeClip();
		if (clip.notes.length + clip.events.length == 0)
		{
			preview.text = 'No hay nada que copiar en ese rango.';
			return;
		}
		onImport(clip, replaceOld);
		close();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		var pressed:Void->Void = null;
		if (!picking)
		{
			#if mobile
			for (touch in FlxG.touches.list)
				if (touch.justPressed)
					for (item in buttons)
						if (item.back.visible && touch.overlaps(item.back, cam))
							pressed = item.click;
			#else
			if (FlxG.mouse.justPressed)
				for (item in buttons)
					if (item.back.visible && FlxG.mouse.overlaps(item.back, cam))
						pressed = item.click;
			#end
		}
		if (pressed != null)
		{
			pressed();
			return;
		}
		#if android
		if (picking)
		{
			var check:Dynamic = lime.system.JNI.createStaticMethod('kb/picker/KBFilePicker', 'poll', '()Ljava/lang/String;');
			var picked:String = check();
			if (picked != null && picked != '')
			{
				picking = false;
				if (picked.charAt(0) == '!') info.text = picked.substr(1);
				else if (picked != '-') load(File.getContent(importFolder() + '/import.json'), picked);
				return;
			}
		}
		#end
		if (FlxG.keys.justPressed.ESCAPE #if android || FlxG.android.justReleased.BACK #end)
		{
			// Si "Archivos" no respondió, el primer BACK solo cancela la espera
			if (picking) picking = false;
			else close();
		}
	}

	override function close()
	{
		controls.isInSubstate = false;
		super.close();
	}

	override function destroy()
	{
		if (cam != null && FlxG.cameras.list.contains(cam))
			FlxG.cameras.remove(cam);
		super.destroy();
	}
}
