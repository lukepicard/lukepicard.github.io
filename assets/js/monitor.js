/* Sceglie il "monitor" del blog: blu, CGA o fosfori verdi.
   Il tema salvato viene applicato prima, da una riga in _includes/head.html:
   qui ci sono il bottoncino e il salvataggio. */
(function () {
  var monitor = [
    { id: "blu", nome: "blu", barra: "#15176A" },
    { id: "cga", nome: "CGA", barra: "#000000" },
    { id: "verde", nome: "verde", barra: "#04140A" }
  ];
  var elenco = document.querySelector(".badges");
  if (!elenco) return;

  var radice = document.documentElement;
  var barra = document.querySelector('meta[name="theme-color"]');
  var attuale = 0;
  function scegli(id) {
    attuale = 0;
    monitor.forEach(function (m, i) {
      if (m.id === id) attuale = i;
    });
  }
  scegli(radice.dataset.monitor);

  var voce = document.createElement("li");
  voce.className = "scelta";
  var bottone = document.createElement("button");
  bottone.type = "button";
  voce.appendChild(bottone);
  elenco.insertBefore(voce, elenco.firstChild);

  function mostra() {
    var m = monitor[attuale];
    if (m.id === "blu") delete radice.dataset.monitor;
    else radice.dataset.monitor = m.id;
    if (barra) barra.content = m.barra;
    bottone.textContent = "Monitor: " + m.nome;
  }

  bottone.addEventListener("click", function () {
    attuale = (attuale + 1) % monitor.length;
    mostra();
    try { localStorage.setItem("monitor", monitor[attuale].id); } catch (e) {}
  });

  /* Con "indietro" il browser può ripescare la pagina com'era: si rilegge la scelta */
  window.addEventListener("pageshow", function (e) {
    if (!e.persisted) return;
    try { scegli(localStorage.getItem("monitor")); } catch (err) { return; }
    mostra();
  });

  mostra();
})();
