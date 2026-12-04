package;

import Conductor.BPMChangeEvent;
import flixel.FlxG;
import flixel.FlxCamera;
import flixel.FlxSubState;

class MusicBeatSubstate extends FlxSubState
{
	public function new()
	{
		super();
		#if mobile
		mobile.TouchInput.reset();
		#end
	}

	private var lastBeat:Float = 0;
	private var lastStep:Float = 0;

	private var curStep:Int = 0;
	private var curBeat:Int = 0;
	private var controls(get, never):Controls;

	inline function get_controls():Controls
		return PlayerSettings.player1.controls;

	#if mobile
	var mobileCam:FlxCamera;
	public var backButton:mobile.MobileButton;

	public function addBackButton():Void
	{
		if (backButton != null)
			return;
		mobileCam = new FlxCamera();
		mobileCam.bgColor.alpha = 0;
		FlxG.cameras.add(mobileCam, false);

		backButton = new mobile.MobileButton(0, 0, 'backButton', 'back', 110);
		backButton.setPosition(FlxG.width - backButton.width - 14, FlxG.height - backButton.height - 14);
		backButton.onClick = function() mobile.TouchInput.tapKey(mobile.TouchInput.K_ESCAPE);
		backButton.cameras = [mobileCam];
		add(backButton);
	}

	override function destroy()
	{
		if (mobileCam != null)
		{
			FlxG.cameras.remove(mobileCam);
			mobileCam = null;
		}
		super.destroy();
	}
	#end

	override function update(elapsed:Float)
	{
		#if mobile
		mobile.TouchInput.update();
		#end
		//everyStep();
		var nextStep = updateCurStep();

		if (nextStep >= 0)
		{
			if (nextStep > curStep)
			{
				for (i in curStep...nextStep)
				{
					curStep++;
					updateBeat();
					stepHit();
				}
			}
			else if (nextStep < curStep)
			{
				//Song reset?
				curStep = nextStep;
				updateBeat();
				stepHit();
			}
		}

		super.update(elapsed);
	}

	private function updateBeat():Void
	{
		lastBeat = curBeat;
		curBeat = Math.floor(curStep / 4);
	}

	private function updateCurStep():Int
	{
		var lastChange:BPMChangeEvent = {
			stepTime: 0,
			songTime: 0,
			bpm: 0
		}
		for (i in 0...Conductor.bpmChangeMap.length)
		{
			if (Conductor.songPosition > Conductor.bpmChangeMap[i].songTime)
				lastChange = Conductor.bpmChangeMap[i];
		}

		return lastChange.stepTime + Math.floor((Conductor.songPosition - lastChange.songTime) / Conductor.stepCrochet);
	}

	public function stepHit():Void
	{
		if (curStep % 4 == 0)
			beatHit();
	}

	public function beatHit():Void
	{
		//do literally nothing dumbass
	}
}
