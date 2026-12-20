package states;

import flixel.FlxState;

// https://gamebanana.com/posts/12920491
// Los mods que hacen "new FreeplayState()" terminan aquí y respetan la opción "Old Freeplay Menu".
class FreeplayState extends FlxState {
    override function create() {
        FlxG.switchState(() -> FreeplayStateSelector.create());
        super.create();
    }
}
