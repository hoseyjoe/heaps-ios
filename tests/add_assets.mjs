// The asset catalog ios-shell/add_assets.sh hands to actool, which compiles the app's icon and its launch
// colour into the bundle. actool and PlistBuddy are Apple's: stand-ins here write down what they were asked.
// What actool makes of the catalog only a Mac can say. Needs a `sh` (on Windows, Git Bash's).
//
//   node --test tests/add_assets.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { delimiter, join } from "node:path";
import { fileURLToPath } from "node:url";

const script = fileURLToPath(new URL("../ios-shell/add_assets.sh", import.meta.url));
const slashes = p => p.replaceAll("\\", "/");

/** Runs the script for an icon and a colour ("" for none): the catalog it made, and the calls to each tool. */
function add({ icon = false, color = "" }) {
  const dir = mkdtempSync(join(tmpdir(), "add-assets-"));
  const at = name => slashes(join(dir, name));
  for (const tool of ["xcrun", "PlistBuddy"]) {
    writeFileSync(at(tool), `#!/bin/sh\necho "$*" >> "${at(tool)}.log"\n`);
    chmodSync(at(tool), 0o755);
  }
  mkdirSync(at("Test.app"));
  writeFileSync(at("icon.png"), "a png");
  const r = spawnSync("sh", [slashes(script), icon ? at("icon.png") : "", color, at("work"), at("Test.app"), "/x/iPhoneSimulator.sdk", "15.0"], {
    encoding: "utf8",
    env: { ...process.env, PATH: dir + delimiter + process.env.PATH, PLIST_BUDDY: at("PlistBuddy") },
  });
  assert.equal(r.status, 0, r.stdout + r.stderr);
  const calls = tool => existsSync(at(tool + ".log")) ? readFileSync(at(tool + ".log"), "utf8").trim().split("\n") : [];
  const catalog = at("work/Assets.xcassets");
  return {
    sets: readdirSync(catalog).filter(n => n != "Contents.json").sort(),
    json: name => JSON.parse(readFileSync(join(catalog, name, "Contents.json"), "utf8")),
    actool: calls("xcrun"), plist: calls("PlistBuddy"),
  };
}

test("a colour alone: a colour set, no icon asked for, Info.plist left alone", () => {
  const made = add({ color: "1A2b3C" });
  assert.deepEqual(made.sets, ["LaunchBackground.colorset"]);
  const colors = made.json("LaunchBackground.colorset").colors;
  // One colour, with no dark variant: the same in Dark Mode.
  assert.equal(colors.length, 1);
  assert.equal(colors[0].appearances, undefined);
  assert.deepEqual(colors[0].color, { "color-space": "srgb", components: { red: "0x1A", green: "0x2b", blue: "0x3C", alpha: "1.000" } });
  assert.equal(made.actool.length, 1);
  assert.doesNotMatch(made.actool[0], /--app-icon/);
  assert.match(made.actool[0], /--platform iphonesimulator --minimum-deployment-target 15\.0/);
  assert.deepEqual(made.plist, []);
});

test("an icon alone: no colour set, and its keys merged into Info.plist", () => {
  const made = add({ icon: true });
  assert.deepEqual(made.sets, ["AppIcon.appiconset"]);
  assert.equal(made.json("AppIcon.appiconset").images[0].filename, "AppIcon.png");
  assert.match(made.actool[0], /--app-icon AppIcon/);
  assert.match(made.plist.at(-1), /Merge .*icon-partial\.plist/);
});

// A bundle has one Assets.car: two runs of actool would leave only the second's.
test("both go in one catalog, compiled once", () => {
  const made = add({ icon: true, color: "FFFFFF" });
  assert.deepEqual(made.sets, ["AppIcon.appiconset", "LaunchBackground.colorset"]);
  assert.equal(made.actool.length, 1);
});
