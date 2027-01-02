import haxe.ui.backend.ios.KeyboardSlide;

/** The keyboard's height while it slides: haxe -p tests -p hxheaps-ios --run KeyboardSlideTest */
class KeyboardSlideTest {
    static var failures = 0;

    static function main() {
        var slide = new KeyboardSlide();
        eq(0, slide.at(0, 0, 10), "down from the start");

        // iOS says where it goes, and how long that takes, as it sets off
        eq(0, slide.at(800, 0.25, 20), "up: it sets off from the bottom");
        var before = 0;
        for (i in 1...5) {
            var now = slide.at(800, 0.25, 20 + i * 0.05);
            check(now > before && now < 800, 'up, after ${i * 50} ms: $now, above $before');
            before = now;
        }
        check(slide.at(800, 0.25, 20.125) > 400, "quick at first, then slower, as iOS moves it");
        eq(800, slide.at(800, 0.25, 20.25), "it is up");
        eq(800, slide.at(800, 0.25, 90), "and stays");

        eq(800, slide.at(900, 0, 100), "a row of suggestions, at once: from where it was");
        eq(900, slide.at(900, 0, 100.02), "and there by the next frame");

        eq(900, slide.at(0, 0.25, 110), "down: it sets off from the top");
        var part = slide.at(0, 0.25, 110.05);
        check(part > 0 && part < 900, 'on its way: $part');
        eq(part, slide.at(800, 0.25, 110.05), "turned round on its way: from where it is, with no jump");
        eq(800, slide.at(800, 0.25, 110.3), "and up again");

        if (failures > 0) Sys.exit(1);
        Sys.println("KeyboardSlideTest: ok");
    }

    static function eq(wanted:Int, got:Int, what:String) check(wanted == got, '$what: $got, not $wanted');

    static function check(ok:Bool, what:String) {
        if (ok) return;
        failures++;
        Sys.println("FAIL " + what);
    }
}
