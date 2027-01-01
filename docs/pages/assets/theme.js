// Runs before first paint. Dark is the default, as on the ML Weft site; a saved choice wins.
document.documentElement.classList.add("js");
try { if (localStorage.getItem("weft-theme") === "light") document.documentElement.dataset.theme = "light"; } catch { /* storage blocked */ }
