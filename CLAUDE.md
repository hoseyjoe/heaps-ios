# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A haxelib "run" library: `heaps-ios` builds the HashLink C (`-hl out/main.c`) of a Heaps / HaxeUI-Heaps project
into an iOS app, and runs it in the Simulator or on an iPhone plugged into the Mac. The iOS sibling of
heaps-android. README.md has the use: every option, the iPhone set-up, and what each native does. Keep it so.

There is nothing to build here on its own, no linter and no CI. An app is built from a project that uses this
library, on a Mac with Xcode; its `haxelib dev` link (`haxelib --global dev heaps-ios <this folder>`) points here.

## Tests

None needs a Mac, and none builds an app. Run all six after any change:

```bash
cmake -P tests/info_plist.cmake      # the Info.plist each option gives
cmake -P tests/hlc_sources.cmake     # which C files are compiled
node --test tests/run-options.mjs    # what Run.hx says of a wrong option
node --test tests/add_assets.mjs     # the icon's and launch colour's asset catalog; needs a sh (Git Bash on Windows)
node --test tests/natives.mjs        # each Haxe native is in a compiled .m, with as many arguments
haxe -p tests -p hxheaps-ios --run KeyboardSlideTest   # the keyboard's height while it slides
```

What they cannot tell: whether Objective-C compiles, what `actool` makes of the catalog, signing, and how
anything looks. Say so rather than calling such a change done; it is done once a Mac has built and shown it.

Logic that can be wrong goes where a test reaches it without a Mac. That is why `info_plist.cmake` and
`hlc_sources.cmake` are files apart from `CMakeLists.txt` and run with `cmake -P`, and why `add_assets.sh` takes
its `xcrun` from the `PATH` and its PlistBuddy from `PLIST_BUDDY`.

## How a build goes

1. `Run.hx` reads the options, then runs CMake on `ios-shell/` into `<project>/bin/ios-heaps/<sdk>/`
   (`iphonesimulator` or `iphoneos`). haxelib runs it from this folder, with the project's as the last argument.
2. `ios-shell/CMakeLists.txt` compiles the app's C, HashLink (static: libhl and its hdlls, from the checkout
   in `$HASHLINK_SRC` or behind the `hashlink` dev link) and the libraries HashLink downloads, into `HeapsApp.app`.
3. Simulator: `simctl` installs and launches it. iPhone: `Device.hx` finds the phone and a provisioning profile
   (Xcode makes one through a stub app when none fits), signs, and `devicectl` installs.

There are two `Device.hx`: the one at the top is step 3's; `hxheaps-ios/haxe/ui/backend/ios/Device.hx` is the
library's, for the app.

## Adding an option

`name=value`, in lower case. It goes through `Run.hx` (parse, check, `-DAPP_...`), a cache variable in
`CMakeLists.txt`, and usually `info_plist.cmake` and `Info.plist.in`; then the tests, the usage line in `Run.hx`'s
comment and README.md. Check its value before the "needs a Mac" line in `Run.hx`, or no test can reach the check.
An option `Run.hx` does not know stops the build, so a project that passes a new one needs this library updated too.

## Adding a native

1. Haxe, in `hxheaps-ios/haxe/ui/backend/ios/`: `@:hlNative("haxeui", "<name>")` under `#if (heaps_ios && hl)`, behind
   a public function that does nothing elsewhere, so the same code compiles on other targets.
2. Objective-C, in `ios-shell/*.m`: `haxeui_<name>(...)`, with an `@autoreleasepool`. A new `.m` goes in both
   `add_executable` and the `-fobjc-arc` line of `CMakeLists.txt`, and a new framework in `target_link_libraries`.

- Strings cross as zero-terminated UTF-16 `hl.Bytes`. A Haxe `String` argument would arrive as a pointer to the
  string object.
- The app's main runs on UIKit's main thread, so a native is on it already and must not wait for the user.
  What answers later is polled from Haxe (`FileDialog`).
- SDL owns the window and its view controller; `window.h` finds the window.
- Keep the calls the same as heaps-android's where it has the feature: an app then differs by a define only.

## Gotchas

- **POST_BUILD steps run only when the app links.** CMake copies `Info.plist` into the bundle again at every
  reconfigure, without linking, so a key merged in after the link is lost (an iPhone then showed a blank icon).
  Keys go in `info_plist.cmake`. A file a POST_BUILD step uses needs `LINK_DEPENDS`, or a
  changed one stays out of the app.
- **A bundle has one `Assets.car`.** Everything in an asset catalog goes through the one `actool` run in `add_assets.sh`.
- **haxe never deletes the C of a class that is gone.** Only the files `hlc.json` lists are compiled; do not glob.
- **HashLink and the app's C have to agree on `HL_LEGACY_HLC`** (type layout, by the Haxe version): `CMakeLists.txt`
  sets it for both.
- **The link is static**, so each primitive the generated C names must exist, used or not. Hence OpenAL
  Soft's headers over Apple's OpenAL framework.
- **The bundle is read-only and replaced by updates.** `main_shim.m` makes Application Support the working directory
  and `HOME`.
- **The toolchain file is read again by every `try_compile` and external project**, which see none of the cache: the SDK
  reaches it through `HEAPS_IOS_SDK` in the environment.
- **iOS keeps an app's launch screen**: delete the app to see a changed one.
- **`encryption=` is a legal answer**, the app's developer's to give. Never fill it in for them.
- **`HL_IOS_KEYBOARD_SLIDE`** (`Keyboard.slideWindow`) is a hint the same fork reads in `win_set_text_input_area`: with
  "0" SDL is given a text area without a height, for which it does not slide the view.
- **`HL_IOS_LAUNCH_COLOR`** (`launchcolor=`, from `main_shim.m`) is another (`libs/sdl/ios_launch.h`). SDL's OpenGL view
  covers its window and is black until a frame is drawn, so a colour given to the `UIWindow` does not show. Before
  there is a window at all, `launch.m`'s own is seen.
- The safe area, and the strips outside it, are HashLink's doing (`libs/sdl/ios_safe_area.h` in the hoseyjoe/hashlink
  fork), not this library's.
- On Windows the working copies are mostly CRLF. `.gitattributes` keeps `*.sh` at LF, which `sh` needs.

## Simplified

The RCA app (hoseyjoe/Simplified2.0) is the main project that uses this. It installs the commit in its
`.haxelib/versions.txt`, so after a change here: push this repository first, then put the new commit there.
Its `TODO-osx.md` lists what is still to be tried on a Mac or a phone.
