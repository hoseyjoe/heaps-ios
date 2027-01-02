package haxe.ui.backend.ios;

/**
    How much of the app the on-screen keyboard covers, for an app that keeps what is typed in clear of it
    itself. Showing and hiding it is SDL's doing, with a text field's focus.
**/
class Keyboard {
    #if (heaps_ios && hl)
    @:hlNative("haxeui", "keyboard_covers")
    static function _covers():Int { return 0; }
    @:hlNative("haxeui", "keyboard_slide_time")
    static function _slideTime():Float { return 0; }

    static final slide = new KeyboardSlide();
    #end

    /** How many pixels of Heaps' window, from its bottom, the keyboard covers now: 0 when it is down, and
        every value between while it slides. The window never resizes for it. Ask every frame. */
    public static function inset():Int {
        #if (heaps_ios && hl)
        return slide.at(_covers(), _slideTime(), haxe.Timer.stamp());
        #else
        return 0;
        #end
    }

    /** Whether the whole window slides up when the keyboard would cover the text being typed, which it does
        until this is called with false: for an app that goes by `inset()`. Needs HashLink (the hoseyjoe
        fork) from 2027-01-01; an older one slides it all the same. */
    public static function slideWindow(slides:Bool):Void {
        #if (heaps_ios && hl)
        sdl.Sdl.setHint("HL_IOS_KEYBOARD_SLIDE", slides ? "1" : "0");
        #end
    }
}
