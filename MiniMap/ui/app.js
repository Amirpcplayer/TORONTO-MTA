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
  let lastZoomFrameTime = 0;
  let displayedZoom = 1;

  const TARGET_FPS = 60;
  const TARGET_FRAME_MS = 1000 / TARGET_FPS;
  // A slightly longer sample buffer lets 20 Hz Lua updates interpolate smoothly
  // at the browser's 60 Hz animation-frame rate without visible stepping.
  const INTERPOLATION_DELAY = 105;

  mapImage.onload = () => { mapReady = true; drawFrame(); };
  mapImage.onerror = () => { mapReady = false; };

  // The geographic image, blips and player marker use one identical center anchor.
  // The crop is shifted to keep the player at the lower-middle screen position.
  const offscreen = document.createElement("canvas");
  offscreen.width = 840;
  offscreen.height = 840;
  const mapCtx = offscreen.getContext("2d", { alpha: false });
  const anchorX = 420;
  const anchorY = 420;
  // Overscan the map around the player so rotation never exposes empty corners.
  const BASE_SOURCE_RANGE = 1800;

  function worldToLocal(x, y, data) {
    const sourceRange = BASE_SOURCE_RANGE / Math.max(0.55, Math.min(2.2, Number(data.zoom) || 1));
    const scale = 840 / sourceRange;
    // North-up map: world orientation never follows the camera.
    const p = { x: (x - data.x) * scale, y: -(y - data.y) * scale };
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
      const sourceRange = BASE_SOURCE_RANGE / Math.max(0.55, Math.min(2.2, Number(data.zoom) || 1));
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
        mapCtx.filter = "saturate(1.08) contrast(1.04) brightness(1.02)";
        mapCtx.drawImage(mapImage, sx, sy, ex - sx, ey - sy, dx, dy, dw, dh);
        mapCtx.filter = "none";
        mapCtx.restore();
      }
    }

    // Safe-zone rectangles use the exact radararea coordinates created from
    // the same cuboid dimensions as the gameplay safe zones.
    for (const area of (data.areas || [])) {
      const x1 = worldToLocal(area.x, area.y, data);
      const x2 = worldToLocal(area.x + area.w, area.y + area.h, data);
      const left = Math.min(x1.x, x2.x);
      const top = Math.min(x1.y, x2.y);
      const width = Math.abs(x2.x - x1.x);
      const height = Math.abs(x2.y - x1.y);
      if (width < 1 || height < 1) continue;

      const r = Number(area.r) || 55;
      const g = Number(area.g) || 235;
      const b = Number(area.b) || 145;
      mapCtx.save();
      // رنگ سبز روشن و قابل تشخیص؛ پرشدگی قوی‌تر برای دیده‌شدن در زوم عادی.
      mapCtx.fillStyle = "rgba(35,255,115,.30)";
      mapCtx.fillRect(left, top, width, height);
      // هاله‌ی بیرونی به‌علاوه‌ی خط سفید-سبز ضخیم برای مرز واضح.
      mapCtx.shadowColor = "rgba(35,255,115,.95)";
      mapCtx.shadowBlur = 13;
      mapCtx.strokeStyle = "rgba(35,255,115,.55)";
      mapCtx.lineWidth = 8;
      mapCtx.strokeRect(left, top, width, height);
      mapCtx.shadowBlur = 3;
      mapCtx.strokeStyle = "rgba(225,255,235,1)";
      mapCtx.lineWidth = 3.5;
      mapCtx.strokeRect(left, top, width, height);
      mapCtx.restore();
    }

    // Restore GTA-style location icons (shops, services, garages, etc.).
    // The map stays north-up; blips use the same fixed world projection.
    const zoom = Math.max(0.55, Math.min(2.2, Number(data.zoom) || 1));
    for (const blip of (data.blips || [])) {
      const p = worldToLocal(blip.x, blip.y, data);
      const iconId = Number(blip.icon) || 0;
      const img = getBlipImage(iconId);
      const size = Math.max(22, Math.min(36, 25 + (Number(blip.size) || 2) * 2.2));
      mapCtx.save();
      mapCtx.globalAlpha = Math.max(0.55, Math.min(1, (Number(blip.a) || 255) / 255));
      if (img.complete && img.naturalWidth > 0) {
        mapCtx.drawImage(img, p.x - size / 2, p.y - size / 2, size, size);
      } else {
        mapCtx.fillStyle = "rgba(255,255,255,.9)";
        mapCtx.strokeStyle = "rgba(10,20,30,.9)";
        mapCtx.lineWidth = 2;
        mapCtx.beginPath();
        mapCtx.arc(p.x, p.y, size * 0.28, 0, Math.PI * 2);
        mapCtx.fill();
        mapCtx.stroke();
      }
      mapCtx.restore();
    }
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
    ctx.drawImage(offscreen, 200, 220, 440, 350, 0, 0, W, H);

    const shade = ctx.createLinearGradient(0, 0, 0, H);
    shade.addColorStop(0, "rgba(3,9,16,.20)");
    shade.addColorStop(.58, "rgba(4,12,20,.015)");
    shade.addColorStop(1, "rgba(3,9,16,.18)");
    ctx.fillStyle = shade;
    ctx.fillRect(0, 0, W, H);
  }

  function drawPlayerMarker(data) {
    // North-up map; rotate only the player's arrow to show facing direction.
    const x = W / 2;
    const y = 124;
    // getPedRotation: 0 = north, positive angles turn counter-clockwise.
    // Canvas Y grows downward, so negate the heading: the single tip points
    // forward and the two wide corners remain behind the character.
    const facing = -(((data && Number(data.rotation)) || 0) % 360);
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(facing * Math.PI / 180);
    ctx.shadowColor = "rgba(0,0,0,.9)";
    ctx.shadowBlur = 5;
    ctx.fillStyle = "#ffffff";
    ctx.strokeStyle = "#15212b";
    ctx.lineWidth = 2.2;
    ctx.beginPath();
    ctx.moveTo(0, -12);
    ctx.lineTo(8, 9);
    ctx.lineTo(0, 5);
    ctx.lineTo(-8, 9);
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
          rotation: angleLerp(a.data.rotation || 0, b.data.rotation || 0, t),
          zoom: b.data.zoom || 1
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
      const targetZoom = Math.max(0.55, Math.min(2.2, Number(latest.zoom) || 1));
      const zoomDelta = lastZoomFrameTime ? Math.min(0.05, Math.max(0, now - lastZoomFrameTime) / 1000) : 1 / 60;
      const zoomEase = 1 - Math.exp(-zoomDelta / 0.22);
      displayedZoom += (targetZoom - displayedZoom) * zoomEase;
      if (Math.abs(targetZoom - displayedZoom) < 0.001) displayedZoom = targetZoom;
      frameData.zoom = displayedZoom;
      lastZoomFrameTime = now;
      drawGeography(frameData);
      drawPerspective();
      drawPlayerMarker(frameData);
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
      lastZoomFrameTime = 0;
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