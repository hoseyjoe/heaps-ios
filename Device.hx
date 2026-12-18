package;

import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;

typedef Phone = {
    /** devicectl's CoreDevice identifier: what `devicectl --device` takes. */
    var id:String;
    /** The hardware UDID: what a provisioning profile lists and xcodebuild's destination names. */
    var udid:String;
    var name:String;
}

/**
 * The device half of Run: a connected iPhone, a development provisioning profile that names it,
 * the bundle signed with that profile, then `devicectl` to install and launch.
 *
 * The CMake build is Unix Makefiles, not Xcode, so nothing in it signs for a device. The profile
 * comes from Xcode all the same: when none on this Mac fits, `provision` builds a stub app with
 * automatic signing under the same bundle id and team, and `xcodebuild -allowProvisioningUpdates
 * -allowProvisioningDeviceRegistration` registers the iPhone with the team and downloads a profile
 * for it. That needs the team's Apple ID signed into Xcode (Settings > Accounts), nothing more.
 */
class Device {
    static final PROFILE_DIRS = [
        "Library/Developer/Xcode/UserData/Provisioning Profiles",   // Xcode 16+
        "Library/MobileDevice/Provisioning Profiles",               // older Xcodes
    ];

    /** The connected iPhone (or iPad), by name or UDID when `want` is given. Fails when there is none. */
    public static function find(want:String):Phone {
        var json = Path.join([tmpDir(), "heaps-ios-devices.json"]);
        if (Run.output("xcrun", ["devicectl", "list", "devices", "--quiet", "--json-output", json]) == null || !FileSystem.exists(json))
            Run.fail("`xcrun devicectl list devices` failed: a device build needs Xcode 15 or later");
        var devices:Array<Dynamic> = haxe.Json.parse(File.getContent(json)).result.devices;
        FileSystem.deleteFile(json);
        var seen = [], phones:Array<Phone> = [];
        for (d in devices) {
            var hw = d.hardwareProperties, props = d.deviceProperties, conn = d.connectionProperties;
            // `reality` is filled in only once the phone is paired: skip what is known to be virtual.
            if (hw == null || hw.platform != "iOS" || hw.reality == "virtual") continue;
            var phone:Phone = {id: d.identifier, udid: hw.udid, name: props != null ? props.name : hw.udid};
            if (want != "" && want != phone.name && want != phone.udid && want != phone.id) continue;
            seen.push(phone.name);
            // A phone paired once and since unplugged stays listed, as "unavailable".
            if (conn != null && conn.tunnelState == "unavailable") continue;
            if (conn != null && conn.pairingState != null && conn.pairingState != "paired")
                Run.fail('${phone.name} is not paired with this Mac yet (${conn.pairingState}): unlock it, tap Trust and enter the passcode');
            if (props != null && props.developerModeStatus == "disabled")
                Run.fail('${phone.name} has Developer Mode off: Settings > Privacy & Security > Developer Mode, then restart it');
            phones.push(phone);
        }
        if (phones.length == 0) {
            var named = want != "" ? ' named "$want"' : "";
            Run.fail(seen.length > 0
                ? 'no iPhone$named is connected (${seen.join(", ")} paired but not reachable): plug it in and unlock it'
                : 'no iPhone$named is connected: plug it in by USB, unlock it and tap Trust');
        }
        if (phones.length > 1 && want == "")
            Run.fail('more than one iPhone is connected (${[for (p in phones) p.name].join(", ")}): pass device=<name>');
        Sys.println('--- heaps-ios: device ${phones[0].name} (${phones[0].udid}) ---');
        return phones[0];
    }

    /** Embeds a profile for `phone` in the bundle and signs it with the certificate the profile names. */
    public static function sign(app:String, appId:String, team:String, phone:Phone, buildDir:String) {
        var profile = findProfile(appId, team, phone.udid);
        if (profile == null) {
            provision(appId, team, phone, buildDir);
            profile = findProfile(appId, team, phone.udid);
            if (profile == null)
                Run.fail('Xcode made no development profile for $appId on ${phone.name} in team $team');
        }
        Sys.println('--- heaps-ios: signing with "${profile.name}" ---');
        File.copy(profile.path, Path.join([app, "embedded.mobileprovision"]));
        var entitlements = Path.join([buildDir, "entitlements.plist"]);
        Run.run("plutil", ["-extract", "Entitlements", "xml1", "-o", entitlements, profile.decoded]);
        // A wildcard profile grants `<prefix>.*`; the app is signed as the one id it is, as Xcode does.
        var appIdent = Run.output("plutil", ["-extract", "application-identifier", "raw", "-o", "-", entitlements]);
        if (appIdent != null && StringTools.endsWith(appIdent, ".*"))
            Run.run("plutil", ["-replace", "application-identifier", "-string",
                appIdent.substr(0, appIdent.length - 1) + appId, entitlements]);
        Run.run("codesign", ["--force", "--sign", profile.identity, "--entitlements", entitlements,
            "--timestamp=none", "--generate-entitlement-der", app]);
    }

    public static function installAndLaunch(app:String, appId:String, phone:Phone) {
        Sys.println('--- heaps-ios: installing on ${phone.name} ---');
        Run.run("xcrun", ["devicectl", "device", "install", "app", "--device", phone.id, app]);
        Sys.println('--- heaps-ios: launching $appId ---');
        // A locked phone refuses the launch; the install has landed all the same.
        if (Sys.command("xcrun", ["devicectl", "device", "process", "launch", "--device", phone.id,
                "--terminate-existing", appId]) != 0)
            Sys.println('heaps-ios: installed, but the launch failed - unlock ${phone.name} and tap the icon. '
                + 'The first launch of a new team asks you to trust it: Settings > General > VPN & Device Management.');
    }

    /**
     * A development profile on this Mac for `appId` (or a wildcard covering it) in `team`, unexpired,
     * that names the phone and one of this Mac's signing identities. The newest wins.
     */
    static function findProfile(appId:String, team:String, udid:String) {
        var identities = signingIdentities();
        var best = null, bestExpiry = 0.0;
        var decodedDir = Path.join([tmpDir(), "heaps-ios-profiles"]);
        if (!FileSystem.exists(decodedDir)) FileSystem.createDirectory(decodedDir);
        var home = Sys.getEnv("HOME");
        for (dir in PROFILE_DIRS) {
            var full = Path.join([home, dir]);
            if (!FileSystem.isDirectory(full)) continue;
            for (f in FileSystem.readDirectory(full)) {
                if (!StringTools.endsWith(f, ".mobileprovision")) continue;
                var path = Path.join([full, f]);
                var decoded = Path.join([decodedDir, Path.withoutExtension(f) + ".plist"]);
                if (Run.output("security", ["cms", "-D", "-i", path, "-o", decoded]) == null) continue;
                inline function get(key:String) return Run.output("plutil", ["-extract", key, "raw", "-o", "-", decoded]);
                if (get("TeamIdentifier.0") != team) continue;
                if (get("Entitlements.get-task-allow") != "true") continue;   // development only
                // The app id's prefix is the team's App ID Prefix, which an older paid team can have
                // apart from its team id: read it off the profile rather than assume the team.
                var prefix = get("ApplicationIdentifierPrefix.0");
                if (prefix == null) prefix = team;
                var appIdent = get("Entitlements.application-identifier");
                if (appIdent != '$prefix.$appId' && appIdent != '$prefix.*') continue;
                var expiry = parseDate(get("ExpirationDate"));
                if (expiry <= Date.now().getTime()) continue;
                if (get("ProvisionsAllDevices") != "true") {
                    var devices = Run.output("plutil", ["-extract", "ProvisionedDevices", "json", "-o", "-", decoded]);
                    if (devices == null || (haxe.Json.parse(devices) : Array<String>).indexOf(udid) < 0) continue;
                }
                var identity = null, i = 0, cert;
                while (identity == null && (cert = get('DeveloperCertificates.$i')) != null) {
                    var sha1 = haxe.crypto.Sha1.make(haxe.crypto.Base64.decode(cert)).toHex().toUpperCase();
                    if (identities.indexOf(sha1) >= 0) identity = sha1;
                    i++;
                }
                if (identity == null) continue;
                // An explicit id outranks a wildcard; then the one that lasts longest.
                var rank = expiry + (appIdent == '$prefix.$appId' ? 1e15 : 0);
                if (best == null || rank > bestExpiry) {
                    best = {path: path, decoded: decoded, identity: identity, name: get("Name")};
                    bestExpiry = rank;
                }
            }
        }
        return best;
    }

    /**
     * Has Xcode register the phone and make a profile: a stub app (CMake, Xcode generator) with
     * automatic signing, built once for the phone. Its product is thrown away.
     */
    static function provision(appId:String, team:String, phone:Phone, buildDir:String) {
        Sys.println('--- heaps-ios: no profile for $appId on ${phone.name} yet: asking Xcode for one ---');
        var src = Path.join([buildDir, "provision-stub"]);
        var out = Path.join([src, "build"]);
        if (!FileSystem.exists(src)) FileSystem.createDirectory(src);
        File.saveContent(Path.join([src, "main.c"]), "int main(void) { return 0; }\n");
        File.saveContent(Path.join([src, "CMakeLists.txt"]), [
            "cmake_minimum_required(VERSION 3.28)",
            "project(provision LANGUAGES C)",
            "set(CMAKE_XCODE_GENERATE_SCHEME ON)",
            "add_executable(provision MACOSX_BUNDLE main.c)",
            "set_target_properties(provision PROPERTIES",
            '    MACOSX_BUNDLE_GUI_IDENTIFIER "$appId"',
            '    XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "$appId"',
            '    XCODE_ATTRIBUTE_DEVELOPMENT_TEAM "$team"',
            '    XCODE_ATTRIBUTE_CODE_SIGN_STYLE Automatic',
            '    XCODE_ATTRIBUTE_CODE_SIGN_IDENTITY "Apple Development"',
            ')',
            ""
        ].join("\n"));
        Run.run("cmake", ["-S", src, "-B", out, "-G", "Xcode", "-DCMAKE_SYSTEM_NAME=iOS",
            "-DCMAKE_OSX_ARCHITECTURES=arm64", "-DCMAKE_OSX_DEPLOYMENT_TARGET=15.0"]);
        var code = Sys.command("xcodebuild", ["-project", Path.join([out, "provision.xcodeproj"]),
            "-scheme", "provision", "-configuration", "Debug", "-destination", 'id=${phone.udid}',
            "-allowProvisioningUpdates", "-allowProvisioningDeviceRegistration", "-quiet", "build"]);
        if (code != 0)
            Run.fail('Xcode could not make a profile for $appId in team $team. Sign in to that team in '
                + 'Xcode > Settings > Accounts; with a free Apple ID, the bundle id must not be taken by another team.');
    }

    /** SHA-1s of the code-signing identities in the keychain. */
    static function signingIdentities():Array<String> {
        var out = Run.output("security", ["find-identity", "-v", "-p", "codesigning"]);
        var found = [];
        if (out != null) for (line in out.split("\n")) {
            var r = ~/\)\s+([0-9A-F]{40})\s/;
            if (r.match(line)) found.push(r.matched(1));
        }
        return found;
    }

    /** plutil prints a <date> as ISO 8601 UTC ("2027-12-17T10:00:00Z"). */
    static function parseDate(s:Null<String>):Float {
        if (s == null) return 0;
        var r = ~/^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d):(\d\d)/;
        if (!r.match(s)) return 0;
        // Date.fromString reads local time; the offset is taken off again. An hour either side of
        // expiry does not matter here.
        var local = Date.fromString('${r.matched(1)}-${r.matched(2)}-${r.matched(3)} ${r.matched(4)}:${r.matched(5)}:${r.matched(6)}');
        return local.getTime() - local.getTimezoneOffset() * 60000.0;
    }

    static function tmpDir():String {
        var t = Sys.getEnv("TMPDIR");
        return t != null && t != "" ? t : "/tmp";
    }
}
