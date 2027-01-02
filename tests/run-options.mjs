// What Run.hx says of its options before it starts a build: a wrong one is named at once. Where there
// is no Mac, a right one gets as far as "needs a Mac"; on a Mac, to the folder with no main.c.
//
//   node --test tests/run-options.mjs
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));
const project = mkdtempSync(join(tmpdir(), "heaps-ios-"));

function run(...options) {
  const r = spawnSync("haxe", ["--run", "Run", "no-such-c", "simulator", "com.example.test", "Test", ...options, project], { cwd: root, encoding: "utf8" });
  assert.equal(r.status, 1, r.stdout + r.stderr);
  return r.stdout + r.stderr;
}
const accepted = /needs a Mac|has no main\.c/;

test("encryption= takes exempt and nonexempt, and may be left out", () => {
  assert.match(run(), accepted);
  assert.match(run("encryption=exempt"), accepted);
  assert.match(run("encryption=nonexempt"), accepted);
  assert.match(run("encryption=nonexempt", "exportcode=test-code"), accepted);
});

test("another encryption= is refused by name", () => {
  assert.match(run("encryption=no"), /encryption "no": `exempt` or `nonexempt`/);
});

test("Apple's code goes with nonexempt only", () => {
  assert.match(run("exportcode=test-code"), /exportcode=.*encryption=nonexempt/);
  assert.match(run("encryption=exempt", "exportcode=test-code"), /exportcode=.*encryption=nonexempt/);
});

test("launchcolor= takes six hex digits, and may be left out", () => {
  assert.match(run("launchcolor=FFFFFF"), accepted);
  assert.match(run("launchcolor=1a2b3c"), accepted);
  for (const wrong of ["white", "FFF", "#FFFFFF", "0xFFFFFF", ""])
    assert.match(run("launchcolor=" + wrong), /launchcolor ".*": six hex digits/, wrong);
});

test("an option it does not know is refused, not taken for a name", () => {
  assert.match(run("encrypton=exempt"), /unknown option encrypton=/);
});
