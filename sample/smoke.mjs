// Runs the scriptable Roku certification checks against a real Roku on the LAN, with the sandbox key.
// It drives the harness over ECP (port 8060) and reads "HARNESS " lines from the debug console (port 8085).
// Usage: node sample/build.mjs && ROKU=... ROKU_DEV_PASSWORD=... sample/sideload.sh && ROKU=... node sample/smoke.mjs
import { connect } from "node:net";

const ROKU = process.env.ROKU;
if (!ROKU) {
  console.error("Set ROKU to the device IP.");
  process.exit(1);
}
const ecp = (path) => fetch(`http://${ROKU}:8060${path}`, { method: "POST" });
const key = (k) => ecp(`/keypress/${k}`);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Debug console: everything the channel prints, kept as lines.
const lines = [];
let partial = "";
const sock = connect(8085, ROKU);
sock.setEncoding("utf8");
sock.on("data", (d) => {
  const parts = (partial + d).split(/\r?\n/);
  partial = parts.pop();
  lines.push(...parts);
});
const crash = /BRIGHTSCRIPT: ERROR|Syntax Error|Runtime Error|STOP \(runtime error|Backtrace:/;
const mark = () => lines.length;
async function waitFor(re, ms, from) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    for (let i = from; i < lines.length; i++) {
      if (crash.test(lines[i])) throw new Error(`BrightScript error: ${lines.slice(i, i + 8).join("\n")}`);
      const m = re.exec(lines[i]);
      if (m) return m;
    }
    await sleep(50);
  }
  return null;
}
const focusNow = () => {
  for (let i = lines.length - 1; i >= 0; i--) {
    const m = /HARNESS focus=(\S+)/.exec(lines[i]);
    if (m) return m[1];
  }
  return "";
};

const results = [];
const check = (name, ok, detail = "") => {
  results.push({ name, ok });
  console.log(`${ok ? "PASS" : "FAIL"}  ${name}${detail ? `  (${detail})` : ""}`);
};

async function moment(name) {
  const from = mark();
  await ecp(`/input?moment=${name}`);
  const m = await waitFor(/HARNESS result=(true|false) moment=(\S+) ms=(\d+)/, 4000, from);
  return m ? { shown: m[1] === "true", ms: Number(m[3]) } : null;
}

try {
  await sleep(500);
  const from = mark();
  await key("Home");
  await sleep(1500);
  await ecp("/launch/dev");
  check("Side-loaded channel starts with no BrightScript errors", !!(await waitFor(/HARNESS ready/, 15000, from)));
  await sleep(1000);
  await ecp("/input?sandbox=on&kids=false&tier=free");

  // Corner and bottom: shown, never take focus. Options hides them (the app's hideAd).
  for (const [m, surface] of [["launch", "corner"], ["menu", "bottom"], ["rotate", "corner"], ["idle", "corner, never a screensaver on Roku"]]) {
    const r = await moment(m);
    check(`${m} shows a sandbox advert (${surface})`, !!r?.shown, r ? `${r.ms} ms` : "no result");
    await sleep(1000);
    check(`${m}: advert doesn't take focus`, focusNow() === "menu", `focus=${focusNow()}`);
    await key("Info");
    await sleep(600);
  }

  // Pause panel and overlay: take focus, Back does nothing before the 5 s sandbox skip time, then dismisses
  // and gives focus back to the menu.
  for (const m of ["pause", "game_over"]) {
    const r = await moment(m);
    check(`${m} shows a sandbox advert`, !!r?.shown, r ? `${r.ms} ms` : "no result");
    await sleep(800);
    check(`${m}: advert takes focus`, focusNow() === "ads", `focus=${focusNow()}`);
    const early = mark();
    await key("Back");
    await sleep(800);
    const leaked = lines.slice(early).some((l) => l.includes("HARNESS back=channel"));
    check(`${m}: Back before the skip time does nothing`, focusNow() === "ads" && !leaked, `focus=${focusNow()}${leaked ? ", Back reached the channel" : ""}`);
    await sleep(4500);
    await key("Back");
    await sleep(800);
    check(`${m}: Back after the skip time dismisses and returns focus`, focusNow() === "menu", `focus=${focusNow()}`);
  }

  // OK on the QR advert enlarges the code; Back shrinks it, Back again dismisses.
  {
    const r = await moment("level_complete");
    check("level_complete shows a sandbox advert", !!r?.shown);
    await sleep(5500);
    await key("Select");
    await sleep(800);
    await key("Back");
    await sleep(600);
    check("Back on the enlarged QR returns to the advert, not the channel", focusNow() === "ads", `focus=${focusNow()}`);
    await key("Back");
    await sleep(800);
    check("Second Back dismisses", focusNow() === "menu", `focus=${focusNow()}`);
  }

  {
    const r = await moment("gameplay");
    check("gameplay (off by default) shows nothing", r && !r.shown);
  }
} catch (e) {
  check("No BrightScript errors", false, e.message);
} finally {
  sock.destroy();
}
const failed = results.filter((r) => !r.ok).length;
console.log(`\n${results.length - failed}/${results.length} passed`);
console.log("Still manual: no-network timing, title-safe on the TV, phone QR scan, RIDA/lat=1 (proxy), live-key checks.");
process.exit(failed ? 1 : 0);
