package states.editors.content;

import objects.Note;
import shaders.RGBPalette;
import flixel.util.FlxDestroyUtil;

class MetaNote extends Note
{
	public static var noteTypeTexts:Map<Int, FlxText> = [];
	public var isEvent:Bool = false;
	public var songData:Array<Dynamic>;
	public var sustainSprite:FlxSprite;
	public var chartY:Float = 0;
	public var chartNoteData:Int = 0;
	public var encodedKeyCount:Int = 4;

	public function new(time:Float, data:Int, songData:Array<Dynamic>)
	{
		// `data` is the raw chart column encoded with the key count active at this note's time.
		// Keep the raw value in chartNoteData so undo/redo restores side/column, while Note receives the normalized lane.
		var rawData:Int = data;
		var normalized:Int = rawData;
		var keyCount:Int = 4;
		var mustPress:Bool = false;
		if(rawData > -1)
		{
			keyCount = ChartingState.getActiveKeyCountAtTime(time);
			normalized = rawData % keyCount;
			if(normalized < 0) normalized += keyCount;
			mustPress = (rawData < keyCount);
		}
		super(time, normalized, null, false, true);
		this.songData = songData;
		this.strumTime = time;
		this.chartNoteData = rawData;
		this.encodedKeyCount = keyCount;
		if(rawData > -1)
			this.mustPress = mustPress;
	}

	function refreshColumnVisuals():Void
	{
		if(!PlayState.isPixelStage)
			loadNoteAnims();
		else
			loadPixelNoteAnims();

		if(rgbShader != null && rgbShader.parent != null && Note.globalRgbShaders.contains(rgbShader.parent)) //Is using a default shader
			rgbShader = new RGBShaderReference(this, Note.initializeGlobalRGBShader(noteData));

		animation.play(Note.colArray[Note.getVisualIndex(this.noteData)] + 'Scroll');
		updateHitbox();
		if(width > height)
			setGraphicSize(ChartingState.GRID_SIZE);
		else
			setGraphicSize(0, ChartingState.GRID_SIZE);

		updateHitbox();
	}

	public function changeNoteData(v:Int)
	{
		var keyCount:Int = ChartingState.getActiveKeyCountAtTime(this.strumTime);
		this.chartNoteData = v; //despite being so arbitrary its sadly needed to fix a bug on moving notes
		this.songData[1] = v;
		this.encodedKeyCount = keyCount;
		this.noteData = v % keyCount;
		if(this.noteData < 0) this.noteData += keyCount;
		this.mustPress = (v > -1 && v < keyCount);
		refreshColumnVisuals();
	}

	/** Encodes this note's lane/side using the key count active at its time. */
	public function setLaneAndSide(lane:Int, press:Bool):Void
	{
		var keyCount:Int = ChartingState.getActiveKeyCountAtTime(this.strumTime);
		if(lane < 0) lane = 0;
		if(lane >= keyCount) lane = keyCount - 1;
		var changed:Bool = (noteData != lane || mustPress != press);
		var raw:Int = lane + (press ? 0 : keyCount);
		this.songData[1] = raw;
		this.chartNoteData = raw;
		this.noteData = lane;
		this.mustPress = press;
		this.encodedKeyCount = keyCount;
		if(changed) refreshColumnVisuals();
	}

	/** Updates raw encoding when the active key count at this note's time changes, preserving lane/side. */
	public function applyKeyCountEncoding(keyCount:Int):Void
	{
		if(isEvent) return;
		if(keyCount < 4) keyCount = 4;
		if(keyCount > 18) keyCount = 18;
		var lane:Int = noteData;
		if(lane < 0) lane = 0;
		var changedLane:Bool = false;
		if(lane >= keyCount)
		{
			lane = keyCount - 1;
			changedLane = true;
		}
		var raw:Int = lane + (mustPress ? 0 : keyCount);
		this.songData[1] = raw;
		this.chartNoteData = raw;
		this.encodedKeyCount = keyCount;
		if(changedLane)
		{
			this.noteData = lane;
			refreshColumnVisuals();
		}
	}

	public function setStrumTime(v:Float)
	{
		this.songData[0] = v;
		this.strumTime = v;
		if(!isEvent && songData != null && songData.length > 1)
			applyKeyCountEncoding(ChartingState.getActiveKeyCountAtTime(v));
	}

	var _lastZoom:Float = -1;
	public function setSustainLength(v:Float, stepCrochet:Float, zoom:Float = 1)
	{
		_lastZoom = zoom;
		v = Math.round(v / (stepCrochet / 2)) * (stepCrochet / 2);
		songData[2] = sustainLength = Math.max(Math.min(v, stepCrochet * 128), 0);

		if(sustainLength > 0)
		{
			if(sustainSprite == null)
			{
				sustainSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
				sustainSprite.scrollFactor.x = 0;
			}
			sustainSprite.setGraphicSize(8, Math.max(ChartingState.GRID_SIZE/4, (Math.round((v * ChartingState.GRID_SIZE + ChartingState.GRID_SIZE) / stepCrochet) * zoom) - ChartingState.GRID_SIZE/2));
			sustainSprite.updateHitbox();
		}
	}

	public var hasSustain(get, never):Bool;
	function get_hasSustain() return (!isEvent && sustainLength > 0);

	public function updateSustainToZoom(stepCrochet:Float, zoom:Float = 1)
	{
		if(_lastZoom == zoom) return;
		setSustainLength(sustainLength, stepCrochet, zoom);
	}

	public function updateSustainToStepCrochet(stepCrochet:Float)
	{
		if(_lastZoom < 0) return;
		setSustainLength(sustainLength, stepCrochet, _lastZoom);
	}
	
	var _noteTypeText:FlxText;
	public function findNoteTypeText(num:Int)
	{
		var txt:FlxText = null;
		if(num != 0)
		{
			if(!noteTypeTexts.exists(num))
			{
				txt = new FlxText(0, 0, ChartingState.GRID_SIZE, (num > 0) ? Std.string(num) : '?', 16);
				txt.autoSize = false;
				txt.alignment = CENTER;
				txt.borderStyle = SHADOW;
				txt.shadowOffset.set(2, 2);
				txt.borderColor = FlxColor.BLACK;
				txt.scrollFactor.x = 0;
				noteTypeTexts.set(num, txt);
			}
			else txt = noteTypeTexts.get(num);
		}
		return (_noteTypeText = txt);
	}

	override function draw()
	{
		if(sustainSprite != null && sustainSprite.exists && sustainSprite.visible && sustainLength > 0)
		{
			sustainSprite.x = this.x + this.width/2 - sustainSprite.width/2;
			sustainSprite.y = this.y + this.height/2;
			sustainSprite.alpha = this.alpha;
			sustainSprite.draw();
		}
		super.draw();

		if(_noteTypeText != null && _noteTypeText.exists && _noteTypeText.visible)
		{
			_noteTypeText.x = this.x + this.width/2 - _noteTypeText.width/2;
			_noteTypeText.y = this.y + this.height/2 - _noteTypeText.height/2;
			_noteTypeText.alpha = this.alpha;
			_noteTypeText.draw();
		}
	}

	override function destroy()
	{
		sustainSprite = FlxDestroyUtil.destroy(sustainSprite);
		super.destroy();
	}
}

class EventMetaNote extends MetaNote
{
	public var eventText:FlxText;
	public function new(time:Float, eventData:Dynamic)
	{
		super(time, -1, eventData);
		this.isEvent = true;
		events = eventData[1];
		//trace('events: $events');
		//loadIcon();

		eventText = new FlxText(0, 0, 400, '', 12);
		eventText.setFormat(Paths.font('vcr.ttf'), 12, FlxColor.WHITE, RIGHT);
		eventText.scrollFactor.x = 0;
		updateEventText();
	}
	// Comprobar en disco si cada evento tiene icono es lento: se recuerda por nombre
	static var iconPaths:Map<String, String> = [];

	public static function clearIconCache()
		iconPaths.clear();

	function loadIcon(){
		var icon:String = 'editors/eventIcon-many';
		if(events.length <= 1)
		{
			var name:String = events[0][0];
			icon = iconPaths.get(name);
			if(icon == null)
			{
				icon = Paths.fileExists('images/editors/events/$name.png', IMAGE) ? 'editors/events/$name' : 'editors/eventIcon';
				iconPaths.set(name, icon);
			}
		}
		loadGraphic(Paths.image(icon));
		setGraphicSize(ChartingState.GRID_SIZE);
		updateHitbox();
	}
	override function draw()
	{
		if(eventText != null && eventText.exists && eventText.visible)
		{
			eventText.y = this.y + this.height/2 - eventText.height/2;
			eventText.alpha = this.alpha;
			eventText.draw();
		}
		super.draw();
	}

	override function setSustainLength(v:Float, stepCrochet:Float, zoom:Float = 1) {}

	public var events:Array<Array<String>>;
	public function updateEventText()
	{
		loadIcon();
		var myTime:Float = Math.floor(this.strumTime);
		if(events.length == 1)
		{
			var event = events[0];
			eventText.text = 'Event: ${event[0]} ($myTime ms)\nValue 1: ${event[1]}\nValue 2: ${event[2]}';
		}
		else if(events.length > 1)
		{
			var eventNames:Array<String> = [for (event in events) event[0]];
			eventText.text = '${events.length} Events ($myTime ms):\n${eventNames.join(', ')}';
		}
		else eventText.text = 'ERROR FAILSAFE';
	}

	override function destroy()
	{
		eventText = FlxDestroyUtil.destroy(eventText);
		super.destroy();
	}
}