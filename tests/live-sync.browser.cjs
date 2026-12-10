// Run with node --test tests/live-sync.browser.cjs. CHROME_BIN can point to Chromium.
const assert = require("node:assert/strict");
const { spawn } = require("node:child_process");
const { mkdtemp, rm } = require("node:fs/promises");
const { tmpdir } = require("node:os");
const path = require("node:path");
const { pathToFileURL } = require("node:url");
const test = require("node:test");

async function calculatorBrowser(t) {
  const profile = await mkdtemp(path.join(tmpdir(), "retrorpn-sync-"));
  const executable = process.env.CHROME_BIN ??
    (process.platform === "darwin" ? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" : "chromium");
  const chrome = spawn(executable, ["--headless", "--disable-gpu", "--no-first-run",
    "--allow-file-access-from-files", "--remote-debugging-pipe", "--user-data-dir=" + profile, "about:blank"],
  { stdio: ["ignore", "ignore", "inherit", "pipe", "pipe"] });

  let id = 0;
  let buffer = "";
  let stopped;
  const requests = new Map();
  const stop = error => {
    stopped = error;
    for (const { reject } of requests.values()) reject(error);
    requests.clear();
  };
  chrome.on("error", stop);
  chrome.on("exit", code => stop(new Error("Chrome exited (" + code + ")")));
  chrome.stdio[3].on("error", stop);
  chrome.stdio[4].setEncoding("utf8");
  chrome.stdio[4].on("data", chunk => {
    buffer += chunk;
    let end;
    while ((end = buffer.indexOf("\0")) >= 0) {
      const message = JSON.parse(buffer.slice(0, end));
      buffer = buffer.slice(end + 1);
      const request = requests.get(message.id);
      if (!request) continue;
      requests.delete(message.id);
      if (message.error) request.reject(new Error(message.error.message));
      else request.resolve(message.result);
    }
  });
  t.after(async () => {
    if (chrome.pid && chrome.exitCode === null && chrome.signalCode === null) {
      const closed = new Promise(resolve => chrome.once("exit", resolve));
      chrome.kill();
      await closed;
    }
    await rm(profile, { recursive: true, force: true });
  });
  const send = (method, params, sessionId) => {
    if (stopped) return Promise.reject(stopped);
    return new Promise((resolve, reject) => {
      requests.set(++id, { resolve, reject });
      chrome.stdio[3].write(JSON.stringify({ id, method, params, sessionId }) + "\0");
    });
  };
  const { targetInfos } = await send("Target.getTargets", {});
  const { sessionId } = await send("Target.attachToTarget", {
    targetId: targetInfos.find(target => target.type === "page").targetId,
    flatten: true,
  });
  const call = (method, params) => send(method, params, sessionId);
  async function evaluate(expression) {
    const result = await call("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
    assert.ok(!result.exceptionDetails, result.exceptionDetails?.exception?.description ?? result.exceptionDetails?.text);
    return result.result.value;
  }

  await call("Emulation.setDeviceMetricsOverride", { width: 340, height: 720, deviceScaleFactor: 1, mobile: true });
  await call("Page.enable", {});
  await call("Page.addScriptToEvaluateOnNewDocument", {
    source: `
      window.syncMessages = [];
      window.webkit = { messageHandlers: { retrorpnConfiguration: {
        postMessage(fields) { syncMessages.push(fields); }
      }}};
    `,
  });
  await call("Page.navigate", { url: pathToFileURL(path.join(__dirname, "../docs/index.html")).href });
  for (let attempt = 0; attempt < 100; attempt++) {
    if (await evaluate("document.documentElement.dataset.calculatorReady === 'true'")) {
      assert.equal(await evaluate("Boolean(configurationBridge && window.syncMessages)"), true,
        "The companion bridge stub must be injected before app.js loads");
      return evaluate;
    }
    await new Promise(resolve => setTimeout(resolve, 30));
  }
  throw new Error("Calculator did not initialize");
}

test("iPhone calculator with delayed and interrupted Watch updates", { timeout: 30000 }, async t => {
  const evaluate = await calculatorBrowser(t);
  const helpers = `
    const paint = () => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
    const expect = (test, description) => { if (!test) throw Error(description); };
    const fresh = new RPNCalculator().model;
    const frame = async (model = {}, ack = 0, other = {}) => {
      applyRetroRPNLiveCalculator(JSON.stringify({
        model: {...fresh, ...model}, keypad: "Advanced", hArmed: false, hWithG: false, ...other
      }), ack);
      await paint();
    };
    const tap = code => { userPress(code); return Number(syncMessages.at(-1)._inputSequence); };
    const x = () => mirrorCalculator.model.x;
    const display = () => mirrorCalculator.model.display;
    const openDisplay = () => {
      for (const type of ["pointerdown", "pointerup"]) {
        lcd.dispatchEvent(new PointerEvent(type, { bubbles: true, pointerId: 1, isPrimary: true }));
      }
    };
    setRetroRPNLiveMirror(false);
    offlineBaseline = offlineWatchFrame = pendingCalculationCopy = null;
    setCalculationConflict(false);
    setRetroRPNLiveMirror(true);
    await frame();
  `;
  async function check(name, scenario) {
    await t.test(name, async () => evaluate(`(async () => { ${helpers} ${scenario} })()`));
  }

  await check("expanded display prefers the iPhone bundle version", `
    window.retroRPNBundleVersion = "2.99";
    openDisplay();
    try {
      expect(lcd.querySelector(".credit-title small")?.textContent === "2.99", "The display ignored the bundle version");
    } finally {
      delete window.retroRPNBundleVersion;
      openDisplay();
    }
  `);

  await check("Enter shows only its assigned H legend in the CLR position", `
    const page = keypadPages.find(page => page.mode === "Advanced");
    const id = assignmentKey(page.mode, 14);
    const previous = keyAssignments[id];
    const factory = defaultAssignments(page.mode, 14);
    const legend = () => page.buttons[14].querySelector(".enter-clear");
    try {
      keyAssignments[id] = {G:factory.G, F:factory.F};
      updateAssignmentLegends();
      expect(legend().hidden, "Clearing H left a CLR label");
      keyAssignments[id].H = 41;
      updateAssignmentLegends();
      expect(!legend().hidden && legend().textContent === functionLegend(41), "Custom H missed the CLR position");
      expect(!page.element.querySelector('.advanced-legend[data-key-code="14"] .number-page-h'),
        "Custom H also appeared above Enter");
      delete keyAssignments[id];
      updateAssignmentLegends();
      expect(!legend().hidden && legend().textContent === "CLR", "Restoring the key did not restore CLR");
    } finally {
      if (previous) keyAssignments[id] = previous;
      else delete keyAssignments[id];
      rebuildKeypadPage(page);
    }
  `);

  await check("rapid digits survive partial, coalesced and correcting acknowledgements", `
    const one = tap(11);
    tap(12);
    const three = tap(13);
    expect(display() === "123", "Digits waited for the Watch");
    await frame({x:1, display:"1", editing:true}, one);
    expect(display() === "123", "Older acknowledgement erased newer digits");
    await frame({x:124, display:"124"}, three);
    expect(display() === "124", "Authoritative correction was ignored");
  `);

  await check("unconfirmed phone taps survive repeated Watch states and are resent in order", `
    const one = tap(11);
    const two = tap(12);
    await frame({x:0,display:"0"}, 0);
    await frame({x:0,display:"0"}, 0);
    expect(display() === "12", "Unacknowledged taps disappeared behind a Watch refresh");
    let pending = JSON.parse(syncMessages.at(-1)._pendingKeys);
    expect(pending.map(key => key.sequence).join() === [one,two].join(), "A later packet did not carry the earlier tap");
    await frame({x:1,display:"1",editing:true}, one);
    const three = tap(13);
    pending = JSON.parse(syncMessages.at(-1)._pendingKeys);
    expect(pending.map(key => key.sequence).join() === [two,three].join(), "Confirmed input was sent again");
    expect(display() === "123", "Input order was lost");
  `);

  await check("the page and its scrolling panels suppress double-tap zoom", `
    for (const selector of ["html", "#state", "#problems"]) {
      expect(getComputedStyle(document.querySelector(selector)).touchAction === "manipulation", "Zoom is enabled on " + selector);
    }
  `);

  await check("a delayed Watch frame cannot pull the iPhone back to its old keypad", `
    await frame({}, 0, {watchRevision:3});
    const lastInput = () => syncMessages.findLast(message => message._pendingKeys !== undefined);
    selectKeypadPage("Classic", null, false, true);
    const swipe = Number(lastInput()._inputSequence);
    expect(JSON.parse(lastInput()._pendingKeys)[0].watchRevision === 3, "Swipe did not record its Watch revision");
    await frame({}, 0, {watchRevision:3});
    expect(keypadMode === "Classic", "An old Watch frame undid the swipe");
    tap(11);
    expect(JSON.parse(lastInput()._pendingKeys).length === 1, "Key reached Watch before the keypad change was confirmed");
    await frame({}, swipe, {keypad:"Classic", watchRevision:3});
    const pending = JSON.parse(lastInput()._pendingKeys);
    expect(pending.length === 1 && pending[0].code === 11, "Held-back key was not sent after the swipe");
    expect(display() === "1", "Swipe confirmation erased the next digit");
  `);

  await check("a conflicting Watch revision preserves the phone input for resolution", `
    await frame({}, 0, {watchRevision:3});
    const input = tap(11);
    await frame({x:7,display:"7"}, input, {watchRevision:4,rejectedInput:input});
    expect(calculationConflict && visibleCalculator().model.display === "1", "Concurrent Watch input erased the phone edit");
    resolveRetroRPNCalculationConflict(false);
    await paint();
    expect(!calculationConflict && visibleCalculator().model.display === "7", "The explicit Watch choice did not take effect");
  `);

  for (const keepPhone of [true, false]) {
    await check("choosing the " + (keepPhone ? "phone" : "Watch") + " resolves a conflict with painting paused", `
      await frame({}, 0, {watchRevision:3});
      const input = tap(11);
      await frame({x:7,display:"7"}, input, {watchRevision:4,rejectedInput:input});
      const originalRAF = window.requestAnimationFrame;
      window.requestAnimationFrame = () => 999;
      try {
        resolveRetroRPNCalculationConflict(${keepPhone});
        if (${keepPhone}) {
          expect(!calculationConflict && visibleCalculator().model.display === "1",
            "The phone choice waited for the Watch");
          finishRetroRPNCalculationCopy(true);
          const copy = syncMessages.findLast(message => message._copyCalculation);
          applyRetroRPNLiveCalculator(copy._copyCalculation, 0);
        }
        expect(!calculationConflict && syncMessages.findLast(message => message._calculationConflict)._calculationConflict === "false",
          "The native conflict controls did not receive dismissal");
        expect(visibleCalculator().model.display === (${keepPhone} ? "1" : "7"), "The selected state was not applied");
      } finally {
        window.requestAnimationFrame = originalRAF;
      }
    `);
  }

  await check("a rejected background copy restores the choice without reverting the phone", `
    await frame({}, 0, {watchRevision:3});
    const input = tap(11);
    await frame({x:7,display:"7"}, input, {watchRevision:4,rejectedInput:input});
    resolveRetroRPNCalculationConflict(true);
    expect(!calculationConflict && visibleCalculator().model.display === "1", "The choice waited for sync");
    userPress(12);
    finishRetroRPNCalculationCopy(false);
    expect(calculationConflict && visibleCalculator().model.display === "12", "A rejected copy discarded local input");
  `);

  await check("disconnecting during a conflict preserves local digits", `
    await frame({}, 0, {watchRevision:3});
    const input = tap(11);
    await frame({x:7,display:"7"}, input, {watchRevision:4,rejectedInput:input});
    setRetroRPNLiveMirror(false, true);
    expect(visibleCalculator().model.display === "1", "Disconnect erased the conflicting phone digit");
    userPress(12);
    setRetroRPNLiveMirror(true);
    await frame({x:7,display:"7"}, 0, {watchRevision:4});
    expect(calculationConflict && visibleCalculator().model.display === "12", "Reconnect overwrote both phone digits");
  `);

  await check("sync status checks the Watch readout as well as the acknowledged model", `
    const status = () => syncMessages.findLast(message => message._calculationSyncStatus)?._calculationSyncStatus;
    await frame({x:60,display:"60"}, 0, {watchReadout:"      12"});
    expect(status() === "different", "Different readouts were called in sync");
    expect(syncMessages.findLast(message => message._calculationSyncStatus)._calculationSyncDetail
      === "Displays differ because of a local rate or formatting",
      "A matching calculation did not explain the readout");
    await frame({x:60,display:"60"}, 0, {watchReadout:"      60"});
    expect(status() === "confirmed", "Matching readouts did not confirm sync");
    await frame({x:60,display:"60"}, 0, {watchPresentation:"stopwatch"});
    expect(status() === "otherView", "A Watch stopwatch was treated as the shared calculator view");
  `);

  await check("G plus stays pending until the Watch confirms ST", `
    await frame({x:42,display:"42"});
    const latestStatus = () => syncMessages.findLast(message => message._calculationSyncStatus)?._calculationSyncStatus;
    const g = tap(4);
    const store = tap(15);
    expect(mirrorCalculator.model.stored === 42 && latestStatus() === "pending", "The optimistic store was shown as confirmed");
    await frame({x:42,display:"42",fMode:true}, g);
    expect(mirrorCalculator.model.stored === 42 && latestStatus() === "pending", "An older frame undid or confirmed ST");
    await frame({x:42,display:"42",stored:42}, store);
    expect(!calculationConflict && latestStatus() === "confirmed", "Matching ST did not confirm sync");
  `);

  await check("a Watch acknowledgement with the wrong ST value preserves the phone store", `
    await frame({x:42,display:"42"});
    tap(4);
    const store = tap(15);
    await frame({x:42,display:"42",stored:0}, store);
    expect(calculationConflict && visibleCalculator().model.stored === 42, "A mismatched acknowledgement erased ST");
    const differences = JSON.parse(syncMessages.findLast(message => message._calculationDifferences)._calculationDifferences);
    expect(differences.some(row => row.label === "ST" && row.phone === "42" && row.watch === "0"), "The conflict omitted ST");
  `);

  await check("unanswered input reports a stall and requests a fresh frame", `
    tap(11);
    pendingMirrorInputs[0].sentAt -= 3000;
    lastLiveProbeAt -= 4000;
    const begin = syncMessages.length;
    for (let count = 0; count < 20 && !syncMessages.slice(begin).some(message => message._refreshLiveCalculation); count++) {
      await new Promise(resolve => setTimeout(resolve, 50));
    }
    const updates = syncMessages.slice(begin);
    expect(updates.some(message => message._calculationSyncStatus === "stalled"), "The silent link still looked synced");
    expect(updates.some(message => message._refreshLiveCalculation), "No recovery frame was requested");
    expect(updates.some(message => message._liveKey === "11") && display() === "1", "The pending digit was lost on retry");
  `);

  await check("Watch register view leaves iPhone keypad, modifiers, FIX and math usable", `
    await frame({x:1, display:"1", fullscreen:true});
    expect(!keypadPager.hidden, "Watch expansion hid the iPhone keypad");
    const g = tap(4);
    expect(annunciatorNames().includes("sym_g"), "G waited for the Watch");
    tap(11);
    expect(Math.abs(x() - Math.sin(1)) < 1e-10, "Shifted sine waited for the Watch");
    await frame({x:1, display:"1", fullscreen:true, fMode:true}, g);
    expect(Math.abs(x() - Math.sin(1)) < 1e-10, "Partial G acknowledgement erased sine");
    await frame({x:1, display:"1", fullscreen:true}, 999);
    tap(H_KEY);
    tap(4);
    expect(mirrorShift.armed && mirrorShift.withG, "GH did not apply locally");
    await frame({x:1, display:"1", fullscreen:true}, 999);
    tap(9);
    tap(H_KEY);
    expect(mirrorCalculator.model.awaitingFixDigit, "FH did not arm FIX");
    tap(12);
    expect(mirrorCalculator.model.fixedDecimals === 2, "FIX did not consume the digit");
  `);

  await check("iPhone register view stays open and scrollable across Watch updates", `
    openDisplay();
    expect(keypadPager.hidden && !calc.model.fullscreen, "Expansion changed the standalone calculator");
    for (const pane of ["stats", "tvm", "storage"]) {
      lcd.querySelector('[data-register-pane="' + pane + '"]').click();
      expect(lcd.dataset.view === "stack-" + pane, "Register tab did not open: " + pane);
    }
    const list = lcd.querySelector(".lcd-storage-rows");
    expect(list.querySelectorAll(".lcd-row").length === 10, "Storage is missing registers");
    await frame({fullscreen:true, numberedRegisters:[10,11,12,13,14,15,16,17,18,19]});
    expect(lcd.dataset.view === "stack-storage", "Incoming frame closed the registers");
    expect(list.querySelector(".lcd-row").getAttribute("aria-label") === "0 10", "Visible registers did not update");
    lcd.querySelector('[aria-label="Close stack"]').click();
    expect(!keypadPager.hidden && lcd.dataset.view === "watch-mirror", "Local close did not restore the mirrored keypad");
  `);

  await check("session reset preserves unrejected inputs and discards the expired frame", `
    const rejected = tap(11);
    tap(12);
    rejectRetroRPNLiveInput(rejected);
    expect(display() === "2", "Rejection erased unrelated pending input");
    const late = JSON.stringify({model:{...fresh,x:23,display:"23"},keypad:"Advanced"});
    applyRetroRPNLiveCalculator(late, 0);
    rejectRetroRPNLiveInput(0);
    await paint();
    expect(visibleCalculator().model.display === "2", "Reset discarded an unrelated phone digit");
    await frame({x:5,display:"5"});
    expect(calculationConflict && visibleCalculator().model.display === "2", "Reconnect overwrote the local calculation");
  `);

  await check("phone storage keeps the visible calculation and its Watch baseline together", `
    await frame({x:12,display:"12",editing:true}, 0, {watchRevision:5});
    tap(13);
    window.dispatchEvent(new Event("pagehide"));
    const saved = JSON.parse(localStorage.getItem(CALCULATOR_STATE_KEY));
    expect(saved.display === "123", "Page recovery would load a stale standalone calculation");
    expect(saved.syncCheckpoint.baseline === calculationSignature(liveMirrorFrame),
      "Saved calculation lost the baseline needed to protect its pending digit");
  `);

  await check("Watch sleep keeps the visible calculation usable while offline", `
    await frame({x:12,display:"12",editing:true,numberedRegisters:[9,0,0,0,0,0,0,0,0,0]});
    tap(13);
    expect(display() === "123", "Pending digit was never visible");
    const forwarded = syncMessages.filter(message => message._liveKey !== undefined).length;
    setRetroRPNLiveMirror(false, true);
    expect(visibleCalculator() === calc && calc.model.display === "123", "Disconnect reverted the visible calculation");
    expect(keypadMode === "Advanced" && calc.model.numberedRegisters[0] === 9, "Disconnect reverted setup or registers");
    userPress(6);
    expect(calc.model.display === "1234", "Phone cannot continue typing while the Watch sleeps");
    expect(syncMessages.filter(message => message._liveKey !== undefined).length === forwarded, "Offline input attempted a live send");
    const watch = {x:12,display:"12",editing:true,numberedRegisters:[9,0,0,0,0,0,0,0,0,0]};
    setRetroRPNLiveMirror(true);
    await frame(watch);
    const request = syncMessages.findLast(message => message._copyCalculation);
    expect(JSON.parse(request._copyCalculation).model.display === "1234", "Phone did not send its offline work");
    expect(visibleCalculator().model.display === "1234", "The returning Watch erased offline typing");
    const copied = JSON.parse(request._copyCalculation).model;
    finishRetroRPNCalculationCopy(true);
    await frame(copied);
    expect(visibleCalculator() === mirrorCalculator && display() === "1234", "Confirming the copy did not restore live sync");
  `);

  await check("a Watch key after wake is kept when the phone did not edit", `
    setRetroRPNLiveMirror(false, true);
    setRetroRPNLiveMirror(true);
    await frame({x:9,display:"9",editing:true}, 0, {watchRevision:6, wakeSyncToken:"wake-adopt"});
    expect(!calculationConflict && display() === "9", "The Watch key was replaced");
    expect(syncMessages.some(message => message._watchWakeReady === "wake-adopt"), "The wake stayed open after adopting the Watch");
  `);

  await check("a newer Watch frame updates the choice and the revision Keep Phone sends", `
    setRetroRPNLiveMirror(false, true);
    userPress(11);
    setRetroRPNLiveMirror(true);
    await frame({x:7,display:"7"}, 0, {watchRevision:4, wakeSyncToken:"wake-choice"});
    expect(calculationConflict && !syncMessages.some(message => message._watchWakeReady === "wake-choice"),
      "Both edits joined or released the Watch");
    await frame({x:8,display:"8"}, 0, {watchRevision:5, wakeSyncToken:"wake-choice"});
    const rows = JSON.parse(syncMessages.findLast(message => message._calculationDifferences)._calculationDifferences);
    expect(rows.some(row => row.label === "Display" && row.phone === "1" && row.watch === "8"),
      "The choice kept the old Watch value");
    resolveRetroRPNCalculationConflict(true);
    const copy = syncMessages.findLast(message => message._copyCalculation);
    expect(JSON.parse(copy._expectedCalculation).watchRevision === 5, "Keep Phone named an old Watch revision");
    finishRetroRPNCalculationCopy(false);
    expect(calculationConflict && visibleCalculator().model.display === "1", "A rejected copy changed the phone");
    const refreshed = JSON.parse(syncMessages.findLast(message => message._calculationDifferences)._calculationDifferences);
    expect(refreshed.some(row => row.label === "Display" && row.watch === "8"), "The rejected copy did not refresh the choice");
  `);

  await check("recording on one side is part of the choice", `
    setRetroRPNLiveMirror(false, true);
    userPress(11);
    calc.model.recMode = true;
    calc.model.progNum = 1;
    calc.model.programs[1] = [11];
    setRetroRPNLiveMirror(true);
    const programs = Array.from({length: 26}, () => []);
    programs[0] = [12];
    await frame({x:4,display:"4",recMode:true,progNum:0,programs}, 0, {watchRevision:3});
    expect(calculationConflict, "Recording did not force a choice");
    const rows = JSON.parse(syncMessages.findLast(message => message._calculationDifferences)._calculationDifferences);
    expect(rows.some(row => row.label === "Recording" && row.phone === "On, slot 2" && row.watch === "On, slot 1"),
      "The choice omitted the recording");
    expect(visibleCalculator().model.display === "1" && visibleCalculator().model.recMode, "The phone recording was replaced");
  `);

  await check("a phone random draw travels with that key", `
    await frame({x:6,display:"6"});
    tap(4);
    const sequence = tap(10);
    const pending = JSON.parse(syncMessages.at(-1)._pendingKeys);
    const key = pending.find(item => item.sequence === sequence);
    expect(Array.isArray(key.randomValues) && key.randomValues.length === 1, "The random draw was not sent");
    expect(x() === key.randomValues[0], "The preview used a different draw");
  `);

  await check("Watch wake waits for offline phone edits to reach the Watch", `
    setRetroRPNLiveMirror(false, true);
    userPress(11);
    setRetroRPNLiveMirror(true);
    await frame({}, 0, {wakeSyncToken:"wake"});
    expect(!syncMessages.some(message => message._watchWakeReady === "wake"), "The Watch was released before the phone copy");
    expect(syncMessages.some(message => message._copyCalculation), "The offline edit was not sent");
    finishRetroRPNCalculationCopy(true);
    await frame({x:1,display:"1",editing:true}, 0, {wakeSyncToken:"wake"});
    expect(syncMessages.some(message => message._watchWakeReady === "wake"), "The Watch was not released after reconciliation");
  `);

  await check("register view stays open on the phone through sleep and wake", `
    openDisplay();
    lcd.querySelector('[data-register-pane="stats"]').click();
    setRetroRPNLiveMirror(false, true);
    expect(calc.model.fullscreen && lcd.dataset.view === "stack-stats", "Sleep closed the register view");
    setRetroRPNLiveMirror(true);
    await frame({x:23,display:"23"});
    expect(mirrorDisplayExpanded && lcd.dataset.view === "stack-stats", "Wake closed the register view");
    lcd.querySelector('[aria-label="Close stack"]').click();
  `);

  await check("a persisted pre-recording signature preserves one-sided edits after upgrade", `
    const legacyBaseline = JSON.parse(calculationSignature(liveMirrorFrame));
    legacyBaseline.splice(3, 1);
    setRetroRPNLiveMirror(false, true);
    offlineBaseline = migrateOfflineBaseline(JSON.stringify(legacyBaseline));
    setRetroRPNLiveMirror(true);
    await frame({x:7,display:"7",editing:true}, 0, {watchRevision:4});
    expect(!calculationConflict && visibleCalculator().model.display === "7",
      "The old baseline falsely classified the untouched phone as edited");
  `);

  await check("an offline Watch edit wins when the phone did not change", `
    setRetroRPNLiveMirror(false, true);
    setRetroRPNLiveMirror(true);
    await frame({x:42,display:"42"});
    expect(visibleCalculator() === mirrorCalculator && display() === "42", "Watch-only change was lost");
  `);

  await check("different offline calculations stay separate until the user chooses", `
    setRetroRPNLiveMirror(false, true);
    userPress(11);
    setRetroRPNLiveMirror(true);
    await frame({x:42,display:"42", stored:17}, 0, {keypad:"Financial"});
    expect(calculationConflict && visibleCalculator().model.display === "1", "Conflict erased the phone calculation");
    const differences = JSON.parse(syncMessages.findLast(message => message._calculationDifferences)._calculationDifferences);
    for (const [label, phone, watch] of [["Display","1","42"], ["Keypad","Advanced","Financial"], ["ST","0","17"]]) {
      expect(differences.some(row => row.label === label && row.phone === phone && row.watch === watch), label + " was missing from the comparison");
    }
    userPress(12);
    const updated = JSON.parse(syncMessages.findLast(message => message._calculationDifferences)._calculationDifferences);
    expect(updated.some(row => row.label === "Display" && row.phone === "12"), "A new phone edit did not refresh the comparison");
    resolveRetroRPNCalculationConflict(false);
    await paint();
    expect(!calculationConflict && visibleCalculator().model.display === "42", "Watch choice did not resolve the conflict");
  `);

  await check("a Watch unlock enables the phone stopwatch during live sync", `
    stopwatchUnlocked = false;
    localStorage.removeItem(stopwatchStorage);
    applyRetroRPNConfiguration({stopwatchUnlocked:"true"});
    applyRetroRPNConfiguration({stopwatchUnlocked:"false"});
    expect(stopwatchUnlocked && localStorage.getItem(stopwatchStorage) === "1", "The unlock did not stick");
    await frame({x:42,display:"42"}, 0, {watchRevision:5});
    mirrorDisplayExpanded = false;
    render();
    try {
      for (const type of ["pointerdown", "pointerup"]) {
        lcd.dispatchEvent(new PointerEvent(type, {bubbles:true, pointerId:1, isPrimary:true}));
        if (type === "pointerdown") {
          await new Promise(resolve => setTimeout(resolve, 475));
          expect(displayPress?.ready && lcd.classList.contains("stopwatch"), "The live phone display did not arm");
        }
      }
      expect(stopwatchStarted !== null, "Release did not start the stopwatch");
      stopStopwatch();
      const packet = syncMessages.findLast(message => message._liveKey === "-4");
      const result = JSON.parse(packet._pendingKeys).at(-1);
      expect(result.stopwatchSeconds === x() && mirrorCalculator.model.y === 42,
        "The phone did not push and send the same result");
      await frame({x:result.stopwatchSeconds,y:42,display:String(result.stopwatchSeconds)}, result.sequence, {watchRevision:5});
    } finally {
      clearTimeout(displayPress?.timer);
      displayPress = null;
      stopwatchStarted = stopwatchElapsed = null;
      cancelAnimationFrame(stopwatchFrame);
      stopwatchUnlocked = false;
      localStorage.removeItem(stopwatchStorage);
      render();
    }
  `);

  await check("the iPhone orientation bridge masks a matching display word", `
    await frame({x:58008,display:"58008",editing:true});
    window.setRetroRPNAudience(true);
    expect(lcd.querySelector(".censor-mosaic"), "The audience signal did not mask the word");
    window.setRetroRPNAudience(false);
    expect(!lcd.querySelector(".censor-mosaic"), "Returning upright did not unmask the display");
  `);

  await check("the portrait opens from the credit while mirroring", `
    openDisplay();
    const credit = lcd.querySelector(".credit-name");
    expect(credit?.textContent === "Ashley Feniello", "Sync hid the credit");
    for (const type of ["pointerdown", "pointerup"]) {
      credit.dispatchEvent(new PointerEvent(type, {bubbles:true, pointerId:2, isPrimary:true}));
    }
    expect(lcd.dataset.view === "portrait", "Credit did not open the portrait");
  `);

  await check("standalone state survives the live session and frames after exit are ignored", `
    const local = calc.model.display;
    tap(11);
    setRetroRPNLiveMirror(false);
    await frame({x:81,display:"81"});
    expect(liveMirrorFrame === null, "Late frame reopened live mode");
    expect(calc.model.display === local && visibleCalculator() === calc, "Sync changed the standalone calculation");
  `);

  await check("custom key assignment and history execute without returning over the link", `
    await frame({x:3,display:"3"}, 0, {undo:{...fresh,x:1,display:"1"}});
    undoOne();
    expect(x() === 1, "Undo waited for the Watch");
    redoOne();
    expect(x() === 3, "Redo waited for the Watch");
    const key = assignmentKey("Advanced", 12);
    const original = keyAssignments[key];
    try {
      keyAssignments[key] = {Tap:14};
      tap(12);
      expect(x() === 3 && mirrorCalculator.model.y === 3, "Custom Enter did not run locally");
    } finally {
      if (original === undefined) delete keyAssignments[key];
      else keyAssignments[key] = original;
    }
  `);

  await check("one repaint can receive several frames and keeps the latest acknowledgement", `
    tap(11);
    const two = tap(12);
    tap(13);
    const queue = (value, ack) => applyRetroRPNLiveCalculator(JSON.stringify({
      model:{...fresh, x:value, display:String(value), editing:true}, keypad:"Advanced"
    }), ack);
    queue(1, two - 1);
    queue(12, two);
    await paint();
    expect(display() === "123", "Coalescing lost the latest acknowledgement or pending digit");
  `);

  await check("a Watch without input acknowledgements still forwards keys and renders its confirmed state", `
    await frame({x:7,display:"7"}, -1);
    tap(11);
    expect(syncMessages.at(-1)._liveKey === "11", "Key was not forwarded");
    expect(display() === "7", "An older Watch cannot reconcile optimistic inputs");
    await frame({x:71,display:"71"}, -1);
    expect(display() === "71", "Older Watch result did not render");
  `);

  await check("Practice sends ordinary keypad inputs and keeps the selected tab", `
    const practice = document.querySelector('.mobile-panels [data-panel="practice"]');
    practice.click();
    await frame({x:9,display:"9"}, 0, {keypad:"Classic", watchRevision:5});
    const begin = syncMessages.length;
    choose({page:"Classic", keys:"12"});
    startPlay();
    for (let count = 0; count < 50 && stepIndex < 2; count++) {
      await new Promise(resolve => setTimeout(resolve, 30));
    }
    const sent = syncMessages.slice(begin);
    expect(sent.some(message => message._liveKey === "11") && sent.some(message => message._liveKey === "12"),
      "Play did not use the normal live key queue");
    expect(!sent.some(message => message._practiceSnapshot !== undefined), "Play sent a separate snapshot");
    expect(visibleCalculator().model.display === "12" && stage.dataset.panel === "practice",
      "Play did not update the shared calculator");
    endPractice();
    expect(visibleCalculator().model.display === "12", "Leaving Practice restored the old stack");
  `);

  await check("Two sums of quotients stays on the shared stack after sleep and reconnect", `
    await frame({x:47,display:"47"}, 0, {keypad:"Classic", watchRevision:5});
    const problem = GROUPS.flatMap(group => group.problems).find(problem => problem.featured);
    choose(problem);
    while (stepIndex < practiceTokens(problem).length) takeStep();
    expect(x() === 60 && mirrorCalculator.model.y === 12, "The ordinary key sequence did not produce the sample stack");
    const result = structuredClone(mirrorCalculator.model);
    await frame(result, pendingMirrorInputs.at(-1).sequence, {keypad:"Classic", watchRevision:5});
    setRetroRPNLiveMirror(false, true);
    expect(visibleCalculator().model.x === 60 && visibleCalculator().model.y === 12, "Sleep restored the pre-practice stack");
    setRetroRPNLiveMirror(true);
    await frame(result, 0, {keypad:"Classic", watchRevision:5});
    expect(visibleCalculator().model.x === 60 && !calculationConflict, "Reconnect discarded the practice result");
    endPractice();
  `);

  await check("incoming macro recording shows the current tape and an acknowledgement extends it", `
    const programs = Array.from({length:26}, () => []);
    programs[0] = [11];
    await frame({recMode:true, programs, progNum:0});
    expect(statePane === "macros" && document.querySelector("[data-live-recording]"), "Recording was not visible");
    const step = tap(12);
    expect(mirrorCalculator.model.programs[0].join() === "11,12", "Local recording step was not visible");
    programs[0].push(12);
    await frame({recMode:true, programs, progNum:0}, step);
    expect(mirrorCalculator.model.programs[0].join() === "11,12", "Confirmation duplicated a recorded step");
  `);
});
