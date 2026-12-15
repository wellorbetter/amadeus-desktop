// This exercises the same pointer handlers and renderer calls used in the pet window.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const script = fs.readFileSync("assets/web/companion.js", "utf8");
const calls = [], posted = [], events = {};
let quiet = false, finish;
const env = {
  MouseEvent: class { constructor(type, options) { Object.assign(this, options, {type}); } },
  window: {}, setTimeout(fn){ finish = fn; }, clearTimeout(){finish = null;}
};
vm.runInNewContext(script, env);
const canvas = {
  getBoundingClientRect: () => ({left:0, top:0, width:100, height:100}),
  dispatchEvent: event => calls.push([event.type, Math.round(event.clientY)]),
};
const react = env.bindCompanion(
  {addEventListener(type, fn) { events[type] = fn; }},
  msg => posted.push(msg), () => quiet, () => canvas,
  { motion: name => calls.push(name), expression: () => calls.push("expression") }
);
const point = {isTrusted:true, isPrimary:true, pointerId:1, button:0, timeStamp:100, clientX:10, clientY:8};
events.pointerdown(point);
events.pointerup({...point,timeStamp:220});
assert.deepEqual(posted, ["user-tap"]);
assert.deepEqual(calls.pop(), ["mousemove", 28]);
finish();
assert.deepEqual(calls.pop(), ["mousemove", 45]);
events.pointerdown(point);
events.pointerup({...point,timeStamp:800});
assert.equal(calls.pop(), "expression");
events.pointerdown(point);
events.pointermove({...point,clientX:22});
events.pointerup(point);
events.pointerdown({...point,isTrusted:false});
events.pointerup(point);
events.pointerdown(point);
events.contextmenu({...point,preventDefault(){}});
events.pointerup(point);
assert.deepEqual(posted,["user-tap","drag","user-menu 10 8"]);
react("nod"); react("think"); react("greet");
assert.deepEqual(calls, [["mousemove",76],["mousemove",30],"tap_body"]);
quiet = true;
assert.equal(react("smile"),false);
events.pointerdown(point);events.pointerup(point);
assert.equal(posted.at(-1),"user-tap");
assert.equal(calls.length,3);
console.log("PASS gesture routing, gaze reset, manual actions and quiet mode");
