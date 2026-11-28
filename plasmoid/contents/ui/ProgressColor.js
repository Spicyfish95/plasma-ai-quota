.pragma library

function normalize(value) {
    const hex = String(value || "").trim().toLowerCase();
    return /^#[0-9a-f]{6}$/.test(hex) ? hex
        : /^#[0-9a-f]{8}$/.test(hex) ? "#" + hex.slice(3) : "";
}
