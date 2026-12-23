package substates;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import haxe.io.Path;
import lime.ui.FileDialog;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import objects.KBSkins;

/** Lista, importa, elige y borra skins de alertas o sierras KB. */
class KBSkinSubState extends MusicBeatSubstate
{
	static inline var ROWS:Int = 7;

	var kind:String;
	var entries:Array<{type:String, name:String}> = [];
	var selected:Int = 0;
	var rows:Array<FlxText> = [];
	var buttons:Array<{bg:FlxSprite, action:String}> = [];
	var info:FlxText;

	// Archivos pendientes de ponerles nombre
	var naming:Bool = false;
	var pngPath:String;
	var xmlPath:String;
	var typed:String = '';
	var confirmOverwrite:Bool = false;
	var confirmDelete:String = null;
	var wait:Int = 5;

	public function new(kind:String)
	{
		super();
		this.kind = kind;
	}

	var uiCam:flixel.FlxCamera;
	var mouseWasVisible:Bool = false;

	override function create()
	{
		super.create();
		KBSkins.createFolders();

		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF101018));
		var title:FlxText = makeText(0, 20, FlxG.width, 40);
		title.text = kind == KBSkins.ALERT ? 'ALERT SKINS' : 'SAWBLADE SKINS';

		for (i in 0...ROWS)
		{
			var row:FlxText = makeText(40, 90 + i * 48, FlxG.width - 80, 28);
			row.wordWrap = false;
			rows.push(row);
		}
		info = makeText(40, 450, FlxG.width - 80, 18);

		var labels = ['UP', 'DOWN', 'SELECT', 'DELETE', 'BACK'];
		for (i => label in labels)
		{
			var x:Float = 90 + i * 225;
			var bg:FlxSprite = new FlxSprite(x, FlxG.height - 85).makeGraphic(200, 60, 0xFF2040A0);
			add(bg);
			makeText(x, FlxG.height - 68, 200, 24).text = label;
			buttons.push({bg: bg, action: label});
		}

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
	}

	function makeText(x:Float, y:Float, width:Float, size:Int):FlxText
	{
		var text:FlxText = new FlxText(x, y, width, '', size);
		text.setFormat(Paths.font('vcr.ttf'), size, FlxColor.WHITE, CENTER);
		add(text);
		return text;
	}

	function refresh(?message:String):Void
	{
		entries = [];
		#if (desktop || android)
		entries.push({type: 'browse', name: ''});
		#end
		for (name in KBSkins.importCandidates(kind))
			entries.push({type: 'import', name: name});
		entries.push({type: 'skin', name: KBSkins.DEFAULT});
		for (name in KBSkins.list(kind))
			entries.push({type: 'skin', name: name});
		selected = Std.int(Math.min(selected, entries.length - 1));
		redraw(message);
	}

	function redraw(?message:String):Void
	{
		var first:Int = Std.int(Math.max(0, Math.min(selected - 3, entries.length - ROWS)));
		for (i => row in rows)
		{
			var entry = entries[first + i];
			row.visible = entry != null;
			if (entry == null)
				continue;
			var name:String = entry.name.length > 28 ? entry.name.substr(0, 25) + '...' : entry.name;
			var label:String = switch (entry.type)
			{
				case 'browse': '[ + IMPORT PNG + XML ]';
				case 'import': '[ + IMPORT "$name" ]';
				default: name + (entry.name == KBSkins.selected(kind) ? '  (IN USE)' : '');
			}
			row.text = first + i == selected ? '> $label <' : label;
			row.color = first + i == selected ? FlxColor.YELLOW : FlxColor.WHITE;
		}
		info.text = message != null ? message : 'To import without a file picker, copy name.png and name.xml into:\n' + KBSkins.importFolder(kind);
	}

	function move(delta:Int):Void
	{
		selected = (selected + delta + entries.length) % entries.length;
		confirmDelete = null;
		FlxG.sound.play(Paths.sound('scrollMenu'));
		redraw();
	}

	function accept():Void
	{
		var entry = entries[selected];
		switch (entry.type)
		{
			case 'browse':
				browse();
			case 'import':
				var base:String = KBSkins.importFolder(kind) + '/' + entry.name;
				startNaming('$base.png', '$base.xml');
			default:
				KBSkins.select(kind, entry.name);
				ClientPrefs.saveSettings();
				FlxG.sound.play(Paths.sound('confirmMenu'));
				redraw();
		}
	}

	function remove_():Void
	{
		var entry = entries[selected];
		if (entry.type != 'skin' || entry.name == KBSkins.DEFAULT)
			return;
		if (confirmDelete != entry.name)
		{
			confirmDelete = entry.name;
			redraw('Press DELETE again to erase "${entry.name}".');
			return;
		}
		confirmDelete = null;
		KBSkins.erase(kind, entry.name);
		ClientPrefs.saveSettings();
		refresh();
	}

	#if android
	var picking:Bool = false;
	#end

	function browse():Void
	{
		#if android
		var open:Dynamic = lime.system.JNI.createStaticMethod('kb/picker/KBFilePicker', 'pick', '(Ljava/lang/String;)V');
		open(KBSkins.importFolder(kind));
		picking = true;
		redraw('Select the PNG and its XML together (long press to select both).');
		#elseif desktop
		pick('png', 'Select the PNG', function(png:String)
		{
			var xml:String = Path.withoutExtension(png) + '.xml';
			if (FileSystem.exists(xml))
				startNaming(png, xml);
			else
				pick('xml', 'Select the XML', function(path:String) startNaming(png, path));
		});
		#end
	}

	#if desktop
	function pick(extension:String, title:String, done:String->Void):Void
	{
		var dialog:FileDialog = new FileDialog();
		dialog.onSelect.add(function(path:String)
		{
			// El menú pudo cerrarse mientras el explorador estaba abierto
			if (info != null && info.exists)
				done(path);
		});
		dialog.browse(OPEN, extension, null, title);
	}
	#end

	function startNaming(png:String, xml:String):Void
	{
		pngPath = png;
		xmlPath = xml;
		typed = KBSkins.cleanName(Path.withoutDirectory(Path.withoutExtension(png)));
		naming = true;
		confirmOverwrite = false;
		ClientPrefs.toggleVolumeKeys(false);
		FlxG.stage.window.onTextInput.add(onText);
		FlxG.stage.window.onKeyDown.add(onKey);
		FlxG.stage.window.textInputEnabled = true;
		for (row in rows)
			row.visible = false;
		rows[2].visible = true;
		rows[2].color = FlxColor.YELLOW;
		for (button in buttons)
			if (button.action == 'SELECT')
				button.bg.color = 0xFF80FF80;
		drawName();
	}

	function drawName(?message:String):Void
	{
		rows[2].text = 'NAME: ${typed}_';
		info.text = message != null ? message : 'Type a name. ENTER or SELECT saves it, ESC or BACK cancels.';
	}

	function stopNaming():Void
	{
		if (!naming)
			return;
		naming = false;
		wait = 5;
		FlxG.stage.window.textInputEnabled = false;
		FlxG.stage.window.onTextInput.remove(onText);
		FlxG.stage.window.onKeyDown.remove(onKey);
		ClientPrefs.toggleVolumeKeys(true);
		for (button in buttons)
			button.bg.color = FlxColor.WHITE;
	}

	function onText(text:String):Void
	{
		typed += text;
		typed = ~/[^A-Za-z0-9 _-]/g.replace(typed, '');
		if (typed.length > 16)
			typed = typed.substr(0, 16);
		confirmOverwrite = false;
		drawName();
	}

	function onKey(key:KeyCode, modifier:KeyModifier):Void
	{
		if (key == KeyCode.BACKSPACE)
		{
			typed = typed.substr(0, typed.length - 1);
			confirmOverwrite = false;
			drawName();
		}
		else if (key == KeyCode.RETURN || key == KeyCode.NUMPAD_ENTER)
			save();
		else if (key == KeyCode.ESCAPE)
			cancelNaming();
	}

	function cancelNaming():Void
	{
		stopNaming();
		refresh();
	}

	function save():Void
	{
		var name:String = KBSkins.cleanName(typed);
		if (name == '' || name.toLowerCase() == KBSkins.DEFAULT.toLowerCase())
		{
			drawName('Choose another name.');
			return;
		}
		if (!confirmOverwrite && KBSkins.list(kind).indexOf(name) != -1)
		{
			confirmOverwrite = true;
			drawName('"$name" already exists. Save again to replace it.');
			return;
		}
		var error:String = KBSkins.importSkin(kind, pngPath, xmlPath, name);
		stopNaming();
		if (error == null)
		{
			KBSkins.select(kind, name);
			ClientPrefs.saveSettings();
			FlxG.sound.play(Paths.sound('confirmMenu'));
		}
		refresh(error == null ? 'Saved "$name". It is now in use.' : error);
	}

	function press(action:String):Void
	{
		if (naming)
		{
			if (action == 'SELECT')
				save();
			else if (action == 'BACK')
				cancelNaming();
			return;
		}
		switch (action)
		{
			case 'UP': move(-1);
			case 'DOWN': move(1);
			case 'SELECT': accept();
			case 'DELETE': remove_();
			case 'BACK':
				FlxG.sound.play(Paths.sound('cancelMenu'));
				close();
		}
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
				wait = 5;
				if (picked == '-')
					redraw();
				else if (picked.charAt(0) == '!')
					redraw(picked.substr(1));
				else
				{
					var base:String = KBSkins.importFolder(kind) + '/' + picked;
					startNaming('$base.png', '$base.xml');
				}
				return;
			}
			// Si "Archivos" no devolvió nada, BACK permite salir
			if (!controls.BACK)
				return;
			picking = false;
		}
		#end
		if (wait > 0)
		{
			wait--;
			return;
		}

		var tapped:Bool = FlxG.mouse.justPressed;
		var p = FlxG.mouse.getScreenPosition(camera);
		#if FLX_TOUCH
		for (touch in FlxG.touches.list)
			if (touch.justPressed)
			{
				tapped = true;
				touch.getScreenPosition(camera, p);
				break;
			}
		#end

		var action:String = null;
		var row:Int = -1;
		if (tapped)
		{
			for (button in buttons)
				if (p.x >= button.bg.x && p.x <= button.bg.x + button.bg.width && p.y >= button.bg.y && p.y <= button.bg.y + button.bg.height)
					action = button.action;
			for (i => text in rows)
				if (text.visible && p.x >= text.x && p.x <= text.x + text.width && p.y >= text.y && p.y < text.y + 48)
					row = i;
		}
		p.put();

		if (naming)
		{
			// Tocar el nombre vuelve a abrir el teclado del móvil
			if (row == 2)
				FlxG.stage.window.textInputEnabled = true;
			if (action != null)
				press(action);
			return;
		}

		if (action != null)
			press(action);
		else if (row != -1)
		{
			selected = Std.int(Math.max(0, Math.min(selected - 3, entries.length - ROWS))) + row;
			confirmDelete = null;
			redraw();
			accept();
		}
		else if (controls.BACK)
			press('BACK');
		else if (controls.UI_UP_P)
			press('UP');
		else if (controls.UI_DOWN_P)
			press('DOWN');
		else if (controls.ACCEPT)
			press('SELECT');
		else if (FlxG.keys.justPressed.DELETE)
			press('DELETE');
	}

	override function destroy()
	{
		stopNaming();
		super.destroy();
		if (uiCam != null)
		{
			FlxG.mouse.visible = mouseWasVisible;
			FlxG.cameras.remove(uiCam);
			uiCam = null;
		}
	}
}
