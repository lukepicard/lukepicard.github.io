# Come scrivere un post

Promemoria per il blog. Questo file resta su GitHub: non diventa una pagina del sito.

## In breve

1. Crea un file in questa cartella: `anno-mese-giorno-titolo.markdown`, per esempio
   `2027-01-15-titolo_breve.markdown`.
2. Copia l'intestazione qui sotto e scrivi il testo dopo il secondo `---`.
3. Salva su un **ramo nuovo**, controlla, poi uniscilo a `main`: è lì che il post va online.

```yaml
---
layout: post
title: "Titolo del post"
date: 2027-01-15 10:00:00 +0100
tags: cinemah ricordi
description: "Una o due frasi per presentare il post."
mastodon: true
---
```

L'indirizzo nasce dalla data e dal nome del file: `/2027/01/15/titolo_breve.html`.
Dopo la pubblicazione non cambiarli, altrimenti i vecchi link si rompono.

## Le opzioni dell'intestazione

| Campo | Serve? | Che cosa fa |
| --- | --- | --- |
| `layout: post` | sì | Dà al post la grafica del blog. |
| `title` | sì | Il titolo. |
| `date` | sì | Data e ora. `+0100` con l'ora solare, `+0200` con l'ora legale. Con una data futura il post non va online. |
| `tags` | no | I "Temi", separati da spazi. Per un tema di più parole usa il trattino: `post-seri`. |
| `description` | no | Riassunto in home (al massimo 30 parole) e nelle anteprime dei link. Se manca, in home compare il primo paragrafo. |
| `image` | no | Immagine per l'anteprima quando il link viene condiviso. Non compare nel post. |
| `ai: true` | no | Mostra "Scritto con l'aiuto di Claude". |
| `mastodon: true` | no | Annuncia il post su Mastodon. |
| `mastodon_testo` | no | Testo dell'annuncio, se lo vuoi diverso da `description`. |
| `mastodon_url` | no | Mostra "Commenta su Mastodon". Con `mastodon: true` si scrive da solo. |
| `published: false` | no | Tiene il post fuori dal sito e non lo annuncia. |

Metti i testi tra virgolette `"…"`. Se dentro ti servono altre virgolette, scrivi `\"`:
`title: "In difesa di \"Star Wars\""`.

Non usare `permalink`, `slug`, `category` o `categories` insieme a `mastodon: true`: cambiano
l'indirizzo e l'annuncio si ferma con un errore.

### Immagine per l'anteprima

```yaml
image:
  path: /assets/2027-01-15/foto.jpg
  alt: "Che cosa si vede nella foto"
```

## L'annuncio su Mastodon

Con `mastodon: true` l'annuncio parte da solo quando il post arriva su `main`. Il testo è il primo
che c'è tra `mastodon_testo`, `description` e titolo; poi una riga vuota e il link, che si aggiunge
da solo. Se è troppo lungo viene accorciato (il limite è 500 caratteri, link compreso).

Dopo l'annuncio, `mastodon_url` viene scritto nel post e compare "Commenta su Mastodon".

- **Vale anche per i post vecchi**: se aggiungi `mastodon: true` a un post già online e senza
  `mastodon_url`, al salvataggio su `main` viene annunciato.
- **Annuncio già fatto a mano**: scrivi tu `mastodon_url` con l'indirizzo del toot.
- **Immagini**: l'annuncio non ha allegati. Per averne una nell'anteprima del link usa `image`.

### Vedere il testo prima di pubblicare

1. Salva il post su un ramo, non su `main`.
2. Vai in **Actions → Annuncia su Mastodon → Run workflow**.
3. Scegli il tuo ramo e lascia la spunta su "Prova".
4. Apri l'esecuzione: il testo è nel passaggio "Mostra il testo". "Pagina già online: no" è normale.

### Se qualcosa va storto

Apri l'esecuzione in **Actions**: l'errore è scritto in rosso.

- **La pagina non è andata online in 10 minuti**: non è stato annunciato nulla. Quando il post è
  online, avvia il workflow da `main` togliendo la spunta "Prova".
- **Annuncio pubblicato ma non salvato**: copia nell'intestazione la riga `mastodon_url: …` che
  trovi nei log.

Puoi riavviare senza timore: se tra gli ultimi 40 toot pubblici ce n'è già uno con il link del post,
non ne viene pubblicato un altro.

## Scrivere il testo

```markdown
Un paragrafo con **grassetto**, *corsivo* e un [link](https://example.com).

## Un titolo dentro il post

- un elenco
- con due voci

> Una citazione.

{: .nota}
Un paragrafo in un riquadro.

Una frase con una nota a piè di pagina.[^1]

[^1]: Il testo della nota.
```

### Immagini nel post

Caricale in `assets/anno-mese-giorno/` e scrivi:

```markdown
![Che cosa si vede nella foto](/assets/2027-01-15/foto.jpg){: width="400"}
```

Il testo tra parentesi quadre lo legge chi non vede l'immagine. `{: width="400"}` è facoltativo:
senza, l'immagine occupa al massimo la larghezza del testo.
