// Every native the Haxe side names is in an Objective-C file the shell compiles, with as many
// arguments. Otherwise only the linker would say so, at the end of an app's build on a Mac.
//
//   node --test tests/natives.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";

const root = new URL("..", import.meta.url);
const read = (path) => readFileSync(new URL(path, root), "utf8");
const count = (args) => (/^\s*(void)?\s*$/.test(args) ? 0 : args.split(",").length);

const shell = read("ios-shell/CMakeLists.txt");
const compiled = shell.match(/add_executable\(app ([^)]*)\)/)[1].split(/\s+/).filter((f) => f.endsWith(".m"));
const arc = shell.match(/set_source_files_properties\(([^)]*)-fobjc-arc/)[1];

const defined = new Map();
for (const file of compiled)
  for (const [, name, args] of read("ios-shell/" + file).matchAll(/^[a-z]\w*[ *]+haxeui_(\w+)\(([^)]*)\) \{/gm)) defined.set(name, count(args));

const folder = "hxheaps-ios/haxe/ui/backend/ios/";
for (const file of readdirSync(new URL(folder, root)))
  for (const [, name, args] of read(folder + file).matchAll(/@:hlNative\("haxeui", "(\w+)"\)\s+static function \w+\(([^)]*)\)/g))
    test(`${file}: ${name}`, () => {
      assert.ok(defined.has(name), `no haxeui_${name} in ${compiled.join(", ")}`);
      assert.equal(defined.get(name), count(args), "arguments");
    });

test("each Objective-C file is there, and compiled with ARC", () => {
  const files = readdirSync(new URL("ios-shell/", root)).filter((f) => f.endsWith(".m"));
  assert.deepEqual([...compiled].sort(), files.sort());
  for (const f of files) assert.ok(arc.includes(f), f);
});

// HashLink's sdl library draws it between the launch screen and the first frame (libs/sdl/ios_launch.h).
test("launchcolor= reaches HashLink", () => {
  assert.match(shell, /if\(APP_LAUNCH_COLOR\)\s+set_source_files_properties\(main_shim\.m PROPERTIES COMPILE_DEFINITIONS "LAUNCH_COLOR=\\"\$\{APP_LAUNCH_COLOR\}\\""\)/);
  const main = read("ios-shell/main_shim.m");
  const hint = main.search(/#ifdef LAUNCH_COLOR\s+(?:\/\/.*\s+)*SDL_SetHint\("HL_IOS_LAUNCH_COLOR", LAUNCH_COLOR\);\s+#endif/);
  assert.ok(hint > 0 && hint < main.indexOf("return heaps_ios_hl_main("), "before the app makes its window");
});

// The keyboard connects a UIWindowScene of its own during the launch: a window made for it took the
// place of the app's, which was then gone.
test("the launch window is for the app's own scene, and made once", () => {
  const launch = read("ios-shell/launch.m");
  const made = launch.indexOf("launch_window = ");
  assert.ok(made > 0);
  for (const guard of [/if \(launch_window\b[^;]*\) return;/, /if \([^;]*role isEqualToString:UIWindowSceneSessionRoleApplication\]\) return;/]) {
    const at = launch.search(guard);
    assert.ok(at > 0 && at < made, `${guard} before it is made`);
  }
});
