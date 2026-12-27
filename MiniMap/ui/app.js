(() => {
  "use strict";
  const root = document.getElementById("minimap");
  const canvas = document.getElementById("map");
  const ctx = canvas.getContext("2d", { alpha: false, desynchronized: true });
  const zoneNode = document.getElementById("zone");
  const coordNode = document.getElementById("coord");
  const W = canvas.width, H = canvas.height;

  const mapImage = new Image();
  // Use the real GTA world-map PNG as the ground texture (not a drawn placeholder).
  mapImage.src = "http://mta/local/images/RADAR.jpg";
  let mapReady = false, latest = null;
  const blipImages = new Map();
  const samples = [];
  let rafHandle = 0;
  let lastFrameTime = 0;
  const TARGET_FPS = 120;
  const TARGET_FRAME_MS = 1000 / TARGET_FPS;
  const INTERPOLATION_DELAY = 48;
  mapImage.onload = () => { mapReady = true; drawFrame(); };
  mapImage.onerror = () => { mapReady = false; };

  // Build the map from geography once per update, then project it into a
  // compact pseudo-3D view using a small number of horizontal strips.
  const offscreen = document.createElement("canvas");
  offscreen.width = 440; offscreen.height = 440;
  const mapCtx = offscreen.getContext("2d", { alpha: false });
  // Tighter ground coverage: close enough to read multiple nearby streets.
  const anchorX = 220, anchorY = 310, viewRange = 400;

  function rotate(x, y, degrees) {
    const a = degrees * Math.PI / 180, c = Math.cos(a), s = Math.sin(a);
    return { x: x * c - y * s, y: x * s + y * c };
  }
  function worldToLocal(x, y, data) {
    const scale = 440 / viewRange;
    const p = rotate((x - data.x) * scale, -(y - data.y) * scale, data.rotation);
    return { x: anchorX + p.x, y: anchorY + p.y };
  }
  function drawGeography(data) {
    mapCtx.fillStyle = "#091a26";
    mapCtx.fillRect(0, 0, 440, 440);

    if (mapReady && mapImage.naturalWidth > 0 && data.interior === 0) {
      const size = mapImage.naturalWidth;
      const sourceSpan = size * viewRange / 6000;
      const sx = (data.x + 3000) / 6000 * size - sourceSpan / 2;
      const sy = (3000 - data.y) / 6000 * size - sourceSpan / 2;
      mapCtx.save();
      mapCtx.translate(anchorX, anchorY);
      mapCtx.rotate(data.rotation * Math.PI / 180);
      mapCtx.translate(-anchorX, -anchorY);
      mapCtx.filter = "grayscale(1) brightness(.62) contrast(1.12)";
      mapCtx.drawImage(mapImage,
        Math.max(0, Math.min(size - sourceSpan, sx)),
        Math.max(0, Math.min(size - sourceSpan, sy)),
        sourceSpan, sourceSpan, 0, 0, 440, 440);
      mapCtx.filter = "none";
      mapCtx.fillStyle = "rgba(4,19,30,.25)";
      mapCtx.fillRect(0, 0, 440, 440);
      mapCtx.restore();
    }

    for (const area of (data.areas || [])) {
      const p1 = worldToLocal(area.x, area.y + area.h, data);
      const p2 = worldToLocal(area.x + area.w, area.y, data);
      mapCtx.fillStyle = "rgba(" + area.r + "," + area.g + "," + area.b + ",.18)";
      mapCtx.fillRect(p1.x, p1.y, p2.x - p1.x, p2.y - p1.y);
      mapCtx.strokeStyle = "rgba(" + area.r + "," + area.g + "," + area.b + ",.65)";
      mapCtx.lineWidth = 1;
      mapCtx.strokeRect(p1.x, p1.y, p2.x - p1.x, p2.y - p1.y);
    }

    for (const blip of (data.blips || [])) {
      const p = worldToLocal(blip.x, blip.y, data);
      if (p.x < -16 || p.x > 456 || p.y < -16 || p.y > 456) continue;
      const iconId = Number.isFinite(Number(blip.icon)) ? Math.max(0, Math.min(63, Number(blip.icon))) : 0;
      let iconImage = blipImages.get(iconId);
      if (!iconImage) {
        iconImage = new Image();
        iconImage.src = "http://mta/local/images/" + iconId + ".png";
        blipImages.set(iconId, iconImage);
      }
      const size = iconId === 0 ? Math.max(7, Math.min(12, (blip.size || 2) * 4)) : 18;
      if (iconImage.complete && iconImage.naturalWidth > 0) {
        mapCtx.save();
        mapCtx.globalAlpha = Math.max(.5, (blip.a || 255) / 255);
        mapCtx.drawImage(iconImage, p.x - size / 2, p.y - size / 2, size, size);
        mapCtx.restore();
      } else {
        mapCtx.fillStyle = "rgba(" + blip.r + "," + blip.g + "," + blip.b + ",.9)";
        mapCtx.beginPath(); mapCtx.arc(p.x, p.y, size / 2, 0, Math.PI * 2); mapCtx.fill();
      }
    }
  }

  function drawPerspective() {
    ctx.clearRect(0, 0, W, H);
    const strips = 36;
    const sourceTop = 14, sourceSpan = 390;
    const stripH = H / strips;
    let previousSourceY = sourceTop;
    for (let i = 0; i < strips; i++) {
      const t0 = i / strips;
      const t1 = (i + 1) / strips;
      // Non-linear sampling compresses the far streets and enlarges the
      // foreground, like a low camera looking forward across the road.
      const sourceY0 = sourceTop + Math.pow(t0, 1.65) * sourceSpan;
      const sourceY1 = sourceTop + Math.pow(t1, 1.65) * sourceSpan;
      const sy = Math.max(previousSourceY, sourceY0);
      const sh = Math.max(1, sourceY1 - sy + 1);
      const t = (i + 0.5) / strips;
      const dw = W * (0.34 + 0.66 * t);
      ctx.drawImage(offscreen, 0, sy, 440, sh, (W - dw) / 2, i * stripH, dw, stripH + 1);
      previousSourceY = sourceY1;
    }
    const shade = ctx.createLinearGradient(0, 0, 0, H);
    shade.addColorStop(0, "rgba(2,10,18,.30)");
    shade.addColorStop(.58, "rgba(3,13,22,.03)");
    shade.addColorStop(1, "rgba(2,10,18,.26)");
    ctx.fillStyle = shade; ctx.fillRect(0, 0, W, H);
  }

  function angleLerp(a, b, t) {
    const delta = ((b - a + 540) % 360) - 180;
    return (a + delta * t + 360) % 360;
  }

  function sampleAt(time) {
    if (samples.length === 0) return latest;
    if (samples.length === 1 || time <= samples[0].time) return samples[0].data;
    for (let i = 1; i < samples.length; i++) {
      const a = samples[i - 1], b = samples[i];
      if (time <= b.time) {
        const span = Math.max(1, b.time - a.time);
        const t = Math.max(0, Math.min(1, (time - a.time) / span));
        return {
          ...b.data,
          x: a.data.x + (b.data.x - a.data.x) * t,
          y: a.data.y + (b.data.y - a.data.y) * t,
          z: a.data.z + ((b.data.z || 0) - (a.data.z || 0)) * t,
          rotation: angleLerp(a.data.rotation || 0, b.data.rotation || 0, t)
        };
      }
    }
    return samples[samples.length - 1].data;
  }

  function drawFrame(timestamp) {
    rafHandle = 0;
    if (!latest || !latest.visible) return;
    const now = Number.isFinite(timestamp) ? timestamp : performance.now();
    if (lastFrameTime && now - lastFrameTime < TARGET_FRAME_MS) {
      rafHandle = requestAnimationFrame(drawFrame);
      return;
    }
    lastFrameTime = now;
    const frameData = sampleAt(now - INTERPOLATION_DELAY);
    if (!frameData) return;
    drawGeography(frameData);
    drawPerspective();
    coordNode.textContent = Math.round(latest.x) + " / " + Math.round(latest.y);
    zoneNode.textContent = latest.interior > 0 ? "INTERIOR" : "SAN ANDREAS";
    rafHandle = requestAnimationFrame(drawFrame);
  }

  function render(data) {
    if (!data || typeof data !== "object") return;
    latest = data;
    if (!data.visible) {
      root.classList.add("is-hidden");
      samples.length = 0;
      lastFrameTime = 0;
      if (rafHandle) { cancelAnimationFrame(rafHandle); rafHandle = 0; }
      return;
    }
    root.classList.remove("is-hidden");
    const time = performance.now();
    samples.push({ time, data });
    while (samples.length > 5) samples.shift();
    if (!rafHandle) drawFrame();
  }
  window.setMiniMapData = render;
})();