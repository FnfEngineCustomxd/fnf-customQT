package backend;

import haxe.Json;
import lime.utils.Assets;

import objects.Note;

typedef SwagSong =
{
	var song:String;
	var notes:Array<SwagSection>;
	var events:Array<Dynamic>;
	var bpm:Float;
	var needsVoices:Bool;
	var speed:Float;
	var offset:Float;

	var player1:String;
	var player2:String;
	var gfVersion:String;
	var stage:String;
	var format:String;

	@:optional var gameOverChar:String;
	@:optional var gameOverSound:String;
	@:optional var gameOverLoop:String;
	@:optional var gameOverEnd:String;
	
	@:optional var disableNoteRGB:Bool;

	@:optional var arrowSkin:String;
	@:optional var splashSkin:String;

	// Multi-key & multi-character extensions (optional, legacy charts default to 4K / 1 BF / 1 opponent)
	@:optional var keyCount:Int;
	@:optional var players:Array<String>;
	@:optional var opponents:Array<String>;
}

typedef KeyCountChange = {
	var time:Float;
	var keyCount:Int;
	var order:Int;
}

typedef SwagSection =
{
	var sectionNotes:Array<Dynamic>;
	var sectionBeats:Float;
	var mustHitSection:Bool;
	@:optional var altAnim:Bool;
	@:optional var gfSection:Bool;
	@:optional var bpm:Float;
	@:optional var changeBPM:Bool;
	// Which characters from Song.players / Song.opponents sing this section (0-indexed)
	@:optional var playerChar:Int;
	@:optional var opponentChar:Int;
}

class Song
{
	public var song:String;
	public var notes:Array<SwagSection>;
	public var events:Array<Dynamic>;
	public var bpm:Float;
	public var needsVoices:Bool = true;
	public var arrowSkin:String;
	public var splashSkin:String;
	public var gameOverChar:String;
	public var gameOverSound:String;
	public var gameOverLoop:String;
	public var gameOverEnd:String;
	public var disableNoteRGB:Bool = false;
	public var speed:Float = 1;
	public var stage:String;
	public var player1:String = 'bf';
	public var player2:String = 'dad';
	public var gfVersion:String = 'gf';
	public var format:String = 'psych_v1';

	// Multi-key / multi-character helpers
	public static inline var DEFAULT_KEY_COUNT:Int = 4;
	public static inline var MIN_KEY_COUNT:Int = 4;
	public static inline var MAX_KEY_COUNT:Int = 18;

	public var keyCount:Int = 4;
	public var players:Array<String> = ['bf'];
	public var opponents:Array<String> = ['dad'];

	/** Normalizes and returns the chart's key count (columns per side). */
	public static function getKeyCount(song:SwagSong):Int
	{
		if (song == null) return DEFAULT_KEY_COUNT;
		var raw:Dynamic = Reflect.field(song, 'keyCount');
		if (raw == null) return DEFAULT_KEY_COUNT;
		var parsed:Null<Float> = Std.parseFloat(Std.string(raw));
		if (parsed == null || Math.isNaN(parsed)) return DEFAULT_KEY_COUNT;
		var count:Int = Std.int(parsed);
		if (count < MIN_KEY_COUNT) count = MIN_KEY_COUNT;
		if (count > MAX_KEY_COUNT) count = MAX_KEY_COUNT;
		return count;
	}

	public static inline var CHANGE_KEY_COUNT_EVENT:String = 'Change Key Count';

	/** Parses a key count value from an event (clamped to 4..18). Returns fallback if invalid. */
	public static function parseKeyCountValue(raw:Dynamic, ?fallback:Int = -1):Int
	{
		if (raw == null) return fallback;
		var num:Null<Float> = Std.parseFloat(Std.string(raw).trim());
		if (num == null || Math.isNaN(num)) return fallback;
		var count:Int = Std.int(num);
		if (count < MIN_KEY_COUNT) count = MIN_KEY_COUNT;
		if (count > MAX_KEY_COUNT) count = MAX_KEY_COUNT;
		return count;
	}

	/** Extracts all "Change Key Count" events from a raw events array, sorted by time. */
	public static function getKeyCountChangesFromList(rawEvents:Array<Dynamic>):Array<KeyCountChange>
	{
		var changes:Array<KeyCountChange> = [];
		if (rawEvents == null) return changes;
		for (ev in rawEvents)
		{
			if (ev == null || !Std.isOfType(ev, Array)) continue;
			var evArr:Array<Dynamic> = cast ev;
			if (evArr.length < 2) continue;
			var time:Null<Float> = Std.parseFloat(Std.string(evArr[0]));
			if (time == null || Math.isNaN(time)) continue;
			var subList:Dynamic = evArr[1];
			if (!Std.isOfType(subList, Array)) continue;
			for (sub in (cast subList : Array<Dynamic>))
			{
				if (sub == null || !Std.isOfType(sub, Array)) continue;
				var subArr:Array<Dynamic> = cast sub;
				if (subArr.length < 1 || subArr[0] != CHANGE_KEY_COUNT_EVENT) continue;
				var val:Dynamic = subArr.length > 1 ? subArr[1] : null;
				var count:Int = parseKeyCountValue(val, -1);
				if (count > 0)
					changes.push({time: time, keyCount: count, order: changes.length});
			}
		}
		changes.sort(function(a:KeyCountChange, b:KeyCountChange):Int
		{
			if (a.time == b.time) return a.order - b.order;
			return a.time < b.time ? -1 : 1;
		});
		return changes;
	}

	/** Extracts all "Change Key Count" events from the chart's events array, sorted by time. */
	public static function getKeyCountChanges(song:SwagSong):Array<KeyCountChange>
	{
		if (song == null) return [];
		var raw:Dynamic = Reflect.field(song, 'events');
		if (raw == null || !Std.isOfType(raw, Array)) return [];
		return getKeyCountChangesFromList(cast raw);
	}

	/** Returns the active key count at a chart time based on the base keyCount and Change Key Count events. */
	public static function getKeyCountAtTime(song:SwagSong, time:Float, ?changes:Array<KeyCountChange>):Int
	{
		var count:Int = getKeyCount(song);
		if (time == null || Math.isNaN(time)) return count;
		if (changes == null) changes = getKeyCountChanges(song);
		for (change in changes)
		{
			if (change.time <= time + 0.0001) count = change.keyCount;
			else break;
		}
		return count;
	}

	public static function sanitizeCharList(raw:Dynamic, fallback:String):Array<String>
	{
		var list:Array<String> = [];
		if (raw != null && Std.isOfType(raw, Array))
		{
			for (item in (cast raw : Array<Dynamic>))
			{
				if (item == null) continue;
				var name:String = Std.string(item).trim();
				if (name.length > 0) list.push(name);
			}
		}
		if (list.length < 1)
		{
			var fb:String = fallback != null ? fallback.trim() : '';
			list.push(fb.length > 0 ? fb : 'bf');
		}
		return list;
	}

	/** BF characters used by this chart (index 0 is also Song.player1). */
	public static function getPlayers(song:SwagSong):Array<String>
	{
		if (song == null) return ['bf'];
		var raw:Dynamic = Reflect.field(song, 'players');
		var fallback:String = Reflect.field(song, 'player1');
		return sanitizeCharList(raw, fallback != null ? Std.string(fallback) : 'bf');
	}

	/** Opponent characters used by this chart (index 0 is also Song.player2). */
	public static function getOpponents(song:SwagSong):Array<String>
	{
		if (song == null) return ['dad'];
		var raw:Dynamic = Reflect.field(song, 'opponents');
		var fallback:String = Reflect.field(song, 'player2');
		return sanitizeCharList(raw, fallback != null ? Std.string(fallback) : 'dad');
	}

	/** Ensures keyCount/players/opponents exist and keep legacy player1/player2 in sync with index 0. */
	public static function ensureMultiData(song:SwagSong):Void
	{
		if (song == null) return;
		var kc:Int = getKeyCount(song);
		var pl:Array<String> = getPlayers(song);
		var op:Array<String> = getOpponents(song);
		song.keyCount = kc;
		song.players = pl;
		song.opponents = op;
		song.player1 = pl[0];
		song.player2 = op[0];
	}

	public static function getSectionPlayerIndex(section:SwagSection, playersCount:Int):Int
	{
		if (section == null || playersCount < 1) return 0;
		var raw:Dynamic = Reflect.field(section, 'playerChar');
		if (raw == null) return 0;
		var parsed:Null<Float> = Std.parseFloat(Std.string(raw));
		if (parsed == null || Math.isNaN(parsed)) return 0;
		var idx:Int = Std.int(parsed);
		if (idx < 0) idx = 0;
		if (idx >= playersCount) idx = playersCount - 1;
		return idx;
	}

	public static function getSectionOpponentIndex(section:SwagSection, opponentsCount:Int):Int
	{
		if (section == null || opponentsCount < 1) return 0;
		var raw:Dynamic = Reflect.field(section, 'opponentChar');
		if (raw == null) return 0;
		var parsed:Null<Float> = Std.parseFloat(Std.string(raw));
		if (parsed == null || Math.isNaN(parsed)) return 0;
		var idx:Int = Std.int(parsed);
		if (idx < 0) idx = 0;
		if (idx >= opponentsCount) idx = opponentsCount - 1;
		return idx;
	}

	public static function convert(songJson:Dynamic) // Convert old charts to psych_v1 format
	{
		if(songJson.gfVersion == null)
		{
			songJson.gfVersion = songJson.player3;
			if(Reflect.hasField(songJson, 'player3')) Reflect.deleteField(songJson, 'player3');
		}

		if(songJson.events == null)
		{
			songJson.events = [];
			for (secNum in 0...songJson.notes.length)
			{
				var sec:SwagSection = songJson.notes[secNum];

				var i:Int = 0;
				var notes:Array<Dynamic> = sec.sectionNotes;
				var len:Int = notes.length;
				while(i < len)
				{
					var note:Array<Dynamic> = notes[i];
					if(note[1] < 0)
					{
						songJson.events.push([note[0], [[note[2], note[3], note[4]]]]);
						notes.remove(note);
						len = notes.length;
					}
					else i++;
				}
			}
		}

		var sectionsData:Array<SwagSection> = songJson.notes;
		if(sectionsData == null) return;
		var keyCount:Int = getKeyCount(cast songJson);

		for (section in sectionsData)
		{
			var beats:Null<Float> = cast section.sectionBeats;
			if (beats == null || Math.isNaN(beats))
			{
				section.sectionBeats = 4;
				if(Reflect.hasField(section, 'lengthInSteps')) Reflect.deleteField(section, 'lengthInSteps');
			}

			for (note in section.sectionNotes)
			{
				var rawData:Int = Std.int(note[1]);
				var gottaHitNote:Bool = (rawData < keyCount) ? section.mustHitSection : !section.mustHitSection;
				note[1] = (rawData % keyCount) + (gottaHitNote ? 0 : keyCount);

				if(note[3] != null && !Std.isOfType(note[3], String))
					note[3] = Note.defaultNoteTypes[note[3]]; //compatibility with Week 7 and 0.1-0.3 psych charts
			}
		}
	}

	public static var chartPath:String;
	public static var loadedSongName:String;
	public static function loadFromJson(jsonInput:String, ?folder:String):SwagSong
	{
		if(folder == null) folder = jsonInput;
		PlayState.SONG = getChart(jsonInput, folder);
		loadedSongName = folder;
		chartPath = _lastPath;
		#if windows
		// prevent any saving errors by fixing the path on Windows (being the only OS to ever use backslashes instead of forward slashes for paths)
		chartPath = chartPath.replace('/', '\\');
		#end
		StageData.loadDirectory(PlayState.SONG);
		return PlayState.SONG;
	}

	static var _lastPath:String;
	public static function getChart(jsonInput:String, ?folder:String):SwagSong
	{
		if(folder == null) folder = jsonInput;
		var rawData:String = null;
		
		var formattedFolder:String = Paths.formatToSongPath(folder);
		var formattedSong:String = Paths.formatToSongPath(jsonInput);
		_lastPath = Paths.json('$formattedFolder/$formattedSong');

		if(NativeFileSystem.exists(_lastPath))
			rawData = NativeFileSystem.getContent(_lastPath);


		return rawData != null ? parseJSON(rawData, jsonInput) : null;
	}

	public static function parseJSON(rawData:String, ?nameForError:String = null, ?convertTo:String = 'psych_v1'):SwagSong
	{
		var songJson:SwagSong = cast Json.parse(rawData);
		if(Reflect.hasField(songJson, 'song'))
		{
			var subSong:SwagSong = Reflect.field(songJson, 'song');
			if(subSong != null && Type.typeof(subSong) == TObject)
				songJson = subSong;
		}

		if(convertTo != null && convertTo.length > 0)
		{
			var fmt:String = songJson.format;
			if(fmt == null) fmt = songJson.format = 'unknown';

			switch(convertTo)
			{
				case 'psych_v1':
					if(!fmt.startsWith('psych_v1')) //Convert to Psych 1.0 format
					{
						trace('converting chart $nameForError with format $fmt to psych_v1 format...');
						songJson.format = 'psych_v1_convert';
						convert(songJson);
					}
			}
		}
		ensureMultiData(songJson);
		return songJson;
	}
}