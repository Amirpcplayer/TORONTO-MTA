const slotsRoot = document.getElementById("slots");
const actions = document.getElementById("actions");
const primary = document.getElementById("primary");
let inventory = [];
let selected = 0;
let draggedSlot = 0;
let dragStarted = false;
let dragStartX = 0;
let dragStartY = 0;
let dragGhost = null;

function removeDragGhost() {
    if (!dragGhost) return;
    const oldGhost = dragGhost;
    dragGhost = null;
    oldGhost.classList.remove("drag-ghost-visible");
    setTimeout(() => oldGhost.remove(), 140);
}

function moveDragGhost(x, y) {
    if (!dragGhost) return;
    dragGhost.style.left = x + "px";
    dragGhost.style.top = y + "px";
}

function createDragGhost(slot, x, y) {
    const source = document.querySelector(".slot[data-slot='" + slot + "']");
    if (!source) return;
    removeDragGhost();
    dragGhost = document.createElement("div");
    dragGhost.className = "drag-ghost";
    const icon = source.querySelector("img, .item-fallback");
    if (icon) {
        const clone = icon.cloneNode(true);
        clone.classList.add("drag-ghost-icon");
        dragGhost.appendChild(clone);
    }
    const amount = source.querySelector(".amount");
    if (amount) {
        const count = document.createElement("span");
        count.className = "drag-ghost-amount";
        count.textContent = amount.textContent;
        dragGhost.appendChild(count);
    }
    document.body.appendChild(dragGhost);
    moveDragGhost(x, y);
    requestAnimationFrame(() => { if (dragGhost) dragGhost.classList.add("drag-ghost-visible"); });
}

window.inventoryOpenAnimation = function() {
    const panel = document.getElementById("inventory");
    panel.classList.remove("closing", "opening");
    void panel.offsetWidth;
    panel.classList.add("opening");
};

window.inventoryCloseAnimation = function() {
    const panel = document.getElementById("inventory");
    panel.classList.remove("opening");
    panel.classList.add("closing");
};

function imagePath(id) {
    return "http://mta/local/Items/" + id + (id === 39 || id === 42 ? ".PNG" : ".png");
}

function isSellable(id) {
    return id === 11 || id === 4 || (id >= 30 && id <= 36) || (id >= 39 && id <= 49);
}

function notifyMTA(eventName, ...args) {
    if (window.mta && typeof window.mta.triggerEvent === "function") {
        window.mta.triggerEvent(eventName, ...args);
    }
}

// Accept both named Lua fields and numeric Lua/JSON arrays.
// JSON arrays are zero-based in JavaScript: [itemID, amount].
function readItem(raw) {
    if (Array.isArray(raw)) {
        return {
            id: Number(raw[0] ?? raw[1] ?? 0) || 0,
            amount: Number(raw[1] ?? raw[2] ?? 0) || 0
        };
    }

    if (!raw || typeof raw !== "object") {
        return { id: 0, amount: 0 };
    }

    return {
        id: Number(raw.Item ?? raw.item ?? raw.ItemID ?? raw.itemID ?? raw.id ?? raw[1] ?? 0) || 0,
        amount: Number(raw.Amount ?? raw.amount ?? raw.count ?? raw.quantity ?? raw[2] ?? 0) || 0
    };
}

window.setInventory = function(data) {
    console.log("[INV DEBUG] Raw CEF data:", JSON.stringify(data));

    // Also tolerate wrapped payloads in case the server sends { inventory: [...] }.
    let source = data;
    if (source && !Array.isArray(source) && typeof source === "object") {
        source = source.inventory ?? source.slots ?? source.items ?? source;
    }

    if (Array.isArray(source)) {
        inventory = source;
    } else if (source && typeof source === "object") {
        inventory = Object.keys(source)
            .filter(key => /^\\d+$/.test(key))
            .sort((a, b) => Number(a) - Number(b))
            .map(key => source[key]);
    } else {
        inventory = [];
    }

    selected = 0;
    actions.classList.add("hidden");
    slotsRoot.innerHTML = "";

    let occupied = 0;

    for (let i = 1; i <= 30; i++) {
        const raw = inventory[i - 1] ?? inventory[i] ?? {};
        const values = readItem(raw);
        const id = values.id;
        const amount = values.amount;
        const filled = id > 0 && amount > 0;

        console.log("[INV DEBUG] Slot", i, "Raw:", JSON.stringify(raw),
            "ID:", id, "Amount:", amount, "Filled:", filled);

        if (filled) occupied++;

        const cell = document.createElement("button");
        cell.className = "slot" + (filled ? "" : " empty");
        cell.type = "button";
        cell.dataset.slot = String(i);

        if (filled) {
            const img = document.createElement("img");
            img.src = imagePath(id);
            img.alt = "Item " + id;

            img.addEventListener("error", function() {
                img.remove();
                const fallback = document.createElement("span");
                fallback.className = "item-fallback";
                fallback.textContent = String(id);
                cell.appendChild(fallback);
            }, { once: true });

            cell.appendChild(img);

            const count = document.createElement("span");
            count.className = "amount";
            count.textContent = String(amount);
            cell.appendChild(count);

            cell.addEventListener("click", event => { if (dragStarted) { event.preventDefault(); return; } selectSlot(i); });
            // Mouse-based dragging is more reliable in MTA embedded CEF than native HTML5 drop.
            cell.addEventListener("mousedown", event => {
                if (event.button !== 0 || !filled) return;
                draggedSlot = i;
                dragStarted = false;
                dragStartX = event.clientX;
                dragStartY = event.clientY;
                event.preventDefault();
            });
        }

        slotsRoot.appendChild(cell);
    }

    console.log("[INV DEBUG] Final occupied slots:", occupied);
    notifyMTA("inventory:cefDebug", JSON.stringify(data), occupied, JSON.stringify(inventory.slice(0, 6)));
    notifyMTA("inventory:cefRendered", occupied);
};

document.addEventListener("mousemove", event => {
    if (!draggedSlot) return;
    const dx = event.clientX - dragStartX;
    const dy = event.clientY - dragStartY;
    if (!dragStarted && Math.hypot(dx, dy) < 5) return;
    if (!dragStarted) {
        dragStarted = true;
        const sourceCell = document.querySelector(".slot[data-slot='" + draggedSlot + "']");
        if (sourceCell) sourceCell.classList.add("dragging");
        createDragGhost(draggedSlot, event.clientX, event.clientY);
    }
    moveDragGhost(event.clientX, event.clientY);
    const target = document.elementFromPoint(event.clientX, event.clientY);
    const targetCell = target && target.closest ? target.closest(".slot") : null;
    document.querySelectorAll(".slot.drag-target").forEach(el => el.classList.remove("drag-target"));
    if (targetCell && Number(targetCell.dataset.slot) !== draggedSlot) targetCell.classList.add("drag-target");
});
document.addEventListener("mouseup", event => {
    if (!draggedSlot) return;
    const from = draggedSlot;
    const wasDragging = dragStarted;
    const target = document.elementFromPoint(event.clientX, event.clientY);
    const targetCell = target && target.closest ? target.closest(".slot") : null;
    const to = targetCell ? Number(targetCell.dataset.slot) : 0;
    draggedSlot = 0;
    dragStarted = false;
    document.querySelectorAll(".slot").forEach(el => el.classList.remove("dragging", "drag-target"));
    removeDragGhost();
    if (wasDragging && to >= 1 && to <= 30 && from !== to) {
        notifyMTA("inventory:move", from, to);
        selected = 0;
        actions.classList.add("hidden");
        document.querySelectorAll(".slot").forEach(el => el.classList.remove("selected"));
    }
});

function selectSlot(slot) {
    const values = readItem(inventory[slot - 1] ?? inventory[slot] ?? {});
    if (!(values.id > 0 && values.amount > 0)) return;

    selected = slot;
    document.querySelectorAll(".slot").forEach(el => {
        el.classList.toggle("selected", Number(el.dataset.slot) === slot);
    });

    primary.textContent = isSellable(values.id) ? "SELL" : "USE";
    actions.classList.remove("hidden");
}

function sendAction(action) {
    if (!selected) return;
    notifyMTA("inventory:action", action, selected);
    actions.classList.add("hidden");
}

document.getElementById("close").addEventListener("click", () => notifyMTA("inventory:close"));
primary.addEventListener("click", () => sendAction("primary"));
document.getElementById("drop").addEventListener("click", () => sendAction("drop"));
document.getElementById("delete").addEventListener("click", () => sendAction("delete"));
document.addEventListener("keydown", e => {
    if (e.key === "Escape") notifyMTA("inventory:close");
});

notifyMTA("inventory:cefReady");
