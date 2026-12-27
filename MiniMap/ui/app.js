(() => {
  "use strict";

  const root = document.getElementById("minimap");
  const canvas = document.getElementById("map");
  const ctx = canvas.getContext("2d", { alpha: false, desynchronized: true });
  const W = canvas.width, H = canvas.height;

  const mapImage = new Image();
  mapImage.src = "http://mta/local/images/RADAR.jpg";

  let mapReady = false;
  let latest = null;
  const blipImages = new Map();
  const samples = [];
  let rafHandle = 0;
  let lastFrameTime = 0;

  const TARGET_FPS = 120;
  const TARGET_FRAME_MS = 1000 / TARGET_FPS;
  const INTERPOLATION_DELAY = 48;

  mapImage.onload = () => { mapReady = true; drawFrame(); };
  mapImage.onerror = () => { mapReady = false; };

  // The player anchor is deliberately below the visual horizon, as in a
  // modern driving-game minimap. All world objects share this same anchor.
  const offscreen = document.createElement("canvas");
  offscreen.width = 840;
  offscreen.height = 840;
  const mapCtx = offscreen.getContext("2d", { alpha: false });
  const anchorX = 420;
  const anchorY = 520;
  // Overscan the map around the player so rotation never exposes empty corners.
  const sourceRange = 1800;

  function rotate(x, y, degrees) {
    const a = degrees * Math.PI / 180;
    const c = Math.cos(a), s = Math.sin(a);
    return { x: x * c - y * s, y: x * s + y * c };
  }

  function worldToLocal(x, y, data) {
    const scale = 840 / sourceRange;
    // GTA heading is clockwise; the world beneath the player turns the
    // opposite way so the player's forward direction remains screen-up.
    const p = rotate((x - data.x) * scale, -(y - data.y) * scale, -(data.rotation || 0));
    return { x: anchorX + p.x, y: anchorY + p.y };
  }

  function getBlipImage(iconId) {
    let img = blipImages.get(iconId);
    if (!img) {
      img = new Image();
      img.src = "http://mta/local/images/" + iconId + ".png";
      blipImages.set(iconId, img);
    }
    return img;
  }

  function drawGeography(data) {
    // Keep the original RADAR.jpg colors; grayscale made the map look empty.
    mapCtx.fillStyle = "#a9b7aa";
    mapCtx.fillRect(0, 0, 840, 840);

    if (mapReady && mapImage.naturalWidth > 0 && data.interior === 0) {
      const mapW = mapImage.naturalWidth;
      const mapH = mapImage.naturalHeight;
      const spanX = mapW * sourceRange / 6000;
      const spanY = mapH * sourceRange / 6000;
      const rawSX = (data.x + 3000) / 6000 * mapW - spanX / 2;
      const rawSY = (3000 - data.y) / 6000 * mapH - spanY / 2;

      // Clip at the real map edges and preserve the matching destination offset.
      const sx = Math.max(0, rawSX);
      const sy = Math.max(0, rawSY);
      const ex = Math.min(mapW, rawSX + spanX);
      const ey = Math.min(mapH, rawSY + spanY);
      if (ex > sx && ey > sy) {
        const dx = (sx - rawSX) / spanX * 840;
        const dy = (sy - rawSY) / spanY * 840;
        const dw = (ex - sx) / spanX * 840;
        const dh = (ey - sy) / spanY * 840;

        mapCtx.save();
        mapCtx.translate(anchorX, anchorY);
        mapCtx.rotate(-(data.rotation || 0) * Math.PI / 180);
        mapCtx.translate(-anchorX, -anchorY);
        mapCtx.filter = "saturate(1.08) contrast(1.04) brightness(1.02)";
        mapCtx.drawImage(mapImage, sx, sy, ex - sx, ey - sy, dx, dy, dw, dh);
        mapCtx.filter = "none";
        mapCtx.restore();
      }
    }

    // Hide unclear GTA blip symbols; keep the player marker only.
  }

  // GTA-style stable map projection: render one continuous image instead
  // of independently resizing dozens of strips (which caused visible waves,
  // gaps and triangular clipping while the camera rotated).
  function drawPerspective() {
    ctx.clearRect(0, 0, W, H);
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = "high";
    // The source crop starts at the top edge of the actual map artwork and
    // keeps the player anchor in the lower-middle part of the rectangle.
    ctx.drawImage(offscreen, 200, 300, 440, 350, 0, 0, W, H);

    const shade = ctx.createLinearGradient(0, 0, 0, H);
    shade.addColorStop(0, "rgba(3,9,16,.20)");
    shade.addColorStop(.58, "rgba(4,12,20,.015)");
    shade.addColorStop(1, "rgba(3,9,16,.18)");
    ctx.fillStyle = shade;
    ctx.fillRect(0, 0, W, H);
  }

  function drawPlayerMarker() {
    // Crisp, high-contrast player arrow, fixed while the map rotates.
    const x = W / 2;
    const y = 124;
    ctx.save();
    ctx.shadowColor = "rgba(0,0,0,.9)";
    ctx.shadowBlur = 5;
    ctx.fillStyle = "#ffffff";
    ctx.strokeStyle = "#15212b";
    ctx.lineWidth = 2.2;
    ctx.beginPath();
    ctx.moveTo(x, y - 12);
    ctx.lineTo(x + 8, y + 9);
    ctx.lineTo(x, y + 5);
    ctx.lineTo(x - 8, y + 9);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
    ctx.restore();
  }

  function angleLerp(a, b, t) {
    const delta = ((b - a + 540) % 360) - 180;
    return (a + delta * t + 360) % 360;
  }

  function sampleAt(time) {
    if (!samples.length) return latest;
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
    if (frameData) {
      drawGeography(frameData);
      drawPerspective();
      drawPlayerMarker();
    }
    rafHandle = requestAnimationFrame(drawFrame);
  }

  function render(data) {
    if (!data || typeof data !== "object") return;
    latest = data;

    if (!data.visible) {
      root.classList.add("is-hidden");
      samples.length = 0;
      lastFrameTime = 0;
      if (rafHandle) {
        cancelAnimationFrame(rafHandle);
        rafHandle = 0;
      }
      return;
    }

    root.classList.remove("is-hidden");
    samples.push({ time: performance.now(), data });
    while (samples.length > 6) samples.shift();
    if (!rafHandle) drawFrame();
  }

  window.setMiniMapData = render;
})();