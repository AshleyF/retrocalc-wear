// Original calculator-sized target range. All geometry is drawn in code.
function outpostGame(onExit, usesLed, onFindPrize = () => {}, hasDiscoveredPrize = false) {
  const map = ["##############", "#............#", "#.#..#..##...#", "#............#",
    "#..#.#.#.....#", "#........#...#", "##############"];
  const targets = [[11.5, 1.5], [9.5, 3.5], [2.5, 1.5], [7.5, 5.5],
    [7.5, 1.5], [6.5, 3.5], [10.5, 2.5], [12.5, 3.5], [8.5, 4.5], [1.5, 5.5], [3.5, 3.5]];
  const creditsCenter = [11.5, 6];
  const creditsLeft = 10.15, creditsRight = 12.85;
  let x = 6.5, y = 1.5, heading = 0;
  let walking = false, backStep = null, frame = 0, previousFrame = 0;
  const activeTargets = new Set([0, 1, 2]);
  let respawnTimer;
  let showingPrize = false;
  const trophyDoorDigits = [
    "11111   11111",
    "00001   00001",
    "00010   00010",
    "00100   00100",
    "01000   01000"
  ];

  // The panel is on the west wall at the end of the southwest passage.
  function trophyDoorDistance(direction) {
    const west = Math.cos(direction);
    if (west >= 0) return Infinity;
    const distance = (1 - x) / west;
    const hitY = y + Math.sin(direction) * distance;
    return hitY >= 5.08 && hitY <= 5.92 ? distance : Infinity;
  }
  const game = document.createElement("section");
  game.className = usesLed ? "outpost outpost-led" : "outpost outpost-lcd";
  const header = document.createElement("header");
  const exit = document.createElement("button");
  exit.textContent = "Exit";
  exit.onclick = () => {
    if (instructions) closePrize();
    else if (showingPrize) return;
    else onExit();
  };
  header.append(exit);
  const screen = document.createElement("canvas");
  const raster = document.createElement("canvas");
  raster.width = 72;
  raster.height = 54;
  const pitch = 3;
  screen.width = raster.width * pitch;
  screen.height = raster.height * pitch;
  screen.tabIndex = 0;
  screen.setAttribute("aria-label", "Outpost target range. Up starts walking, Down stops or steps back, Left and Right turn, and Space stops and fires.");
  const status = document.createElement("span");
  status.setAttribute("aria-live", "polite");
  const creditsReader = document.createElement("div");
  creditsReader.className = "outpost-credits-reader";
  creditsReader.hidden = true;
  const creditsScroll = document.createElement("div");
  creditsScroll.className = "outpost-credits-scroll";
  for (const line of outpostCreditsLines()) {
    const row = document.createElement("div");
    row.textContent = line || "\u00a0";
    if (line) {
      const maxSize = line.startsWith("(") && line.endsWith(")") ? ".66rem" : ".78rem";
      row.style.fontSize = `min(${maxSize}, ${94 / ([...line].length * 0.63)}cqw)`;
    }
    creditsScroll.append(row);
  }
  creditsScroll.style.animationDuration = `${2 + creditsScroll.children.length * 0.44}s`;
  creditsReader.append(creditsScroll);
  game.append(header, screen, creditsReader, status);
  const context = raster.getContext("2d");
  const display = screen.getContext("2d");
  display.imageSmoothingEnabled = false;
  const credits = makeOutpostCredits();
  const creditsStart = performance.now();
  const creditsTickMs = 55;
  let creditsTimer = 0;
  let showingCredits = false;

  function keepCreditsMoving(visible) {
    if (showingCredits === visible) return;
    showingCredits = visible;
    if (!visible) {
      clearInterval(creditsTimer);
      creditsTimer = 0;
    } else {
      creditsTimer = setInterval(() => {
        if (!game.isConnected) keepCreditsMoving(false);
        else if (!walking && !document.hidden) draw();
      }, creditsTickMs);
    }
  }

  function moving() { return walking || backStep !== null; }

  function scheduleMovement() {
    if (frame) return;
    previousFrame = performance.now();
    frame = requestAnimationFrame(walk);
  }

  function setWalking(active) {
    walking = active;
    backStep = null;
    if (walking) scheduleMovement();
    else {
      cancelAnimationFrame(frame);
      frame = 0;
    }
  }

  function walk(now) {
    frame = 0;
    if (!moving() || !game.isConnected) { setWalking(false); return; }
    const elapsed = now - previousFrame;
    if (elapsed >= 30) {
      const seconds = Math.min(elapsed, 70) / 1000;
      if (walking) {
        if (!move(seconds * 1.2)) setWalking(false);
      } else {
        const duration = 0.4;
        const next = Math.min(duration, backStep.elapsed + seconds);
        const distance = time => 0.65 * (1 - (1 - time / duration) ** 2);
        const moved = move(distance(backStep.elapsed) - distance(next), backStep.direction);
        if (!moved || next >= duration) backStep = null;
        else backStep.elapsed = next;
      }
      previousFrame = now;
      draw();
    }
    if (moving()) frame = requestAnimationFrame(walk);
  }

  function wall(px, py) { return map[Math.floor(py)]?.[Math.floor(px)] !== "."; }

  function ray(angle) {
    const dx = Math.cos(angle), dy = Math.sin(angle);
    let depth = 0.04;
    while (depth < 14 && !wall(x + dx * depth, y + dy * depth)) depth += 0.04;
    return depth;
  }

  function bearing([tx, ty]) {
    const angle = Math.atan2(ty - y, tx - x) - heading;
    return { offset: Math.atan2(Math.sin(angle), Math.cos(angle)), distance: Math.hypot(tx - x, ty - y) };
  }

  function drones() {
    return Array.from(activeTargets, index => ({ index, ...bearing(targets[index]) }));
  }

  function stopOrStepBack() {
    if (moving()) setWalking(false);
    else {
      backStep = { elapsed: 0, direction: heading };
      scheduleMovement();
    }
    draw();
  }

  function move(amount, direction = heading) {
    const previousX = x, previousY = y;
    amount = Math.max(-2, Math.min(2, amount));
    const steps = Math.max(1, Math.ceil(Math.abs(amount) / 0.05));
    const dx = Math.cos(direction) * amount / steps, dy = Math.sin(direction) * amount / steps;
    for (let step = 0; step < steps; step++) {
      if (!wall(x + dx, y)) x += dx;
      if (!wall(x, y + dy)) y += dy;
    }
    return Math.hypot(x - previousX, y - previousY) > 0.0001;
  }

  function scheduleRespawn() {
    if (respawnTimer != null || activeTargets.size >= 3) return;
    respawnTimer = setTimeout(() => {
      respawnTimer = undefined;
      if (!game.isConnected) return;
      if (!document.hidden && !showingPrize) {
        const available = targets.map((_, index) => index).filter(index =>
          !activeTargets.has(index) && bearing(targets[index]).distance > 1.2);
        if (available.length) {
          activeTargets.add(available[Math.floor(Math.random() * available.length)]);
          draw();
        }
      }
      scheduleRespawn();
    }, 3000);
  }

  function fire() {
    setWalking(false);
    const hit = drones().filter(target =>
      Math.abs(target.offset) < Math.atan2(0.30, target.distance) &&
      target.distance < ray(heading + target.offset)).sort((a, b) => a.distance - b.distance)[0];
    const panel = trophyDoorDistance(heading);
    if (panel <= 4 && panel < (hit?.distance ?? Infinity) && Math.abs(panel - ray(heading)) <= 0.05) {
      openPrize();
      return;
    }
    if (hit) {
      activeTargets.delete(hit.index);
      scheduleRespawn();
    }
    flashUntil = performance.now() + 130;
    draw();
    clearTimeout(flash);
    flash = setTimeout(draw, 130);
  }

  function draw() {
    if (showingPrize) return;
    const firing = performance.now() < flashUntil;
    const { width, height } = raster;
    const center = width / 2, horizon = height / 2;
    const focal = width / (2 * Math.tan(0.55));
    const colors = usesLed
      ? ["#290a0f", "#301013", "#5c141a", "#991f21", "#c22929", "#ff382e"]
      : ["#747f6e", "#66735c", "#54614a", "#404a38", "#2b3626", "#282828"];
    const fill = (px, py, w, h, color) => {
      context.fillStyle = color;
      context.fillRect(Math.round(px), Math.round(py), Math.max(1, Math.round(w)), Math.max(1, Math.round(h)));
    };
    fill(0, 0, width, horizon, colors[0]);
    fill(0, horizon, width, horizon, colors[1]);
    const depths = [];
    let creditsVisible = false;
    const scroll = Math.floor((performance.now() - creditsStart) / creditsTickMs) % credits.height;
    for (let px = 0; px < width; px++) {
      const angle = Math.atan((px + 0.5 - center) / focal);
      const direction = heading + angle;
      const measured = ray(direction);
      const depth = Math.max(0.06, measured * Math.cos(angle));
      depths.push(depth);
      const wallHeight = Math.min(height * 2, focal / depth);
      const shade = depth < 2.5 ? 4 : depth < 5 ? 3 : 2;
      fill(px, horizon - wallHeight / 2, 1, wallHeight, colors[shade]);

      const secret = trophyDoorDistance(direction);
      if (Math.abs(secret - measured) <= 0.05) {
        const panelHeight = focal * 0.36 / depth;
        const top = horizon - panelHeight / 2;
        const hitY = y + Math.sin(direction) * secret;
        const u = Math.floor((5.92 - hitY) / 0.84 * 23);
        for (let py = Math.max(0, Math.ceil(top)); py < Math.min(height, top + panelHeight); py++) {
          const v = Math.floor((py - top) / panelHeight * 9);
          const ink = v === 0 || v === 8 || u <= 0 || u >= 22 || trophyDoorDigits[v - 2]?.[u - 5] === "1";
          fill(px, py, 1, 1, ink ? colors[5] : colors[0]);
        }
      }

      // The panel is painted into the south wall and inherits its perspective.
      const south = Math.sin(direction);
      if (south <= 0) continue;
      const surface = (creditsCenter[1] - y) / south;
      if (Math.abs(surface - measured) > 0.05) continue;
      const hitX = x + Math.cos(direction) * surface;
      if (hitX < creditsLeft || hitX >= creditsRight) continue;
      const surfaceDepth = Math.max(0.06, surface * Math.cos(angle));
      const panelHeight = focal * 0.88 / surfaceDepth;
      const top = horizon - panelHeight / 2;
      const u = Math.min(credits.width - 1, Math.floor((creditsRight - hitX) / (creditsRight - creditsLeft) * credits.width));
      creditsVisible = true;
      for (let py = Math.max(0, Math.ceil(top)); py < Math.min(height, top + panelHeight); py++) {
        const v = Math.floor((py - top) * credits.window / panelHeight);
        const lit = credits.bits[((v + scroll) % credits.height) * credits.width + u];
        fill(px, py, 1, 1, lit ? colors[5] : colors[0]);
      }
    }
    for (const drone of drones().sort((a, b) => b.distance - a.distance)) {
      if (Math.abs(drone.offset) >= 1.1) continue;
      const depth = Math.max(0.1, drone.distance * Math.cos(drone.offset));
      const position = center + Math.tan(drone.offset) * focal;
      const radius = Math.min(height * 0.36, focal * 0.30 / depth);
      for (let px = 0; px < width; px++) {
        const dx = px + 0.5 - position;
        if (depth >= depths[px] || Math.abs(dx) >= radius) continue;
        for (let py = Math.max(0, Math.floor(horizon - radius)); py < Math.min(height, Math.ceil(horizon + radius)); py++) {
          const distance = Math.hypot(dx, py + 0.5 - horizon) / radius;
          if (distance > 1) continue;
          const ink = distance > 0.81 ? colors[0] : distance > 0.57 || distance < 0.29 ? colors[5] : colors[0];
          fill(px, py, 1, 1, ink);
        }
      }
    }
    const reticle = colors[firing ? 5 : 4];
    fill(center - 1, horizon - 3, 1, 6, reticle);
    fill(center - 3, horizon, 5, 1, reticle);
    fill(center - 4, height - 5, 8, 5, colors[4]);
    fill(center - 2, height - (firing ? 10 : 7), 4, 5, colors[firing ? 5 : 3]);
    presentOutpostRaster(display, raster, pitch);
    const panel = bearing(creditsCenter);
    creditsReader.hidden = !creditsVisible || moving() || panel.distance >= 2.5 ||
      Math.abs(panel.offset) >= 0.30 || Math.abs(x - creditsCenter[0]) >= 1.05 ||
      panel.distance > ray(heading + panel.offset) + 0.05;
    keepCreditsMoving(creditsVisible);
    const progress = creditsVisible ? "RETRO RPN · CREDITS WALL" :
      "Swipe to move · Tap to fire";
    if (status.textContent !== progress) status.textContent = progress;
  }

  let start, flash, flashUntil = 0;
  function followDrag(event) {
    if (start?.id !== event.pointerId) return;
    const dx = event.clientX - start.x, dy = event.clientY - start.y;
    if (!start.axis && Math.hypot(dx, dy) >= 8) start.axis = Math.abs(dx) > Math.abs(dy) ? "turn" : "travel";
    if (start.axis === "turn") {
      heading += (dx - start.turned) * 0.022;
      start.turned = dx;
      draw();
    }
  }

  screen.addEventListener("pointerdown", event => {
    if (showingPrize || start || event.button !== 0) return;
    start = { id: event.pointerId, x: event.clientX, y: event.clientY, turned: 0 };
    screen.setPointerCapture(event.pointerId);
  });
  screen.addEventListener("pointermove", followDrag);
  screen.addEventListener("pointerup", event => {
    if (start?.id !== event.pointerId) return;
    followDrag(event);
    const { axis, y } = start;
    start = null;
    if (axis === "travel") {
      if (event.clientY < y) { setWalking(true); draw(); }
      else if (event.clientY > y) stopOrStepBack();
    }
    else if (!axis) fire();
  });
  screen.addEventListener("pointercancel", () => { start = null; });
  screen.addEventListener("lostpointercapture", () => { start = null; });
  screen.addEventListener("keydown", event => {
    if (showingPrize) return;
    switch (event.key) {
      case "ArrowLeft": heading -= Math.PI / 5; break;
      case "ArrowRight": heading += Math.PI / 5; break;
      case "ArrowUp": setWalking(true); break;
      case "ArrowDown": stopOrStepBack(); break;
      case " ": fire(); break;
      case "Escape": onExit(); break;
      default: return;
    }
    event.stopPropagation();
    event.preventDefault();
    if (event.key !== " ") draw();
  });
  let trophyButton, instructions;
  let prizeFrame = 0;
  function openPrize() {
    showingPrize = true;
    const firstVisit = !hasDiscoveredPrize;
    if (firstVisit) {
      hasDiscoveredPrize = true;
      onFindPrize();
    }
    clearTimeout(respawnTimer);
    respawnTimer = undefined;
    keepCreditsMoving(false);
    creditsReader.hidden = true;
    screen.hidden = true;
    header.hidden = true;
    const trophy = document.createElement("canvas");
    trophy.className = "outpost-trophy";
    trophy.width = 216;
    trophy.height = 162;
    trophyButton = document.createElement("button");
    trophyButton.type = "button";
    trophyButton.className = "outpost-trophy-button";
    trophyButton.setAttribute("aria-label", "HP-01 calculator watch. Open stopwatch instructions");
    trophyButton.onclick = openInstructions;
    trophyButton.append(trophy);
    screen.after(trophyButton);
    status.textContent = "You found the HP-01!";
    const context = trophy.getContext("2d");
    const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)").matches;
    const started = performance.now();
    function animate(time) {
      if (!showingPrize || instructions || !game.isConnected) return;
      drawHP01(context, trophy.width, trophy.height, reducedMotion ? -0.35 : ((time - started) / 1000 - 0.35), usesLed);
      if (!reducedMotion) prizeFrame = requestAnimationFrame(animate);
    }
    animate(started);
    trophyButton.focus();
  }

  function openInstructions() {
    cancelAnimationFrame(prizeFrame);
    trophyButton.hidden = true;
    status.hidden = true;
    instructions = document.createElement("section");
    instructions.className = "outpost-instructions";
    const title = document.createElement("h2");
    title.textContent = "RetroRPN Stopwatch Unlocked!";
    const start = document.createElement("p");
    start.textContent = "Hold the calculator display, then release to start.";
    const stop = document.createElement("p");
    stop.textContent = "Tap anywhere to stop.";
    instructions.append(title, start, stop);
    trophyButton.after(instructions);
    header.hidden = false;
    exit.textContent = "Close";
    exit.focus();
  }

  function closePrize() {
    showingPrize = false;
    instructions.remove();
    instructions = undefined;
    status.hidden = false;
    cancelAnimationFrame(prizeFrame);
    trophyButton.remove();
    screen.hidden = false;
    exit.textContent = "Exit";
    scheduleRespawn();
    draw();
    screen.focus();
  }

  draw();
  return game;
}


function presentOutpostRaster(display, raster, pitch) {
  const { width, height } = display.canvas;
  display.clearRect(0, 0, width, height);
  display.imageSmoothingEnabled = false;
  display.drawImage(raster, 0, 0, width, height);
  for (let x = pitch - 1; x < width; x += pitch) display.clearRect(x, 0, 1, height);
  for (let y = pitch - 1; y < height; y += pitch) display.clearRect(0, y, width, 1);
}

let hp01Raster;

// Orthographic projection with separate case and front-face paint passes.
function drawHP01(display, width, height, angle, usesLed = true) {
  if (!hp01Raster) {
    hp01Raster = document.createElement("canvas");
    hp01Raster.width = 72;
    hp01Raster.height = 54;
  }
  const context = hp01Raster.getContext("2d");
  const cosine = Math.cos(angle), sine = Math.sin(angle);
  const solids = [];
  const palette = usesLed
    ? ["#4e1419", "#862226", "#b53633", "#e65b50", "#ff7e6a", "#280a10", "#ff382e"]
    : ["#252b23", "#3f493b", "#576451", "#78886c", "#9caa8e", "#20261e", "#bdcbb1"];

  function project([x, y], z) {
    z += 1.35;
    const depth = z * cosine - x * sine;
    return [36 + 7.6 * (x * cosine + z * sine), 27 + 7.6 * (y + depth * 0.16), depth];
  }
  function paint(vertices, color) {
    context.beginPath();
    vertices.forEach(([x, y], index) => index ? context.lineTo(x,y) : context.moveTo(x,y));
    context.closePath();
    context.fillStyle = palette[color];
    context.fill();
  }
  function prism(far, near, face, edge) {
    const emit = (vertices, color) => {
      const [a,b,c] = vertices;
      if ((b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0]) <= 0) return;
      solids.push({ vertices, color, depth: vertices.reduce((sum, p) => sum + p[2], 0) / vertices.length });
    };
    emit(near, face);
    emit([...far].reverse(), edge);
    for (let i = 0; i < near.length; i++) {
      const next = (i + 1) % near.length;
      emit([near[next], near[i], far[i], far[next]], edge);
    }
  }
  function solid(outline, back, front, face, edge) {
    prism(outline.map(point => project(point, back)), outline.map(point => project(point, front)), face, edge);
  }
  function chamfer(w, h, radius, y = 0) {
    const x = w / 2, top = y - h / 2, bottom = y + h / 2;
    return [[-x+radius,top],[x-radius,top],[x,top+radius],[x,bottom-radius],
      [x-radius,bottom],[-x+radius,bottom],[-x,bottom-radius],[-x,top+radius]];
  }
  context.clearRect(0, 0, 72, 54);
  // The case bridges the open front of an elliptical, linked bracelet.
  const links = 20;
  function braceletPoint(index, side, outside) {
    const angle = 0.44 + (2 * Math.PI - 0.88) * index / links;
    const taper = Math.max(0, 1 - Math.min(index, links - index) / 4);
    const x = side * (0.80 + 0.50 * taper);
    const y = (outside ? 3.08 : 2.84) * Math.sin(angle);
    const z = -1.50 + (outside ? 1.68 : 1.44) * Math.cos(angle);
    return project([x, y], z);
  }
  for (let link = 0; link < links; link++) {
    const vertices = outside => [
      braceletPoint(link, -1, outside), braceletPoint(link, 1, outside),
      braceletPoint(link + 1, 1, outside), braceletPoint(link + 1, -1, outside)
    ];
    prism(vertices(false), vertices(true), link % 2 ? 2 : 3, 1);
  }
  solid(chamfer(2.85, 2.96, 0.23), -0.44, 0.19, 3, 1);
  solid(chamfer(2.69, 2.78, 0.18), 0.19, 0.24, 4, 2);
  for (const {vertices, color} of solids.sort((a,b) => a.depth-b.depth)) paint(vertices, color);
  if (cosine <= 0) {
    presentOutpostRaster(display, hp01Raster, Math.max(1, Math.round(width / 72)));
    return;
  }
  const face = (outline, color) => paint(outline.map(point => project(point, 0.245)), color);
  const rect = (x, y, w, h, color) => face([[x,y],[x+w,y],[x+w,y+h],[x,y+h]], color);
  face(chamfer(2.55, 2.65, 0.17), 5);
  face(chamfer(2.36, 0.60, 0.12, -0.87), 0);
  // 11:34:10, from the reference, using tiny seven-segment strokes.
  const segments = [[0,.0,.17,.05],[.15,.03,.05,.17],[.15,.20,.05,.17],
    [0,.35,.17,.05],[-.02,.20,.05,.17],[-.02,.03,.05,.17],[0,.175,.17,.05]];
  const time = ["12","12",":","01236","1256",":","12","012345"];
  let x = -1.02;
  for (const digit of time) {
    if (digit === ":") {
      rect(x, -0.95, 0.055, 0.06, 6);
      rect(x, -0.80, 0.055, 0.06, 6);
      x += 0.12;
    } else {
      for (const index of digit) {
        const [dx,dy,w,h] = segments[Number(index)];
        rect(x+dx, -1.08+dy, w, h, 6);
      }
      x += 0.30;
    }
  }
  for (let dash = 0; dash < 9; dash++) rect(-0.82 + dash*0.193, -0.48, 0.083, 0.045, 3);
  for (let row = 0; row < 4; row++) {
    for (let col = 0; col < 7; col++) {
      const cx = (col - 3) * 0.325, cy = -0.21 + row * 0.343;
      const key = Array.from({length: 8}, (_, i) => {
        const phase = i * Math.PI / 4;
        return [cx + 0.133*Math.cos(phase), cy + 0.129*Math.sin(phase)];
      });
      face(key, row === 0 || row === 3 ? 3 : 2);
      rect(cx-0.040, cy-0.039, 0.080, 0.075, 4);
    }
  }
  presentOutpostRaster(display, hp01Raster, Math.max(1, Math.round(width / 72)));
}

function outpostCreditsLines() {
  return ["CREDITS", "", ...OUTPOST_CREDITS.flatMap(([heading, entries]) => [
    ...(heading ? [heading] : []), ...entries, ""
  ])];
}

function outpostPixelCreditsLines() {
  return outpostCreditsLines().flatMap(line => {
    const rows = [""];
    for (const word of line.split(" ")) {
      const current = rows.at(-1);
      const next = current ? current + " " + word : word;
      if (current && [...next].length > 18) rows.push(word);
      else rows[rows.length - 1] = next;
    }
    return rows;
  });
}

// Rasterize once. The distant scrolling window is sampled as part of the wall surface.
function makeOutpostCredits() {
  const canvas = document.createElement("canvas");
  const lines = outpostPixelCreditsLines();
  canvas.width = 108;
  canvas.height = lines.length * 10 + 34;
  const context = canvas.getContext("2d");
  context.font = 'bold 9px Menlo, Consolas, "DejaVu Sans Mono", monospace';
  context.textAlign = "center";
  context.textBaseline = "top";
  lines.forEach((line, index) => context.fillText(line, canvas.width / 2, 3 + index * 10, canvas.width - 6));
  const pixels = context.getImageData(0, 0, canvas.width, canvas.height).data;
  const bits = Uint8Array.from({ length: canvas.width * canvas.height }, (_, i) => pixels[i * 4 + 3] >= 112);
  return { width: canvas.width, height: canvas.height, window: 34, bits };
}
