(() => {
  function revealManualSection() {
    const target = document.getElementById(location.hash.slice(1));
    const details = target?.closest("details");
    if (details) details.open = true;
  }

  window.addEventListener("hashchange", revealManualSection);
  revealManualSection();

  const catalog = document.querySelector("#function-catalog");
  if (!catalog || typeof KEYPAD_DATA === "undefined") return;

  const keyNames = ["÷", "7", "8", "9", "G", "×", "4", "5", "6", "F",
    "−", "1", "2", "3", "ENTER", "+", "0", ".", "+/−"];
  const factory = new Map([
    [270, ["Hold ENTER"]],
    [77, ["Advanced F → H → ."]],
    [626, ["G → F while recording"]],
    [78, ["G → hold +"]],
    [79, ["F → hold +"]],
  ]);
  const addLocation = (code, location) => {
    if (!factory.has(code)) factory.set(code, []);
    factory.get(code).push(location);
  };
  for (const [layout, keys] of Object.entries(KEYPAD_DATA.layouts)) {
    for (const [key, assignments] of Object.entries(keys)) {
      for (const [slot, code] of Object.entries(assignments)) {
        if (slot === "Macro") {
          addLocation(300 + code, `${layout} G → ${keyNames[key]}`);
          addLocation(600 + code, `${layout} F → ${keyNames[key]}`);
          addLocation(360 + code, `${layout} F → G → ${keyNames[key]}`);
          continue;
        }
        const shift = Number(key) === 98 ? "F → H"
          : `${slot === "GH" ? "G → H" : slot} → ${keyNames[key]}`;
        addLocation(code, `${layout} ${shift}`);
      }
    }
  }

  for (const [category, functions] of Object.entries(KEYPAD_DATA.catalog).sort(([a], [b]) => a.localeCompare(b))) {
    if (category === "Conversions") continue;
    const group = document.createElement("details");
    const heading = document.createElement("summary");
    heading.textContent = category.replace("Constants / ", "Constants · ").replace("Financial / ", "Financial · ");
    const list = document.createElement("dl");
    list.className = "function-list";
    for (const [code, legend, name] of functions) {
      const term = document.createElement("dt");
      const key = document.createElement("kbd");
      key.textContent = legend;
      term.append(key, " ", name);
      const locations = document.createElement("dd");
      locations.textContent = category === "Basic Arithmetic" ? `Tap ${keyNames[code - 250]} on any factory keypad`
        : factory.get(code)?.join(" · ") ?? "Available to assign";
      list.append(term, locations);
    }
    group.append(heading, list);
    catalog.append(group);
  }
})();
