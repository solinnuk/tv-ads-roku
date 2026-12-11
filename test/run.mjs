// Runs the BrightScript unit tests in the brs interpreter. A test prints "FAIL ..." on failure.
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const bin = join(root, "node_modules", ".bin", "brs");
const files = [join(root, "components/SolinnAds/SolinnAdsLogic.brs"), join(root, "test/logic.test.brs")];
const r = spawnSync(bin, files, { encoding: "utf8" });
const out = (r.stdout ?? "") + (r.stderr ?? "");
process.stdout.write(out);
const passed = /ALL (\d+) PASSED/.exec(out);
if (r.status !== 0 || /^FAIL /m.test(out) || !passed) {
  console.error("Roku tests failed");
  process.exit(1);
}

// Parse-check the SceneGraph scripts (they need a device to run, but must at least compile).
for (const f of ["SolinnAds.brs", "SolinnAdsTask.brs"]) {
  const p = spawnSync(bin, [join(root, "components/SolinnAds/SolinnAdsLogic.brs"), join(root, "components/SolinnAds", f)], { encoding: "utf8" });
  const o = (p.stdout ?? "") + (p.stderr ?? "");
  if (p.status !== 0 || /\.brs\(\d+/.test(o)) {
    process.stdout.write(o);
    console.error(`${f} doesn't parse`);
    process.exit(1);
  }
}
// The certification harness channel in sample/ must parse too.
for (const f of ["sample/source/main.brs", "sample/components/HarnessScene.brs"]) {
  const p = spawnSync(bin, [join(root, f)], { encoding: "utf8" });
  const o = (p.stdout ?? "") + (p.stderr ?? "");
  if (p.status !== 0 || /\.brs\(\d+/.test(o)) {
    process.stdout.write(o);
    console.error(`${f} doesn't parse`);
    process.exit(1);
  }
}
console.log("SceneGraph scripts parse");
