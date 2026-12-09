// Codes 500 onward are stable and shared with the watch engine.
const CATALOG_CONSTANTS = [
  2 * Math.PI,
  0.5772156649015329,
  149597870700,
  6.957e8,
  6.3781e6,
  9.1093837139e-31,
  1.67262192595e-27,
  1.66053906892e-27,
  1.602176634e-19,
  2.0678338484619295e-15,
  7.748091729863649e-5,
  96485.33212331001,
  299792458,
  6.02214076e23,
  6.62607015e-34,
  1.380649e-23,
  8.31446261815324
];

// The watch calculator. Key codes are column + row * 5, the same numbers
// the watch stores in a programmable function. Kept in a function so the
// names do not collide with the page script.
(function () {

// One calculator step per paint, so a click can land between iterations.
function yieldFrame(work) {
  if (typeof requestAnimationFrame === "function") requestAnimationFrame(work);
  else setTimeout(work, 0);
}

const EXPONENT_KEY = 20;
const ANGLE_UNITS = Object.freeze({ Radians: 1, Degrees: Math.PI / 180 });
const ADVANCED_VALUE_BASE = 21;
const ADVANCED_VALUE_COUNT = 17;
const CASH_FLOW_LIMIT = 512;

function dateFromNumber(number) {
  if (!Number.isInteger(number) || number < 10101 || number > 99991231) return null;
  const year = Math.floor(number / 10000), month = Math.floor(number / 100) % 100, day = number % 100;
  if (month < 1 || month > 12 || day < 1 || day > monthLength(year, month)) return null;
  const date = new Date(0);
  date.setUTCFullYear(year, month - 1, day);
  return date;
}

function monthLength(year, month) {
  if (month === 2) return year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0) ? 29 : 28;
  return [4, 6, 9, 11].includes(month) ? 30 : 31;
}

function dateNumber(date) {
  const year = date.getUTCFullYear();
  return year >= 1 && year <= 9999 ? year * 10000 + (date.getUTCMonth() + 1) * 100 + date.getUTCDate() : NaN;
}

function dateAdd(number, days) {
  const start = dateFromNumber(number);
  if (!start || !Number.isInteger(days) || Math.abs(days) > 3660000) return NaN;
  start.setUTCDate(start.getUTCDate() + days);
  return dateNumber(start);
}

function dateDifference(first, second) {
  const start = dateFromNumber(first), end = dateFromNumber(second);
  return start && end ? (end - start) / 86400000 : NaN;
}

function comparableTerm(n) {
  const nearest = Math.round(n);
  const tolerance = Math.max(1e-8, Math.abs(nearest) * 1e-9);
  return Math.abs(n - nearest) <= tolerance ? nearest : n;
}

function amortize(registers, payments, begins) {
  const [n, percent, pv, pmt] = registers;
  const rate = percent / 100;
  if (![n, rate, pv, pmt, payments].every(Number.isFinite) || rate <= -1 ||
      !Number.isInteger(payments) || payments < 0 || payments > comparableTerm(n)) return null;
  if (payments === 0) return [pv, 0, 0];
  const growth = Math.expm1(payments * Math.log1p(rate));
  const annuity = rate === 0 ? payments : growth / rate * (begins ? 1 + rate : 1);
  const balance = pv + pv * growth + pmt * annuity;
  const principal = pv - balance;
  const interest = -pmt * payments - principal;
  const results = [balance, principal, interest];
  return results.every(Number.isFinite) ? results : null;
}

function depreciation(method, cost, salvage, life, year, factor) {
  if (![cost, salvage, life, year].every(Number.isFinite) || cost < salvage || salvage < 0 ||
      life <= 0 || year < 1 || year > life || !Number.isInteger(year) || !Number.isInteger(life)) return null;
  const base = cost - salvage;
  if (method === 0) return [base / life, base * (1 - year / life)];
  if (method === 1) {
    const remaining = (life - year) / life * ((life - year + 1) / (life + 1));
    return [base * (2 * ((life - year + 1) / life) / (life + 1)), base * remaining];
  }
  if (!Number.isFinite(factor) || factor <= 0) return null;
  const rate = Math.min(1, factor / 100 / life);
  const before = Math.max(salvage, cost * Math.pow(1 - rate, year - 1));
  const after = Math.max(salvage, before * (1 - rate));
  return [before - after, after - salvage];
}

function financialRoot(residual) {
  const atZero = residual(0);
  if (atZero === 0) return 0;
  for (const bound of [-36, 36]) {
    const edge = residual(bound);
    if (Number.isNaN(edge)) continue;
    if (edge === 0) return bound;
    if ((edge < 0) === (atZero < 0)) continue;
    let near = 0, far = bound;
    for (let iteration = 0; iteration < 100; iteration++) {
      const mid = (near + far) / 2;
      const value = residual(mid);
      if (Number.isNaN(value)) return NaN;
      if (value === 0) return mid;
      if ((value < 0) === (atZero < 0)) near = mid;
      else far = mid;
    }
    return (near + far) / 2;
  }
  return NaN;
}

function cashFlowNPV(flows, percent) {
  if (!flows.length || !Number.isFinite(percent) || percent <= -100) return NaN;
  const discount = 1 / (1 + percent / 100);
  const value = flows.reduceRight((balance, flow) => flow + balance * discount, 0);
  return Number.isFinite(value) ? value : NaN;
}

function cashFlowIRR(flows) {
  const signs = flows.filter(value => value !== 0).map(value => value > 0);
  if (signs.filter((sign, i) => i > 0 && sign !== signs[i - 1]).length !== 1) return NaN;
  const scale = Math.max(...flows.map(Math.abs));
  const first = flows.findIndex(value => value !== 0);
  let last = flows.length - 1;
  while (flows[last] === 0) last--;
  const scaled = flows.slice(first, last + 1).map(value => value / scale);
  return Math.expm1(financialRoot(q => {
    const factor = Math.exp(-Math.abs(q));
    const step = (balance, flow) => flow + balance * factor;
    return q >= 0 ? scaled.reduceRight(step, 0) : scaled.reduce(step, 0);
  })) * 100;
}

function makeBond(settlement, maturity, annualCoupon) {
  const start = dateFromNumber(settlement), end = dateFromNumber(maturity);
  if (!start || !end || start >= end || !Number.isFinite(annualCoupon) || annualCoupon < 0) return null;
  const endYear = end.getUTCFullYear(), endMonth = end.getUTCMonth() + 1, endDay = end.getUTCDate();
  const couponDate = months => {
    const index = (endYear - 1) * 12 + endMonth - 1 - months;
    if (index < 0) return null;
    const y = Math.floor(index / 12) + 1, m = index % 12 + 1;
    const last = monthLength(y, m);
    const day = endDay === monthLength(endYear, endMonth) ? last : Math.min(last, endDay);
    return dateFromNumber(y * 10000 + m * 100 + day);
  };
  let coupons = Math.max(1, Math.floor((endYear * 12 + endMonth - start.getUTCFullYear() * 12 - start.getUTCMonth() - 1) / 6));
  let previous = couponDate(6 * coupons);
  while (previous && previous > start) previous = couponDate(6 * ++coupons);
  const next = couponDate(6 * (coupons - 1));
  if (!previous || !next) return null;
  const fraction = (next - start) / (next - previous);
  const coupon = annualCoupon / 2;
  const accrued = coupon * (1 - fraction);
  return {
    accrued,
    cleanPrice(rate) {
      if (!Number.isFinite(rate) || rate <= -1) return NaN;
      if (coupons === 1) return (100 + coupon) / (1 + rate * fraction) - accrued;
      const q = Math.log1p(rate);
      const couponValue = coupon === 0 ? 0 : coupon * (rate === 0 ? coupons : -Math.expm1(-coupons * q) / -Math.expm1(-q));
      return Math.exp(-fraction * q) * (couponValue + 100 * Math.exp(-(coupons - 1) * q)) - accrued;
    },
  };
}

function sexagesimal(value, toPacked) {
  if (!Number.isFinite(value)) return NaN;
  const magnitude = Math.abs(value), whole = Math.floor(magnitude);
  let result;
  if (toPacked) {
    const totalSeconds = Math.round((magnitude - whole) * 3600 * 1e8) / 1e8;
    if (totalSeconds >= 3600) result = whole + 1;
    else {
      const minutes = Math.floor(totalSeconds / 60);
      result = whole + minutes / 100 + (totalSeconds - minutes * 60) / 10000;
    }
  } else {
    const packedMinutes = (magnitude - whole) * 100;
    const minutes = Math.floor(packedMinutes + 1e-10);
    const seconds = Math.max(0, packedMinutes - minutes) * 100;
    if (minutes >= 60 || seconds >= 60 - 1e-8) return NaN;
    result = whole + minutes / 60 + seconds / 3600;
  }
  return Math.sign(value) * result;
}

const TVM_BASE = 130;
const TVM_VARIABLE_COUNT = 5;

function tvmCoefficients(periods, q, begins) {
  if (q === 0) return [1, periods, 1];
  if (q > 0) {
    const annuity = -Math.expm1(-periods * q) / (begins ? -Math.expm1(-q) : Math.expm1(q));
    return [1, annuity, Math.exp(-periods * q)];
  }
  const annuity = Math.expm1(periods * q) / Math.expm1(q);
  return [Math.exp(periods * q), begins ? annuity * Math.exp(q) : annuity, 1];
}

function tvmLogRate(periods, pv, pmt, fv, begins) {
  const scale = Math.max(Math.abs(pv), Math.abs(pmt), Math.abs(fv));
  if (!(periods > 0) || scale === 0) return NaN;
  const start = pv / scale, payment = pmt / scale, end = fv / scale;
  // Accept conventional cash flows with one sign change so the solve has one rate.
  const signs = [start + (begins ? payment : 0), periods > 1 ? payment : 0,
    end + (begins ? 0 : payment)].filter(value => value !== 0).map(value => value > 0);
  if (signs.filter((sign, i) => i > 0 && sign !== signs[i - 1]).length !== 1) return NaN;
  const balance = q => {
    const [present, annuity, future] = tvmCoefficients(periods, q, begins);
    return start * present + payment * annuity + end * future;
  };
  const atZero = balance(0);
  if (Math.abs(atZero) <= 1e-14) return 0;
  for (let distance = 1; distance <= 512; distance *= 2) {
    for (const bound of [-Math.min(distance, 36), distance]) {
      const value = balance(bound);
      if (!Number.isFinite(value)) continue;
      if (value === 0 && Math.abs(bound) < 36) return bound;
      if (value === 0 || (value < 0) === (atZero < 0)) continue;
      let same = 0, opposite = bound;
      for (let iteration = 0; iteration < 90; iteration++) {
        const mid = (same + opposite) / 2;
        const atMid = balance(mid);
        if (atMid === 0) return mid;
        if ((atMid < 0) === (atZero < 0)) same = mid;
        else opposite = mid;
      }
      return (same + opposite) / 2;
    }
  }
  return NaN;
}

function solveTVM(variable, registers, begins) {
  if (!registers.slice(0, TVM_VARIABLE_COUNT).every((value, i) => i === variable || Number.isFinite(value))) return NaN;
  const [periods, percent, pv, pmt, fv] = registers;
  if (variable === 1) return Math.expm1(tvmLogRate(periods, pv, pmt, fv, begins)) * 100;
  const rate = percent / 100;
  if (rate <= -1) return NaN;
  const q = Math.log1p(rate);
  if (variable === 0) {
    const slope = rate * pv + (begins ? pmt * (1 + rate) : pmt);
    if (slope === 0) return NaN;
    const result = rate === 0 ? -(pv + fv) / slope : Math.log1p(-rate * (pv + fv) / slope) / q;
    return result >= 0 && Number.isFinite(result) ? comparableTerm(result) : NaN;
  }
  if (periods < 0) return NaN;
  const [present, payment, future] = tvmCoefficients(periods, q, begins);
  if (variable === 2) return -(pmt * payment + fv * future) / present;
  if (variable === 3) return -(pv * present + fv * future) / payment;
  return -(pv * present + pmt * payment) / future;
}

function fixChoiceLabel(code) {
  if (code === 16) return "0";
  if (code >= 11 && code <= 13) return String(code - 10);
  if (code >= 6 && code <= 8) return String(code - 2);
  if (code >= 1 && code <= 3) return String(code + 6);
  return code === 17 ? "ALL" : null;
}

function awaitingNumberedRegister(state) {
  return state.numberedMemoryAction === "store" || state.numberedMemoryAction === "recall";
}

function registerChoiceLabel(code, action) {
  const digit = fixChoiceLabel(code);
  if (!digit || digit === "ALL") return null;
  if (action === "tvmRecall" && Number(digit) > 4) return null;
  return digit;
}

const ADVANCED_FUNCTION_BASE = 41;
const DISPLAY_CELL_COUNT = 8;
const CUSTOM_CONVERSION_BASE = 1000;
const ADVANCED_FUNCTION_COUNT = 57;

const KEY_LABELS = {
  0: "÷",
  1: "7",
  2: "8",
  3: "9",
  4: "f",
  5: "×",
  6: "4",
  7: "5",
  8: "6",
  9: "g",
  10: "−",
  11: "1",
  12: "2",
  13: "3",
  14: "ENTER",
  15: "+",
  16: "0",
  17: "·",
  18: "+/−",
  [EXPONENT_KEY]: "EX",
};

function logGammaPositive(x) {
  // Shift into the accurate range of Stirling's log-gamma expansion (DLMF 5.11.1).
  let correction = 0;
  while (x < 16) {
    correction += Math.log(x);
    x += 1;
  }
  const inverse = 1 / x;
  const z = inverse * inverse;
  const series = inverse * (1/12 + z * (-1/360 + z * (1/1260 +
    z * (-1/1680 + z * (1/1188 - z * 691/360360)))));
  return (x - 0.5) * Math.log(x) - x + 0.5 * Math.log(2 * Math.PI) + series - correction;
}

function gamma(x) {
  if (x === Infinity || x >= 172) return Infinity;
  if (!Number.isFinite(x) || (x <= 0 && Number.isInteger(x))) return NaN;
  if (Number.isInteger(x) && x > 0) {
    let value = 1;
    for (let i = 2; i < x; i += 1) value *= i;
    return value;
  }
  if (x > 0) return Math.exp(logGammaPositive(x));

  // Reflection (DLMF 5.5.3). Reduce the sine around the nearest integer and
  // combine magnitudes in log space so large negative arguments can underflow cleanly.
  const nearest = Math.round(x);
  const sine = Math.sin(Math.PI * (x - nearest)) * (nearest % 2 === 0 ? 1 : -1);
  return Math.sign(sine) * Math.exp(Math.log(Math.PI) - Math.log(Math.abs(sine)) - logGammaPositive(1 - x));
}

function commonDivisorOrMultiple(y, x, multiple) {
  if (!Number.isInteger(x) || !Number.isInteger(y)) return NaN;
  let a = Math.abs(y);
  let b = Math.abs(x);
  while (b !== 0) {
    const remainder = a % b;
    a = b;
    b = remainder;
  }
  if (!multiple) return a;
  return a === 0 ? 0 : (Math.abs(y) / a) * Math.abs(x);
}

function combinations(n, r) {
  if (!Number.isSafeInteger(n) || !Number.isSafeInteger(r) || r < 0 || r > n) return NaN;
  const count = Math.min(r, n - r);
  let result = 1n;
  for (let i = 1n; i <= BigInt(count); i++) {
    result = result * (BigInt(n) - BigInt(count) + i) / i;
  }
  const value = Number(result);
  return Number.isFinite(value) ? value : Infinity;
}

function freshStatistics() {
  return { count: 0, sumX: 0, sumXX: 0, sumY: 0, sumYY: 0, sumXY: 0,
    meanX: 0, meanY: 0, spreadX: 0, spreadY: 0, cross: 0 };
}

function freshModel() {
  return {
    x: 0,
    y: 0,
    z: 0,
    t: 0,
    lastX: 0,
    display: "0",
    fixedDecimals: null,
    awaitingFixDigit: false,
    editing: true,
    hasTypedMantissa: false,
    fMode: false,
    gMode: false,
    recMode: false,
    fullscreen: false,
    stored: 0,
    programs: Array.from({ length: 26 }, () => []),

    customConversions: [],
    numberedRegisters: Array(10).fill(0),
    statistics: freshStatistics(),
    numberedMemoryAction: null,
    tvmBegins: false,
    tvmRegisters: Array(TVM_VARIABLE_COUNT).fill(0),
    cashFlows: [],


    // The next number raises the stack. ENTER, clear X, and store turn this
    // off, so that number replaces X instead. X and Y already hold their values.
    lift: true,
    progNum: 0,
  };
}

function cloneModel(model) {
  return {
    x: model.display === "NaN" ? 0 : model.x,
    y: model.y,
    z: model.z,
    t: model.t,
    lastX: model.lastX ?? 0,
    display: model.display,
    fixedDecimals: model.fixedDecimals ?? null,
    awaitingFixDigit: model.awaitingFixDigit ?? false,
    editing: model.editing,
    hasTypedMantissa: model.hasTypedMantissa,
    fMode: model.fMode,
    gMode: model.gMode,
    recMode: model.recMode,
    fullscreen: model.fullscreen,
    stored: model.stored,
    programs: Array.from({ length: 26 }, (_, index) => model.programs[index]?.slice() ?? []),

    customConversions: model.customConversions?.slice() ?? [],
    numberedRegisters: model.numberedRegisters?.length === 10 ? model.numberedRegisters.slice() : Array(10).fill(0),
    numberedMemoryAction: model.numberedMemoryAction ?? null,
    tvmBegins: model.tvmBegins ?? false,
    tvmRegisters: model.tvmRegisters?.length === TVM_VARIABLE_COUNT ? model.tvmRegisters.slice() :
      model.tvmRegisters == null && typeof model.tvmBegins === "boolean" && model.numberedRegisters?.length === 10 ?
        model.numberedRegisters.slice(0, TVM_VARIABLE_COUNT) : Array(TVM_VARIABLE_COUNT).fill(0),
    cashFlows: model.cashFlows?.slice() ?? [],
    statistics: { ...freshStatistics(), ...model.statistics },


    lift: model.lift ?? true,
    progNum: model.progNum >= 0 && model.progNum < 26 ? model.progNum : 0,
  };
}

function sameModel(a, b) {
  return (
    Object.is(a.x, b.x) &&
    Object.is(a.y, b.y) &&
    Object.is(a.z, b.z) &&
    Object.is(a.t, b.t) &&
    Object.is(a.lastX, b.lastX) &&
    a.display === b.display &&
    a.fixedDecimals === b.fixedDecimals &&
    a.awaitingFixDigit === b.awaitingFixDigit &&
    a.editing === b.editing &&
    a.hasTypedMantissa === b.hasTypedMantissa &&
    a.fMode === b.fMode &&
    a.gMode === b.gMode &&
    a.recMode === b.recMode &&
    a.fullscreen === b.fullscreen &&
    Object.is(a.stored, b.stored) &&
    a.progNum === b.progNum &&
    a.customConversions.length === b.customConversions.length &&
    a.customConversions.every((conversion, index) => conversion === b.customConversions[index]) &&
    a.numberedMemoryAction === b.numberedMemoryAction &&
    a.tvmBegins === b.tvmBegins &&
    a.tvmRegisters.every((value, index) => Object.is(value, b.tvmRegisters[index])) &&
    sameKeys(a.cashFlows, b.cashFlows) &&
    Object.keys(a.statistics).every(key => Object.is(a.statistics[key], b.statistics[key])) &&
    a.numberedRegisters.every((value, index) => Object.is(value, b.numberedRegisters[index])) &&


    a.lift === b.lift &&
    a.programs.every((program, index) => sameKeys(program, b.programs[index]))
  );
}

function sameKeys(a, b) {
  return a.length === b.length && a.every((key, index) => key === b[index]);
}

class RPNCalculator {
  constructor() {
    const initial = freshModel();
    this.model = initial;
    this.state = cloneModel(initial);
    this.randomSource = () => Math.random();
    this.angleUnit = "Radians";
    this.suppressPublish = false;
    this.playDepth = 0;
    this.past = [];
    this.future = [];
    this.pastKeys = [];
    this.futureKeys = [];
    this.tapeLimit = 400;
    this.previousRecording = [];
    this.replayedKey = null;
    this.repeatArmed = false;
    this.exponentPreview = null;
    this.repeatJob = null;
    this.playFrames = [];
    this.suspendPlayback = false;
    this.idleWaiters = [];
    this.yieldRepeats = true;
    this.onUpdate = null;
  }

  applySyncedPrograms(programs) {
    for (const model of [this.state, this.model, ...this.past, ...this.future]) {
      model.programs = programs.map(program => [...program]);
    }
  }

  restore(snapshot) {
    this.holdCheckpoint = null;
    this.exponentPreview = null;
    this.cancelRepeat();
    this.state = cloneModel(snapshot);
    this.model = cloneModel(this.state);
    this.past = [];
    this.future = [];
    this.pastKeys = [];
    this.futureKeys = [];
    this.previousRecording = [];
    this.replayedKey = null;
    this.repeatArmed = false;
  }

  cancelRepeat() {
    const job = this.repeatJob;
    if (job) {
      job.cancelled = true;
      this.repeatJob = null;
      if (job.finish) job.finish();
    }
    while (this.playFrames.length) {
      const frame = this.playFrames.pop();
      if (frame.insertingPrevious) this.state.recMode = frame.wasRecording;
      this.suppressPublish = frame.wasSuppressed;
      this.playDepth = Math.max(0, this.playDepth - 1);
    }
    this.suspendPlayback = false;
    this.settleIdle();
  }

  whenIdle() {
    if (!this.repeatJob && this.playFrames.length === 0) return Promise.resolve();
    return new Promise((resolve) => this.idleWaiters.push(resolve));
  }

  settleIdle() {
    if (this.repeatJob || this.playFrames.length > 0) return;
    const waiters = this.idleWaiters;
    this.idleWaiters = [];
    waiters.forEach((resolve) => resolve());
  }

  pressConversion(conversion) {
    if (this.state.awaitingFixDigit || awaitingNumberedRegister(this.state)) return;
    if (!Number.isFinite(conversion.scale) || !Number.isFinite(conversion.offset)) return;
    let index = this.state.customConversions.findIndex(entry =>
      entry.label === conversion.label && entry.scale === conversion.scale &&
      entry.offset === conversion.offset && entry.keepsInput === conversion.keepsInput);
    if (index < 0) {
      index = this.state.customConversions.length;
      this.state.customConversions.push(conversion);
    }
    const code = CUSTOM_CONVERSION_BASE + index;
    this.press(Math.floor(code / 5), code % 5);
  }

  press(row, column) {
    this.finishExponentPreview();
    if (row >= 0) this.cancelRepeat();
    this.applyKey(row, column);
  }

  pushStopwatchResult(seconds) {
    this.finishExponentPreview();
    this.cancelRepeat();
    const before = cloneModel(this.state);
    this.finishEntry();
    this.push();
    this.setResult(seconds);
    // Stopwatch input has no physical key to replay on the keypad.
    this.recordHistory(before, -1);
    this.model = cloneModel(this.state);
  }

  beginHoldCheckpoint() {
    if (this.holdCheckpoint) return;
    this.cancelRepeat();
    this.holdCheckpoint = {
      state: cloneModel(this.state),
      past: this.past.slice(),
      future: this.future.slice(),
      pastKeys: this.pastKeys.slice(),
      futureKeys: this.futureKeys.slice(),
      previousRecording: this.previousRecording.slice(),
      replayedKey: this.replayedKey,
      repeatArmed: this.repeatArmed
    };
  }

  finishHoldCheckpoint(cancelled) {
    const checkpoint = this.holdCheckpoint;
    this.holdCheckpoint = null;
    if (!cancelled || !checkpoint) return;
    this.cancelRepeat();
    Object.assign(this, checkpoint);
    this.model = cloneModel(this.state);
  }

  // Show EEX while Enter is held, before committing it to the undo tape.
  beginExponentPreview() {
    if (this.state.awaitingFixDigit || awaitingNumberedRegister(this.state)) return;
    if (this.exponentPreview) return;
    this.cancelRepeat();
    this.exponentPreview = cloneModel(this.state);
    this.applyKey(Math.floor(EXPONENT_KEY / 5), EXPONENT_KEY % 5, false);
  }

  finishExponentPreview(cancelled = false) {
    const before = this.exponentPreview;
    if (!before) return;
    this.exponentPreview = null;
    if (cancelled) {
      this.state = before;
      this.model = cloneModel(this.state);
    } else {
      this.recordHistory(before, EXPONENT_KEY);
    }
  }

  applyKey(row, column, tracksHistory = true) {
    const publish = !this.suppressPublish;
    // Opening the stack is not a key. A running macro keeps going so the
    // stack can be watched. A real key, even one that only closes the
    // stack, still stops it.
    // A display tap opens the stack even while a macro is mid-play.
    // Keys of that macro must still run, so only a real key closes it.
    const stackGesture = row < 0 || (this.playDepth === 0 && this.state.fullscreen && row >= 0);
    const requested = column + row * 5;
    if (this.state.awaitingFixDigit && !stackGesture && fixChoiceLabel(requested) === null) return;
    if (awaitingNumberedRegister(this.state) && !stackGesture && registerChoiceLabel(requested) === null) return;
    const armed = this.repeatArmed || (this.playDepth === 0 && this.state.fMode && this.state.gMode);
    this.repeatArmed = false;
    const before = cloneModel(this.state);
    let code = requested;
    if (requested >= 300 && requested <= 325 && armed && this.state.fMode && this.state.gMode) {
      code = requested + 60;
    } else if (requested === EXPONENT_KEY && (this.state.fMode || this.state.gMode)) {
      code = 14;
    } else if (requested === 5 && this.state.gMode && !this.state.fMode && this.playDepth === 0 &&
               !stackGesture) {
      // Record square root explicitly so old G × macros keep their original meaning.
      code = ADVANCED_FUNCTION_BASE + 4;
    }
    // A macro played while recording is stored as the call. Its own keys
    // run with playDepth > 0 and must not be copied into the new macro.
    // Opening the stack is not a key, so it must not be stored either.
    if (this.state.recMode && this.playDepth === 0 && row >= 0 && !(code >= 600 && code <= 626)) {
      this.state.programs[this.state.progNum].push(code);
    }
    const takesArgument = !stackGesture && (this.consumeFixArgument(code) || this.consumeNumberedMemoryArgument(code));
    if (stackGesture) {
      this.state.fullscreen = !this.state.fullscreen;
    } else if (takesArgument) {
      // A digit used as an argument is not entered into X.
    } else if (code >= CUSTOM_CONVERSION_BASE) {
      const conversion = this.state.customConversions[code - CUSTOM_CONVERSION_BASE];
      if (conversion) {
        this.finishEntry();
        this.clearAdvancedShifts();
        const value = this.state.x * conversion.scale + conversion.offset;
        if (conversion.keepsInput) this.push();
        this.unOp(value);
      }
    } else if (code >= 500 && code < 500 + CATALOG_CONSTANTS.length) {
      this.clearAdvancedShifts();
      this.constant(CATALOG_CONSTANTS[code - 500]);
    } else if (code >= 200 && code <= 218) {
      this.clearAdvancedShifts();
      this.fShift(code - 200);
    } else if (code >= 220 && code <= 238) {
      this.clearAdvancedShifts();
      this.gShift(code - 220);
    } else if (code >= 250 && code <= 270) {
      this.clearAdvancedShifts();
      this.primary(code - 250);
    } else if (code >= 300 && code <= 325) {
      this.clearAdvancedShifts();
      this.playRecording(code - 300);
    } else if (code >= 600 && code <= 625) {
      this.clearAdvancedShifts();
      if (!this.state.recMode) this.startRecording(code - 600);
    } else if (code === 626) {
      this.clearAdvancedShifts();
      if (this.state.recMode) {
        const program = this.state.programs[this.state.progNum];
        while ([4, 9].includes(program.at(-1))) program.pop();
        this.stopRecording(0);
      }
    } else if (code >= 330 && code <= 355) {
      this.clearAdvancedShifts();
      if (this.state.recMode) this.stopRecording();
      else this.startRecording(code - 330);
    } else if (code >= 360 && code <= 385) {
      this.clearAdvancedShifts();
      this.repeatProgram(code - 360);
    } else if (code >= 143 && code <= 172) {
      this.finishEntry();
      this.clearAdvancedShifts();
      this.additionalFunction(code);
    } else if (code >= TVM_BASE && code <= TVM_BASE + 12) {
      this.finishEntry();
      this.clearAdvancedShifts();
      this.applyTVM(code - TVM_BASE);
    } else if (code === 115) {
      this.clearAdvancedShifts();
    } else if ((code >= ADVANCED_FUNCTION_BASE && code < ADVANCED_FUNCTION_BASE + ADVANCED_FUNCTION_COUNT) ||
               (code >= 110 && code <= 114) || (code >= 116 && code <= 126)) {
      this.finishEntry();
      this.clearAdvancedShifts();
      this.advancedFunction(code - ADVANCED_FUNCTION_BASE);
    } else if (code >= ADVANCED_VALUE_BASE && code < ADVANCED_VALUE_BASE + ADVANCED_VALUE_COUNT) {
      this.finishEntry();
      this.push();
      this.state.x = code - ADVANCED_VALUE_BASE + 1;
      this.state.lift = true;
      this.clearAdvancedShifts();
      this.updateDisplay();
    } else if (this.state.fMode && this.state.gMode) {
      if (armed) this.fChord(code);
      else this.gChord(code);
    } else if (this.state.fMode) {
      const keep = code === 9 && !this.state.recMode && this.playDepth > 0;
      this.state.fMode = false;
      if (armed && code >= 0 && code <= 3) this.repeatProgram(code);
      else this.fShift(code);
      if (keep) this.state.fMode = true;
    } else if (this.state.gMode) {
      const keep = code === 4;
      this.state.gMode = false;
      this.gShift(code);
      if (keep) this.state.gMode = true;
    } else {
      this.primary(code);
    }
    if (publish) {
      if (this.state.display === "NaN") this.state.x = 0;
      if (tracksHistory) this.recordHistory(before, code);
      this.model = cloneModel(this.state);
    } else if (row < 0) {
      this.model = cloneModel(this.state);
    }
  }

  recordHistory(before, code) {
    if (sameModel(before, this.state) || isStackToggle(before, this.state)) return;
    this.past.push(before);
    this.pastKeys.push(code);
    if (this.past.length > this.tapeLimit) {
      this.past.shift();
      this.pastKeys.shift();
    }
    this.future = [];
    this.futureKeys = [];
  }

  undo() {
    this.finishExponentPreview();
    this.cancelRepeat();
    const previous = this.past.pop();
    if (!previous) return false;
    const key = this.pastKeys.pop();
    this.future.push(cloneModel(this.state));
    if (key !== undefined) this.futureKeys.push(key);
    const viewingStack = this.state.fullscreen;
    this.state = previous;
    this.state.fullscreen = viewingStack;
    this.model = cloneModel(this.state);
    this.replayedKey = key === undefined ? null : key;
    return true;
  }

  redo() {
    this.finishExponentPreview();
    this.cancelRepeat();
    const next = this.future.pop();
    if (!next) return false;
    const key = this.futureKeys.pop();
    this.past.push(cloneModel(this.state));
    if (key !== undefined) this.pastKeys.push(key);
    const viewingStack = this.state.fullscreen;
    this.state = next;
    this.state.fullscreen = viewingStack;
    this.model = cloneModel(this.state);
    this.replayedKey = key === undefined ? null : key;
    return true;
  }

  pressDisplay() {
    this.press(-1, 0);
  }

  readout(register) {
    const { x, y, z, t, stored, display, editing, fixedDecimals } = this.model;
    const isOtherRegister = register >= 1 && register <= 4;
    if (!isOtherRegister && (editing || display === "NaN")) return renderReadout(x, display);
    if (isOtherRegister) return this.registerReadout([x, y, z, t, stored][register]);
    const fixed = fixedValue(x, fixedDecimals);
    return renderReadout(x, fixed ?? display, fixed === null);
  }

  registerReadout(value) {
    const fixed = fixedValue(value, this.model.fixedDecimals);
    return renderReadout(value, fixed ?? displayValue(value), fixed === null);
  }

  primary(key) {
    const state = this.state;
    switch (key) {
      case 0:
        this.binOp(state.y / state.x);
        break;
      case 1:
        this.digit("7");
        break;
      case 2:
        this.digit("8");
        break;
      case 3:
        this.digit("9");
        break;
      case 4:
        state.fMode = true;
        break;
      case 5:
        this.binOp(state.y * state.x);
        break;
      case 6:
        this.digit("4");
        break;
      case 7:
        this.digit("5");
        break;
      case 8:
        this.digit("6");
        break;
      case 9:
        state.gMode = true;
        break;
      case 10:
        this.binOp(state.y - state.x);
        break;
      case 11:
        this.digit("1");
        break;
      case 12:
        this.digit("2");
        break;
      case 13:
        this.digit("3");
        break;
      case 14:
      case 19:
        this.push();
        this.disableLift();
        break;
      case 15:
        this.binOp(state.y + state.x);
        break;
      case 16:
        this.digit("0");
        break;
      case 17:
        this.decimalPoint();
        break;
      case 18:
        this.changeSign();
        break;
      case EXPONENT_KEY:
        this.beginExponent();
        break;
      default:
        break;
    }
  }

  trigInput() {
    return this.state.x * ANGLE_UNITS[this.angleUnit];
  }

  trigOutput(radians) {
    return radians / ANGLE_UNITS[this.angleUnit];
  }

  fShift(key) {
    const state = this.state;
    switch (key) {
      case 0:
        this.playRecording(0);
        break;
      case 1:
        this.playRecording(1);
        break;
      case 2:
        this.playRecording(2);
        break;
      case 3:
        this.playRecording(3);
        break;
      case 5:
        this.binOp(Math.pow(state.y, state.x));
        break;
      case 6:
        this.unOp(Math.exp(state.x));
        break;
      case 7:
        this.unOp(Math.pow(10, state.x));
        break;
      case 8:
        this.unOp(1 / state.x);
        break;
      case 9:
        if (state.recMode) this.stopRecording();
        else state.gMode = true;
        break;
      case 10:
        this.constant(this.randomSource());
        break;
      case 11:
        this.unOp(Math.sin(this.trigInput()));
        break;
      case 12:
        this.unOp(Math.cos(this.trigInput()));
        break;
      case 13:
        this.unOp(Math.tan(this.trigInput()));
        break;
      case 14:
      case 19:
        state.x = 0;
        this.updateDisplay();
        this.disableLift();
        break;
      case 15:
        state.stored = state.x;
        this.disableLift();
        break;
      case 16:
        this.constant(Math.E);
        break;
      case 17:
        {
          const temp = state.x;
          state.x = state.y;
          state.y = temp;
          this.updateDisplay();
          state.editing = false;
          state.lift = true;
        }
        break;
      case 18:
        this.rotateDown();
        this.updateDisplay();
        state.editing = false;
        state.lift = true;
        break;
      default:
        break;
    }
  }

  gShift(key) {
    const state = this.state;
    switch (key) {
      case 0:
        if (state.recMode) this.stopRecording();
        else this.startRecording(0);
        break;
      case 1:
        if (state.recMode) this.stopRecording();
        else this.startRecording(1);
        break;
      case 2:
        if (state.recMode) this.stopRecording();
        else this.startRecording(2);
        break;
      case 3:
        if (state.recMode) this.stopRecording();
        else this.startRecording(3);
        break;
      case 4:
        state.fMode = true;
        this.repeatArmed = true;
        break;
      case 5:
        this.binOp(Math.pow(state.y, 1 / state.x));
        break;
      case 6:
        this.unOp(Math.log(state.x));
        break;
      case 7:
        this.unOp(Math.log10(state.x));
        break;
      case 8:
        this.unOp(truncatingToInt32(state.x));
        break;
      case 10:
        this.unOp(Math.abs(state.x));
        break;
      case 11:
        this.unOp(this.trigOutput(Math.asin(state.x)));
        break;
      case 12:
        this.unOp(this.trigOutput(Math.acos(state.x)));
        break;
      case 13:
        this.unOp(this.trigOutput(Math.atan(state.x)));
        break;
      case 14:
      case 19:
        this.delete();
        break;
      case 15:
        this.finishEntry();
        this.constant(state.stored);
        break;
      case 16:
        this.constant(Math.PI);
        break;
      case 17:
        this.constant(state.y);
        break;
      case 18:
        this.rotateUp();
        this.updateDisplay();
        state.editing = false;
        state.lift = true;
        break;
      default:
        break;
    }
  }

  // F is the active shift, and a macro key repeats the program.
  fChord(code) {
    if (this.playDepth === 0) {
      if (code === 4) { this.state.fMode = false; return; }
      if (code === 9) { this.state.gMode = false; return; }
      this.clearAdvancedShifts();
      if (code >= 0 && code <= 3) this.repeatProgram(code);
      return;
    }
    // Preserve the behavior of stored raw keystrokes.
    if (code === 9) return;
    this.state.fMode = false;
    this.state.gMode = false;
    if (code >= 0 && code <= 3) this.repeatProgram(code);
    else if (code !== 4 && code !== 15) this.fShift(code);
  }

  // G is the active shift, and F arms macro repeat.
  gChord(code) {
    if (code === 4) {
      this.repeatArmed = true;
      return;
    }
    this.state.fMode = false;
    this.state.gMode = false;
    if (code !== 9 && code !== 15) this.gShift(code);
  }

  startRecording(program) {
    this.finishEntry();
    this.previousRecording = this.state.programs[program].slice();
    this.state.recMode = true;
    this.state.progNum = program;
    this.state.programs[program] = [];
  }

  stopRecording(trim = 2) {
    const program = this.state.programs[this.state.progNum];
    program.splice(Math.max(0, program.length - trim));
    this.state.recMode = false;
  }

  repeatProgram(program) {
    this.finishEntry();
    const raw = this.state.x;
    // Infinity survives decrementing, so it only stops on cancellation.
    const count = raw > 0 ? Math.trunc(raw) : 0;
    this.pop();
    this.updateDisplay();
    const playOnce = () => {
      const wasRecording = this.state.recMode;
      this.state.recMode = false;
      this.playRecording(program);
      this.state.recMode = wasRecording;
    };
    if (count === 0 || (!this.yieldRepeats && count !== Infinity)) {
      for (let i = 0; i < count; i += 1) playOnce();
      return;
    }
    // A repeat met while another macro is playing yields too, so each inner
    // pass can draw before the next one starts.
    if (this.playDepth > 0) this.suspendPlayback = true;
    let finish = () => {};
    const done = new Promise((resolve) => {
      finish = () => resolve();
    });
    const job = { cancelled: false, done, finish };
    const cursor = { left: count };
    this.repeatJob = job;
    const step = () => {
      if (job.cancelled || this.repeatJob !== job) return;
      const framesBefore = this.playFrames.length;
      playOnce();
      if (job.cancelled) return;
      if (this.playFrames.length > framesBefore) {
        this.playFrames[this.playFrames.length - 1].after = () => this.finishRepeatStep(job, cursor, step);
        return;
      }
      this.finishRepeatStep(job, cursor, step);
    };
    yieldFrame(step);
  }

  finishRepeatStep(job, cursor, step) {
    if (job.cancelled) return;
    cursor.left -= 1;
    if (this.state.display === "NaN") this.state.x = 0;
    this.model = cloneModel(this.state);
    if (this.onUpdate) this.onUpdate();
    if (cursor.left <= 0) {
      if (this.repeatJob === job) this.repeatJob = null;
      job.finish();
      if (this.playFrames.length > 0) yieldFrame(() => this.resumePlayback());
      else this.settleIdle();
      return;
    }
    this.repeatJob = job;
    yieldFrame(step);
  }

  playRecording(program) {
    if (this.playDepth >= 16) return;
    let keys = this.state.programs[program].slice();
    const insertingPrevious = this.state.recMode && this.state.progNum === program;
    if (insertingPrevious) {
      const recorded = keys;
      if (
        recorded.length >= 2 &&
        recorded[recorded.length - 2] === 4 &&
        [program, 300 + program].includes(recorded[recorded.length - 1])
      ) {
        recorded.splice(recorded.length - 2, 2);
      }
      recorded.push(...this.previousRecording);
      this.state.programs[program] = recorded;
      keys = this.previousRecording.slice();
    }
    this.playDepth += 1;
    const frame = {
      keys,
      index: 0,
      wasSuppressed: this.suppressPublish,
      wasRecording: this.state.recMode,
      insertingPrevious,
      after: null,
    };
    this.suppressPublish = true;
    if (insertingPrevious) this.state.recMode = false;
    this.finishEntry();
    this.runKeys(frame);
  }

  // Runs a macro until it ends or a nested repeat needs the screen.
  // The rest of the keys resume after that repeat draws each pass.
  runKeys(frame) {
    while (frame.index < frame.keys.length) {
      const key = frame.keys[frame.index];
      frame.index += 1;
      this.applyKey(Math.floor(key / 5), key % 5);
      if (this.suspendPlayback) {
        this.suspendPlayback = false;
        this.playFrames.push(frame);
        return;
      }
    }
    if (frame.insertingPrevious) this.state.recMode = frame.wasRecording;
    this.suppressPublish = frame.wasSuppressed;
    this.playDepth = Math.max(0, this.playDepth - 1);
    if (frame.after) frame.after();
    else this.settleIdle();
  }

  resumePlayback() {
    if (this.playFrames.length === 0) {
      this.settleIdle();
      return;
    }
    this.runKeys(this.playFrames.pop());
  }

  // Keep the raw editing display in the existing snapshot and undo format.
  exponentStart() {
    return this.state.editing ? this.state.display.indexOf("E") : -1;
  }

  exponentDigitsStart() {
    const start = this.exponentStart() + 1;
    if (start === 0) return -1;
    return this.state.display[start] === "-" ? start + 1 : start;
  }

  beginExponent() {
    const state = this.state;
    if (this.exponentStart() >= 0) this.finishEntry();
    if (!state.editing) {
      if (state.lift) this.push();
      state.display = "1";
      state.editing = true;
      state.lift = true;
    } else if (!state.hasTypedMantissa && state.display === "0") {
      state.display = "1";
    }
    state.hasTypedMantissa = true;
    if (state.display.endsWith(".")) state.display = state.display.slice(0, -1);
    state.display += "E0";
    this.updateValue();
  }

  finishEntry() {
    if (this.exponentStart() >= 0) this.updateDisplay();
    this.state.editing = false;
  }

  // ENTER, clear X, and store leave a finished X. The next number replaces it.
  disableLift() {
    this.finishEntry();
    this.state.lift = false;
  }

  digit(character) {
    const state = this.state;
    const digitsStart = this.exponentDigitsStart();
    if (digitsStart >= 0) {
      const digits = state.display.slice(digitsStart).replace(/^0+/, "");
      if (digits.length < 3) {
        state.display = state.display.slice(0, digitsStart) + digits + character;
        this.updateValue();
      }
      return;
    }
    if (!state.editing) {
      if (state.lift) this.push();
      state.display = "";
      state.editing = true;
      state.lift = true;
    }
    state.hasTypedMantissa = true;
    if (state.display === "0") state.display = "";
    if (state.display === "-0") state.display = "-";
    if (displayLength(state.display) < DISPLAY_CELL_COUNT) {
      state.display += character;
      this.updateValue();
    }
  }

  decimalPoint() {
    if (this.exponentStart() >= 0) return;
    const state = this.state;
    if (!state.editing) {
      if (state.lift) this.push();
      state.display = "0";
      state.editing = true;
      state.lift = true;
    }
    state.hasTypedMantissa = true;
    if (!state.display.includes(".")) {
      state.display += ".";
      this.updateValue();
    }
  }

  changeSign() {
    const state = this.state;
    const start = this.exponentStart() + 1;
    if (start > 0) {
      const exponent = state.display.slice(start);
      state.display = state.display.slice(0, start) + (exponent.startsWith("-") ? exponent.slice(1) : "-" + exponent);
      this.updateValue();
      return;
    }
    if (!state.display) return;
    if (state.display[0] === "-") state.display = state.display.slice(1);
    else state.display = "-" + state.display;
    this.updateValue();
    if (!state.editing) state.lift = true;
  }

  delete() {
    const state = this.state;
    const digitsStart = this.exponentDigitsStart();
    if (digitsStart >= 0) {
      const last = state.display.length - 1;
      state.display = state.display.slice(0, last) + (last === digitsStart ? "0" : "");
      this.updateValue();
      return;
    }
    if (state.display === "0" || state.display === "-0") return;
    if (state.display.length > 1) state.display = state.display.slice(0, -1);
    else state.display = "0";
    this.updateValue();
  }

  push() {
    const state = this.state;
    state.t = state.z;
    state.z = state.y;
    state.y = state.x;
  }

  // Drop toward X. T is copied down and also left in place.
  pop() {
    const state = this.state;
    state.x = state.y;
    state.y = state.z;
    state.z = state.t;
  }

  resetKeypadShifts() {
    this.repeatArmed = false;
    this.clearAdvancedShifts();
  }

  clearAdvancedShifts() {
    this.state.fMode = false;
    this.state.gMode = false;


  }

  advancedFunction(index) {
    const x = this.state.x;
    switch (index) {
      case 0: this.unOp(Math.sinh(x)); break;
      case 1: this.unOp(Math.cosh(x)); break;
      case 2: this.unOp(Math.tanh(x)); break;
      case 3: {
        let value = 1;
        if (Number.isNaN(x) || x < 0 || Math.trunc(x) !== x) value = NaN;
        else if (x > 170) value = Infinity;
        else for (let i = 2; i <= x; i += 1) value *= i;
        this.unOp(value);
        break;
      }
      case 4: this.unOp(Math.sqrt(x)); break;
      case 5: this.unOp(Math.abs(x)); break;
      case 6: this.unOp(Math.log2(x)); break;
      case 7: {
        const whole = Math.trunc(x);
        this.unOp(Math.abs(x - whole) >= 0.5 ? whole + Math.sign(x) : whole);
        break;
      }
      case 8: this.unOp(x - Math.trunc(x)); break;
      case 9: this.unOp(x * (180 / Math.PI)); break;
      case 10: this.unOp(x * (Math.PI / 180)); break;
      case 11: {
        const remainder = this.state.y % x;
        this.binOp(Number.isFinite(x) && remainder !== 0 && Math.sign(remainder) !== Math.sign(x)
          ? remainder + x : remainder);
        break;
      }
      case 12: this.unOp(Math.log1p(x)); break;
      case 13: this.unOp(x * x); break;
      case 14: this.unOp(Math.expm1(x)); break;
      case 15: this.unOp(Math.sign(x)); break;
      case 16: this.unOp(1 / x); break;
      case 17: this.unOp(Math.asinh(x)); break;
      case 18: this.unOp(Math.acosh(x)); break;
      case 19: this.unOp(Math.atanh(x)); break;
      case 20: this.pop(); this.setResult(this.state.x); break;
      case 21: this.constant((1 + Math.sqrt(5)) / 2); break;
      case 22:
        this.state.y = this.state.z = this.state.t = 0;
        this.state.statistics = freshStatistics();
        this.setResult(0);
        this.state.lift = false;
        break;
      case 23: {
        const validBase = Number.isFinite(x) && x > 0 && x !== 1;
        this.binOp(validBase && this.state.y > 0 ? Math.log(this.state.y) / Math.log(x) : NaN);
        break;
      }
      case 24: this.unOp(this.state.y * (x / 100)); break;
      case 25: this.constant(this.state.lastX); break;
      case 26: this.unOp((x - this.state.y) / this.state.y * 100); break;
      case 27: this.unOp(gamma(x)); break;
      case 28:
      case 29: this.binOp(commonDivisorOrMultiple(this.state.y, x, index === 29)); break;
      case 30: this.binOp(combinations(this.state.y, x)); break;
      case 31:
        if (x === 0) this.binOp(NaN);
        else if (this.state.y < 0 && Math.abs(x % 2) === 1) this.binOp(-Math.pow(-this.state.y, 1 / x));
        else this.binOp(Math.pow(this.state.y, 1 / x));
        break;
      case 32: {
        const y = this.state.y;
        this.state.y = this.trigOutput(Math.atan2(y, x));
        this.unOp(Math.hypot(x, y));
        break;
      }
      case 33: {
        const angle = this.state.y * ANGLE_UNITS[this.angleUnit];
        this.state.y = x * Math.sin(angle);
        this.unOp(x * Math.cos(angle));
        break;
      }
      case 34:
        if (x === -1) this.state.fixedDecimals = null;
        else if (Number.isInteger(x) && x >= 0 && x <= 6) this.state.fixedDecimals = x;
        break;
      case 35:
        this.state.awaitingFixDigit = true;
        break;
      case 36:
        this.state.fixedDecimals = null;
        break;
      case 37: this.state.numberedMemoryAction = "store"; break;
      case 38: this.state.numberedMemoryAction = "recall"; break;
      case 39: this.unOp(x * 1.8 + 32); break;
      case 40: this.unOp((x - 32) / 1.8); break;
      case 41: this.unOp(x * 0.3048); break;
      case 42: this.unOp(x / 0.3048); break;
      case 43: this.unOp(x * 2.54); break;
      case 44: this.unOp(x / 2.54); break;
      case 45: this.unOp(x * 1.609344); break;
      case 46: this.unOp(x / 1.609344); break;
      case 47: this.binOp(this.state.y * (x / 100)); break;
      case 48: this.binOp(this.state.y * (1 + x / 100)); break;
      case 49: this.unOp(x * 0.45359237); break;
      case 50: this.unOp(x / 0.45359237); break;
      case 51:
      case 53: this.binOp(Number.isFinite(x) && x > 0 ? this.state.y * x : NaN); break;
      case 52:
      case 54: this.binOp(Number.isFinite(x) && x > 0 ? this.state.y / x : NaN); break;
      case 55: this.unOp(x * 236.5882365); break;
      case 56: this.unOp(x / 236.5882365); break;
      case 69: this.binOp(Math.pow(this.state.y, x)); break;
      case 70: this.unOp(Math.cbrt(x)); break;
      case 71: this.unOp(x * x * x); break;
      case 72: this.unOp(Math.pow(2, x)); break;
      case 73:
        this.push();
        [this.state.y, this.state.z] = [this.state.z, this.state.y];
        this.setResult(x);
        break;
      case 75: this.unOp(x * (10 / 9)); break;
      case 76: this.unOp(x * (9 / 10)); break;
      case 77: this.unOp(x * (200 / Math.PI)); break;
      case 78: this.unOp(x * (Math.PI / 200)); break;
      case 79: this.accumulateStatistics(1); break;
      case 80: this.accumulateStatistics(-1); break;
      case 81: {
        const stats = this.state.statistics;
        if (!stats.count) this.unOp(NaN);
        else this.statisticsResult(stats.meanX, stats.meanY);
        break;
      }
      case 82: {
        const stats = this.state.statistics;
        if (stats.count < 2) this.unOp(NaN);
        else {
          const degrees = stats.count - 1;
          this.statisticsResult(Math.sqrt(Math.max(0, stats.spreadX) / degrees),
            Math.sqrt(Math.max(0, stats.spreadY) / degrees));
        }
        break;
      }
      case 83: this.state.statistics = freshStatistics(); break;
      case 84: {
        const stats = this.state.statistics;
        this.unOp(stats.count >= 2 && stats.spreadX > 0 && stats.spreadY > 0
          ? Math.min(1, Math.max(-1, stats.cross / Math.sqrt(stats.spreadX) / Math.sqrt(stats.spreadY))) : NaN);
        break;
      }
      case 85: {
        const stats = this.state.statistics;
        if (stats.count < 2 || stats.spreadX <= 0) this.unOp(NaN);
        else {
          const slope = stats.cross / stats.spreadX;
          this.statisticsResult(stats.meanY - slope * stats.meanX, slope);
        }
        break;
      }
    }
  }

  accumulateStatistics(direction) {
    const { x, y } = this.state;
    const stats = { ...this.state.statistics };
    const count = stats.count + direction;
    if (!Number.isFinite(x) || !Number.isFinite(y) || count < 0) {
      this.unOp(NaN);
      return;
    }
    if (count === 0) {
      this.state.statistics = freshStatistics();
    } else {
      stats.count = count;
      stats.sumX += direction * x;
      stats.sumXX += direction * x * x;
      stats.sumY += direction * y;
      stats.sumYY += direction * y * y;
      stats.sumXY += direction * x * y;
      // Track centered sums as well as the registers visible on the calculator.
      const dx = x - stats.meanX, dy = y - stats.meanY;
      stats.meanX += direction * dx / count;
      stats.meanY += direction * dy / count;
      stats.spreadX += direction * dx * (x - stats.meanX);
      stats.spreadY += direction * dy * (y - stats.meanY);
      stats.cross += direction * dx * (y - stats.meanY);
      if (count === 1) stats.spreadX = stats.spreadY = stats.cross = 0;
      if (!Object.values(stats).every(Number.isFinite)) {
        this.unOp(NaN);
        return;
      }
      this.state.statistics = stats;
    }
    this.unOp(count);
  }

  statisticsResult(x, y) {
    this.state.lastX = this.state.x;
    this.push();
    this.push();
    this.state.y = y;
    this.setResult(x);
  }

  additionalFunction(code) {
    const state = this.state;
    const { x, y, z, t, statistics: stats, tvmRegisters: registers, cashFlows } = state;
    switch (code) {
      case 143: this.unOp(y === 0 ? NaN : x / y * 100); break;
      case 144: {
        const result = amortize(registers, x, state.tvmBegins);
        if (!result) { this.unOp(NaN); break; }
        const [balance, principal, interest] = result;
        state.lastX = x;
        this.push();
        this.push();
        state.y = principal;
        state.z = interest;
        this.setResult(balance);
        break;
      }
      case 145: case 146: case 147: {
        const result = depreciation(code - 145, t, z, y, x, registers[1]);
        if (!result) { this.unOp(NaN); break; }
        state.lastX = x;
        state.y = result[1];
        state.z = t;
        this.setResult(result[0]);
        break;
      }
      case 148: this.binOp(dateAdd(y, x)); break;
      case 149: this.binOp(dateDifference(y, x)); break;
      case 150:
        if (Number.isFinite(x) && cashFlows.length < CASH_FLOW_LIMIT) {
          cashFlows.push(x);
          state.lift = false;
        } else this.unOp(NaN);
        break;
      case 151: this.unOp(cashFlows[x] ?? NaN); break;
      case 152: cashFlows.length = 0; break;
      case 153: this.constant(cashFlows.length); break;
      case 154: this.constant(cashFlows.pop() ?? NaN); break;
      case 155: this.unOp(cashFlowNPV(cashFlows, x)); break;
      case 156: this.constant(cashFlowIRR(cashFlows)); break;
      case 157: case 158: {
        const bond = makeBond(y, x, registers[3]);
        if (!bond) { this.unOp(NaN); break; }
        if (code === 157) {
          const price = bond.cleanPrice(registers[1] / 200);
          if (!Number.isFinite(price)) { this.unOp(NaN); break; }
          state.lastX = x;
          state.y = bond.accrued;
          this.setResult(price);
        } else {
          const price = registers[2];
          this.binOp(price > 0 && Number.isFinite(price) ?
            Math.expm1(financialRoot(q => bond.cleanPrice(Math.expm1(q)) - price)) * 200 : NaN);
        }
        break;
      }
      case 159: {
        const [n, percent, pv] = registers;
        const interest = pv * (percent / 100) * n;
        this.constant(n >= 0 && Number.isFinite(interest) ? interest : NaN);
        break;
      }
      case 160: this.constant(stats.sumX === 0 ? NaN : stats.sumXY / stats.sumX); break;
      case 161: {
        if (!Number.isInteger(x) || !Number.isInteger(y) || x < 0 || y < x) { this.binOp(NaN); break; }
        if (x >= 171) { this.binOp(Infinity); break; }
        let product = 1;
        for (let index = 0; index < x; index++) product *= y - index;
        this.binOp(product);
        break;
      }
      case 162: case 163: this.unOp(sexagesimal(x, code === 162)); break;
      case 164: {
        if (stats.count < 2 || stats.spreadX <= 0) { this.unOp(NaN); break; }
        const estimate = stats.meanY + (x - stats.meanX) * (stats.cross / stats.spreadX);
        state.lastX = x;
        this.push();
        state.y = stats.spreadY > 0 ?
          Math.min(1, Math.max(-1, stats.cross / Math.sqrt(stats.spreadX) / Math.sqrt(stats.spreadY))) : NaN;
        this.setResult(estimate);
        break;
      }
      case 165: this.binOp(x === 0 ? NaN : Math.trunc(y / x)); break;
      case 166: this.unOp(x < 0 ? NaN : Math.floor(Math.sqrt(x))); break;
      case 167:
        if (!Number.isFinite(y) || !Number.isInteger(x) || x <= 0 || x > CASH_FLOW_LIMIT - cashFlows.length) {
          this.unOp(NaN);
        } else {
          cashFlows.push(...Array(x).fill(y));
          this.binOp(y);
        }
        break;
      case 168: this.binOp(y % x); break;
      case 169: state.stored += x; break;
      case 170: state.stored -= x; break;
      case 171: state.stored *= x; break;
      case 172: if (x !== 0) state.stored /= x; break;
    }
  }

  applyTVM(operation) {
    const state = this.state;
    if (operation < TVM_VARIABLE_COUNT) {
      state.tvmRegisters[operation] = state.x;
      state.lift = false;
    } else if (operation < 2 * TVM_VARIABLE_COUNT) {
      const variable = operation - TVM_VARIABLE_COUNT;
      const value = solveTVM(variable, state.tvmRegisters, state.tvmBegins);
      if (Number.isFinite(value)) state.tvmRegisters[variable] = value;
      this.push();
      this.setResult(Number.isFinite(value) ? value : NaN);
    } else if (operation === 10) {
      state.tvmBegins = !state.tvmBegins;
      this.push();
      this.setResult(Number(state.tvmBegins));
    } else if (operation === 11) {
      state.tvmRegisters.fill(0, 0, TVM_VARIABLE_COUNT);
      state.tvmBegins = false;
    } else {
      state.numberedMemoryAction = "tvmRecall";
    }
  }

  consumeNumberedMemoryArgument(code) {
    const state = this.state;
    const action = state.numberedMemoryAction;
    if (action === null) return false;
    if (action === "tvmRecall" && (code === 4 || code === 9)) return false;
    let register = null;
    if (action === "tvmRecall" && code >= TVM_BASE && code < TVM_BASE + 2 * TVM_VARIABLE_COUNT) {
      register = (code - TVM_BASE) % TVM_VARIABLE_COUNT;
    } else if (code === 16) register = 0;
    else if (code >= 11 && code <= 13) register = code - 10;
    else if (code >= 6 && code <= 8) register = code - 2;
    else if (code >= 1 && code <= 3) register = code + 6;
    if (register === null) {
      state.numberedMemoryAction = null;
      return false;
    }
    // Digits past FV are not TVM registers. Leave the prompt up and do not type them.
    if (action === "tvmRecall" && register >= TVM_VARIABLE_COUNT) return true;
    state.numberedMemoryAction = null;

    if (action === "store") {
      state.numberedRegisters[register] = state.x;
      state.lift = false;
    } else {
      if (action === "tvmRecall") this.clearAdvancedShifts();
      this.constant((action === "tvmRecall" ? state.tvmRegisters : state.numberedRegisters)[register]);
    }
    return true;
  }

  consumeFixArgument(code) {
    const state = this.state;
    const label = fixChoiceLabel(code);
    if (!state.awaitingFixDigit || label === null) return false;
    state.awaitingFixDigit = false;
    const digits = Number(label);
    state.fixedDecimals = digits < DISPLAY_CELL_COUNT ? digits : null;
    return true;
  }

  unOp(value) {
    this.state.lastX = this.state.x;
    this.setResult(value);
  }

  setResult(value) {
    this.state.x = value;
    this.state.editing = false;
    this.state.lift = true;
    this.updateDisplay();
  }

  binOp(value) {
    this.state.lastX = this.state.x;
    this.pop();
    this.setResult(value);
  }

  constant(value) {
    const state = this.state;
    if (state.editing) {
      this.finishEntry();
      this.push();
    } else if (state.lift) {
      this.push();
    }
    state.x = value;
    state.editing = false;
    state.lift = true;
    this.updateDisplay();
  }

  // Toward X, the HP-35 roll down. 4, 3, 2, 1 becomes 2 in X.
  rotateDown() {
    const state = this.state;
    const temp = state.x;
    state.x = state.y;
    state.y = state.z;
    state.z = state.t;
    state.t = temp;
  }

  // Away from X. The reverse of roll down.
  rotateUp() {
    const state = this.state;
    const temp = state.t;
    state.t = state.z;
    state.z = state.y;
    state.y = state.x;
    state.x = temp;
  }

  updateDisplay() {
    this.state.display = displayValue(this.state.x);
  }

  updateValue() {
    this.state.x = parseDisplay(this.state.display);
  }
}

function isStackToggle(before, after) {
  const previous = cloneModel(before);
  const current = cloneModel(after);
  previous.fullscreen = false;
  current.fullscreen = false;
  return sameModel(previous, current);
}

function displayLength(text) {
  return [...text].reduce((count, character) => count + (character === "." ? 0 : 1), 0);
}

function parseDisplay(text) {
  switch (text) {
    case "":
    case "-":
    case ".":
    case "-.":
      return 0;
    case "NaN":
      return NaN;
    case "Infinity":
      return Infinity;
    case "-Infinity":
      return -Infinity;
    default: {
      const value = Number(text);
      return Number.isNaN(value) ? 0 : value;
    }
  }
}

function truncatingToInt32(value) {
  if (Number.isNaN(value)) return 0;
  if (value >= 2147483647) return 2147483647;
  if (value <= -2147483648) return -2147483648;
  return Math.trunc(value);
}

function fixedValue(value, decimals) {
  if (!Number.isInteger(decimals) || decimals < 0 || decimals > 9 ||
      !Number.isFinite(value) || Math.abs(value) >= 100000000) return null;
  for (let places = Math.min(decimals, DISPLAY_CELL_COUNT - 1); places >= 0; places--) {
    let text = value.toFixed(places);
    // Match the watch formatter's half-even rule for exact binary ties.
    const twice = Math.abs(value) * 2 ** (places + 1);
    if (twice % 2 === 1 && Number(text.at(-1)) % 2 === 1) {
      text = (value - Math.sign(value) * 0.5 / 10 ** places).toFixed(places);
    }
    if (text.length <= (DISPLAY_CELL_COUNT + (places === 0 ? 0 : 1))) return text;
  }
  return null;
}

function displayValue(value, decimals) {
  const fixed = fixedValue(value, decimals);
  if (fixed !== null) return fixed;
  if (Number.isNaN(value)) return "NaN";
  if (value === Infinity) return "Infinity";
  if (value === -Infinity) return "-Infinity";
  if (Number.isSafeInteger(value)) return String(value);
  return javaToString(value);
}

function javaToString(value) {
  if (Number.isNaN(value)) return "NaN";
  if (value === Infinity) return "Infinity";
  if (value === -Infinity) return "-Infinity";
  if (value === 0) return Object.is(value, -0) ? "-0.0" : "0.0";
  const negative = value < 0;
  const { digits, exponent } = significand(String(Math.abs(value)));
  const body =
    exponent < -3 || exponent >= DISPLAY_CELL_COUNT
      ? formatScientific(digits, exponent)
      : formatPlain(digits, exponent);
  return negative ? "-" + body : body;
}

function decimalFormatScientific(value) {
  if (Number.isNaN(value)) return "NaN";
  if (value === Infinity) return "Infinity";
  if (value === -Infinity) return "-Infinity";
  if (value === 0) return "0.0E0";
  const negative = value < 0;
  const { digits, exponent } = significand(String(Math.abs(value)));
  const rounded = roundHalfEven(digits, 6);
  const body = formatScientific(rounded.digits, exponent + rounded.exponentDelta);
  return negative ? "-" + body : body;
}

function significand(swift) {
  let text = swift.toLowerCase();
  if (text.startsWith("-")) text = text.slice(1);
  let exponent = 0;
  const marker = text.indexOf("e");
  if (marker >= 0) {
    exponent = Number.parseInt(text.slice(marker + 1), 10) || 0;
    text = text.slice(0, marker);
  }
  const pieces = text.split(".");
  const whole = pieces[0] || "0";
  const fraction = pieces.length > 1 ? pieces[1] : "";
  if (whole !== "0" && whole !== "") {
    const lead = whole.length - 1 + exponent;
    const digits = trimZeros(whole + fraction);
    return { digits: digits || "0", exponent: lead };
  }
  let zeros = 0;
  for (const character of fraction) {
    if (character === "0") zeros += 1;
    else break;
  }
  const digits = trimZeros(fraction.slice(zeros));
  return { digits: digits || "0", exponent: exponent - zeros - 1 };
}

function formatScientific(digits, exponent) {
  const safe = digits || "0";
  const lead = safe[0];
  let fraction = trimZeros(safe.slice(1));
  if (!fraction) fraction = "0";
  return `${lead}.${fraction}E${exponent}`;
}

function formatPlain(digits, exponent) {
  const safe = digits || "0";
  if (exponent >= 0) {
    const integerCount = exponent + 1;
    let all = safe;
    if (all.length < integerCount) all += "0".repeat(integerCount - all.length);
    const integerPart = all.slice(0, integerCount);
    let fraction = trimZeros(all.slice(integerCount));
    if (!fraction) fraction = "0";
    return `${integerPart}.${fraction}`;
  }
  const zeros = "0".repeat(Math.max(0, -exponent - 1));
  return `0.${zeros}${safe}`;
}

function roundHalfEven(digits, maxDigits) {
  if (digits.length <= maxDigits) return { digits, exponentDelta: 0 };
  const kept = [...digits.slice(0, maxDigits)];
  const rest = digits.slice(maxDigits);
  const next = rest[0] || "0";
  const nonzeroRemainder = [...rest.slice(1)].some((character) => character !== "0");
  let roundUp = false;
  if (next > "5") roundUp = true;
  else if (next === "5") {
    const last = Number(kept[kept.length - 1]);
    if (nonzeroRemainder || last % 2 === 1) roundUp = true;
  }
  if (!roundUp) return { digits: trimZeros(kept.join("")), exponentDelta: 0 };
  let index = kept.length - 1;
  while (index >= 0) {
    if (kept[index] < "9") {
      kept[index] = String.fromCharCode(kept[index].charCodeAt(0) + 1);
      return { digits: trimZeros(kept.join("")), exponentDelta: 0 };
    }
    kept[index] = "0";
    index -= 1;
  }
  return { digits: "1", exponentDelta: 1 };
}

function trimZeros(digits) {
  let text = digits;
  while (text.length > 1 && text.endsWith("0")) text = text.slice(0, -1);
  return text;
}

function renderReadout(value, text, allowScientificFallback = true) {
  const cells = Array.from({ length: DISPLAY_CELL_COUNT }, () => ({ glyph: " ", dot: false }));
  const put = (index, glyph) => {
    if (index >= 0 && index < DISPLAY_CELL_COUNT) cells[index].glyph = glyph;
  };
  const rightmost = DISPLAY_CELL_COUNT - 1;
  const message = { Infinity: "1nfin", "-Infinity": "-1nfin", NaN: "error" }[text];
  if (message) {
    [...message].reverse().forEach((glyph, offset) => put(rightmost - offset, glyph));
    return cells;
  }

  let parts = text.split("E");
  let exponentLength = 0;
  let index = rightmost;
  if (parts.length > 1) {
    exponentLength = measuredExponent(parts[1]);
    index -= exponentLength;
  } else if (allowScientificFallback && needsScientific(value)) {
    const scientific = decimalFormatScientific(value);
    parts = scientific.split("E");
    if (parts.length > 1) {
      exponentLength = measuredExponent(parts[1]);
      index -= exponentLength;
    }
  }

  let mantissa = parts[0];
  const maxLength = (DISPLAY_CELL_COUNT + (mantissa.includes(".") ? 1 : 0)) - exponentLength;
  if (mantissa.length > maxLength) {
    mantissa = stripTrailingFractionZeros(mantissa.slice(0, maxLength));
  }
  for (const character of [...mantissa].reverse()) {
    if (character === ".") {
      if (index >= 0 && index < DISPLAY_CELL_COUNT) cells[index].dot = true;
    } else if (index >= 0 && index < DISPLAY_CELL_COUNT) {
      cells[index].glyph = character;
      index -= 1;
    }
  }

  if (parts.length > 1) {
    let exponentIndex = rightmost;
    let negative = false;
    for (const character of [...parts[1]].reverse()) {
      if (character === "-") negative = true;
      put(exponentIndex, character === "-" ? " " : character);
      if (character === "-") cells[exponentIndex].glyph = "-";
      exponentIndex -= 1;
    }
    if (!negative) put(exponentIndex, " ");
  }
  return cells;
}

function stripTrailingFractionZeros(mantissa) {
  const dot = mantissa.indexOf(".");
  if (dot < 0) return mantissa;
  let fraction = mantissa.slice(dot + 1);
  while (fraction.endsWith("0")) fraction = fraction.slice(0, -1);
  if (!fraction) return mantissa.slice(0, dot);
  return mantissa.slice(0, dot) + "." + fraction;
}

function needsScientific(value) {
  return (
    value >= 100000000 ||
    value <= -10000000 ||
    (value > 0 && value < 0.0000001) ||
    (value < 0 && value > -0.000001)
  );
}

function measuredExponent(exponent) {
  let length = exponent.length;
  if (!exponent.startsWith("-")) length += 1;
  return length;
}

function debugText(cells) {
  return cells.map((cell) => (cell.glyph === " " ? " " : cell.glyph) + (cell.dot ? "." : "")).join("");
}

const TYPE_CODES = {
  0: 16,
  1: 11,
  2: 12,
  3: 13,
  4: 6,
  5: 7,
  6: 8,
  7: 1,
  8: 2,
  9: 3,
  ".": 17,
  "±": 18,
  "+": 15,
  "-": 10,
  "×": 5,
  "÷": 0,
  f: 4,
  g: 9,
  E: 14,
  e: EXPONENT_KEY,
};

function typeKeys(calc, keys) {
  for (const character of keys) {
    const key = TYPE_CODES[character];
    calc.press(Math.floor(key / 5), key % 5);
  }
}

const CALCULATOR_WORDS = new Set([
  "BOOB", "BOOBS", "BOOBIES", "BOOBLESS", "BIGBOOB", "BIGBOOBS",
  "HELL", "BELL", "HELLBELL", "HELLSBELL", "HELLSBELLS",
]);
const UPSIDE_DOWN = { 0: "O", 1: "I", 2: "Z", 3: "E", 4: "H", 5: "S", 6: "G", 7: "L", 8: "B", 9: "G" };

function calculatorWord(text) {
  const raw = String(text ?? "");
  if (/[a-z]/i.test(raw)) return null;
  let digits = "";
  let sawDot = false;
  for (const ch of raw) {
    if (ch >= "0" && ch <= "9") digits += ch;
    else if (ch === "." || ch === ",") sawDot = true;
    else if (ch !== " " && ch !== "-" && ch !== "+") return null;
  }
  if (sawDot) digits = digits.replace(/0+$/, "");
  if (!digits) return null;
  let word = "";
  for (let index = digits.length - 1; index >= 0; index -= 1) word += UPSIDE_DOWN[digits[index]];
  return CALCULATOR_WORDS.has(word) ? word : null;
}

const RetroRPN = {
  RPNCalculator,
  KEY_LABELS,
  EXPONENT_KEY,
  ANGLE_UNITS,
  ADVANCED_FUNCTION_BASE,
  DISPLAY_CELL_COUNT,
  CUSTOM_CONVERSION_BASE,
  displayValue,
  renderReadout,
  debugText,
  fixChoiceLabel,
  registerChoiceLabel,
  awaitingNumberedRegister,
  calculatorWord,
  typeKeys,
};

if (typeof window !== "undefined") window.RetroRPN = RetroRPN;
if (typeof module !== "undefined" && module.exports) module.exports = RetroRPN;
})();
