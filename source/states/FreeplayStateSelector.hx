package states;

import mikolka.vslice.freeplay.FreeplayState as VSliceFreeplayState;

/**
 * Devuelve el Freeplay que corresponda según la opción "Old Freeplay Menu".
 */
class FreeplayStateSelector
{
	public static function create():MusicBeatState
	{
		if (ClientPrefs.data.oldFreeplay || !VSliceFreeplayState.available())
			return new FreeplayStatePsych();
		return VSliceFreeplayState.build();
	}
}
