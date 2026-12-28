package options;

import options.Option;

/** Todo lo de rendimiento en un solo sitio. Si algo falla, apaga o enciende su botón. */
class OptimizationSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('optimization_menu', 'Optimization');
		rpcTitle = 'Optimization Settings Menu';

		toggle('Low Quality', 'Removes some background details.', 'lowQuality');
		toggle('Anti-Aliasing', 'Turn off for more speed and sharper edges.', 'antialiasing');
		toggle('Shaders', 'Turn off on weak devices.', 'shaders');
		toggle('GPU Caching', 'Textures use less RAM. Turn off if a mod reads pixels.', 'cacheOnGPU');
		toggle('Note Splashes', 'Splash effect when you hit a note.', 'noteSplashes');
		toggle('Recycle Splashes', 'Reuses splashes instead of creating new ones.\nTurn off if splashes look wrong.', 'optSplashRecycle');
		toggle('Rating Popups', 'Rating and combo numbers.', 'popUpRating');
		toggle('Simple Rating Animation', 'No bounce on rating and combo: fewer tweens per note.', 'optSimpleRating');
		toggle('Camera Zooms', 'Camera zoom on the beat.', 'camZooms');
		toggle('Smart Icon Update', 'Only resizes health icons while they are moving.', 'optIconScale');
		toggle('Freeplay Song Preview', 'Plays a preview of the marked song. Turn off to scroll without stutters.', 'freeplayPreview');
		toggle('Skip Unused Scripts', 'No per-frame script calls when the song has no scripts.', 'optScriptSkip');

		var option:Option = new Option('Framerate', 'FPS limit. 60 keeps phones cooler.', 'framerate', INT);
		option.minValue = 30;
		option.maxValue = 240;
		option.displayFormat = '%v FPS';
		option.onChange = function()
		{
			var fps:Int = ClientPrefs.data.framerate;
			if (fps > FlxG.drawFramerate)
			{
				FlxG.updateFramerate = fps;
				FlxG.drawFramerate = fps;
			}
			else
			{
				FlxG.drawFramerate = fps;
				FlxG.updateFramerate = fps;
			}
		};
		addOption(option);

		super();
	}

	function toggle(name:String, description:String, variable:String):Void
		addOption(new Option(name, description, variable, BOOL));
}
