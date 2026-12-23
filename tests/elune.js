// Runs a Lua test script under Elune: Lua 5.1 with WoW-style taint (https://github.com/meorawr/elune, MIT).
// The pinned release is downloaded once per user (checksum verified) into ~/.cache/elune. ELUNE_BIN=<path to the lua
// binary> uses another build instead.
//
//   require("./elune").run({ script: "test.lua", globals: { FILES: [{ name, src }] }, args: [] });
//
// `globals` are set before the script runs (strings, numbers, booleans, arrays, plain objects); `args` reach it as `...`.
// The script's failure ends the process with exit code 1. In Lua, the global `Elune` holds the taint helpers below.
const { spawnSync, execFileSync } = require("child_process");
const crypto = require("crypto"), fs = require("fs"), os = require("os"), path = require("path");

const VERSION = "4.0";
const BUILDS = {
  "win32-x64": ["windows-amd64.zip", "7a293ff5124c398c8516b05f7deae552223b48415fcb27ee756661554e2d6646"],
  "linux-x64": ["linux-x86_64.tar.xz", "223aea3eb6f8cbbf7b8849d4375dc450fd80a81971c67ca0e52ce0422ae4cb40"],
  "darwin-arm64": ["darwin-arm64.tar.xz", "9fec326f18d261d2efe34f27f07d37f2ecdbbc5f31920ad59922f4ebc8732b48"],
};

const HELPERS = `
Elune = {}
-- Compiles src as the addon's code: whatever it writes, and whoever reads that, is tainted by the addon's name.
function Elune.addon(addon, src, name)
  local chunk, err = securecallfunction(function()
    debug.setstacktaint(addon)
    return loadstring(src, name or ("@" .. addon))
  end)
  if not chunk then error(err, 2) end
  return chunk
end
-- Calls fn without its taint reaching the caller, as the game does when it calls an addon.
Elune.call = securecallfunction
-- Name of the addon that tainted t[key], or nil when it is secure.
function Elune.taint(t, key)
  local _, by = issecurevariable(t, key)
  return by
end
-- Makes fn a stand-in for an engine function: what it returns carries no taint, even if an addon stored it.
function Elune.engine(fn)
  local function clean(...)
    debug.setstacktaint(nil)
    local out = {}
    for i = 1, select("#", ...) do out[i] = debug.setvaluetaint((select(i, ...)), nil) end
    return unpack(out, 1, select("#", ...))
  end
  return function(...) return clean(securecallfunction(fn, ...)) end
end
`;

function sleep(ms) { Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms); }

function install() {
  if (process.env.ELUNE_BIN) return process.env.ELUNE_BIN;
  const key = process.platform + "-" + process.arch, build = BUILDS[key];
  if (!build) throw new Error("Elune has no " + key + " build; set ELUNE_BIN to a lua binary built from its source");
  const [asset, sha256] = build;
  const base = path.join(os.homedir(), ".cache", "elune"), dir = path.join(base, VERSION);
  const name = "elune-" + VERSION + "-" + asset.replace(/\.(zip|tar\.xz)$/, "");
  const bin = path.join(dir, name, "bin", process.platform === "win32" ? "lua.exe" : "lua5.1");
  if (fs.existsSync(bin)) return bin;

  fs.mkdirSync(base, { recursive: true });
  const tmp = fs.mkdtempSync(path.join(base, "tmp-"));
  try {
    const file = "elune-" + VERSION + "-" + asset;
    console.log("downloading " + file);
    execFileSync("curl", ["-fsSL", "--retry", "3", "-o", file,
      "https://github.com/meorawr/elune/releases/download/v" + VERSION + "/" + file], { cwd: tmp, stdio: "inherit" });
    const got = crypto.createHash("sha256").update(fs.readFileSync(path.join(tmp, file))).digest("hex");
    if (got !== sha256) throw new Error("checksum mismatch for " + file + ": " + got);
    // Windows' own tar reads zip files; the one Git Bash puts first does not.
    const tar = process.platform === "win32" ? path.join(process.env.SystemRoot, "System32", "tar.exe") : "tar";
    execFileSync(tar, ["-xf", file], { cwd: tmp, stdio: "inherit" });
    fs.unlinkSync(path.join(tmp, file));
    for (let tries = 0; !fs.existsSync(bin); tries++) {
      try { fs.renameSync(tmp, dir); }               // several test runs may install at once: the first one wins
      catch (e) { if (fs.existsSync(bin)) break; if (tries === 20) throw e; sleep(100); }
    }
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
  return bin;
}

function quote(s) {
  return '"' + Buffer.from(s, "utf8").toString("latin1").replace(/[\\"\x00-\x1f\x7f-\xff]/g,
    (c) => "\\" + String(c.charCodeAt(0)).padStart(3, "0")) + '"';
}

function literal(v) {
  if (typeof v === "string") return quote(v);
  if (typeof v === "number" || typeof v === "boolean") return String(v);
  if (v === null || v === undefined) return "nil";
  if (Array.isArray(v)) return "{" + v.map(literal).join(",") + "}";
  return "{" + Object.entries(v).map(([k, x]) => "[" + quote(k) + "]=" + literal(x)).join(",") + "}";
}

function run({ script, globals = {}, args = [], cwd }) {
  const bin = install();
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "elune-"));
  let result;
  try {
    const main = path.join(tmp, "main.lua");
    fs.writeFileSync(main, HELPERS
      + Object.entries(globals).map(([k, v]) => "_G[" + quote(k) + "] = " + literal(v) + "\n").join("")
      + "assert(loadfile(" + quote(path.resolve(script)) + "))(...)\n");
    result = spawnSync(bin, [main, ...args.map(String)], { cwd, stdio: "inherit" });
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(1);
}

module.exports = { VERSION, install, run };
