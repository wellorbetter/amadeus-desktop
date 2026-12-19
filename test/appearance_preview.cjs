// Local, synthetic browser harness for the Amadeus appearance preview.
const path = require("node:path");
const vm = require("node:vm"),
  fs = require("node:fs"),
  assert = require("node:assert/strict");
const html = fs.readFileSync(
  path.resolve(__dirname, "../assets/web/kurisu.html"),
  "utf8",
);
const scripts = Array.from(
  html.matchAll(/<script>([\s\S]*?)<\/script>/g),
  (m) => m[1],
);
for (const drawn of [false, true]) {
  const out = [],
    after = [],
    policies = [],
    runs = [],
    listeners = {};
  class Canvas {
    constructor() {
      this.width = 96;
      this.height = 128;
      this.style = {};
    }
    getContext() {
      return {
        readPixels(x, y, w, h, a, b, buf) {
          if (drawn) buf.fill(255);
        },
      };
    }
    getBoundingClientRect() {
      return {
        x: 0,
        y: 0,
        width: 96,
        height: 128,
        left: 0,
        top: 0,
        bottom: 128,
        right: 96,
      };
    }
    addEventListener() {}
  }
  const c = new Canvas(),
    box = { style: {}, getBoundingClientRect: () => c.getBoundingClientRect() };
  const ctx = {
    URLSearchParams,
    location: new URL("https://preview.local/?model=Mock%20A%23B.model.json"),
    navigator: { userAgent: "test" },
    HTMLCanvasElement: Canvas,
    HTMLMediaElement: class {},
    devicePixelRatio: 1,
    innerWidth: 384,
    innerHeight: 280,
    chrome: { webview: { postMessage: (x) => out.push(x) } },
    addEventListener: (t, f) => (listeners[t] = f),
    document: {
      readyState: "complete",
      head: { appendChild: (o) => policies.push(o.content) },
      createElement: (t) => (t === "canvas" ? new Canvas() : {}),
      getElementById: (t) => box,
      querySelector: () => c,
      addEventListener() {},
    },
    setInterval: (f) => {
      ctx.poll = f;
    },
    clearInterval() {},
    setTimeout: (f, n) => after.push([f, n]),
    clearTimeout() {},
    L2Dwidget: { init: (options) => runs.push(options) },
  };
  ctx.window = ctx;
  vm.createContext(ctx);
  for (const script of scripts) vm.runInContext(script, ctx);
  assert.equal(policies.length, 1);
  assert.match(policies[0], /connect-src https:\/\/model\.local/);
  assert.equal(
    runs[0].model.jsonPath,
    "https://model.local/Mock%20A%23B.model.json",
  );
  ctx.poll();
  for (let [fn, n] of after.slice()) if ([800, 2000, 4000].includes(n)) fn();
  assert.equal(
    out.filter((x) => x === "[pet] preview-ready").length,
    drawn ? 1 : 0,
  );
  assert(!out.some((x) => /^\[pet\] model-fit(?:-shrink)? x=/.test(x)));
  if (drawn) {
    const initial = box.style.transform;
    ctx.innerHeight = 130;
    listeners.resize();
    assert.notEqual(initial, box.style.transform);
  }
  console.log(
    "PASS synthetic renderer",
    drawn ? "measured, resize, ready" : "empty, no ready",
  );
}
