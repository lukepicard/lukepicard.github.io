/* Sceglie il "monitor" del blog: blu, CGA, fosfori verdi, Amiga o LCARS.
   Il tema salvato viene applicato prima, da una riga in _includes/head.html:
   qui ci sono il bottoncino e il salvataggio. */
(function () {
  var monitor = [
    { id: "blu", nome: "blu", barra: "#15176A" },
    { id: "cga", nome: "CGA", barra: "#000000" },
    { id: "verde", nome: "verde", barra: "#04140A" },
    { id: "amiga", nome: "Amiga", barra: "#000033" },
    { id: "lcars", nome: "LCARS", barra: "#000000" }
  ];
  var elenco = document.querySelector(".badges");
  if (!elenco) return;

  var radice = document.documentElement;
  var indirizzo = document.currentScript.src;
  var caricato = false;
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
    /* Lo schermo dei sensori si scarica solo se serve: monitor LCARS, in home */
    if (m.id === "lcars" && !caricato && document.querySelector(".mast .art")) {
      caricato = true;
      var script = document.createElement("script");
      script.src = indirizzo.replace("monitor.js", "lcars.js");
      document.head.appendChild(script);
    }
    document.dispatchEvent(new Event("monitor"));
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
