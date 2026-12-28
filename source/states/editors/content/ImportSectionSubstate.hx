package states.editors.content;

import backend.Song;
#if sys
import sys.io.File;
#end

typedef ImportItem = {beat:Float, length:Float, data:Array<Dynamic>}
typedef ImportClip = {notes:Array<ImportItem>, events:Array<ImportItem>, length:Float, useNotes:Bool, useEvents:Bool}

/** Ventana "Importar de otra canción": elegir archivo, elegir secciones, importar. */
class ImportSectionSubstate extends MusicBeatSubstate
{
	var chart:SwagSong; // de aquí salen secciones, BPM y notas
	var extraEvents:Array<Dynamic> = []; // events.json opcional
	var targetSec:Int;
	var onImport:(ImportClip, Bool)->Void;

	var first:Int = 0;
	var last:Int = 0;
	var info:FlxText;
	var range:FlxText;
	var preview:FlxText;
	var useNotes:PsychUICheckBox;
	var useEvents:PsychUICheckBox;
	var replaceCheck:PsychUICheckBox;
	var fileDialog:FileDialogHandler = new FileDialogHandler();
	var picking:Bool = false;
	var forEvents:Bool = false;

	public function new(targetSec:Int, onImport:(ImportClip, Bool)->Void)
	{
		this.targetSec = targetSec;
		this.onImport = onImport;
		super();
	}

	override function create()
	{
		controls.isInSubstate = true;
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		var bg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		bg.scale.set(560, 440);
		bg.updateHitbox();
		bg.screenCenter();
		bg.alpha = 0.92;
		add(bg);
		var x:Float = bg.x + 30;
		var y:Float = bg.y + 16;

		label(x, y, 'IMPORTAR DE OTRA CANCIÓN', 20);
		label(x, y + 36, '1. Elige el chart (.json) de la otra canción');
		button(x, y + 58, 'Elegir chart...', () -> browse(false), 190);
		button(x + 200, y + 58, 'Añadir events.json', () -> browse(true), 190);
		info = label(x, y + 92, 'Ningún archivo elegido.', 12);

		label(x, y + 134, '2. ¿Qué secciones quieres copiar?');
		range = label(x, y + 158, '', 16);
		label(x, y + 188, 'Desde:', 12);
		arrows(x + 55, y + 182, d -> setRange(first + d, last));
		label(x + 270, y + 188, 'Hasta:', 12);
		arrows(x + 320, y + 182, d -> setRange(first, last + d));
		button(x, y + 218, 'Toda la canción', () -> setRange(0, 999999), 160);

		label(x, y + 256, '3. Importar');
		useNotes = new PsychUICheckBox(x, y + 282, 'Notas', 60, refresh);
		useEvents = new PsychUICheckBox(x + 110, y + 282, 'Eventos', 60, refresh);
		replaceCheck = new PsychUICheckBox(x + 230, y + 282, 'Reemplazar lo que haya ahí', 200);
		useNotes.checked = useEvents.checked = true;
		for (box in [useNotes, useEvents, replaceCheck]) add(box);
		preview = label(x, y + 312, '', 12);

		button(x + 60, y + 364, 'IMPORTAR', confirm, 180);
		button(x + 260, y + 364, 'Cancelar', close, 180);
		// Sin esto los botones miden el toque con la cámara del grid (desplazada) y no responden
		for (member in members) member.cameras = cameras;
		refresh();
		super.create();
	}

	function label(x:Float, y:Float, text:String, size:Int = 14):FlxText
	{
		var txt = new FlxText(x, y, 500, text, size);
		add(txt);
		return txt;
	}

	function button(x:Float, y:Float, text:String, onClick:Void->Void, width:Int)
		add(new PsychUIButton(x, y, text, onClick, width, 28));

	function arrows(x:Float, y:Float, move:Int->Void)
	{
		for (i => step in [-5, -1, 1, 5])
			button(x + i * 44, y, step > 0 ? '+$step' : '$step', () -> move(step), 40);
	}

	function setRange(a:Int, b:Int)
	{
		if (chart == null) return;
		var max:Int = chart.notes.length - 1;
		var movedFirst:Bool = a != first;
		first = Std.int(FlxMath.bound(a, 0, max));
		last = Std.int(FlxMath.bound(b, 0, max));
		if (first > last)
		{
			if (movedFirst) last = first;
			else first = last;
		}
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
				extraEvents = [];
				first = last = Std.int(Math.min(targetSec, song.notes.length - 1));
				info.text = '$name: ${song.notes.length} secciones, ${song.bpm} BPM';
			}
			refresh();
		}
		catch (e:Dynamic)
			info.text = 'No se pudo leer $name: $e';
	}

	// Convierte las secciones elegidas a beats, para que cuadren con cualquier BPM
	function makeClip():ImportClip
	{
		var beats:Array<Float> = [];
		var times:Array<Float> = [];
		var crochets:Array<Float> = [];
		var bpm:Float = chart.bpm;
		var beat:Float = 0;
		var time:Float = 0;
		for (section in chart.notes)
		{
			if (section.changeBPM) bpm = section.bpm;
			var length:Float = section.sectionBeats > 0 ? section.sectionBeats : 4;
			beats.push(beat);
			times.push(time);
			crochets.push(Conductor.calculateCrochet(bpm));
			beat += length;
			time += length * crochets[crochets.length - 1];
		}
		beats.push(beat);

		function beatAt(t:Float):Float
		{
			var i:Int = times.length - 1;
			while (i > 0 && times[i] > t + 1) i--;
			return beats[i] + (t - times[i]) / crochets[i];
		}

		var start:Float = beats[first];
		var end:Float = beats[last + 1];
		var clip:ImportClip = {notes: [], events: [], length: end - start, useNotes: useNotes.checked, useEvents: useEvents.checked};
		function add(list:Array<ImportItem>, data:Array<Dynamic>, sustain:Float)
		{
			var at:Float = beatAt(data[0]);
			if (at < start - 0.005 || at >= end - 0.005) return;
			var length:Float = sustain > 0 ? beatAt(data[0] + sustain) - at : 0;
			list.push({beat: Math.max(0, at - start), length: length, data: data});
		}
		if (useNotes.checked)
			for (section in chart.notes)
				for (note in section.sectionNotes)
					add(clip.notes, note, note[2]);
		if (useEvents.checked)
		{
			for (event in (chart.events != null ? chart.events : []))
				add(clip.events, cast event, 0);
			for (event in extraEvents)
				add(clip.events, event, 0);
		}
		return clip;
	}

	function refresh()
	{
		if (chart == null)
		{
			range.text = '-';
			preview.text = '';
			return;
		}
		var clip = makeClip();
		range.text = 'Secciones ${first + 1} a ${last + 1} de ${chart.notes.length}';
		preview.text = 'Se copiarán ${clip.notes.length} notas y ${clip.events.length} eventos,\nempezando en TU sección ${targetSec + 1}.';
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
		onImport(clip, replaceCheck.checked);
		close();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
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
}
