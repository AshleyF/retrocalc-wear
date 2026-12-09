const { test } = require("node:test");
const assert = require("node:assert/strict");
const { RPNCalculator, calculatorWord } = require("../docs/engine.js");
const { conversionRecipe, nextFreeCustomPair } = require("../docs/conversion-editor.js");

function press(calc, code) {
  calc.press(Math.floor(code / 5), code % 5);
}

function ready(calc, patch = {}) {
  calc.restore({
    ...calc.model,
    x: 0, y: 0, z: 0, t: 0, display: "0", editing: false, lift: true,
    ...patch,
  });
}

test("a saved error keeps X at 0", () => {
  const calc = new RPNCalculator();
  ready(calc, { x: -1, display: "-1" });
  press(calc, 226);
  assert.equal(calc.model.display, "NaN");
  assert.equal(calc.model.x, 0);
  const saved = JSON.parse(JSON.stringify(calc.model));
  saved.x = NaN;
  calc.restore(saved);
  assert.equal(calc.model.x, 0);
  press(calc, 11);
  assert.equal(calc.model.x, 1);
  assert.equal(calc.model.y, 0);
  assert.notEqual(calc.model.display, "NaN");
});

test("a save from before stack lift pushes the next digit", () => {
  const calc = new RPNCalculator();
  const snapshot = { ...calc.model, x: 5, display: "5", editing: false, y: 1 };
  delete snapshot.lift;
  calc.restore(snapshot);
  assert.equal(calc.model.lift, true);
  press(calc, 1);
  assert.equal(calc.model.x, 7);
  assert.equal(calc.model.y, 5);
});

test("TVM recall ignores digits past FV and still accepts 0 through 4", () => {
  const calc = new RPNCalculator();
  ready(calc, { x: 9, display: "9", tvmRegisters: [10, 20, 30, 40, 50] });
  press(calc, 142);
  assert.equal(calc.model.numberedMemoryAction, "tvmRecall");
  press(calc, 7);
  assert.equal(calc.model.x, 9);
  assert.equal(calc.model.numberedMemoryAction, "tvmRecall");
  press(calc, 9);
  assert.equal(calc.model.numberedMemoryAction, "tvmRecall");
  assert.equal(calc.model.gMode, true);
  press(calc, 6);
  assert.equal(calc.model.x, 50);
  assert.equal(calc.model.numberedMemoryAction, null);
});

test("amortizing the original term works when solved N is one ulp low", () => {
  const calc = new RPNCalculator();
  const payment = -386.656030588565;
  ready(calc, { tvmRegisters: [0, 0.5, 20000, payment, 0] });
  press(calc, 135);
  assert.equal(calc.model.x, 60);

  ready(calc, { x: 60, display: "60", tvmRegisters: [60, 0.5, 20000, payment, 0] });
  press(calc, 144);
  const exact = calc.model.x;
  assert.equal(Number.isFinite(exact), true);

  const low = 60 - Number.EPSILON * 8;
  ready(calc, { x: 60, display: "60", tvmRegisters: [low, 0.5, 20000, payment, 0] });
  press(calc, 144);
  assert.equal(calc.model.x, exact);
  assert.notEqual(calc.model.display, "NaN");
});

test("a fractional period solves for interest", () => {
  const calc = new RPNCalculator();
  ready(calc, { tvmRegisters: [0.5, 0, -100, 0, 110] });
  press(calc, 136);
  assert.ok(Math.abs(calc.model.x - 21) < 1e-9);
});

test("simple interest accepts a rate of -100 percent", () => {
  const calc = new RPNCalculator();
  ready(calc, { tvmRegisters: [2, -100, 100, 0, 0] });
  press(calc, 159);
  assert.equal(calc.model.x, -200);
  ready(calc, { tvmRegisters: [2, -50, 100, 0, 0] });
  press(calc, 159);
  assert.equal(calc.model.x, -100);
});

test("combinations of large arguments stay exact", () => {
  const calc = new RPNCalculator();
  ready(calc, { x: 23, y: 54, display: "23" });
  press(calc, 71);
  assert.equal(calc.model.x, 1085929983159840);
  ready(calc, { x: 24, y: 55, display: "24" });
  press(calc, 71);
  assert.equal(calc.model.x, 2488589544741300);
  ready(calc, { x: 3, y: 10, display: "3" });
  press(calc, 71);
  assert.equal(calc.model.x, 120);
});

test("store, TVM store, and cash-flow append replace X with the next digit", () => {
  const calc = new RPNCalculator();
  ready(calc, { x: 8, y: 1, display: "8" });
  press(calc, 78);
  press(calc, 16);
  assert.equal(calc.model.numberedRegisters[0], 8);
  assert.equal(calc.model.lift, false);
  press(calc, 11);
  assert.equal(calc.model.x, 1);
  assert.equal(calc.model.y, 1);

  ready(calc, { x: 8, y: 1, display: "8" });
  press(calc, 130);
  assert.equal(calc.model.tvmRegisters[0], 8);
  assert.equal(calc.model.lift, false);
  press(calc, 11);
  assert.equal(calc.model.y, 1);

  ready(calc, { x: 4, y: 1, display: "4" });
  press(calc, 150);
  assert.deepEqual(calc.model.cashFlows, [4]);
  assert.equal(calc.model.lift, false);
  press(calc, 11);
  assert.equal(calc.model.y, 1);
});

test("undo restores lift after a TVM store and a cash-flow append", () => {
  const calc = new RPNCalculator();
  ready(calc, { x: 4, y: 1, display: "4", tvmRegisters: [0, 0, 0, 0, 0] });
  press(calc, 130);
  assert.equal(calc.undo(), true);
  assert.equal(calc.model.lift, true);
  assert.equal(calc.model.tvmRegisters[0], 0);
  press(calc, 11);
  assert.equal(calc.model.y, 4);

  ready(calc, { x: 4, y: 1, display: "4", cashFlows: [] });
  press(calc, 150);
  assert.equal(calc.undo(), true);
  assert.equal(calc.model.lift, true);
  assert.deepEqual(calc.model.cashFlows, []);
  press(calc, 11);
  assert.equal(calc.model.y, 4);
});

test("FIX and begin mode survive a save", () => {
  const calc = new RPNCalculator();
  ready(calc, { tvmBegins: true });
  press(calc, 76);
  assert.equal(calc.model.awaitingFixDigit, true);
  calc.restore(JSON.parse(JSON.stringify(calc.model)));
  assert.equal(calc.model.awaitingFixDigit, true);
  assert.equal(calc.model.tvmBegins, true);
});

test("an older financial save keeps the TVM registers that used to share storage", () => {
  const calc = new RPNCalculator();
  const snapshot = {
    ...calc.model,
    numberedRegisters: [60, 0.5, 20000, -390, 0, 5, 6, 7, 8, 9],
    tvmBegins: false,
  };
  delete snapshot.tvmRegisters;
  calc.restore(snapshot);
  assert.deepEqual(calc.model.tvmRegisters, [60, 0.5, 20000, -390, 0]);
  assert.deepEqual(calc.model.numberedRegisters, [60, 0.5, 20000, -390, 0, 5, 6, 7, 8, 9]);
});

test("upside-down calculator words match the readout and ignore ordinary results", () => {
  const cases = require("../apple/Engine/Tests/RetroRPNEngineTests/Fixtures/calculator-words.json");
  for (const [readout, word] of cases) assert.equal(calculatorWord(readout), word, readout);
});

test("each new custom factor takes the next free letter pair", () => {
  assert.equal(nextFreeCustomPair([]), 0);
  assert.equal(nextFreeCustomPair([{ category: "Custom factor", customPair: 0 }]), 1);
  const full = Array.from({ length: 13 }, (_, customPair) => ({ category: "Custom factor", customPair }));
  assert.equal(nextFreeCustomPair(full), 0);
});

test("numbered Store and Recall ignore non-digit keys while awaiting a register", () => {
  const calc = new RPNCalculator();
  const numberedRegisters = [0, 0, 7, 0, 0, 0, 0, 0, 0, 0];
  for (const [opcode, action] of [[78, "store"], [79, "recall"]]) {
    ready(calc, { x: 4, y: 3, display: "4", numberedRegisters });
    press(calc, opcode);
    const waiting = calc.model;
    for (const key of [5, 4, 9, 14, 17, 270]) press(calc, key);
    assert.deepEqual(calc.model, waiting);
    calc.pressConversion({ label: "test", scale: 2 });
    assert.deepEqual(calc.model, waiting);
    assert.equal(calc.model.numberedMemoryAction, action);
    press(calc, 12);
    assert.equal(calc.model.numberedMemoryAction, null);
    assert.equal(action === "store" ? calc.model.numberedRegisters[2] : calc.model.x, action === "store" ? 4 : 7);
  }
});

test("Celsius and Fahrenheit recipes convert common landmarks exactly", () => {
  const pair = {
    category: "Temperature",
    from: {short: "°F", scale: 5 / 9, offset: 255.3722222222222},
    to: {short: "°C", scale: 1, offset: 273.15},
  };
  for (const [fahrenheit, celsius] of [[32, 0], [212, 100], [-40, -40]]) {
    for (const [reverse, input, expected] of [[false, fahrenheit, celsius], [true, celsius, fahrenheit]]) {
      const calc = new RPNCalculator();
      ready(calc, {x: input});
      calc.pressConversion(conversionRecipe(pair, reverse));
      assert.equal(calc.model.x, expected);
    }
  }
});

test("synced macros preserve the calculation and survive undo and redo", () => {
  const calc = new RPNCalculator();
  press(calc, 11);
  press(calc, 12);
  const programs = Array.from({ length: 26 }, () => []);
  programs[0] = [13];
  calc.applySyncedPrograms(programs);
  assert.equal(calc.model.x, 12);
  assert.ok(calc.undo());
  assert.equal(calc.model.x, 1);
  assert.deepEqual(calc.model.programs[0], [13]);
  assert.ok(calc.redo());
  assert.equal(calc.model.x, 12);
  assert.deepEqual(calc.model.programs[0], [13]);
});
