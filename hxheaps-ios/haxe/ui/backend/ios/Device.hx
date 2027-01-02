package haxe.ui.backend.ios;

/** The device the app runs on, as far as iOS says: an app is no longer given the name its owner gave it. */
class Device {
    #if (heaps_ios && hl)
    @:hlNative("haxeui", "device_model")
    static function _model():hl.Bytes { return null; }
    @:hlNative("haxeui", "status_bar_light")
    static function _statusBarLight(light:Bool):Void {}
    #end

    /** "iPhone", "iPad" or "iPod touch", in the Simulator too; "" off iOS. */
    public static function model():String {
        #if (heaps_ios && hl)
        var raw = _model();
        return raw == null ? "" : @:privateAccess String.fromUCS2(raw);
        #else
        return "";
        #end
    }

    /** The status bar's text: white, for a dark app, or black. Until this is called it is iOS's choice, by
        the phone's Dark Mode rather than by what the app shows behind it. Once the window is open. */
    public static function statusBarLight(light:Bool):Void {
        #if (heaps_ios && hl)
        _statusBarLight(light);
        #end
    }
}
