.pragma library

function command(url, args) {
    const script = decodeURIComponent(url.toString().replace(/^file:\/\//, ""));
    return "/usr/bin/python3 -B " + [script, ...args].map(value => "'" + value.replace(/'/g, "'\\''") + "'").join(" ");
}

function refreshRules(value) {
    try {
        const rules = JSON.parse(value);
        return rules && typeof rules === "object" ? rules : {};
    } catch (error) {
        return {};
    }
}

function refreshMinutes(value) {
    return Number.isInteger(value) && value !== 0 && Math.abs(value) <= 60 ? value : 5;
}
