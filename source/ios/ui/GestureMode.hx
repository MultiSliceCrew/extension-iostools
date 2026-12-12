package ios.ui;

enum abstract GestureMode(Int) from Int to Int
{
	var SHOWN = 0;
	var HIDDEN = 1;
	var DEFERRED = 2;
}
