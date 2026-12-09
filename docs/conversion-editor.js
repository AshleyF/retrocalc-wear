const conversionStorage = "retrorpn.conversionKeys";
const rateLifetime = 86_400_000;
const DEFAULT_TIP_CONVERSION = { category: "Tip", rate: 15, manual: true };

async function currencyQuote(source, destination) {
  const response = await fetch(`https://api.frankfurter.dev/v2/rate/${source}/${destination}`, {
    signal: AbortSignal.timeout(10000)
  });
  if (!response.ok) throw new Error("Currency rate unavailable");
  const { rate, date } = await response.json();
  if (!Number.isFinite(rate) || rate <= 0 || !date) throw new Error("Invalid currency rate");
  return { rate, date, fetched: Date.now(), manual: false };
}

function defaultConversionChoice(code) {
  if (code === 10) return DEFAULT_TIP_CONVERSION;
  const units = {
    5: ["Temperature", "°F", "°C"], 6: ["Length", "ft", "m"],
    7: ["Cooking", "cup", "mL"], 8: ["Length", "mi", "km"],
    11: ["Mass", "lb", "kg"], 12: ["Currency", "USD", "EUR"], 13: ["Currency", "USD", "JPY"]
  }[code];
  if (!units) return null;
  const [category, source, target] = units;
  const list = CONVERSION_UNITS.find(([name]) => name === category)[1];
  const unit = id => {
    const [short, name, scale, offset] = list.find(([symbol]) => symbol === id);
    return { short, name, scale, offset };
  };
  return { category, from: unit(source), to: unit(target) };
}

function renderKeyEditorPage(dialog, title, back, help) {
  const header = document.createElement("header");
  const control = (label, action) => {
    const button = document.createElement("button");
    button.type = "button";
    button.textContent = label;
    button.onclick = action;
    header.append(button);
    return button;
  };
  if (help) {
    const mark = control("?", help);
    mark.className = "key-help";
    mark.setAttribute("aria-label", "What this key does");
  }
  if (back) control("Back", back);
  const heading = document.createElement("h2");
  heading.id = "assignment-editor-heading";
  heading.textContent = title;
  heading.tabIndex = -1;
  header.append(heading);
  control("×", () => dialog.close()).setAttribute("aria-label", "Close key editor");

  const list = document.createElement("div");
  list.className = "conversion-content";
  dialog.replaceChildren(header, list);
  if (dialog.open) heading.focus({ preventScroll: true });
  return { list };
}

function editConversion(dialog, save, { nextCustomPair = 0, single = false, backToKey } = {}) {
  const freeCustomPair = typeof nextCustomPair === "function" ? nextCustomPair : () => nextCustomPair;
  let revision = 0;
  let content;

  function page(title, back) {
    const token = ++revision;
    const { list } = renderKeyEditorPage(dialog, title, back);
    content = list;
    return () => dialog.open && list.isConnected && revision === token;
  }

  function button(label, action, parent = content) {
    const item = document.createElement("button");
    item.type = "button";
    item.textContent = label;
    item.onclick = action;
    parent.append(item);
    return item;
  }

  function note(message) {
    const text = document.createElement("p");
    text.textContent = message;
    content.append(text);
    return text;
  }

  function editValue(config, back, initial, apply) {
    const tip = config.category === "Tip";
    const title = tip ? "Tip percentage" : config.category === "Currency" ?
      `Custom rate · ${conversionLabels(config).join(" per ")}` : factorRateBasis(config);
    page(title, back);
    const field = document.createElement("input");
    field.type = "number";
    field.step = "any";
    field.inputMode = "decimal";
    field.setAttribute("aria-label", title);
    field.value = initial ?? "";
    content.append(field);
    const status = note("");
    status.setAttribute("role", "status");
    const applyButton = button("Apply", () => {
      const rate = field.valueAsNumber;
      if (!Number.isFinite(rate) || (tip ? rate < 0 : rate <= 0 || !Number.isFinite(1 / rate))) {
        status.textContent = tip ? "Enter a valid percentage." : "Enter a positive rate.";
        return;
      }
      apply({ ...config, rate: config.category === "Currency" && config.swapped ? 1 / rate : rate, manual: true, date: undefined, fetched: undefined });
    });
    field.addEventListener("keydown", event => {
      if (event.key === "Enter") {
        event.preventDefault();
        applyButton.click();
      }
    });
    field.focus();
    field.select();
  }

  function details(config, back = categories, saveChanges = false) {
    const { category, from, to } = config;
    const currency = category === "Currency";
    const tip = category === "Tip";
    const factor = category === "Custom factor";
    if (tip && config.rate == null) config = DEFAULT_TIP_CONVERSION;
    const title = from ? (single ? directionalConversionLabel(config, false) : conversionLabels(config).join(" ↔ "))
      : tip ? `Tip ${config.rate}%` : category;
    const active = page(title, back);
    let automatic = currency && !config.manual &&
      config.rate != null && Date.now() - config.fetched < rateLifetime ? config : null;
    if (saveChanges && (!factor || config.rate != null)) save(automatic ?? config);
    const edit = (initial, draft = config) =>
      editValue(draft, () => details(draft, back), initial, updated => details(updated, back, true));
    const swap = () => details({ ...(automatic ?? config), swapped: !config.swapped }, back, true);
    if (currency) {
      note(conversionLabels(config).join(" per "));
      button("Swap", swap);
      if (config.manual) {
        button(`Custom rate · ${displayedRate(config)}`, () => edit(displayedRate(config)));
        button("Use automatic rate", () => details({ category, from, to, swapped: config.swapped }, back, true));
      } else {
        const status = note("");
        status.setAttribute("role", "status");
        const showRate = () => { status.textContent = `Automatic rate · ${displayedRate(automatic)} (${automatic.date})`; };
        button("Custom rate", () => edit(displayedRate(automatic ?? config), automatic ?? config));
        if (automatic) showRate();
        else {
          status.textContent = "Looking up rate…";
          currencyQuote(from.short, to.short).then(quote => {
            if (!active()) return;
            automatic = { ...config, ...quote };
            showRate();
            if (saveChanges) save(automatic);
          }).catch(() => {
            if (active()) status.textContent = "Rate unavailable. You can enter a custom rate.";
          });
        }
      }
    } else if (tip || factor) {
      if (factor) {
        config = { ...config, customPair: config.customPair ?? freeCustomPair() };
        const [toLabel, fromLabel] = conversionLabels(config);
        note(`${toLabel} ↔ ${fromLabel}`);
        note(factorRateBasis(config));
      }
      button(tip ? `Tip percentage · ${config.rate}%` : config.rate == null ? "Enter factor" : `Factor · ${displayedRate(config)}`,
        () => edit(displayedRate(config)));
    } else {
      const [source, target] = config.swapped ? [to.name, from.name] : [from.name, to.name];
      note(single ? `${source} → ${target}` : `${target} ↔ ${source}`);
      button("Swap", swap);
    }
  }

  function units(category, list, from, previous = categories, path = []) {
    const title = from ? `${from.short} ${single ? "→" : "↔"} …` : single ? "From" : "Left Unit";
    const back = () => units(category, list, from, previous, path);
    const choices = list.filter(([short, , , , group]) =>
      short !== from?.short && path.every((part, level) => group?.split(" / ")[level] === part));
    page(path.at(-1) ? `${title} · ${path.at(-1)}` : title, previous);
    if (!choices.length) {
      note("No matching units in this group.");
      return;
    }
    if (category === "Currency" && path.length < 2) {
      const groups = new Set(choices.map(([, , , , group]) => group.split(" / ")[path.length]));
      for (const group of [...groups].sort()) {
        button(group, () => units(category, list, from, back, [...path, group]));
      }
      return;
    }
    if (category === "Currency") choices.sort((a, b) => a[1].localeCompare(b[1]));
    for (const [short, name, scale, offset] of choices) {
      const unit = { short, name, scale, offset };
      button(category === "Currency" ? `${short} · ${name}` : name, () => {
        if (!from) units(category, list, unit, back);
        // Pair labels name the destination of each shift. The first pick goes on G.
        else details({ category, from, to: unit, swapped: single ? undefined : true }, back, true);
      });
    }
  }

  function categories() {
    page(single ? "Conversion" : "Conversion Pair", backToKey);
    for (const [category, list] of CONVERSION_UNITS) {
      button(category, () => list.length ? units(category, list) : details({ category }, categories, true));
    }
  }

  categories();
}

function directionalConversionLabel(config, reverse) {
  const [target, source] = conversionLabels(config);
  if (config.category === "Tip") return reverse ? source : target;
  return reverse ? `${target}→${source}` : `${source}→${target}`;
}

function nextFreeCustomPair(choices) {
  const used = new Set(choices.filter(choice => choice?.category === "Custom factor").map(choice => choice.customPair));
  let next = 0;
  while (used.has(next) && next < 13) next++;
  return next % 13;
}

function displayedRate(config) {
  return config.category === "Currency" && config.swapped && config.rate != null ? 1 / config.rate : config.rate;
}

function factorRateBasis(config) {
  const [source, destination] = conversionLabels(config);
  return `${destination} units per ${source} unit`;
}

function conversionLabels(config) {
  if (config.category === "Tip") return ["Tip", "Tot"];
  let labels;
  if (config.category === "Custom factor") {
    const start = 65 + 2 * (config.customPair ?? 0);
    return [String.fromCharCode(start), String.fromCharCode(start + 1)];
  } else {
    labels = [config.to.short, config.from.short];
  }
  return config.swapped ? labels.reverse() : labels;
}

function conversionUnits(config, reverse) {
  return reverse !== Boolean(config.swapped) ? [config.to, config.from] : [config.from, config.to];
}

function conversionRecipe(config, reverse) {
  const label = conversionLabels(config)[Number(reverse)];
  if (config.category === "Tip") {
    return { label, scale: config.rate / 100 + Number(reverse), offset: 0, keepsInput: !reverse };
  }
  reverse = reverse !== (config.category === "Custom factor" || Boolean(config.swapped));
  if (config.rate != null) {
    return { label, scale: reverse ? 1 / config.rate : config.rate, offset: 0, keepsInput: false };
  }
  const [from, to] = reverse ? [config.to, config.from] : [config.from, config.to];
  // Use the direct Celsius–Fahrenheit formula to avoid subtracting two rounded Kelvin offsets.
  if (from.short === "°C" && to.short === "°F") {
    return { label, scale: 1.8, offset: 32, keepsInput: false };
  }
  if (from.short === "°F" && to.short === "°C") {
    return { label, scale: 5 / 9, offset: -32 * (5 / 9), keepsInput: false };
  }
  return { label, scale: from.scale / to.scale, offset: (from.offset - to.offset) / to.scale, keepsInput: false };
}

if (typeof module !== "undefined" && module.exports) module.exports = { conversionRecipe, nextFreeCustomPair };
