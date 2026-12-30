# Luke (B)Log: appunti per riprendere il lavoro

Blog personale di Luca, in italiano. Jekyll su GitHub Pages, https://lukepicard.github.io.
Aggiornato al 30 dicembre 2026.

## Come si lavora

- Lavorare su un ramo, mai direttamente su `main`: ogni modifica a `main` pubblica il sito.
  Unica eccezione: l'annuncio automatico, che scrive `mastodon_url` nell'articolo.
- Aprire una pull request e unirla solo dopo l'ok di Luca; poi controllare l'action e il sito.
- Mostrare il codice un file alla volta, spiegando in parole semplici a che cosa serve.
- Non modificare il testo dei post. Indirizzi dei post, `/about/` e `/feed.xml` non devono cambiare.
- HTML e CSS semplici: niente framework, niente JavaScript per l'aspetto.
- JavaScript è ammesso solo per la sezione "Da Mastodon", per il cambio di gioco e per la scelta del
  monitor (eccezione alla regola qui sopra), senza librerie.

## Pubblicazione

- Compilazione standard "pages build and deployment" da `main`, senza un workflow nel repository
  (quello che c'è serve solo per gli annunci su Mastodon).
- GitHub usa `github-pages` 232 (Jekyll 3.10): il `Gemfile` deve avere lo stesso numero, vedi
  https://github.com/actions/jekyll-build-pages/blob/main/Gemfile
- `Gemfile.lock` non va nel repository: chiede versioni che GitHub non ha e fa comparire un avviso.
- Solo i plugin supportati da GitHub Pages. In uso: `jekyll-feed`, `jekyll-paginate`, `jekyll-seo-tag`.
- L'avviso su Node.js 20 nell'action dipende da GitHub.

Anteprima locale:

```bash
bundle install
bundle exec jekyll serve
```

## Dove stanno le cose

- `_config.yml`: titolo, sottotitolo, `url`, `author`, profili social, 5 post per pagina.
- `_layouts/`: `default`, `home`, `post`, `page`.
- `_includes/`: intestazione, menu, piè di pagina, computer a pixel, date in italiano,
  minuti di lettura, riassunto.
- `_includes/computer.html`: SVG del computer con tre videogiochi (easter egg: un clic passa al
  successivo, in `assets/js/computer.js`, solo nella home; nessun indizio). Il suo stile sta apposta lì
  dentro (blocco `<style>`) e non in `luke.css`.
- `assets/icone/`: favicon (SVG, PNG 32px di riserva) e icona per la schermata Home (180px),
  collegate in `_includes/head.html`.
- `assets/js/mastodon.js`: sezione "Da Mastodon" nella prima pagina della home, sotto gli articoli.
  Ultimi 3 post pubblici di lucapicard su livellosegreto.it dal 29 dicembre 2026; esclude
  risposte, condivisioni, post che iniziano con @ o che linkano il blog. Con un avviso sul
  contenuto mostra solo avviso e link. Testo inserito sempre come testo semplice, mai HTML.
  Se non c'è nulla o Mastodon non risponde, la sezione non compare.
- `assets/css/luke.css`: unico foglio di stile, colori come variabili in cima.
- Agli indirizzi di `luke.css`, `mastodon.js`, `computer.js`, `monitor.js` e (tramite lui) `lcars.js` si aggiunge `?v=` con l'ora di pubblicazione, così
  il browser scarica la versione nuova. Farlo anche per ogni nuovo file CSS o JavaScript.
- Monitor: cinque temi, nell'ordine blu (predefinito, senza regole sue), CGA, fosfori verdi (`verde`),
  Amiga e LCARS.
  - `assets/js/monitor.js`: aggiunge il bottoncino nel piè di pagina e salva la scelta in
    `localStorage` (chiave `monitor`); caricato da `_includes/piede.html`. Senza JavaScript il blog
    resta blu e il bottoncino non c'è.
  - `_includes/head.html`: una riga prima del foglio di stile applica il tema salvato senza lampo blu.
  - `assets/css/luke.css`: i temi stanno in fondo, sotto `[data-monitor=...]`.
  - Il CGA usa solo nero, `#55FFFF`, `#FF55FF` e bianco: ogni aggiunta deve rispettarlo.
  - Un colore nuovo nel computer a pixel va abbinato anche in CGA, verde e Amiga (regole
    `.art [fill=...]`); con LCARS il computer è nascosto.
  - Amiga: solo colori a tre cifre `#RGB` (i 4096), anche dentro i PNG, niente mezze trasparenze,
    sfumature a fasce nette. La curva della cornice è un PNG a pixel da 2 dentro il CSS, uno per computer
    e uno per telefono: dipende da `--s`, `--b` e dalla larghezza di `.elbow`.
  - LCARS: tinte piatte su nero, curve vettoriali, carattere Anton, palette nello stile di Michael Okuda.
    Niente loghi, navi o altri marchi di Star Trek. Il pezzo curvo di `.elbow` si sovrappone di 1px alle
    barre, altrimenti con lo zoom si vede un filo.
  - `assets/js/lcars.js`: lo schermo dei sensori in home, un canvas con tre viste (mappa, sensori,
    segnali) in ciclo continuo. Lo carica `monitor.js`, solo in home con LCARS: non va nei layout.
    Un clic passa alla vista successiva (easter egg: nessun pulsante, cursore o scritta che lo suggerisca).
    Fermo con "riduci movimento" e quando non è visibile.
  - La 404 resta nera e viola e le foto negli articoli tengono i loro colori, con ogni monitor.
- `assets/fonts/`: woff2 e licenze. Sixtyfour (nome del blog), Jersey 10 (titoli, date, menu),
  Lexend 400 e 700 (testo), Anton (solo monitor LCARS, si scarica solo con quello).
- `index.html` (deve restare HTML, lo richiede la paginazione), `archivio.html`, `about.markdown`.
- `404.html`: pagina completa, senza layout (`layout: null`); il suo stile è in fondo a `luke.css`
  (classe `.spento`) e il colore del tema del browser viene da `theme_color`.

## Annuncio su Mastodon

- `.github/workflows/annuncia-su-mastodon.yml` (quando e con quali permessi) e
  `.github/scripts/annuncia.rb` (la logica, solo Ruby senza gemme).
- Parte a ogni push su `main` che tocca `_posts/`, oppure a mano; a mano è in prova, se non si toglie
  la spunta. La prova legge il ramo scelto, senza chiave e senza permessi di scrittura.
- Riguarda solo i post con `mastodon: true` e senza `mastodon_url`. Aspetta la pagina (10 minuti al
  massimo), pubblica, scrive `mastodon_url` su `main`, chiede a Pages di ripubblicare con l'API
  `pages/builds`: i commit fatti con `GITHUB_TOKEN` non avviano la pubblicazione.
- La chiave è nel secret `MASTODON_TOKEN` (solo `write:statuses`), passata al solo passaggio che pubblica.
- Mai due annunci: un'esecuzione alla volta, `Idempotency-Key` (Mastodon la ricorda solo per un'ora) e
  controllo degli ultimi 40 post pubblici: se uno ha già il link dell'articolo, si usa quello.
- L'indirizzo è calcolato come fa Jekyll, in UTC. Con `permalink`, `slug`, `category` o `categories`
  lo script si ferma: se servono, o se cambia `permalink` in `_config.yml`, va aggiornato.
- Niente avvio da pull request; solo action ufficiali di GitHub, fissate per SHA.
- Dopo ogni modifica: `ruby .github/scripts/prova_annuncia.rb` (dati finti, non contatta nessuno).

## Scrivere un post

- `_posts/README.md`: istruzioni per Luca, escluse dal sito in `_config.yml`. Aggiornarle insieme alle opzioni.
- `ai: true` nell'intestazione mostra "Scritto con l'aiuto di Claude". Lo decide Luca.
- `description:` sostituisce il riassunto in home (di norma il primo paragrafo di testo).
- `tags:` compaiono come "Temi" (testo semplice, non ci sono pagine per tema).
- `mastodon: true` annuncia l'articolo su Mastodon quando arriva su `main`. Lo decide Luca.
- `mastodon_testo:` testo dell'annuncio; se manca vale `description`, poi il titolo. Il link si aggiunge
  da solo; un testo troppo lungo viene accorciato.
- `mastodon_url:` (indirizzo del post su Mastodon) mostra il link "Commenta su Mastodon". Con
  `mastodon: true` lo scrive il workflow.
- Nota in riquadro: `{: .nota}` sulla riga prima del paragrafo.

## Scelte fatte

- La grafica parte da tre file di riferimento forniti da Luca (non sono nel repository).
- Il nome in home è in Sixtyfour, anche se nel riferimento usciva in Jersey 10.
- Sotto i 980px il riquadro "Lettura" va sopra il testo; sotto i 760px cambia la cornice.
- Testo a 17px, interlinea 1.65. Lexend non ha il corsivo: lo simula il browser.
- Colonna di testo a 36em, scelta da Luca: circa 73 caratteri per riga, al massimo 82.
- Un solo account Mastodon, livellosegreto.it, con `rel="me"`.
- Sfondo da tubo catodico (`body::before`: righe e alone di fosforo). Le irregolarità delle
  righe sui diversi schermi sono volute. Le stesse righe stanno su cornice, menu e cursore
  (lì scorrono con la pagina, ed è voluto). In stampa niente sfondo, testo scuro su bianco.
- Le animazioni del sito sono due (più lo schermo dei sensori LCARS): il cursore dopo il nome del blog (in home lampeggia sempre,
  altrove 5 volte) e il videogioco nel monitor, una volta sola a ogni apertura della home o cambio di gioco.
  Con "riduci movimento" sono ferme entrambe.
- Computer e favicon sono disegni originali, senza marchi.
- La 404 è volutamente diversa dal resto del sito: schermo nero, scritta viola al centro, righe
  sopra al testo, senza cornice, menu né piè di pagina. Non va uniformata.
- Nessun logo o marchio di Star Trek: il disegno è originale.
- `minima` è stato rimosso, con `/assets/main.css` e le sue icone.

## Controlli prima di unire

- Compilare senza errori con la versione di `github-pages` indicata sopra.
- Guardare home, un post lungo, Archivio, Chi sono e 404 a 390, 768 e 1280px.
- Nessuno scorrimento laterale, nessun link interno rotto, contrasto almeno 4,5:1,
  zone da toccare di almeno 44px nel menu e nei pulsanti.

## Ancora aperto

- Primo annuncio vero su Mastodon: controllare action, pulsante sull'articolo e commit su `main`.
