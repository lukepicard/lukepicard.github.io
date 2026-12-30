/* Schermo dei sensori del monitor LCARS, al posto del computer della home.
   Tre viste in ciclo continuo, disegnate su canvas alla risoluzione dello schermo.
   Easter egg: a ogni clic si passa alla vista successiva, senza indizi, come con il computer.
   Lavora solo quando il monitor è LCARS e lo schermo è visibile. */
(function () {
  var ospite = document.querySelector(".mast .art");
  if (!ospite) return;

  var A = "#FF9900", R = "#FF9966", G = "#FFCC66", T = "#FFCC99", X = "#CC6666",
      L = "#CC99CC", V = "#9999CC", I = "#9999FF", C = "#99CCFF", B = "#3366CC", E = "#664466";
  var GIRO = Math.PI * 2;
  var calma = matchMedia("(prefers-reduced-motion:reduce)");

  /* ---- Struttura ---- */
  var schermo = document.createElement("div");
  schermo.className = "sensori";
  var tela = document.createElement("canvas");
  tela.setAttribute("role", "img");
  schermo.appendChild(tela);
  ospite.after(schermo);
  var c = tela.getContext("2d");

  var viste = [
    { testo: "Mappa stellare che ruota, con una rotta tracciata tra i sistemi", disegna: mappa },
    { testo: "Scansione circolare dei sensori a lungo raggio", disegna: sensori },
    { testo: "Analisi dei segnali: onde, spettro e quattro luci accese", disegna: segnali }
  ];
  var vista = 0, fermo = calma.matches, t = 6, W = 0, H = 0, u = 1;

  tela.addEventListener("click", function () { vista = (vista + 1) % viste.length; aggiorna(); });

  function aggiorna() {
    tela.setAttribute("aria-label", viste[vista].testo);
    ridisegna();
    avvia();
  }

  /* ---- Attrezzi ---- */
  /* Numeri casuali ma sempre uguali: il cielo non cambia a ogni visita */
  function caso(seme) {
    return function () {
      seme = (seme + 0x6D2B79F5) | 0;
      var x = Math.imul(seme ^ (seme >>> 15), 1 | seme);
      x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x;
      return ((x ^ (x >>> 14)) >>> 0) / 4294967296;
    };
  }
  function scrivi(s, x, y, colore, corpo, lato) {
    c.font = "400 " + corpo * u + "px Anton,'Arial Narrow',sans-serif";
    c.textAlign = lato || "left";
    c.fillStyle = colore;
    c.fillText(s, x, y);
  }
  function linea(x1, y1, x2, y2, colore, spessore) {
    c.beginPath(); c.moveTo(x1, y1); c.lineTo(x2, y2);
    c.strokeStyle = colore; c.lineWidth = (spessore || 1) * u; c.stroke();
  }
  function arco(x, y, r, da, a, colore, spessore) {
    c.beginPath(); c.arc(x, y, r, da, a);
    c.strokeStyle = colore; c.lineWidth = (spessore || 1) * u; c.stroke();
  }
  function punto(x, y, r, colore) {
    c.beginPath(); c.arc(x, y, r, 0, GIRO); c.fillStyle = colore; c.fill();
  }
  function due(n) { return (n < 10 ? "0" : "") + n; }

  /* Colonne di cifre che scorrono, una riga alla volta in evidenza */
  function cifre(x, y, righe, colonne, passo, seme) {
    var k = Math.floor(t * 1.5), accesa = k % righe;
    for (var r = 0; r < righe; r++) {
      var dado = caso(seme + r * 97 + Math.floor((k + r * 3) / 11) * 31);
      for (var q = 0; q < colonne; q++) {
        var n = Math.floor(dado() * Math.pow(10, 2 + (q % 3)));
        scrivi(String(n), x + (q + 1) * passo, y + r * 13 * u, r === accesa ? G : [V, R, L][q % 3], 9.5, "right");
      }
    }
  }

  /* ---- 1. Mappa stellare ---- */
  var d = caso(1987), stelle = [], fondo = [], i;
  for (i = 0; i < 2600; i++) {
    var braccio = i % 3, q = Math.pow(d(), .62), ang = braccio * GIRO / 3 + q * 4.1 + (d() - .5) * (1.05 - q * .55);
    stelle.push({ x: Math.cos(ang) * q, z: Math.sin(ang) * q, y: (d() - .5) * .16 * (1.15 - q),
      r: .55 + d() * d() * 1.35, k: [T, C, L, V, "#FFFFFF", R][Math.floor(d() * 6)], a: .5 + d() * .5 });
  }
  for (i = 0; i < 160; i++) fondo.push([d(), d(), .3 + d() * .7, d() * GIRO]);
  var sistemi = [["KATAAN", .62, .3, .3], ["TANAGRA", .86, 1.35, -.2], ["RISA", .55, 2.45, .2], ["VEGA", .8, 3.4, .3],
    ["ROMULUS", .84, 4.45, -.18], ["BETAZED", .66, 5.4, .28]].map(function (s) {
      return { nome: s[0], x: Math.cos(s[2]) * s[1], z: Math.sin(s[2]) * s[1], y: s[3] };
    });

  function mappa() {
    var stretta = W / H < 1.6, cx = stretta ? W * .5 : W * .6, cy = H * .53, raggio = stretta ? W * .43 : Math.min(H * .72, W * .36);
    var giro = t * GIRO / 90, incl = .44 + Math.sin(t * GIRO / 45) * .06, sg = Math.sin(giro), cg = Math.cos(giro);
    function proietta(p) {
      var x = p.x * cg - p.z * sg, z = p.x * sg + p.z * cg, prof = 1 / (1 - z * .2);
      return { x: cx + x * raggio * prof, y: cy + (z * incl - p.y * .62) * raggio * prof, z: z, f: prof };
    }
    fondo.forEach(function (s) {
      c.globalAlpha = s[2] * (.55 + .35 * Math.sin(t * .8 + s[3])); punto(s[0] * W, s[1] * H, .7 * u, C);
    });
    c.globalAlpha = 1;
    /* nebulose */
    [[.45, .9, B, .3], [.5, 3.4, E, .6], [0, 0, R, .26]].forEach(function (n) {
      var p = proietta({ x: Math.cos(n[1]) * n[0], z: Math.sin(n[1]) * n[0], y: 0 }), r = raggio * (n[0] ? .5 : .34);
      c.save(); c.translate(p.x, p.y); c.scale(1, .55);
      var s = c.createRadialGradient(0, 0, 0, 0, 0, r);
      s.addColorStop(0, n[2]); s.addColorStop(1, "transparent");
      c.globalAlpha = n[3]; c.fillStyle = s; c.fillRect(-r, -r, 2 * r, 2 * r); c.restore();
    });
    /* griglia polare */
    c.lineWidth = .7 * u;
    for (var k = 1; k <= 5; k++) {
      c.beginPath();
      for (var g = 0; g <= 120; g++) {
        var p = proietta({ x: Math.cos(g / 120 * GIRO) * k / 5, z: Math.sin(g / 120 * GIRO) * k / 5, y: 0 });
        g ? c.lineTo(p.x, p.y) : c.moveTo(p.x, p.y);
      }
      c.strokeStyle = k === 5 ? A : V; c.globalAlpha = k === 5 ? .9 : .38; c.stroke();
    }
    for (k = 0; k < 24; k++) {
      var e = k / 24 * GIRO, m = k % 6 === 0, p1 = proietta({ x: Math.cos(e) * (m ? 0 : .8), z: Math.sin(e) * (m ? 0 : .8), y: 0 }),
          p2 = proietta({ x: Math.cos(e), z: Math.sin(e), y: 0 });
      c.globalAlpha = m ? .5 : .32; linea(p1.x, p1.y, p2.x, p2.y, V, .7);
      if (m) { var p3 = proietta({ x: Math.cos(e) * 1.07, z: Math.sin(e) * 1.07, y: 0 });
        c.globalAlpha = .95; scrivi(due(k * 15), p3.x, p3.y + 3 * u, A, 9, "center"); }
    }
    stelle.forEach(function (s) {
      var p = proietta(s);
      c.globalAlpha = s.a * (.6 + .4 * (p.z + 1) / 2); c.fillStyle = s.k;
      var r = s.r * p.f * u; c.fillRect(p.x - r / 2, p.y - r / 2, r, r);
    });
    c.globalAlpha = 1;
    /* rotta con la nave in viaggio */
    var posti = sistemi.map(proietta), fase = t / 6 % sistemi.length, da = Math.floor(fase), a = (da + 1) % sistemi.length;
    c.setLineDash([5 * u, 4 * u]); c.lineDashOffset = -t * 9 * u;
    for (k = 0; k < posti.length; k++) {
      var w = posti[(k + 1) % posti.length];
      c.globalAlpha = k === da ? 1 : .42; linea(posti[k].x, posti[k].y, w.x, w.y, k === da ? G : X, k === da ? 1.5 : 1);
    }
    c.setLineDash([]); c.globalAlpha = 1;
    sistemi.forEach(function (s, n) {
      var p = posti[n], b = proietta({ x: s.x, z: s.z, y: 0 }), meta = n === a;
      c.globalAlpha = .75; linea(p.x, p.y, b.x, b.y, C, .8);
      c.beginPath(); c.ellipse(b.x, b.y, 4 * u, 4 * u * incl, 0, 0, GIRO); c.strokeStyle = C; c.stroke();
      c.globalAlpha = .25; punto(p.x, p.y, 6.5 * u, meta ? G : C);
      c.globalAlpha = 1; punto(p.x, p.y, 2.6 * u, meta ? G : "#FFFFFF");
      var lato = p.x < cx - raggio * .25 ? -1 : 1;
      scrivi(s.nome, p.x + lato * (meta ? 19 : 10) * u, p.y + (meta ? 4 : -4) * u, meta ? G : T, 11, lato < 0 ? "right" : "left");
      if (meta) {
        var l = (12 + 2 * Math.sin(t * 3)) * u, z = 5 * u;
        [[-1, -1], [1, -1], [1, 1], [-1, 1]].forEach(function (o) {
          c.beginPath(); c.moveTo(p.x + o[0] * l, p.y + o[1] * (l - z)); c.lineTo(p.x + o[0] * l, p.y + o[1] * l);
          c.lineTo(p.x + o[0] * (l - z), p.y + o[1] * l); c.strokeStyle = A; c.lineWidth = 1.6 * u; c.stroke();
        });
      }
    });
    var f = fase - da; f = f * f * (3 - 2 * f);
    var nx = posti[da].x + (posti[a].x - posti[da].x) * f, ny = posti[da].y + (posti[a].y - posti[da].y) * f;
    c.globalAlpha = .3; punto(nx, ny, 7 * u, A); c.globalAlpha = 1; punto(nx, ny, 3 * u, A);
    /* dati */
    var sm = sistemi[a], gradi = Math.round((Math.atan2(sm.z, sm.x) + GIRO) % GIRO / GIRO * 360);
    scrivi("CARTOGRAFIA STELLARE", 0, 13 * u, A, 14);
    scrivi("ROTTA " + gradi + " PUNTO " + due(Math.round(sm.y * 100 + 30)), 0, H - 20 * u, T, 11);
    scrivi("DESTINAZIONE " + sm.nome, 0, H - 5 * u, G, 11);
    scrivi("ARRIVO " + ((1 - (fase - da)) * 47).toFixed(1), W, H - 5 * u, C, 11, "right");
    if (!stretta) cifre(0, 36 * u, 9, 3, 30 * u, 47);
  }

  /* ---- 2. Sensori a lungo raggio ---- */
  var echi = [], z = caso(47);
  for (i = 0; i < 26; i++) echi.push({ a: z() * GIRO, r: .16 + z() * .76, g: 1.3 + z() * 2.6, k: [C, G, R, L][i % 4] });

  function sensori() {
    var stretta = W / H < 1.6, r = Math.min(H * .455, W * .44), cx = stretta ? W / 2 : W * .5, cy = H * .5, s = t * GIRO / 8 % GIRO, k, a;
    /* fascio */
    if (c.createConicGradient) {
      var f = c.createConicGradient(s - 1.5, cx, cy);
      f.addColorStop(0, "rgba(153,204,255,0)"); f.addColorStop(1.5 / GIRO, "rgba(153,204,255,.42)"); f.addColorStop(1.501 / GIRO, "rgba(153,204,255,0)");
      c.beginPath(); c.arc(cx, cy, r * .93, 0, GIRO); c.fillStyle = f; c.fill();
    }
    for (k = 1; k <= 4; k++) { c.globalAlpha = k === 4 ? 1 : .55; arco(cx, cy, r * .93 * k / 4, 0, GIRO, k === 4 ? V : B, k === 4 ? 1.4 : 1); }
    c.globalAlpha = .5; linea(cx - r * .93, cy, cx + r * .93, cy, V, .8); linea(cx, cy - r * .93, cx, cy + r * .93, V, .8);
    c.globalAlpha = 1;
    for (k = 0; k < 180; k++) {
      a = k / 180 * GIRO; var lungo = k % 15 === 0, m = k % 5 === 0, r1 = r * (lungo ? .88 : m ? .905 : .918);
      linea(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1, cx + Math.cos(a) * r * .93, cy + Math.sin(a) * r * .93, lungo ? A : V, lungo ? 1.4 : .7);
    }
    /* diaframma: settori che ruotano in versi opposti */
    for (k = 0; k < 5; k++) arco(cx, cy, r * .985, k * GIRO / 5 + t * .12, k * GIRO / 5 + t * .12 + [1, .7, .35, 1.05, .5][k], [A, L, X, R, V][k], 5);
    for (k = 0; k < 8; k++) arco(cx, cy, r * .3, k * GIRO / 8 - t * .3, k * GIRO / 8 - t * .3 + .5, k % 2 ? R : L, 2.4);
    for (k = 0; k < 3; k++) arco(cx, cy, r * .52, k * GIRO / 3 + t * .2, k * GIRO / 3 + t * .2 + .9, C, 1.6);
    linea(cx, cy, cx + Math.cos(s) * r * .93, cy + Math.sin(s) * r * .93, C, 1.6);
    var ultimo = null, minimo = 9;
    echi.forEach(function (e, n) {
      var passato = (s - e.a + GIRO) % GIRO, forza = Math.pow(1 - passato / GIRO, 2.2);
      var x = cx + Math.cos(e.a) * e.r * r * .88, y = cy + Math.sin(e.a) * e.r * r * .88;
      c.globalAlpha = forza * .3; punto(x, y, e.g * 3.2 * u, e.k);
      c.globalAlpha = .12 + forza * .88; punto(x, y, e.g * u, e.k); c.globalAlpha = 1;
      if (passato < minimo) { minimo = passato; ultimo = { x: x, y: y, n: n, e: e }; }
    });
    arco(ultimo.x, ultimo.y, (7 + minimo * 16) * u, 0, GIRO, G, 1.3);
    scrivi("SENSORI", 0, 13 * u, A, 14); scrivi("LUNGO RAGGIO", 0, 28 * u, L, 11);
    scrivi("SETTORE " + due(1 + Math.floor(s / GIRO * 24)), W, 13 * u, C, 14, "right");
    scrivi("ECO " + due(ultimo.n + 1), 0, H - 20 * u, G, 11);
    scrivi("DIST " + (ultimo.e.r * 47).toFixed(2), 0, H - 5 * u, T, 11);
    scrivi(Math.round(s / GIRO * 360) + " GRADI", W, H - 5 * u, T, 11, "right");
    if (!stretta) {
      cifre(0, 52 * u, 10, 3, 30 * u, 12);
      for (k = 0; k < 14; k++) {
        var v = .5 + .5 * Math.sin(t * (.5 + k * .07) + k * 1.7), y0 = 30 * u + k * 13 * u, lw = 92 * u;
        c.fillStyle = "#332233"; c.fillRect(W - lw, y0, lw, 7 * u);
        c.fillStyle = [V, R, L, A][k % 4]; c.fillRect(W - lw * v, y0, lw * v, 7 * u);
      }
    }
  }

  /* ---- 3. Segnali ---- */
  function segnali() {
    var y0 = 26 * u, hO = H * .43, sinistra = 0, destra = W, k, x;
    c.lineWidth = .7 * u;
    for (k = 0; k <= 24; k++) { c.globalAlpha = k % 6 ? .3 : .75; linea(W * k / 24, y0, W * k / 24, y0 + hO, k % 6 ? E : V, .7); }
    for (k = 0; k <= 6; k++) { c.globalAlpha = k === 3 ? .8 : .35; linea(0, y0 + hO * k / 6, W, y0 + hO * k / 6, k === 3 ? V : E, .7); }
    c.globalAlpha = 1;
    [[B, .36, 3, .9, 2.4], [L, .3, 5, -1.3, 1.4], [C, .42, 8, 1.7, 1.6], [A, .47, 13, -2.2, 1.7]].forEach(function (o, n) {
      c.beginPath();
      for (x = 0; x <= W; x += Math.max(1, u)) {
        var p = x / W, inv = Math.pow(Math.sin(p * Math.PI), 1.4) * (.6 + .4 * Math.sin(p * 7 + t * .7 + n * 2));
        var y = y0 + hO / 2 + Math.sin(p * GIRO * o[2] + t * o[3]) * inv * hO * o[1];
        x ? c.lineTo(x, y) : c.moveTo(x, y);
      }
      c.strokeStyle = o[0]; c.lineWidth = o[4] * u; c.lineJoin = "round"; c.stroke();
    });
    var scan = W * (t / 7 % 1); c.fillStyle = "rgba(255,204,102,.16)"; c.fillRect(scan - 16 * u, y0, 16 * u, hO); linea(scan, y0, scan, y0 + hO, G, 1.4);
    /* spettro */
    var base = H - 18 * u, alto = base - (y0 + hO + 14 * u), lato = Math.min(alto, W * .22), fino = W - lato - 16 * u, n = 48, passo = fino / n;
    for (k = 0; k < n; k++) {
      var v = Math.pow(.5 + .5 * Math.sin(k * .43 + t * .9) * Math.cos(k * .17 - t * .6), 1.5) * .8 + .1 * Math.abs(Math.sin(t * 2.3 + k * 2.1)) + .06;
      var pezzi = Math.max(1, Math.round(v * alto / (5 * u)));
      for (x = 0; x < pezzi; x++) { var q = x * 5 * u / alto; c.fillStyle = q > .72 ? X : q > .45 ? A : V; c.fillRect(k * passo, base - (x + 1) * 5 * u, passo - 2 * u, 3.6 * u); }
    }
    /* figura di Lissajous */
    var cx = W - lato / 2, cy = base - alto / 2, r = lato * .44;
    arco(cx, cy, r * 1.1, 0, GIRO, V, 1); c.globalAlpha = .4; linea(cx - r * 1.1, cy, cx + r * 1.1, cy, V, .7); linea(cx, cy - r * 1.1, cx, cy + r * 1.1, V, .7); c.globalAlpha = 1;
    c.beginPath();
    for (k = 0; k <= 260; k++) { var a = k / 260 * GIRO, px = cx + Math.sin(a * 3 + t * .5) * r * .78, py = cy + Math.sin(a * 4) * r * .78; k ? c.lineTo(px, py) : c.moveTo(px, py); }
    c.strokeStyle = G; c.lineWidth = 1.5 * u; c.stroke();
    scrivi("ANALISI SEGNALI", 0, 13 * u, A, 14);
    /* Ci sono quattro luci */
    for (k = 0; k < 4; k++) {
      x = W - (4 - k) * 21 * u + 12 * u;
      var luce = c.createRadialGradient(x, 9 * u, 0, x, 9 * u, 12 * u); luce.addColorStop(0, "#FFFFFF"); luce.addColorStop(.42, T); luce.addColorStop(.5, "rgba(255,204,153,.4)"); luce.addColorStop(1, "rgba(255,204,153,0)");
      c.fillStyle = luce; c.fillRect(x - 12 * u, 0, 24 * u, 22 * u);
    }
    scrivi("LUCI 4", W - 92 * u, 13 * u, T, 11, "right");
    scrivi("FREQ " + (47 + Math.sin(t * .4) * 3).toFixed(3), 0, H - 3 * u, C, 11);
    scrivi("FASE " + Math.round(t * 28.6 % 360), W, H - 3 * u, T, 11, "right");
  }

  /* ---- Ciclo ---- */
  var visibile = true, richiesta = 0, prima = 0;
  function attivo() { return document.documentElement.dataset.monitor === "lcars"; }
  function misura() {
    var q = tela.getBoundingClientRect(), dpr = Math.min(window.devicePixelRatio || 1, 3);
    if (!q.width) return false;
    var w = Math.round(q.width * dpr), h = Math.round(q.height * dpr);
    if (tela.width !== w || tela.height !== h) { tela.width = w; tela.height = h; }
    W = w; H = h; u = dpr * Math.min(q.width / 480, q.width < 420 ? 1 : 1.2);
    if (q.width < 420) u = dpr * Math.max(.92, q.width / 370);
    return true;
  }
  function ridisegna() {
    if (!attivo() || !misura()) return;
    c.setTransform(1, 0, 0, 1, 0, 0); c.globalAlpha = 1; c.fillStyle = "#000"; c.fillRect(0, 0, W, H);
    viste[vista].disegna();
    c.globalAlpha = 1;
  }
  function passo(ora) {
    richiesta = 0;
    if (!attivo() || fermo || !visibile) { prima = 0; return; }
    richiesta = requestAnimationFrame(passo);
    if (prima && ora - prima < 30) return;
    if (prima) t += Math.min(ora - prima, 100) / 1000;
    prima = ora;
    ridisegna();
  }
  function avvia() { if (!richiesta && !fermo && visibile && attivo()) { prima = 0; richiesta = requestAnimationFrame(passo); } }

  document.addEventListener("monitor", function () { ridisegna(); avvia(); });
  new ResizeObserver(ridisegna).observe(tela);
  new IntersectionObserver(function (v) { visibile = v[v.length - 1].isIntersecting; avvia(); }).observe(tela);
  calma.addEventListener("change", function () { fermo = calma.matches; aggiorna(); });
  if (document.fonts) document.fonts.load("400 12px Anton").then(ridisegna, function () {});
  /* per le prove: imposta l'istante da mostrare */
  schermo.mostra = function (v, istante) { vista = v; t = istante; fermo = true; aggiorna(); };
  aggiorna();
})();
