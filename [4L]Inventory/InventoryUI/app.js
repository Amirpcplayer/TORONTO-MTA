const slotsRoot = document.getElementById("slots");
const actions = document.getElementById("actions");
const primary = document.getElementById("primary");
let inventory = [];
let selected = 0;
let draggedSlot = 0;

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
            cell.draggable = true;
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

            cell.addEventListener("click", () => selectSlot(i));
            cell.addEventListener("dragstart", event => {
                if (!filled) { event.preventDefault(); return; }
                draggedSlot = i;
                event.dataTransfer.effectAllowed = "move";
                event.dataTransfer.setData("text/plain", String(i));
                cell.classList.add("dragging");
            });
        }

        cell.addEventListener("dragover", event => {
            if (draggedSlot && draggedSlot !== i) {
                event.preventDefault();
                event.dataTransfer.dropEffect = "move";
                cell.classList.add("drag-target");
            }
        });
        cell.addEventListener("dragleave", () => cell.classList.remove("drag-target"));
        cell.addEventListener("drop", event => {
            event.preventDefault();
            cell.classList.remove("drag-target");
            const from = draggedSlot || Number(event.dataTransfer.getData("text/plain"));
            if (from && from !== i) {
                notifyMTA("inventory:move", from, i);
                selected = 0;
                actions.classList.add("hidden");
                document.querySelectorAll(".slot").forEach(el => el.classList.remove("selected"));
            }
            draggedSlot = 0;
        });
        cell.addEventListener("dragend", () => {
            draggedSlot = 0;
            document.querySelectorAll(".slot").forEach(el => {
                el.classList.remove("dragging", "drag-target");
            });
        });

        slotsRoot.appendChild(cell);
    }

    console.log("[INV DEBUG] Final occupied slots:", occupied);
    notifyMTA("inventory:cefDebug", JSON.stringify(data), occupied, JSON.stringify(inventory.slice(0, 6)));
    notifyMTA("inventory:cefRendered", occupied);
};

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
