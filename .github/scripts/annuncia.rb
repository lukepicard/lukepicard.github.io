# frozen_string_literal: true

# Annuncia su Mastodon gli articoli nuovi del blog.
# Lo avvia .github/workflows/annuncia-su-mastodon.yml, un passaggio alla volta:
#
#   ruby annuncia.rb prova      mostra il testo, non pubblica e non scrive nulla
#   ruby annuncia.rb attendi    trova gli articoli e aspetta che siano online
#   ruby annuncia.rb annuncia   pubblica su Mastodon (l'unico che usa la chiave)
#   ruby annuncia.rb salva      scrive mastodon_url nell'articolo, su main
#   ruby annuncia.rb aggiorna   chiede a GitHub Pages di ripubblicare il sito
#
# Usa solo ciò che è già compreso in Ruby: niente da installare.

require "cgi"
require "date"
require "digest"
require "json"
require "net/http"
require "time"
require "uri"
require "yaml"

# Testi e nomi dei file sono in UTF-8, qualunque sia il computer.
Encoding.default_external = Encoding::UTF_8

# Un problema previsto: si ferma tutto con un messaggio leggibile.
class Errore < StandardError; end

# Le richieste a internet. Non segue i reindirizzamenti, così le chiavi
# arrivano soltanto al sito a cui sono destinate.
class Rete
  Risposta = Struct.new(:codice, :testo) do
    def json
      JSON.parse(testo)
    rescue JSON::ParserError
      raise Errore, "Risposta non leggibile (codice #{codice})."
    end
  end

  # Problemi di collegamento: la richiesta potrebbe anche essere arrivata.
  class NonRaggiungibile < StandardError; end

  def chiedi(metodo, indirizzo, intestazioni: {}, dati: nil)
    uri = URI(indirizzo)
    richiesta = Net::HTTP.const_get(metodo.capitalize).new(uri)
    richiesta["User-Agent"] = "annuncio-blog"
    intestazioni.each { |nome, valore| richiesta[nome] = valore }
    if dati
      richiesta["Content-Type"] = "application/json"
      richiesta.body = JSON.generate(dati)
    end
    risposta = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                                   open_timeout: 10, read_timeout: 30) do |http|
      http.max_retries = 0
      http.request(richiesta)
    end
    Risposta.new(risposta.code.to_i, risposta.body.to_s.dup.force_encoding("UTF-8"))
  rescue SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError, Net::ProtocolError => e
    raise NonRaggiungibile, e.class.name
  end
end

# Un file di _posts/.
class Articolo
  # La stessa regola con cui Jekyll riconosce l'intestazione.
  INTESTAZIONE = /\A(---\s*\n.*?\n?)^((---|\.\.\.)\s*$\n?)/m
  NOME = %r{\A(?:.*/)?(\d{4}-\d{1,2}-\d{1,2})-([^/]*)\.(?:markdown|mkdown|mkdn|mkd|md|html)\z}
  # Campi che cambierebbero l'indirizzo in modi che questo script non calcola.
  NON_GESTITI = %w[permalink slug category categories].freeze

  attr_reader :file, :campi

  def self.leggi_campi(contenuto)
    trovata = contenuto.match(INTESTAZIONE) or return nil
    campi = YAML.safe_load(trovata[1], permitted_classes: [Date, Time])
    campi.is_a?(Hash) ? campi : nil
  end

  def initialize(file, contenuto)
    @file = file
    @campi = self.class.leggi_campi(contenuto) || {}
  end

  def da_annunciare?
    campi["mastodon"] == true && campi["published"] != false && vuoto?(campi["mastodon_url"])
  end

  # L'indirizzo che Jekyll dà all'articolo: /anno/mese/giorno/nome.html
  def indirizzo(sito)
    usati = NON_GESTITI.reject { |campo| vuoto?(campi[campo]) }
    raise Errore, "#{file}: non so calcolare l'indirizzo con #{usati.join(', ')}." unless usati.empty?

    parti = file.match(NOME) or raise Errore, "#{file}: il nome deve essere anno-mese-giorno-titolo.markdown."
    "#{sito}/#{giorno(parti[1]).strftime('%Y/%m/%d')}/#{nome_pagina(parti[2])}.html"
  end

  def testo
    %w[mastodon_testo description title].each do |campo|
      return campi[campo].to_s.strip unless vuoto?(campi[campo])
    end
    raise Errore, "#{file}: mancano mastodon_testo, description e title."
  end

  private

  def vuoto?(valore)
    valore.nil? || valore.to_s.strip.empty?
  end

  # GitHub Pages compila in UTC: un articolo delle 00:30 italiane ha
  # nell'indirizzo il giorno prima. Se manca la data vale quella del nome.
  def giorno(dal_nome)
    data = campi["date"]
    case data
    when nil then Date.parse(dal_nome)
    when Time then data.getutc.to_date
    when Date then data
    else (Time.parse("#{data} UTC") rescue raise(Errore, "#{file}: data non valida.")).getutc.to_date
    end
  end

  # Come fa Jekyll: lettere, numeri e pochi segni; il resto diventa un trattino.
  def nome_pagina(nome)
    pulito = nome.gsub(/[^\p{M}\p{L}\p{Nd}._~!$&'()+,;=@]+/, "-").gsub(/\A-|-\z/, "")
    pulito.gsub(/[^A-Za-z0-9\-._~!$&'()+,;=@]/) { |c| c.bytes.map { |b| format("%%%02X", b) }.join }
  end
end

# Compone il testo rispettando il limite dell'istanza.
module Testo
  module_function

  # Mastodon conta ogni link come un numero fisso di caratteri.
  def lunghezza(testo, per_link)
    testo.gsub(%r{https?://\S+}, "x" * per_link).grapheme_clusters.size
  end

  def componi(testo, link, limite, per_link)
    spazio = limite - per_link - 2 # 2 = i due a capo della riga vuota
    "#{accorcia(testo, spazio, per_link)}\n\n#{link}"
  end

  # Se è troppo lungo toglie parole dal fondo e chiude con i puntini.
  def accorcia(testo, spazio, per_link)
    return testo if lunghezza(testo, per_link) <= spazio

    corto = testo
    while lunghezza("#{corto}…", per_link) > spazio
      senza_ultima = corto.sub(/\s+\S*\z/, "")
      # Una sola parola lunghissima: si taglia a metà.
      senza_ultima = corto.grapheme_clusters.first(spazio - 1).join if senza_ultima == corto
      raise Errore, "Il testo non si può accorciare." if senza_ultima == corto

      corto = senza_ultima
    end
    "#{corto.sub(/[\s,;:.]+\z/, '')}…"
  end
end

# Aggiunge mastodon_url all'intestazione senza toccare altro.
module Intestazione
  module_function

  def aggiungi(contenuto, mastodon_url)
    trovata = contenuto.match(Articolo::INTESTAZIONE)
    prima = trovata && Articolo.leggi_campi(contenuto) or raise Errore, "Intestazione non trovata."
    a_capo = contenuto[/\r?\n/]
    riga = "mastodon_url: #{mastodon_url}"

    testa = trovata[1]
    resto = contenuto[testa.length..]
    vuota = /^mastodon_url:[ \t]*(?:""|''|~|null)?[ \t]*(?=\r?$)/
    nuova = testa.match?(vuota) ? testa.sub(vuota) { riga } : "#{testa}#{riga}#{a_capo}"
    nuovo = nuova + resto

    # Controllo finale: deve essere cambiato solo quel campo.
    unless Articolo.leggi_campi(nuovo) == prima.merge("mastodon_url" => mastodon_url)
      raise Errore, "Non riesco ad aggiungere mastodon_url senza toccare altro."
    end

    nuovo
  end
end

# I passaggi dell'annuncio.
class Annuncio
  ATTESA_MASSIMA = 600 # secondi, in tutto
  PAUSA = 15
  TENTATIVI = 4

  def initialize(cartella: Dir.pwd, ambiente: ENV, rete: Rete.new, uscita: $stdout,
                 dormi: ->(s) { sleep(s) }, orologio: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
    @cartella = cartella
    @ambiente = ambiente
    @rete = rete
    @uscita = uscita
    @dormi = dormi
    @orologio = orologio
    configurazione = YAML.safe_load(File.read(File.join(cartella, "_config.yml"), encoding: "UTF-8"))
    @sito = configurazione.fetch("url").chomp("/") + configurazione["baseurl"].to_s.chomp("/")
    profilo = configurazione.fetch("mastodon").first
    @utente = profilo.fetch("username")
    @istanza = "https://#{profilo.fetch('instance')}"
  end

  def prova
    articoli = trova
    limiti = limiti_istanza unless articoli.empty?
    articoli.each do |articolo|
      link = articolo.indirizzo(@sito)
      mostra(articolo.file, componi(articolo, link, limiti))
      scrivi("Pagina già online: #{online?(link) ? 'sì' : 'no'}")
      gia_fatto = annuncio_esistente(link)
      scrivi("Annuncio già presente: #{gia_fatto}") if gia_fatto
    end
    scrivi("PROVA: non ho pubblicato nulla.")
  end

  def attendi
    lista = trova.map { |articolo| { "file" => articolo.file, "link" => articolo.indirizzo(@sito), "articolo" => articolo } }
    unless lista.empty?
      limiti = limiti_istanza
      lista.each { |voce| voce["testo"] = componi(voce.delete("articolo"), voce["link"], limiti) }
      aspetta_pagine(lista.map { |voce| voce["link"] })
    end
    conserva("da_annunciare", lista)
    segnala("pronti", !lista.empty?)
  end

  def annuncia
    chiave = @ambiente["MASTODON_TOKEN"].to_s.strip
    raise Errore, "Manca il secret MASTODON_TOKEN." if chiave.empty?

    fatti = []
    recupera("da_annunciare").each do |voce|
      indirizzo = annuncio_esistente(voce["link"])
      if indirizzo
        scrivi("#{voce['file']}: c'è già un annuncio, non ne pubblico un altro.")
      else
        mostra(voce["file"], voce["testo"])
        indirizzo = pubblica(voce, chiave)
      end
      # Subito nei log: serve se un passaggio successivo non riesce.
      scrivi("Annuncio di #{voce['file']}: #{indirizzo}")
      controlla_indirizzo(indirizzo)
      fatti << { "file" => voce["file"], "mastodon_url" => indirizzo }
      conserva("annunciati", fatti)
      segnala("annunciati", true) if fatti.size == 1
    end
  end

  def salva
    falliti = 0
    salvati = 0
    recupera("annunciati").each do |voce|
      salva_uno(voce["file"], voce["mastodon_url"])
      salvati += 1
    rescue Errore, Rete::NonRaggiungibile => e
      falliti += 1
      errore("#{voce['file']}: annuncio pubblicato, ma non salvato (#{e.message}). " \
             "Aggiungi a mano nell'intestazione: mastodon_url: #{voce['mastodon_url']}")
    end
    segnala("salvati", true) if salvati.positive?
    raise Errore, "Alcuni indirizzi vanno inseriti a mano: vedi sopra." if falliti.positive?
  end

  def aggiorna
    con_tentativi("GitHub Pages") do
      github("post", "/pages/builds")
    end.then do |risposta|
      unless risposta.codice == 201
        raise Errore, "Il link è salvato, ma GitHub Pages non ha accettato la richiesta (codice #{risposta.codice}). " \
                      "Il pulsante comparirà alla prossima pubblicazione del sito."
      end
    end
    scrivi("Ho chiesto a GitHub Pages di ripubblicare il sito.")
  end

  private

  def trova
    trovati = Dir.glob("_posts/**/*", base: @cartella).sort.filter_map do |file|
      percorso = File.join(@cartella, file)
      next unless File.file?(percorso) && file.match?(Articolo::NOME)

      articolo = Articolo.new(file, File.binread(percorso).force_encoding("UTF-8"))
      articolo if articolo.da_annunciare?
    rescue Psych::Exception, ArgumentError
      @uscita.puts("::warning::Un articolo ha l'intestazione non leggibile e viene ignorato.")
      scrivi("Intestazione non leggibile: #{file}")
      nil
    end
    scrivi(trovati.empty? ? "Nessun articolo da annunciare." : "Articoli da annunciare: #{trovati.size}")
    trovati
  end

  def limiti_istanza
    risposta = con_tentativi("Mastodon") { @rete.chiedi("get", "#{@istanza}/api/v2/instance") }
    raise Errore, "Non riesco a leggere i limiti di Mastodon (codice #{risposta.codice})." unless risposta.codice == 200

    limiti = risposta.json.dig("configuration", "statuses") || {}
    [limiti["max_characters"], limiti["characters_reserved_per_url"]].tap do |valori|
      raise Errore, "Mastodon non indica i suoi limiti." unless valori.all?(Integer)
    end
  end

  def componi(articolo, link, limiti)
    completo = Testo.componi(articolo.testo, link, *limiti)
    scrivi("#{articolo.file}: testo troppo lungo, accorciato.") unless completo.start_with?("#{articolo.testo}\n\n")
    completo
  end

  def online?(link)
    # Il parametro evita di ricevere una copia vecchia.
    @rete.chiedi("get", "#{link}?attesa=#{Time.now.to_i}").codice == 200
  rescue Rete::NonRaggiungibile
    false
  end

  def aspetta_pagine(link)
    scadenza = @orologio.call + ATTESA_MASSIMA
    loop do
      link = link.reject { |uno| online?(uno) }
      return scrivi("Tutte le pagine sono online.") if link.empty?
      break if @orologio.call + PAUSA > scadenza

      scrivi("Aspetto #{link.join(', ')}")
      @dormi.call(PAUSA)
    end
    raise Errore, "Dopo 10 minuti non risponde ancora: #{link.join(', ')}. Non ho pubblicato nulla."
  end

  # Idempotency-Key vale solo un'ora: questo controllo copre le esecuzioni
  # ripetute più tardi. Se non riesce ci si ferma, per non rischiare doppioni.
  def annuncio_esistente(link)
    profilo = leggi_mastodon("/api/v1/accounts/lookup?acct=#{CGI.escape(@utente)}")
    post = leggi_mastodon("/api/v1/accounts/#{Integer(profilo.fetch('id'), 10)}/statuses" \
                          "?limit=40&exclude_replies=true&exclude_reblogs=true")
    cercato = "href=\"#{CGI.escapeHTML(link)}\""
    post.find { |uno| CGI.unescapeHTML(uno["content"].to_s).include?(CGI.unescapeHTML(cercato)) }&.fetch("url")
  end

  def leggi_mastodon(percorso)
    risposta = con_tentativi("Mastodon") { @rete.chiedi("get", @istanza + percorso) }
    unless risposta.codice == 200
      raise Errore, "Non riesco a controllare i post già pubblicati (codice #{risposta.codice}). Mi fermo."
    end

    risposta.json
  end

  def pubblica(voce, chiave)
    # Stesso articolo, stessa chiave: ripetere la richiesta non crea doppioni.
    intestazioni = { "Authorization" => "Bearer #{chiave}",
                     "Idempotency-Key" => Digest::SHA256.hexdigest(voce["link"]) }
    dati = { status: voce["testo"], visibility: "public", language: "it" }
    risposta = con_tentativi("Mastodon") do
      @rete.chiedi("post", "#{@istanza}/api/v1/statuses", intestazioni: intestazioni, dati: dati)
    end
    raise Errore, "Mastodon ha rifiutato l'annuncio (codice #{risposta.codice})." unless risposta.codice == 200

    risposta.json["url"].to_s
  end

  # L'indirizzo finisce nell'intestazione: accetto solo la forma prevista.
  def controlla_indirizzo(indirizzo)
    return if indirizzo.match?(%r{\A#{Regexp.escape(@istanza)}/[\w@./-]+\z})

    raise Errore, "Indirizzo dell'annuncio inatteso: inseriscilo a mano nell'articolo."
  end

  def salva_uno(file, mastodon_url)
    percorso = "/contents/#{file.split('/').map { |parte| URI.encode_www_form_component(parte).gsub('+', '%20') }.join('/')}"
    TENTATIVI.times do |giro|
      @dormi.call(giro * 3) if giro.positive?
      letto = github("get", "#{percorso}?ref=main")
      next if letto.codice >= 500
      raise Errore, "lettura del file, codice #{letto.codice}" unless letto.codice == 200

      contenuto = letto.json["content"].unpack1("m").force_encoding("UTF-8")
      gia_scritto = Articolo.leggi_campi(contenuto)&.fetch("mastodon_url", nil).to_s.strip
      return scrivi("#{file}: mastodon_url c'è già.") unless gia_scritto.empty?

      # "sha" fa rifiutare la scrittura se intanto il file è cambiato.
      scritto = github("put", percorso, {
        message: "Aggiunge il link all'annuncio su Mastodon",
        content: [Intestazione.aggiungi(contenuto, mastodon_url)].pack("m0"),
        sha: letto.json["sha"], branch: "main"
      })
      return scrivi("#{file}: mastodon_url salvato su main.") if [200, 201].include?(scritto.codice)
      raise Errore, "scrittura, codice #{scritto.codice}" unless scritto.codice == 409 || scritto.codice >= 500
    rescue Rete::NonRaggiungibile
      next
    end
    raise Errore, "GitHub non ha accettato la modifica"
  end

  def github(metodo, percorso, dati = nil)
    base = @ambiente["GITHUB_API_URL"] || "https://api.github.com"
    @rete.chiedi(metodo, "#{base}/repos/#{@ambiente.fetch('GITHUB_REPOSITORY')}#{percorso}", dati: dati,
                 intestazioni: { "Authorization" => "Bearer #{@ambiente.fetch('GITHUB_TOKEN')}",
                                 "Accept" => "application/vnd.github+json", "X-GitHub-Api-Version" => "2022-11-28" })
  end

  # Riprova se il sito non risponde o ha un guasto momentaneo.
  def con_tentativi(chi)
    TENTATIVI.times do |giro|
      @dormi.call(giro * 5) if giro.positive?
      risposta = yield
      return risposta if risposta.codice < 500 || giro == TENTATIVI - 1
    rescue Rete::NonRaggiungibile => e
      raise Errore, "#{chi} non risponde (#{e.message})." if giro == TENTATIVI - 1
    end
  end

  def percorso_dati(nome)
    File.join(@ambiente.fetch("RUNNER_TEMP"), "#{nome}.json")
  end

  def conserva(nome, dati)
    File.write(percorso_dati(nome), JSON.generate(dati))
  end

  def recupera(nome)
    JSON.parse(File.read(percorso_dati(nome), encoding: "UTF-8"))
  end

  # Dice al workflow se il passaggio successivo ha qualcosa da fare.
  def segnala(nome, valore)
    File.open(@ambiente.fetch("GITHUB_OUTPUT"), "a") { |f| f.puts("#{nome}=#{valore}") }
  end

  def mostra(file, testo)
    scrivi("--- Testo per #{file} ---")
    scrivi(testo)
    scrivi("--- fine ---")
  end

  # Il "| " davanti impedisce che una riga di testo sia presa per un comando.
  def scrivi(testo)
    testo.to_s.split(/\r\n|\r|\n/, -1).each { |riga| @uscita.puts("| #{riga}") }
    @uscita.flush
  end

  def errore(testo)
    @uscita.puts("::error::#{testo.gsub('%', '%25').gsub("\r", '%0D').gsub("\n", '%0A')}")
  end
end

if $PROGRAM_NAME == __FILE__
  passaggio = ARGV.first
  abort("Passaggio sconosciuto.") unless %w[prova attendi annuncia salva aggiorna].include?(passaggio)
  begin
    Annuncio.new.public_send(passaggio)
  rescue Errore => e
    puts "::error::#{e.message.gsub('%', '%25').gsub(/\r?\n/, ' ')}"
    exit 1
  end
end
