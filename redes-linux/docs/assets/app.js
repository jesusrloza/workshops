// Talleres · interactividad: copiar comandos, checklist de pasos, progreso, tema y menú móvil.
(function () {
  "use strict";
  const KEY = (window.LAB_ID || "podman") + "-lab-progress";  // un progreso por taller
  const STEPS = window.LAB_STEPS || {};

  const load = () => { try { return JSON.parse(localStorage.getItem(KEY)) || {}; } catch (e) { return {}; } };
  const save = (s) => { try { localStorage.setItem(KEY, JSON.stringify(s)); } catch (e) { /* sin storage: no pasa nada */ } };
  let state = load();

  // ---- ilustraciones con una animación que termina (p. ej. el molde de la fábrica): empiezan cuando se ven,
  // no al cargar la página, y «Repetir» las vuelve a empezar. Las que se repiten sin fin no cuentan.
  document.querySelectorAll(".diagram-wrap:not(.dg-anim)").forEach((fig) => {
    const svg = fig.querySelector("svg");
    if (!svg || !svg.getAnimations) return;
    const anims = () => svg.getAnimations({ subtree: true }).filter((a) => a.effect.getComputedTiming().iterations !== Infinity);
    if (!anims().length) return;   // sin animación, o con movimiento reducido
    const replay = () => anims().forEach((a) => { a.cancel(); a.play(); });
    anims().forEach((a) => a.pause());
    new IntersectionObserver((es, io) => { if (es[0].isIntersecting) { replay(); io.disconnect(); } }, { threshold: 0.6 }).observe(svg);
    const b = document.createElement("button");
    b.type = "button"; b.className = "dg-btn dg-replay"; b.textContent = "↻ Repetir";
    b.addEventListener("click", replay);
    svg.parentElement.after(b);
  });

  // ---- diagramas paso a paso: los pasos ya funcionan sin JS (radios + :has); esto añade
  // anterior, siguiente y reproducir, y anuncia el paso a los lectores de pantalla
  document.querySelectorAll(".dg-anim").forEach((fig) => {
    const radios = [...fig.querySelectorAll(".dg-steps input")];
    const caps = [...fig.querySelectorAll(".dg-caps li")];
    const live = fig.querySelector(".dg-live"), play = fig.querySelector(".dg-play");
    const cur = () => radios.findIndex((r) => r.checked);
    const go = (i) => { const k = Math.max(0, Math.min(radios.length - 1, i)); radios[k].checked = true; live.textContent = caps[k].textContent; follow(k); };
    // En el móvil el diagrama se desplaza de lado: cada paso deja a la vista lo que cuenta.
    const box = fig.querySelector(".dg-scroll"), pkt = fig.querySelector(".dg-pkt");
    const follow = (k) => {
      const max = box.scrollWidth - box.clientWidth;
      if (max <= 0) return;
      let left = max * k / (radios.length - 1);
      if (pkt) {
        const move = pkt.getAnimations().find((a) => a.transitionProperty === "translate");
        const x = parseFloat(move ? move.effect.getKeyframes().at(-1).translate : getComputedStyle(pkt).translate);
        left = (x + pkt.getBBox().width / 2) * box.scrollWidth / fig.querySelector("svg").viewBox.baseVal.width - box.clientWidth / 2;
      }
      box.scrollTo({ left, behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth" });
    };
    let timer = null;
    const stop = () => { clearInterval(timer); timer = null; play.textContent = "▶ Reproducir"; };
    fig.querySelectorAll(".dg-btn").forEach((b) => { b.hidden = false; });
    radios.forEach((r, k) => r.addEventListener("change", () => { stop(); live.textContent = caps[k].textContent; follow(k); }));
    fig.querySelector(".dg-prev").addEventListener("click", () => { stop(); go(cur() - 1); });
    fig.querySelector(".dg-next").addEventListener("click", () => { stop(); go(cur() + 1); });
    play.addEventListener("click", () => {
      if (timer) return stop();
      if (cur() === radios.length - 1) go(0);
      play.textContent = "⏸ Pausa";
      timer = setInterval(() => (cur() === radios.length - 1 ? stop() : go(cur() + 1)), 2600);
    });
  });

  // ---- copiar: en bloques "terminal" solo copia los comandos (sin prompt ni salida)
  document.querySelectorAll(".code .copy").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const block = btn.closest(".code");
      const cmds = block.querySelectorAll(".cmd .c");
      const text = cmds.length
        ? Array.from(cmds, (c) => c.textContent).join("\n")
        : block.querySelector("pre code").textContent;
      try {
        await navigator.clipboard.writeText(text);
      } catch (e) {
        const ta = document.createElement("textarea");
        ta.value = text; document.body.appendChild(ta); ta.select();
        try { document.execCommand("copy"); } catch (_) { /* nada */ }
        ta.remove();
      }
      const label = btn.querySelector("span") || btn;
      label.textContent = "¡Copiado!"; btn.classList.add("ok");
      setTimeout(() => { label.textContent = "Copiar"; btn.classList.remove("ok"); }, 1400);
    });
  });

  // ---- checklist de pasos
  const countDone = (slug) => Object.keys(state).filter((k) => k.startsWith(slug + ":") && state[k]).length;

  document.querySelectorAll(".step-check").forEach((cb) => {
    cb.checked = !!state[cb.dataset.key];
    cb.addEventListener("change", () => {
      state[cb.dataset.key] = cb.checked;
      if (!cb.checked) delete state[cb.dataset.key];
      save(state); refresh();
    });
  });

  function refresh() {
    let total = 0, done = 0;
    Object.entries(STEPS).forEach(([slug, n]) => {
      if (!n) return;
      const d = Math.min(countDone(slug), n);
      total += n; done += d;
      document.querySelectorAll(`[data-slug="${slug}"]`).forEach((el) => {
        el.classList.toggle("done", d === n);
        el.classList.toggle("partial", d > 0 && d < n);
        const bar = el.querySelector(".bar > span");
        if (bar) bar.style.width = (100 * d / n) + "%";
        const small = el.querySelector("small");
        if (small && el.classList.contains("page-progress")) small.textContent = `${d} de ${n} pasos`;
      });
    });
    const tb = document.getElementById("total-bar");
    if (tb && total) {
      tb.style.width = (100 * done / total) + "%";
      document.getElementById("total-text").textContent = `${done} de ${total} pasos completados`;
    }
  }
  refresh();

  // ---- índice al margen: marca dónde vas y qué pasos ya hiciste
  const rail = document.querySelector(".rail");
  if (rail) {
    const links = [...rail.querySelectorAll("a")];
    const heads = links.map((a) => document.getElementById(decodeURIComponent(a.hash.slice(1))));
    const sync = () => {
      const end = innerHeight + scrollY >= document.documentElement.scrollHeight - 2;
      const k = end ? heads.length - 1 : heads.findLastIndex((h) => h.getBoundingClientRect().top < 140);
      links.forEach((a, i) => { if (i === k) a.setAttribute("aria-current", "true"); else a.removeAttribute("aria-current"); });
      heads.forEach((h, i) => links[i].classList.toggle("done", !!h.querySelector(".step-check")?.checked));
    };
    addEventListener("scroll", sync, { passive: true });
    addEventListener("change", sync);
    sync();
  }

  // ---- glosario: cada término es un botón que abre su definición en un popover.
  // Clic, tap o Enter la fijan (y Esc o clic fuera la cierran: lo hace el navegador);
  // con ratón, además, se abre al pasar por encima y se cierra al salir.
  const canHover = matchMedia("(hover: hover) and (pointer: fine)").matches;
  document.querySelectorAll(".term[popovertarget]").forEach((btn) => {
    const pop = document.getElementById(btn.getAttribute("popovertarget"));
    if (!pop || typeof pop.showPopover !== "function") return;
    let pinned = false, timer;
    const isOpen = () => pop.matches(":popover-open");
    const place = () => {
      const r = btn.getBoundingClientRect(), m = 8;
      const w = pop.offsetWidth || 300, h = pop.offsetHeight || 0;
      const left = Math.min(Math.max(m, r.left + r.width / 2 - w / 2), innerWidth - w - m);
      let top = r.bottom + 6;
      if (h && top + h > innerHeight - m && r.top - h - 6 > m) top = r.top - h - 6;
      pop.style.left = left + "px";
      pop.style.top = top + "px";
    };
    pop.labPlace = place;
    pop.addEventListener("beforetoggle", (e) => { if (e.newState === "open") place(); });
    pop.addEventListener("toggle", (e) => {
      const open = e.newState === "open";
      btn.classList.toggle("open", open);
      if (open) place(); else pinned = false;
    });
    btn.addEventListener("click", (e) => {
      // Abierto por hover: el clic lo fija en vez de cerrarlo.
      if (isOpen() && !pinned) e.preventDefault();
      pinned = true;
    });
    if (canHover) {
      const show = () => { clearTimeout(timer); timer = setTimeout(() => { if (!isOpen()) { pop.showPopover(); place(); } }, 180); };
      const hide = () => { clearTimeout(timer); timer = setTimeout(() => { if (!pinned && isOpen()) pop.hidePopover(); }, 250); };
      btn.addEventListener("mouseenter", show);
      btn.addEventListener("mouseleave", hide);
      pop.addEventListener("mouseenter", () => clearTimeout(timer));
      pop.addEventListener("mouseleave", hide);
    }
  });
  const replace = () => document.querySelectorAll(".gloss:popover-open").forEach((p) => p.labPlace?.());
  if (document.querySelector(".gloss")) {
    addEventListener("scroll", replace, { passive: true });
    addEventListener("resize", replace);
  }

  // ---- anatomía de comandos: resalta a la vez la pieza y su explicación
  document.querySelectorAll(".anatomy").forEach((fig) => {
    const mark = (n, on) => fig.querySelectorAll(`[data-n="${n}"]`).forEach((el) => el.classList.toggle("hl", on));
    fig.querySelectorAll("[data-n]").forEach((el) => {
      el.addEventListener("mouseenter", () => mark(el.dataset.n, true));
      el.addEventListener("mouseleave", () => mark(el.dataset.n, false));
    });
  });

  // ---- tema claro / oscuro
  const root = document.documentElement;
  const themeBtn = document.querySelector(".theme-btn");
  const systemDark = matchMedia("(prefers-color-scheme: dark)");
  const isDark = () => (root.dataset.theme ? root.dataset.theme === "dark" : systemDark.matches);
  // La etiqueta dice lo que hará el botón (el icono también: luna → oscuro, sol → claro)
  const syncTheme = () => {
    const label = isDark() ? "Cambiar a tema claro" : "Cambiar a tema oscuro";
    themeBtn?.setAttribute("aria-label", label);
    themeBtn?.setAttribute("title", label);
  };
  themeBtn?.addEventListener("click", () => {
    root.dataset.theme = isDark() ? "light" : "dark";
    try { localStorage.setItem("lab-theme", root.dataset.theme); } catch (e) { /* nada */ }
    syncTheme();
  });
  systemDark.addEventListener("change", syncTheme);
  syncTheme();

  // ---- menú móvil
  const mb = document.querySelector(".menu-btn");
  mb?.addEventListener("click", () => {
    const open = document.body.classList.toggle("nav-open");
    mb.setAttribute("aria-expanded", String(open));
  });
  document.querySelector(".sidebar")?.addEventListener("click", (e) => {
    if (e.target.closest("a")) document.body.classList.remove("nav-open");
  });
})();
