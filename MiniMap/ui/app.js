(() => {
  "use strict";
  const root = document.getElementById("minimap");
  const canvas = document.getElementById("map");
  const ctx = canvas.getContext("2d", { alpha: false, desynchronized: true });
  const zoneNode = document.getElementById("zone");
  const coordNode = document.getElementById("coord");
  const W = canvas.width, H = canvas.height;
  const anchorX = W * 0.5, anchorY = H * 0.76;
  const viewRange = 650;
  const mapImage = new Image();
  let mapReady = false, latest = null;
  let lastDimension = null, lastInterior = null;

  function rotate(x, y, degrees) {
    const a = degrees * Math.PI / 180, c = Math.cos(a), s = Math.sin(a);
    return { x: x * c - y * s, y: x * s + y * c };
  }
  function worldToCanvas(x, y, data) {
    const scale = W / viewRange;
    const p = rotate((x - data.x) * scale, -(y - data.y) * scale, data.rotation);
    return { x: anchorX + p.x, y: anchorY + p.y };
  }
  function drawMap(data) {
    ctx.fillStyle = "#091a26";
    ctx.fillRect(0, 0, W, H);

    if (mapReady && data.interior === 0) {
      const imageSize = mapImage.naturalWidth;
      const sourceSize = Math.max(1, imageSize * viewRange / 6000);
      const sourceX = (data.x + 3000) / 6000 * imageSize - sourceSize / 2;
      const sourceY = (3000 - data.y) / 6000 * imageSize - sourceSize / 2;
      ctx.save();
      ctx.translate(anchorX, anchorY);
      ctx.rotate(data.rotation * Math.PI / 180);
      ctx.filter = "grayscale(1) brightness(.62) contrast(1.12)";
      ctx.drawImage(mapImage,
        Math.max(0, Math.min(imageSize - sourceSize, sourceX)),
        Math.max(0, Math.min(imageSize - sourceSize, sourceY)),
        Math.min(sourceSize, imageSize),
        Math.min(sourceSize, imageSize),
        -W / 2, -H / 2, W, W);
      ctx.filter = "none";
      ctx.fillStyle = "rgba(4,19,30,.25)";
      ctx.fillRect(-W / 2, -H / 2, W, W);
      ctx.restore();
    } else {
      ctx.strokeStyle = "rgba(102,177,199,.2)";
      ctx.lineWidth = 2;
      for (let x = -W; x < W * 2; x += 55) {
        ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, H); ctx.stroke();
      }
      for (let y = 0; y < H; y += 42) {
        ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(W, y); ctx.stroke();
      }
    }

    for (const area of (data.areas || [])) {
      const p1 = worldToCanvas(area.x, area.y + area.h, data);
      const p2 = worldToCanvas(area.x + area.w, area.y, data);
      ctx.fillStyle = "rgba(" + area.r + "," + area.g + "," + area.b + ",.18)";
      ctx.fillRect(p1.x, p1.y, p2.x - p1.x, p2.y - p1.y);
      ctx.strokeStyle = "rgba(" + area.r + "," + area.g + "," + area.b + ",.65)";
      ctx.lineWidth = 1;
      ctx.strokeRect(p1.x, p1.y, p2.x - p1.x, p2.y - p1.y);
    }

    for (const blip of (data.blips || [])) {
      const p = worldToCanvas(blip.x, blip.y, data);
      if (p.x < -10 || p.x > W + 10 || p.y < -10 || p.y > H + 10) continue;
      const size = blip.icon && blip.icon !== 0 ? 5 : 3.5;
      ctx.fillStyle = "rgba(" + blip.r + "," + blip.g + "," + blip.b + "," + Math.max(.5, (blip.a || 255) / 255) + ")";
      ctx.beginPath(); ctx.arc(p.x, p.y, size, 0, Math.PI * 2); ctx.fill();
      ctx.strokeStyle = "rgba(4,15,24,.85)"; ctx.lineWidth = 1; ctx.stroke();
    }

    const shade = ctx.createLinearGradient(0, 0, 0, H);
    shade.addColorStop(0, "rgba(2,10,18,.24)");
    shade.addColorStop(1, "rgba(2,10,18,.12)");
    ctx.fillStyle = shade; ctx.fillRect(0, 0, W, H);
  }

  function render(data) {
    if (!data || typeof data !== "object") return;
    latest = data;
    if (!data.visible) {
      root.classList.add("is-hidden");
      return;
    }
    root.classList.remove("is-hidden");
    drawMap(data);
    coordNode.textContent = Math.round(data.x) + " / " + Math.round(data.y);
    zoneNode.textContent = data.interior > 0 ? "INTERIOR" : "SAN ANDREAS";
  }

  mapImage.onload = () => { mapReady = true; if (latest) render(latest); };
  mapImage.onerror = () => { mapReady = false; };
  mapImage.src = "http://mta/local/map.png";
  window.setMiniMapData = render;
})();