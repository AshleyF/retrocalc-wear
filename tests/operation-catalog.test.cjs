const { test } = require("node:test");
const assert = require("node:assert/strict");
const { readFileSync } = require("node:fs");
const { join } = require("node:path");
const { runInNewContext } = require("node:vm");
const { RPNCalculator } = require("../docs/engine.js");

const root = join(__dirname, "..");
const source = readFileSync(join(root, "docs/keypad-layouts.js"), "utf8");
const catalog = runInNewContext(source + "\nKEYPAD_DATA.catalog");
const cases = require("../apple/Engine/Tests/RetroRPNEngineTests/Fixtures/operation-cases.json");
const edges = require("../apple/Engine/Tests/RetroRPNEngineTests/Fixtures/edge-cases.json");

test("every catalog operation has a shared engine case", () => {
  const tested = new Set(cases.map(operation => operation.code));
  const missing = Object.values(catalog).flat().filter(([code]) => !tested.has(code));
  assert.deepEqual(Array.from(missing, ([code, , name]) => `${code}: ${name}`), []);
});

function exercise(operation) {
    const calc = new RPNCalculator();
    calc.randomSource = () => 0.25;
    calc.yieldRepeats = false;
    calc.angleUnit = operation.angle ?? "Radians";
    const press = code => calc.press(Math.floor(code / 5), code % 5);
    for (const [x, y] of operation.samples ?? []) {
      calc.restore({ ...calc.model, display: String(x), x, y });
      press(120);
    }
    calc.restore({
      ...calc.model, display: String(operation.x), x: operation.x, y: operation.y,
      z: operation.z ?? 0, t: operation.t ?? 0, editing: operation.editing ?? false,
      lastX: operation.lastX ?? 0, stored: operation.stored ?? 0,
      fixedDecimals: operation.initialFixed ?? null, tvmRegisters: operation.tvm ?? calc.model.tvmRegisters,
      tvmBegins: operation.begins ?? false, cashFlows: operation.flows ?? [],
    });
    if (operation.program !== undefined) {
      const programs = calc.model.programs.map((program, index) => index === operation.program ? [2, 15] : program);
      calc.restore({ ...calc.model, programs });
    }
    press(operation.code);
    for (const code of operation.after ?? []) press(code);
    const result = calc.model;
    if (operation.recorded !== undefined) {
      assert.equal(result.recMode, false);
      assert.deepEqual(result.programs[operation.recorded], [2]);
    }
    const check = (actual, expected) => {
      if (expected === undefined) return;
      const tolerance = expected === 0 ? 1e-9 : Math.abs(expected) * 1e-10;
      assert.ok(Math.abs(actual - expected) <= tolerance, `${operation.name ?? operation.code}: expected ${expected}, got ${actual}`);
    };
    check(result.x, operation.result);
    check(result.y, operation.resultY);
    check(result.z, operation.resultZ);
    check(result.stored, operation.resultStored);
    if (operation.resultCount !== undefined) assert.equal(result.statistics.count, operation.resultCount);
    if (operation.resultBank !== undefined) check(result.tvmRegisters[operation.resultBank], operation.resultBankValue);
    if (operation.resultFlows) assert.deepEqual(result.cashFlows, operation.resultFlows);
    if (operation.display !== undefined) assert.equal(result.display, operation.display);
    if (operation.display === "NaN") assert.equal(result.x, 0);
    if (operation.display === "Infinity") assert.equal(result.x, Infinity);
    if (operation.display === "-Infinity") assert.equal(result.x, -Infinity);
    if (operation.fixed !== undefined) assert.equal(result.fixedDecimals ?? -1, operation.fixed);
    if (operation.timing !== undefined) assert.equal(result.tvmBegins, operation.timing);
    if (operation.clearedTVM) assert.deepEqual(result.tvmRegisters, [0, 0, 0, 0, 0]);
}

for (const operation of cases) {
  test(`operation ${operation.code}, X=${operation.x}, Y=${operation.y}`, () => exercise(operation));
}

for (const operation of edges) {
  test(operation.name, () => exercise(operation));
}

test("physical shift order switches to F or arms macro iteration only", () => {
  const calc = new RPNCalculator();
  const press = code => calc.press(Math.floor(code / 5), code % 5);
  press(4); // G then F
  press(9);
  assert.equal(calc.model.fMode, false);
  assert.equal(calc.model.gMode, true);
  press(4); // F then G
  assert.equal(calc.model.fMode, true);
  assert.equal(calc.model.gMode, true);
  press(5); // Multiply has no action in the iteration chord.
  assert.equal(calc.model.x, 0);
  assert.equal(calc.model.fMode, false);
  assert.equal(calc.model.gMode, false);
});

test("FIX ignores unrelated keys and waits for a digit or ALL", () => {
  const calc = new RPNCalculator();
  const press = code => calc.press(Math.floor(code / 5), code % 5);
  for (const code of [3, 14, 12, 76, 5, 15, 9, 14]) press(code);
  assert.equal(calc.model.awaitingFixDigit, true);
  assert.equal(calc.model.x, 2);
  assert.equal(calc.model.y, 9);
  press(13);
  assert.equal(calc.model.fixedDecimals, 3);
  assert.equal(calc.model.awaitingFixDigit, false);
  press(76);
  press(17);
  assert.equal(calc.model.fixedDecimals, null);
  assert.equal(calc.model.awaitingFixDigit, false);
});
