package options;

import backend.AssetToggles;
import options.Option;

/** Activa o desactiva scripts, eventos y shaders del engine uno por uno. */
class EngineScriptsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('engine_scripts_menu', 'Engine Scripts');
		rpcTitle = 'Engine Scripts Menu';

		var files:Array<String> = AssetToggles.scriptFiles();

		toggle('All Scripts', 'Turns all scripts, events and shaders below on or off.', files);
		for (key in files)
		{
			var path:String = key.substr(AssetToggles.FILE.length);
			var name:String = path.replace('assets/', '').replace('shared/', '').replace('_', ' ').replace('/', ' - ');
			toggle(name, '$path\nUnchecked = it is not loaded in songs.', [key]);
		}

		super();
	}

	function toggle(name:String, description:String, keys:Array<String>):Void
	{
		var option:Option = new Option(name, description, 'assetToggle', BOOL);
		option.defaultValue = true;
		option.getValue = function():Dynamic
		{
			for (key in keys)
				if (!AssetToggles.isEnabled(key))
					return false;
			return true;
		};
		option.setValue = function(value:Dynamic):Dynamic
		{
			AssetToggles.set(keys, value == true);
			return value;
		};
		option.onChange = function() reloadCheckboxes();
		addOption(option);
	}
}
