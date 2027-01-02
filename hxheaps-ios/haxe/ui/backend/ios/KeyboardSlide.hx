package haxe.ui.backend.ios;

/**
    Where the keyboard is while it slides. iOS says only where it goes and how long that takes, as it
    sets off; this is how high it is meanwhile. Plain arithmetic (tests/KeyboardSlideTest.hx).
**/
class KeyboardSlide {
    var from:Float = 0;
    var to:Float = 0;
    var since:Float = 0;
    var time:Float = 0;

    public function new() {}

    /** Its height at `now`, in seconds, when it goes to `height` in `time` seconds. Called every frame. */
    public function at(height:Int, time:Float, now:Float):Int {
        if (height != to) {
            from = place(now);
            to = height;
            since = now;
            this.time = time;
        }
        return Math.round(place(now));
    }

    /** Quick at first, then slower, much as iOS's own curve is, which it gives no formula for. */
    function place(now:Float):Float {
        var gone = now - since;
        // without a time it still takes this frame: it is where it was until the next
        if (gone <= 0) return from;
        if (gone >= time) return to;
        var left = 1 - gone / time;
        return to + (from - to) * left * left * left;
    }
}
