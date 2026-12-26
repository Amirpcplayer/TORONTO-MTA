const slotsRoot = document.getElementById("slots");
const actions = document.getElementById("actions");
const primary = document.getElementById("primary");
let inventory = [];
let selected = 0;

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

window.setInventory = function(data) {
    console.log("[INV DEBUG] Raw CEF data:", JSON.stringify(data));
    inventory = Array.isArray(data)
        ? data
        : (data && typeof data === "object"
            ? Object.keys(data).sort((a, b) => Number(a) - Number(b)).map(key => data[key])
            : []);

    selected = 0;
    actions.classList.add("hidden");
    slotsRoot.innerHTML = "";

    let occupied = 0;

    for (let i = 1; i <= 30; i++) {
        const item = inventory[i - 1] || {};
        const id = Number(item.Item ?? item.item ?? item[1]) || 0;
        const amount = Number(item.Amount ?? item.amount ?? item[2]) || 0;
        const filled = id > 0 && amount > 0;
        console.log("[INV DEBUG] Slot", i, "ID:", id, "Amount:", amount, "Filled:", filled);
        if (filled) occupied++;

        const cell = document.createElement("button");
        cell.className = "slot" + (filled ? "" : " empty");
        cell.type = "button";
        cell.dataset.slot = String(i);

        if (filled) {
            const img = document.createElement("img");
            img.src = imagePath(id);
            img.alt = "Item " + id;

            // Keep the item identifiable even if its image file fails to load.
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
        }

        slotsRoot.appendChild(cell);
    }

    notifyMTA("inventory:cefRendered", occupied);
};

function selectSlot(slot) {
    const item = inventory[slot - 1] || {};
    if (!(Number(item.Item ?? item.item ?? item[1]) > 0 &&
          Number(item.Amount ?? item.amount ?? item[2]) > 0)) return;

    selected = slot;
    document.querySelectorAll(".slot").forEach(el => {
        el.classList.toggle("selected", Number(el.dataset.slot) === slot);
    });

    const itemID = Number(item.Item ?? item.item ?? item[1]) || 0;
    primary.textContent = isSellable(itemID) ? "SELL" : "USE";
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

// Handshake proves that app.js loaded, not just the HTML document.
notifyMTA("inventory:cefReady");
