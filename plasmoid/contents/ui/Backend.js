.pragma library

function command(url, args) {
    const script = decodeURIComponent(url.toString().replace(/^file:\/\//, ""));
    return "/usr/bin/python3 -B " + [script, ...args].map(value => "'" + value.replace(/'/g, "'\\''") + "'").join(" ");
}
