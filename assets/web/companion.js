// Drive the installed renderer through its existing canvas events. No model assets here.
function bindCompanion(surface, post, quiet, getCanvas, play) {
  let down = null;
  let timer;
  function gaze(x, y) {
    const canvas = getCanvas();
    if (!canvas) return;
    const rect = canvas.getBoundingClientRect();
    canvas.dispatchEvent(new MouseEvent("mousemove", {
      view: window, bubbles: true,
      clientX: rect.left + rect.width * x,
      clientY: rect.top + rect.height * y
    }));
  }

  function react(cue) {
    clearTimeout(timer);
    if (quiet() || !getCanvas()) return false;
    switch (cue) {
      case "listen": gaze(.52, .28); break;
      case "think": gaze(.73, .30); break;
      case "nod": gaze(.5, .76); break;
      case "smile": play.expression(); return true;
      case "greet": play.motion("tap_body"); return true;
      default: return false;
    }
    timer = setTimeout(() => gaze(.5, .45), cue === "nod" ? 230 : 850);
    return true;
  }

  surface.addEventListener("pointerdown", e => {
    if (!e.isTrusted || !e.isPrimary || e.button !== 0) return;
    down = e;
  });
  surface.addEventListener("pointermove", e => {
    if (!down || down.pointerId !== e.pointerId) return;
    if (Math.hypot(e.clientX-down.clientX, e.clientY-down.clientY) > 8) {
      down = null;
      post("drag");
    }
  });
  surface.addEventListener("pointercancel", () => { down = null; });
  surface.addEventListener("contextmenu", e => {
    e.preventDefault();
    down = null;
    post("user-menu " + Math.round(e.clientX) + " " + Math.round(e.clientY));
  });
  surface.addEventListener("pointerup", e => {
    if (!down || e.pointerId !== down.pointerId) return;
    const held = e.timeStamp - down.timeStamp >= 480;
    down = null;
    if (held) {
      react("smile");
    } else {
      react("listen");
      post("user-tap");
    }
  });
  return react;
}
