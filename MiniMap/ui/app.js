(() => {
  "use strict";
  const root = document.getElementById("minimap");
  const canvas = document.getElementById("map");
  const ctx = canvas.getContext("2d", { alpha: true });
  const zoneNode = document.getElementById("zone");
  const coordNode = document.getElementById("coord");
  const W = canvas.width, H = canvas.height;

  const mapImage = new Image();
  mapImage.src = "http://mta/local/map.png";
  let mapReady = false, latest = null, lastFrame = 0;
  mapImage.onload = () => { mapReady = true; };
  mapImage.onerror = () => { mapReady = false; };

  const offscreen = document.createElement("canvas");
  offscreen.width = 440; offscreen.height = 440;
  const mapCtx = offscreen.getContext("2d");
  const anchorX = 220, anchorY = 310, viewRange = 1550;

  function rotate(x, y, degrees) {
    const a = degrees * Math.PI / 180, c = Math.cos(a), s = Math.sin(a);
    return { x: x * c - y * s, y: x * s + y * c };
  }
  function worldToLocal(x, y, data) {
    const scale = 440 / viewRange;
    const v = rotate((x - data.x) * scale, -(y - data.y) * scale, -data.rotation);
    return { x: anchorX + v.x, y: anchorY + v.y };
  }
  function drawFallbackGrid() {
    mapCtx.fillStyle = "#0b1c28";
    mapCtx.fillRect(0, 0, 440, 440);
    mapCtx.save();
    mapCtx.translate(anchorX, anchorY);
    mapCtx.rotate(-((latest && latest.rotation) || 0) * Math.PI / 180);
    mapCtx.strokeStyle = "rgba(102,177,199,.22)";
    mapCtx.lineWidth = 5;
    for (let x = -700; x <= 700; x += 150) {
      mapCtx.beginPath(); mapCtx.moveTo(x, -900); mapCtx.lineTo(x, 500); mapCtx.stroke();
    }
    for (let y = -700; y <= 700; y += 150) {
      mapCtx.beginPath(); mapCtx.moveTo(-900, y); mapCtx.lineTo(900, y); mapCtx.stroke();
    }
    mapCtx.strokeStyle = "rgba(180,222,235,.25)";
    mapCtx.lineWidth = 11;
    mapCtx.beginPath(); mapCtx.moveTo(-650, -170);
    mapCtx.bezierCurveTo(-150, -90, 150, 100, 700, 160); mapCtx.stroke();
    mapCtx.restore();
  }
  function drawGeography(data) {
    mapCtx.clearRect(0, 0, 440, 440);
    mapCtx.fillStyle = "#091a26"; mapCtx.fillRect(0, 0, 440, 440);
    if (mapReady && mapImage.naturalWidth > 0) {
      const scale = 440 / viewRange, mapSize = 6000 * scale;
      const mapLeft = anchorX - (data.x + 3000) * scale;
      const mapTop = anchorY - (3000 - data.y) * scale;
      mapCtx.save();
      mapCtx.translate(anchorX, anchorY);
      mapCtx.rotate(-data.rotation * Math.PI / 180);
      mapCtx.translate(-anchorX, -anchorY);
      mapCtx.filter = "grayscale(1) brightness(.58) contrast(1.2)";
      mapCtx.drawImage(mapImage, mapLeft, mapTop, mapSize, mapSize);
      mapCtx.filter = "none";
      mapCtx.fillStyle = "rgba(4,19,30,.34)";
      mapCtx.fillRect(0, 0, 440, 440);
      mapCtx.restore();
    } else drawFallbackGrid();

    const now = performance.now();
    for (const area of (data.areas || [])) {
      const p1 = worldToLocal(area.x, area.y + area.h, data);
      const p2 = worldToLocal(area.x + area.w, area.y, data);
      const alpha = Math.max(.12, Math.min(.42, (area.a || 90) / 255));
      const pulse = area.flash ? (.72 + Math.sin(now / 170) * .28) : 1;
      mapCtx.save(); mapCtx.globalAlpha = pulse;
      mapCtx.fillStyle = "rgba(" + area.r + "," + area.g + "," + area.b + "," + alpha + ")";
      mapCtx.strokeStyle = "rgba(" + area.r + "," + area.g + "," + area.b + ",.78)";
      mapCtx.lineWidth = 2;
      mapCtx.fillRect(p1.x, p1.y, p2.x - p1.x, p2.y - p1.y);
      mapCtx.strokeRect(p1.x, p1.y, p2.x - p1.x, p2.y - p1.y);
      mapCtx.restore();
    }

    for (const blip of (data.blips || [])) {
      const p = worldToLocal(blip.x, blip.y, data);
      const size = blip.icon && blip.icon !== 0 ? 6.5 : Math.max(3, Math.min(6, (blip.size || 2) * 1.8));
      if (p.x < -15 || p.x > 455 || p.y < -15 || p.y > 455) continue;
      mapCtx.save();
      mapCtx.shadowColor = "rgba(" + blip.r + "," + blip.g + "," + blip.b + ",.8)";
      mapCtx.shadowBlur = 7;
      mapCtx.fillStyle = "rgba(" + blip.r + "," + blip.g + "," + blip.b + "," + Math.max(.5, (blip.a || 255) / 255) + ")";
      mapCtx.strokeStyle = "rgba(4,15,24,.9)"; mapCtx.lineWidth = 2;
      mapCtx.beginPath();
      if (blip.icon === 2) {
        mapCtx.moveTo(p.x, p.y - size); mapCtx.lineTo(p.x + size * .72, p.y);
        mapCtx.lineTo(p.x, p.y + size); mapCtx.lineTo(p.x - size * .72, p.y);
      } else mapCtx.arc(p.x, p.y, size, 0, Math.PI * 2);
      mapCtx.closePath(); mapCtx.fill(); mapCtx.stroke(); mapCtx.restore();
    }
  }
  function drawPerspective() {
    ctx.clearRect(0, 0, W, H);
    const topSource = 35, sourceSpan = 360, stripHeight = 3;
    for (let y = 0; y < H; y += stripHeight) {
      const t = y / H, sourceY = topSource + t * sourceSpan;
      const sourceH = sourceSpan / H * stripHeight + 1;
      const destWidth = W * (.66 + .34 * t), destX = (W - destWidth) / 2;
      ctx.drawImage(offscreen, 0, sourceY, 440, sourceH, destX, y, destWidth, stripHeight + 1);
    }
    const shade = ctx.createLinearGradient(0, 0, 0, H);
    shade.addColorStop(0, "rgba(2,10,18,.38)");
    shade.addColorStop(.58, "rgba(3,13,22,.05)");
    shade.addColorStop(1, "rgba(2,10,18,.34)");
    ctx.fillStyle = shade; ctx.fillRect(0, 0, W, H);
    const vignette = ctx.createRadialGradient(W / 2, H * .56, 20, W / 2, H * .56, W * .72);
    vignette.addColorStop(.45, "rgba(0,0,0,0)");
    vignette.addColorStop(1, "rgba(0,5,12,.55)");
    ctx.fillStyle = vignette; ctx.fillRect(0, 0, W, H);
  }
  function render(now) {
    requestAnimationFrame(render);
    if (!latest || now - lastFrame < 28) return;
    lastFrame = now;
    if (!latest.visible) { root.classList.add("is-hidden"); return; }
    root.classList.remove("is-hidden");
    drawGeography(latest); drawPerspective();
    coordNode.textContent = String(Math.round(latest.x)).padStart(4, "0") + " / " +
      String(Math.round(latest.y)).padStart(4, "0");
    zoneNode.textContent = latest.interior > 0 ? "INTERIOR" : "SAN ANDREAS";
  }
  window.setMiniMapData = data => { if (data && typeof data === "object") latest = data; };
  requestAnimationFrame(render);
})();
