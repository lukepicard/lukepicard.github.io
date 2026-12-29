/* Sezione "Da Mastodon": ultimi 3 post pubblici, letti dall'API dell'istanza.
   Senza librerie. I testi entrano nella pagina solo come testo semplice. */
(function () {
  var sezione = document.querySelector(".masto");
  if (!sezione) return;

  var QUANTI = 3;
  var sito = "https://" + sezione.dataset.istanza;
  var blog = sezione.dataset.blog;
  var dal = new Date(sezione.dataset.dal);

  function leggi(percorso) {
    return fetch(sito + percorso).then(function (risposta) {
      if (!risposta.ok) throw new Error("Mastodon: " + risposta.status);
      return risposta.json();
    });
  }

  // DOMParser crea un documento inerte: niente script né immagini caricate.
  function documento(html) {
    return new DOMParser().parseFromString(html, "text/html");
  }

  function testoSemplice(doc) {
    doc.querySelectorAll("br").forEach(function (br) { br.replaceWith("\n"); });
    doc.querySelectorAll("p, li").forEach(function (p) { p.append("\n\n"); });
    return doc.body.textContent.replace(/\n{3,}/g, "\n\n").trim();
  }

  function linkaIlBlog(stato, doc) {
    var indirizzi = Array.from(doc.querySelectorAll("a[href]"), function (a) { return a.getAttribute("href"); });
    if (stato.card) indirizzi.push(stato.card.url);
    indirizzi.push(doc.body.textContent);
    return indirizzi.join(" ").toLowerCase().indexOf(blog) !== -1;
  }

  // Restituisce i dati da mostrare, oppure null se il post va escluso.
  function scegli(stato, id) {
    if (stato.visibility !== "public" || stato.account.id !== id) return null;
    if (stato.reblog || stato.in_reply_to_id) return null;
    if (!(new Date(stato.created_at) >= dal)) return null;
    if (String(stato.url).indexOf(sito + "/") !== 0) return null;

    var doc = documento(stato.content);
    if (linkaIlBlog(stato, doc)) return null;
    var testo = testoSemplice(doc);
    if (testo.charAt(0) === "@") return null;
    if (stato.spoiler_text) testo = "Avviso: " + stato.spoiler_text;
    if (!testo) return null; // solo immagini: non c'è testo da mostrare

    return { quando: new Date(stato.created_at), testo: testo, url: stato.url };
  }

  // Legge fino a 3 pagine da 40 post, finché non ne trova abbastanza.
  function cerca(id, prima, trovati, pagine) {
    var percorso = "/api/v1/accounts/" + encodeURIComponent(id) +
      "/statuses?limit=40&exclude_replies=true&exclude_reblogs=true" +
      (prima ? "&max_id=" + encodeURIComponent(prima) : "");
    return leggi(percorso).then(function (stati) {
      stati.forEach(function (stato) {
        var post = scegli(stato, id);
        if (post) trovati.push(post);
      });
      var ultimo = stati[stati.length - 1];
      if (trovati.length >= QUANTI || pagine >= 3 || !ultimo || new Date(ultimo.created_at) < dal) {
        return trovati.slice(0, QUANTI);
      }
      return cerca(id, ultimo.id, trovati, pagine + 1);
    });
  }

  function elemento(nome, classe, testo) {
    var el = document.createElement(nome);
    if (classe) el.className = classe;
    if (testo) el.textContent = testo;
    return el;
  }

  // Stessa forma dei post della home: data grande a sinistra, testo a destra.
  function articolo(post) {
    var parti = {};
    new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", day: "numeric", month: "short", year: "numeric" })
      .formatToParts(post.quando)
      .forEach(function (p) { parti[p.type] = p.value; });

    var art = elemento("article", "post");
    var data = elemento("time", "date");
    data.dateTime = post.quando.toISOString();
    data.append(elemento("b", "", parti.day), " " + parti.month + " " + parti.year);

    var link = elemento("a", "", "Leggi su Mastodon");
    link.href = post.url;
    var meta = elemento("p", "meta");
    meta.append(link);

    var corpo = elemento("div");
    corpo.append(elemento("p", "testo", post.testo), meta);
    art.append(data, corpo);
    return art;
  }

  leggi("/api/v1/accounts/lookup?acct=" + encodeURIComponent(sezione.dataset.utente))
    .then(function (account) { return cerca(account.id, null, [], 1); })
    .then(function (post) {
      if (!post.length) return;
      post.forEach(function (p) { sezione.append(articolo(p)); });
      sezione.hidden = false;
    })
    .catch(function () { /* se Mastodon non risponde, la sezione resta nascosta */ });
})();
