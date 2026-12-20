package backend;

#if target.threaded
import sys.thread.Thread;
#end

/** Runs a function off the main thread when the target supports threads; otherwise runs it inline. */
class ThreadUtil
{
	public static function execAsync(func:Void->Void):Void
	{
		#if target.threaded
		Thread.create(function():Void
		{
			try
			{
				func();
			}
			catch (e:Dynamic)
			{
				trace('[ThreadUtil] Uncaught exception in async task: $e');
			}
		});
		#else
		func();
		#end
	}
}
