/* Shared by the browser lobby and the FiveM DUI world texture. No network art. */
(() => {
  const params = new URLSearchParams(location.search);
  const rift = ["nyrai_harbor", "nyrai_mesa"].includes(params.get("scene"));
  const id = rift ? "nyrai_harbor" : "nyrai_emerald";
  const canvas = document.querySelector("canvas"),
    ctx = canvas.getContext("2d", { alpha: false });
  const W = 1672,
    H = 941,
    image = new Image();
  const motion = matchMedia("(prefers-reduced-motion: reduce)");
  let paused = false,
    loaded = false,
    frame = 0,
    elapsed = 0,
    last = 0,
    raf = 0;
  let seed = 73021;
  const random = () => (seed = (1664525 * seed + 1013904223) >>> 0) / 4294967296;
  const mod = (a, b) => ((a % b) + b) % b;
  function surface(w, h) {
    const c = document.createElement("canvas");
    c.width = w;
    c.height = h;
    return [c, c.getContext("2d")];
  }
  const beams = ["#45e6ff42", "#64eaff90"].map(color => {
    const [sprite, paint] = surface(256, 256);
    const vertical = paint.createLinearGradient(0, 0, 0, 256);
    vertical.addColorStop(0, "#45e6ff00");
    vertical.addColorStop(.4, "#45e6ff00");
    vertical.addColorStop(1, color);
    paint.fillStyle = vertical;
    paint.fillRect(0, 0, 256, 256);
    const feather = paint.createLinearGradient(0, 0, 256, 0);
    feather.addColorStop(0, "#0000");
    feather.addColorStop(.35, "#000");
    feather.addColorStop(.65, "#000");
    feather.addColorStop(1, "#0000");
    paint.globalCompositeOperation = "destination-in";
    paint.fillStyle = feather;
    paint.fillRect(0, 0, 256, 256);
    return sprite;
  });
  // Cache soft irregular cloud sprites once; frame work is compositing, not blur.
  const [cloud, fog] = surface(384, 192);
  for (let i = 0; i < 45; i++) {
    const x = 60 + random() * 264,
      y = 64 + random() * 64,
      radius = 22 + random() * 52;
    const g = fog.createRadialGradient(x, y, 0, x, y, radius);
    g.addColorStop(0, "rgba(173,207,184,.12)");
    g.addColorStop(1, "rgba(109,149,155,0)");
    fog.fillStyle = g;
    fog.fillRect(x - radius, y - radius, radius * 2, radius * 2);
  }
  const fogBanks = Array.from({ length: 17 }, (_, i) => ({
    x: random() * (W + 700),
    y: 380 + random() * 430,
    w: 360 + random() * 620,
    h: 100 + random() * 170,
    speed: 7 + random() * 15,
    phase: i * 1.77,
  }));
  const sparks = Array.from({ length: 70 }, () => ({
    x: random() * W,
    y: random() * H,
    speed: 5 + random() * 23,
    size: 0.7 + random() * 1.8,
    phase: random() * 8,
  }));
  const [flag, fc] = surface(160, 92);
  function paintFlag() {
    const g = fc.createLinearGradient(0, 0, 0, 92);
    g.addColorStop(0, "#15393e");
    g.addColorStop(0.5, "#205057");
    g.addColorStop(1, "#09191c");
    fc.fillStyle = g;
    fc.fillRect(0, 0, 160, 92);
    fc.strokeStyle = "#88bfc866";
    fc.lineWidth = 2;
    fc.strokeRect(7, 7, 146, 78);
    fc.fillStyle = "#d8e8c1";
    fc.font = "italic 900 26px LobbyFlag, Arial";
    fc.textAlign = "center";
    fc.fillText("NYRA-I", 80, 52);
    fc.font = "9px Arial";
    fc.fillText("NEVER   SURRENDER", 80, 68);
    for (let y = 0; y < 92; y += 2) {
      fc.fillStyle = "#00000018";
      fc.fillRect(0, y, 160, 1);
    }
  }
  paintFlag();
  new FontFace(
    "LobbyFlag",
    "url(../../../assets/TacticRoundExtraExtended-BlackItalic-kICBj3FJ.woff2)",
  )
    .load()
    .then((font) => {
      document.fonts.add(font);
      paintFlag();
      if (loaded && motion.matches) render(0);
    })
    .catch(() => {});

  function glow(x, y, rx, ry, alpha, color = "90,255,143") {
    ctx.save();
    ctx.translate(x, y);
    ctx.scale(rx, ry);
    const g = ctx.createRadialGradient(0, 0, 0, 0, 0, 1);
    g.addColorStop(0, `rgba(${color},${alpha})`);
    g.addColorStop(1, `rgba(${color},0)`);
    ctx.fillStyle = g;
    ctx.fillRect(-1, -1, 2, 2);
    ctx.restore();
  }
  function flagAt(x, y, scale, t, phase, reverse = false) {
    ctx.save();
    ctx.translate(x, y);
    ctx.scale(scale, scale);
    ctx.strokeStyle = "#071618";
    ctx.lineWidth = 7;
    ctx.beginPath();
    ctx.moveTo(0, -12);
    ctx.lineTo(-8, 218);
    ctx.stroke();
    ctx.strokeStyle = "#82b4bc6e";
    ctx.lineWidth = 2;
    ctx.stroke();
    if (reverse) ctx.scale(-1, 1);
    for (let x = 0; x < 160; x += 2) {
      const wave = (Math.sin(x * 0.055 - t * 2.3 + phase) * 8 * x) / 160;
      const taper = 1 - (x / 160) * 0.18;
      ctx.save();
      if (reverse) {
        ctx.translate(x * 2 + 2, 0);
        ctx.scale(-1, 1);
        ctx.drawImage(flag, 158 - x, 0, 2, 92, x, wave + x * 0.055, 2.5, 92 * taper);
      } else ctx.drawImage(flag, x, 0, 2, 92, x, wave + x * 0.055, 2.5, 92 * taper);
      ctx.restore();
      ctx.fillStyle = `rgba(0,0,0,${0.12 + 0.12 * Math.sin(x * 0.055 - t * 2.3 + phase)})`;
      ctx.fillRect(x, wave + x * 0.055, 2.5, 92 * taper);
    }
    ctx.restore();
  }
  const planePath = new Path2D(
    "M58 0 L25 4 L-4 29 L-18 29 L-5 5 L-38 5 L-49 16 L-58 16 L-53 1 L-60 -2 L-52 -6 L-57 -20 L-48 -20 L-36 -9 L-5 -8 L-18 -32 L-4 -31 L26 -5 Z",
  );
  function plane(t, index) {
    const x = mod(t * (12 + index * 3) + 610 + index * 540, W + 300) - 150;
    const y = (rift ? 158 : 195) + index * 66 + Math.sin(t * 0.12 + index) * 13;
    const scale = 0.13 + index * 0.08;
    ctx.save();
    ctx.translate(x, y);
    ctx.scale(scale, scale);
    ctx.rotate(-0.06);
    ctx.strokeStyle = "#c9e4d51e";
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(-45, -8);
    ctx.lineTo(-195, -12);
    ctx.moveTo(-45, 7);
    ctx.lineTo(-190, 10);
    ctx.stroke();
    ctx.globalAlpha = 0.76;
    ctx.fillStyle = rift ? "#051518" : "#172123";
    ctx.fill(planePath);
    ctx.strokeStyle = "#cad7ad65";
    ctx.lineWidth = 1;
    ctx.stroke(planePath);
    ctx.restore();
  }
  function bolt(x, y, length, alpha, phase) {
    ctx.save();
    ctx.globalAlpha = alpha;
    ctx.lineCap = "round";
    ctx.lineJoin = "round";
    ctx.beginPath();
    ctx.moveTo(x, y);
    for (let i = 1; i <= 11; i++) {
      x += Math.sin(i * 17.21 + phase) * 21;
      y += length / 11;
      ctx.lineTo(x, y);
      if (i === 5 || i === 8) {
        ctx.lineTo(x + 30, y + 15);
        ctx.lineTo(x + 22, y + 35);
        ctx.moveTo(x, y);
      }
    }
    ctx.strokeStyle = "#28d3ed";
    ctx.lineWidth = 6;
    ctx.stroke();
    ctx.strokeStyle = "#d3ffe5";
    ctx.lineWidth = 1.4;
    ctx.stroke();
    ctx.restore();
  }
  function render(t) {
    const s = Math.max(canvas.width / W, canvas.height / H);
    ctx.setTransform(s, 0, 0, s, (canvas.width - W * s) / 2, (canvas.height - H * s) / 2);
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = "source-over";
    ctx.drawImage(image, 0, 0, W, H);
    plane(t, 0);
    plane(t, 1);
    ctx.globalCompositeOperation = "screen";
    if (rift) {
      glow(245, 392, 102, 170, 0.09 + 0.05 * Math.sin(t * 1.5));
      glow(1480, 445, 88, 155, 0.1 + 0.06 * Math.sin(t * 1.3 + 2));
      glow(410, 62, 35, 25, 0.15 + 0.07 * Math.sin(t * 2));
      glow(1390, 67, 28, 20, 0.13 + 0.07 * Math.sin(t * 1.6));
      const cycle = t % 19;
      // A brief distant storm strike, never a full-screen white flash.
      if (cycle > 6 && cycle < 6.6) {
        const intensity = Math.pow(Math.sin(((cycle - 6) / 0.6) * Math.PI), 2) * 0.7;
        bolt(730, 18, 320, intensity, Math.floor(t / 19));
        glow(760, 120, 260, 170, intensity * 0.13);
      }
      if (cycle > 13 && cycle < 13.5)
        bolt(1260, 5, 245, Math.sin((cycle - 13) * Math.PI * 2) * 0.6, 12);
    } else {
      glow(651, 138, 125, 175, 0.12 + 0.055 * Math.sin(t * 1.25));
      for (let i = 0; i < 9; i++) {
        const age = mod(t * 0.8 + i * 1.33, 12),
          size = 65 + age * 13;
        ctx.globalAlpha = Math.sin((age / 12) * Math.PI) * 0.36;
        ctx.drawImage(
          cloud,
          594 + Math.sin(age * 0.5) * 26 - size / 2,
          138 - age * 13,
          size,
          size * 0.6,
        );
      }
    }
    ctx.globalAlpha = 1;
    for (const bank of fogBanks) {
      const x = mod(bank.x + t * bank.speed, W + bank.w) - bank.w;
      ctx.globalAlpha = (rift ? 0.36 : 0.23) * (0.8 + 0.2 * Math.sin(t * 0.2 + bank.phase));
      ctx.drawImage(cloud, x, bank.y + Math.sin(t * 0.13 + bank.phase) * 16, bank.w, bank.h);
    }
    ctx.globalAlpha = 1;
    for (const p of sparks) {
      const x = mod(p.x + Math.sin(t * 0.3 + p.phase) * 20 + t * 3, W);
      const y = mod(p.y - t * p.speed, H);
      ctx.globalAlpha = (0.25 + Math.sin(t * 1.2 + p.phase) * 0.2) * (y > 800 ? 0.3 : 1);
      ctx.fillStyle = rift && p.phase < 3 ? "#ffc47c" : "#b4f5ff";
      ctx.beginPath();
      ctx.arc(x, y, p.size, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = "source-over";
    // Actual fabric strips deform independently, including their printed mark.
    flagAt(rift ? 348 : 310, rift ? 490 : 555, 0.68, t, 0);
    flagAt(rift ? 1390 : 1450, rift ? 550 : 558, 0.58, t, 2, true);
    if (!rift) {
      const tongue = t % 11;
      if (tongue > 7 && tongue < 7.65) {
        const reach = Math.sin(((tongue - 7) / 0.65) * Math.PI) * 55;
        ctx.strokeStyle = "#d09b91";
        ctx.lineWidth = 2;
        ctx.lineCap = "round";
        ctx.beginPath();
        ctx.moveTo(1564, 233);
        ctx.quadraticCurveTo(1540 - reach * 0.3, 236, 1564 - reach, 230);
        ctx.stroke();
      }
    }
    frame++;
    document.documentElement.dataset.frame = String(frame);
  }
  function resize() {
    const ratio = Math.min(1, 1920 / innerWidth);
    canvas.width = Math.max(1, Math.round(innerWidth * ratio));
    canvas.height = Math.max(1, Math.round(innerHeight * ratio));
    if (loaded) render(motion.matches ? 0 : elapsed);
  }
  function tick(now) {
    raf = 0;
    if (paused || document.hidden || motion.matches || !loaded) {
      last = 0;
      return;
    }
    if (!last || now - last >= 1000 / 30) {
      if (last) elapsed += Math.min((now - last) / 1000, 0.1);
      last = now;
      render(elapsed);
    }
    raf = requestAnimationFrame(tick);
  }
  function wake() {
    if (params.has("generation")) return; // FiveM drives offscreen frames from its lobby camera.
    if (raf) cancelAnimationFrame(raf);
    raf = 0;
    last = 0;
    if (loaded && motion.matches) render(0);
    else if (loaded && !paused && !document.hidden) raf = requestAnimationFrame(tick);
  }
  addEventListener("message", (event) => {
    if (params.has("generation") && event.data?.type === "lobby-clock") {
      if (loaded && !motion.matches && Number.isFinite(event.data.time)) render(event.data.time);
      return;
    }
    if (event.data?.type !== "nyrai-scene-active" || typeof event.data.active !== "boolean") return;
    paused = !event.data.active;
    wake();
  });
  addEventListener("resize", resize);
  document.addEventListener("visibilitychange", wake);
  if (motion.addEventListener) motion.addEventListener("change", wake);
  else motion.addListener(wake);
  image.onload = () => {
    loaded = true;
    resize();
    wake();
    document.documentElement.dataset.scene = id;
    document.documentElement.dataset.ready = "true";
    fetch(`https://${params.get('resource') || 'shop'}/lobbyBackgroundReady`, {
      method: 'POST', headers: {'Content-Type':'application/json'},
      body: JSON.stringify({token: params.get('generation'), scene:id})
    }).catch(() => {});
  };
  image.src = `./${id}.webp`;
  resize();
})();
