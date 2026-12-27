(() => {
  "use strict";

  const root = document.getElementById("minimap");
  const canvas = document.getElementById("map");
  const ctx = canvas.getContext("2d", { alpha: false, desynchronized: true });
  const W = canvas.width, H = canvas.height;

  const mapImage = new Image();
  mapImage.src = "http://mta/local/images/RADAR.jpg";
  const playerImage = new Image();
  playerImage.src = "http://mta/local/images/2.png";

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
  offscreen.width = 440;
  offscreen.height = 440;
  const mapCtx = offscreen.getContext("2d", { alpha: false });
  const anchorX = 220;
  const anchorY = 310;
  const viewRange = 400;

  function rotate(x, y, degrees) {
    const a = degrees * Math.PI / 180;
    const c = Math.cos(a), s = Math.sin(a);
    return { x: x * c - y * s, y: x * s + y * c };
  }

  function worldToLocal(x, y, data) {
    const scale = 440 / viewRange;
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
    mapCtx.fillStyle = "#111923";
    mapCtx.fillRect(0, 0, 440, 440);

    if (mapReady && mapImage.naturalWidth > 0 && data.interior === 0) {
      const mapW = mapImage.naturalWidth;
      const mapH = mapImage.naturalHeight;
      const sourceSpanX = mapW * viewRange / 6000;
      const sourceSpanY = mapH * viewRange / 6000;
      const sx = (data.x + 3000) / 6000 * mapW - sourceSpanX / 2;
      const sy = (3000 - data.y) / 6000 * mapH - sourceSpanY / 2;
      const scaleX = 440 / sourceSpanX;
      const scaleY = 440 / sourceSpanY;

      mapCtx.save();
      // Rotate the complete world around the exact player anchor. The old
      // version rotated around a point 90px away from the map crop center.
      mapCtx.translate(anchorX, anchorY);
      mapCtx.rotate(-(data.rotation || 0) * Math.PI / 180);
      mapCtx.translate(-anchorX, -anchorY);
      mapCtx.filter = "grayscale(1) brightness(.78) contrast(1.16)";
      // Keep the draw operation limited to the visible crop for performance.
      // Do not clamp sx/sy: clipping the source preserves the player's exact
      // world position even when close to the edge of the map.
      mapCtx.drawImage(
        mapImage,
        sx, sy, sourceSpanX, sourceSpanY,
        0, anchorY - 220, 440, 440
      );
      mapCtx.filter = "none";
      mapCtx.fillStyle = "rgba(8,18,29,.12)";
      mapCtx.fillRect(0, 0, 440, 440);
      mapCtx.restore();
    }

    // Radar areas are drawn as rotated world-space polygons, not skewed
    // axis-aligned rectangles.
    for (const area of (data.areas || [])) {
      const p1 = worldToLocal(area.x, area.y, data);
      const p2 = worldToLocal(area.x + area.w, area.y, data);
      const p3 = worldToLocal(area.x + area.w, area.y + area.h, data);
      const p4 = worldToLocal(area.x, area.y + area.h, data);
      mapCtx.beginPath();
      mapCtx.moveTo(p1.x, p1.y);
      mapCtx.lineTo(p2.x, p2.y);
      mapCtx.lineTo(p3.x, p3.y);
      mapCtx.lineTo(p4.x, p4.y);
      mapCtx.closePath();
      mapCtx.fillStyle = "rgba(" + area.r + "," + area.g + "," + area.b + ",.16)";
      mapCtx.fill();
      mapCtx.strokeStyle = "rgba(" + area.r + "," + area.g + "," + area.b + ",.48)";
      mapCtx.lineWidth = 1.2;
      mapCtx.stroke();
    }

    for (const blip of (data.blips || [])) {
      const p = worldToLocal(blip.x, blip.y, data);
      if (p.x < -24 || p.x > 464 || p.y < -24 || p.y > 464) continue;

      const iconId = Number.isFinite(Number(blip.icon))
        ? Math.max(0, Math.min(63, Number(blip.icon))) : 0;
      const iconImage = getBlipImage(iconId);
      const size = iconId === 0
        ? Math.max(7, Math.min(12, (blip.size || 2) * 4))
        : 17;

      if (iconImage.complete && iconImage.naturalWidth > 0) {
        mapCtx.save();
        mapCtx.globalAlpha = Math.max(.55, (blip.a || 255) / 255);
        mapCtx.shadowColor = "rgba(0,0,0,.8)";
        mapCtx.shadowBlur = 3;
        mapCtx.drawImage(iconImage, p.x - size / 2, p.y - size / 2, size, size);
        mapCtx.restore();
      } else {
        mapCtx.fillStyle = "rgba(" + blip.r + "," + blip.g + "," + blip.b + ",.95)";
        mapCtx.beginPath();
        mapCtx.arc(p.x, p.y, size / 2, 0, Math.PI * 2);
        mapCtx.fill();
      }
    }
  }

  function drawPerspective() {
    ctx.clearRect(0, 0, W, H);
    const strips = 44;
    const sourceTop = 14;
    const sourceSpan = 390;
    const stripH = H / strips;
    let previousSourceY = sourceTop;

    for (let i = 0; i < strips; i++) {
      const t0 = i / strips;
      const t1 = (i + 1) / strips;
      const sourceY0 = sourceTop + Math.pow(t0, 1.65) * sourceSpan;
      const sourceY1 = sourceTop + Math.pow(t1, 1.65) * sourceSpan;
      const sy = Math.max(previousSourceY, sourceY0);
      const sh = Math.max(1, sourceY1 - sy + 1);
      const t = (i + .5) / strips;
      const dw = W * (.42 + .58 * t);
      ctx.drawImage(
        offscreen, 0, sy, 440, sh,
        (W - dw) / 2, i * stripH, dw, stripH + 1
      );
      previousSourceY = sourceY1;
    }

    const shade = ctx.createLinearGradient(0, 0, 0, H);
    shade.addColorStop(0, "rgba(3,9,16,.22)");
    shade.addColorStop(.55, "rgba(4,12,20,.015)");
    shade.addColorStop(1, "rgba(3,9,16,.20)");
    ctx.fillStyle = shade;
    ctx.fillRect(0, 0, W, H);
  }

  function drawPlayerMarker() {
    // The marker is composited AFTER perspective, so it stays crisp and
    // remains anchored at the same point while the map rotates underneath.
    const x = W / 2;
    const y = 168;
    ctx.save();
    ctx.shadowColor = "rgba(0,0,0,.9)";
    ctx.shadowBlur = 5;
    ctx.shadowOffsetY = 1;

    if (playerImage.complete && playerImage.naturalWidth > 0) {
      const sizeW = 19, sizeH = 23;
      ctx.drawImage(playerImage, x - sizeW / 2, y - sizeH / 2, sizeW, sizeH);
    } else {
      ctx.fillStyle = "#f4fbff";
      ctx.strokeStyle = "#15212b";
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(x, y - 11);
      ctx.lineTo(x + 7, y + 8);
      ctx.lineTo(x, y + 5);
      ctx.lineTo(x - 7, y + 8);
      ctx.closePath();
      ctx.fill();
      ctx.stroke();
    }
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