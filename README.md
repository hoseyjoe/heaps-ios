# heaps-ios

Turns the HashLink C (`-hl out/main.c`) output of a Heaps / HaxeUI-Heaps project into an iOS app
and runs it in the iOS Simulator or on an iPhone plugged into the Mac. The iOS sibling of
heaps-android. No App Store or TestFlight packaging yet.

## Use

In the project's iOS hxml:

```
--library heaps-ios
-hl build/ios/c/main.c
-D no-compilation
--cmd haxelib run heaps-ios build/ios/c simulator com.example.MyApp "My App"
```

`haxelib run heaps-ios <hlcDir> [simulator|device] [appId] [label] [version=<s>] [build=<n>] [icon=<png>] [launchcolor=<RRGGBB>] [privacy=<xcprivacy>] [encryption=exempt|nonexempt] [exportcode=<code>] [team=<id>] [device=<name>]`

`icon=` is the app's icon, a 1024 px PNG without transparency (iOS rounds the corners itself):
`ios-shell/add_assets.sh` compiles it into the bundle with `actool`, which makes every size.

`launchcolor=` is the launch screen's background (`launchcolor=FFFFFF`), which iOS shows until the app
draws: give it the colour the app starts with. iOS takes the launch screen away before the app has drawn,
or has a window: a window in that colour is there from the start (`ios-shell/launch.m`), and the app's own
view has it until the first frame, with a HashLink fork from 2027-01-02 (`libs/sdl/ios_launch.h`).
Without `launchcolor=` iOS uses white, or black in Dark Mode. iOS keeps
an app's launch screen, so delete the app from the phone or Simulator to see a changed one.

`privacy=` is the app's privacy manifest (`PrivacyInfo.xcprivacy`), which the App Store asks for. Without
it the app gets `ios-shell/PrivacyInfo.xcprivacy`: the reasons for the calls HashLink, SDL, SQLite and
libuv make that Apple lists, and no data collected. An app that sends data off the device needs its
own; start from that file and keep its reasons.

`encryption=` answers the App Store's export question in `Info.plist` (`ITSAppUsesNonExemptEncryption`):
`exempt` when the app has no encryption, or only what needs no papers; `nonexempt` otherwise, with
`exportcode=` once Apple has given it a code. Without it App Store Connect asks at every upload. The
answer is yours, not this library's: an app that uses HTTPS here uses Mbed TLS, built into it, while
the exemption Apple describes is for the encryption in iOS itself.

An option it does not know stops the build.

Needs a Mac with Xcode, CMake 3.28+, and a HashLink 2.0+ checkout: `$HASHLINK_SRC`, or the one
the project's `hashlink` haxelib is a dev link into. With a project-local `.haxelib`, link the
library globally too (`haxelib --global dev heaps-ios <this folder>`): `haxelib run` looks there.

## On an iPhone

`device` instead of `simulator`, and `team=<Team ID>` (or `$HEAPS_IOS_TEAM`): the Apple developer
team to sign as. The phone must be plugged in by USB, unlocked, trusted, and in Developer Mode
(Settings > Privacy & Security); `device=<name or UDID>` picks one when several are. The team's
Apple ID must be signed into Xcode (Settings > Accounts).

The build is the same CMake build against the `iphoneos` SDK (`bin/ios-heaps/iphoneos/`).
`Device.hx` then looks among Xcode's provisioning profiles for a development profile for the
bundle id in that team which lists the phone. When there is none (the first build for a phone),
it builds a stub app with automatic signing under the same id
(`bin/ios-heaps/iphoneos/provision-stub/`, CMake's Xcode generator) with
`xcodebuild -allowProvisioningUpdates -allowProvisioningDeviceRegistration`: Xcode registers the
phone with the team and downloads the profile. The real bundle gets that profile as
`embedded.mobileprovision` and is `codesign`ed with its entitlements and the keychain identity
whose certificate the profile names, then `xcrun devicectl` installs and launches it. A free
Apple ID works too; its profiles last 7 days instead of a year.

## What it does

`Run.hx` configures `ios-shell/` with CMake (`ios.toolchain.cmake`, arm64) into
`<project>/bin/ios-heaps/<sdk>/`. That one build compiles the generated C, HashLink (libhl and the
hdlls, static) and the libraries HashLink downloads (SDL3, libpng, libjpeg-turbo, vorbis,
Mbed TLS, libuv) into `HeapsApp.app`, with the project's `assets/` inside. It then boots an
iPhone simulator if none is running, installs the app and launches it.

`ios-shell/main_shim.m` is the entry point SDL calls. It makes the app's Application Support
folder both `HOME` and the working directory (the bundle is read-only on a device and replaced by
every update, so nothing may be saved there), links `assets` in it to the bundle's, and runs
HashLink's main.

## Sound

Add `--library hlopenal` to the project's hxml (and no `-D hl-no-audio`): that puts `openal` in
`hlc.json`, and the shell then builds HashLink's OpenAL binding against Apple's OpenAL.framework
(deprecated, still in the SDK), compiled with OpenAL Soft's headers only so every prim Heaps
references links; the EFX/SOFT extensions Apple lacks raise a Haxe error if called. The audio
session is Ambient: it mixes with the player's music and is silenced by the ring/silent switch.

## The keyboard

A Heaps text field starts SDL text input when it takes focus, and that raises the iOS keyboard:
`main_shim.m` sets `SDL_HINT_ENABLE_SCREEN_KEYBOARD` so it also does in the Simulator, where SDL
sees the Mac's keyboard. SDL slides the whole view up when the keyboard would cover the field
being typed in (HashLink's binding pads the field's rect so its border clears the keyboard too).
In the Simulator, I/O > Keyboard > Toggle Software Keyboard shows it.

The view's top then goes under the status bar. An app that moves its own content clear of the keyboard
asks for no sliding, `haxe.ui.backend.ios.Keyboard.slideWindow(false)` (it needs HashLink, the hoseyjoe
fork, from 2027-01-01; an older one slides it all the same), and each frame for how many pixels of Heaps'
window the keyboard covers from the bottom, `Keyboard.inset()`: 0 when it is down, and what is between
while it slides. haxeui3's Heaps backend does both. An iPad's floating keyboard counts as covering nothing.

## The safe area

HashLink's SDL binding (libs/sdl/ios_safe_area.h in the hoseyjoe fork) shows Heaps the safe area
as if it were the window, so the app stays clear of the status bar, the Dynamic Island and the
home indicator; the bands outside take the clear colour. `sdl.Sdl.setHint("HL_IOS_SAFE_AREA", "0")`
before the window is made gives the app the whole screen.

## Files and the clipboard

`haxe.ui.backend.ios.FileDialog` is the iOS document picker (the Files sheet), with the calls of
heaps-android's `haxe.ui.backend.android.FileDialog`: `openToFile(mime, subdir, callback)` copies
the pick into `subdir` of the working directory and hands back its path; `saveAs(mime, name,
bytes, callback)` asks where to save. The natives are in `ios-shell/file_dialog.m`.

The clipboard needs nothing here: `hxd.System.getClipboardText` / `setClipboardText` go through
SDL, which uses the iOS pasteboard.

## Phone or tablet

`haxe.ui.backend.ios.Device.model()` is what iOS calls the device: "iPhone", "iPad" or "iPod touch"
(`ios-shell/device.m`). iOS no longer gives an app the name its owner gave it.

## The status bar

Behind it is the clear colour (the safe area, above), and iOS picks its text, black or white, by the
phone's Dark Mode. `haxe.ui.backend.ios.Device.statusBarLight(true)` makes the text white, for a dark
clear colour, and `false` black. Call it once the window is open, and again when the colour changes.

## Tests

None needs a Mac, and none builds an app:

```
cmake -P tests/info_plist.cmake
cmake -P tests/hlc_sources.cmake
node --test tests/run-options.mjs
node --test tests/add_assets.mjs
node --test tests/natives.mjs
haxe -p tests -p hxheaps-ios --run KeyboardSlideTest
```

The first checks the `Info.plist` each option gives (`ios-shell/info_plist.cmake`), the second
that only the C files `hlc.json` lists are compiled, not those of classes that are gone
(`ios-shell/hlc_sources.cmake`), the third what `Run.hx` says of a wrong option, the
fourth the asset catalog the icon and the launch colour go in (`ios-shell/add_assets.sh`, with stand-ins for
Apple's tools; it needs a `sh`, Git Bash's on Windows), the fifth that each native the Haxe side names is in
an Objective-C file the shell compiles and that the launch colour is passed on to HashLink, the last where
the keyboard is while it slides.

## Not done yet

- Opening URLs, and heaps-android's other `haxeui_*` natives (back button, billing).
- TestFlight and App Store packaging (a distribution profile, an `.ipa`, upload).
