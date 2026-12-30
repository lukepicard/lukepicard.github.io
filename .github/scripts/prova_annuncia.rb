# frozen_string_literal: true

# Prove di annuncia.rb con dati finti: non contatta nessun sito.
#
#   ruby .github/scripts/prova_annuncia.rb

require "minitest/autorun"
require "socket"
require "stringio"
require "tmpdir"
require_relative "annuncia"

# Finge di essere il blog, Mastodon e GitHub.
class ReteFinta
  R = Rete::Risposta
  attr_reader :richieste, :post, :file
  attr_accessor :online_dopo, :guasti_post, :risposta_persa, :codice_put, :conflitti, :codice_lettura_post, :codice_pages

  def initialize(file: {})
    @file = file
    @richieste = []
    @post = []
    @chiavi = {}
    @online_dopo = 0
    @guasti_post = 0
    @conflitti = 0
    @codice_put = 200
    @codice_pages = 201
    @codice_lettura_post = 200
  end

  def quante(metodo, pezzo)
    @richieste.count { |r| r[:metodo] == metodo && r[:indirizzo].include?(pezzo) }
  end

  def chiedi(metodo, indirizzo, intestazioni: {}, dati: nil)
    @richieste << { metodo: metodo, indirizzo: indirizzo, intestazioni: intestazioni, dati: dati }
    case [metodo, indirizzo]
    in ["get", %r{\Ahttps://blog\.example/}]
      @online_dopo -= 1
      R.new(@online_dopo.negative? ? 200 : 404, "")
    in ["get", %r{/api/v2/instance\z}]
      json(configuration: { statuses: { max_characters: 500, characters_reserved_per_url: 23 } })
    in ["get", %r{/accounts/lookup}] then json(id: "42")
    in ["get", %r{/accounts/42/statuses}] then R.new(@codice_lettura_post, JSON.generate(@post))
    in ["post", "https://social.example/api/v1/statuses"] then pubblica(intestazioni, dati)
    in ["get", %r{/contents/(.+)\?ref=main\z}]
      contenuto = @file[URI.decode_www_form_component(Regexp.last_match(1))]
      contenuto ? json(content: [contenuto].pack("m"), sha: Digest::SHA1.hexdigest(contenuto)) : R.new(404, "{}")
    in ["put", %r{/contents/(.+)\z}] then scrivi(URI.decode_www_form_component(Regexp.last_match(1)), dati)
    in ["post", %r{/pages/builds\z}] then R.new(@codice_pages, "{}")
    end
  end

  private

  def json(dati) = R.new(200, JSON.generate(dati))

  def pubblica(intestazioni, dati)
    if @guasti_post.positive?
      @guasti_post -= 1
      return R.new(503, "")
    end
    esistente = @chiavi[intestazioni["Idempotency-Key"]]
    unless esistente
      link = dati[:status].split("\n").last
      esistente = { url: "https://social.example/@luca/#{100 + @post.size}", content: "<a href=\"#{link}\">x</a>" }
      @post << esistente
      @chiavi[intestazioni["Idempotency-Key"]] = esistente
    end
    if @risposta_persa
      @risposta_persa = false
      raise Rete::NonRaggiungibile, "Net::ReadTimeout"
    end
    json(esistente)
  end

  def scrivi(nome, dati)
    if @conflitti.positive?
      @conflitti -= 1
      @file[nome] += "Riga aggiunta nel frattempo.\n"
      return R.new(409, "{}")
    end
    return R.new(@codice_put, "{}") unless @codice_put == 200
    return R.new(409, "{}") unless dati[:sha] == Digest::SHA1.hexdigest(@file[nome])

    @file[nome] = dati[:content].unpack1("m").force_encoding("UTF-8")
    json({})
  end
end

class ProvaAnnuncio < Minitest::Test
  CHIAVE = "chiave-finta-da-non-mostrare"
  FILE = "_posts/2026-12-30-prova.markdown"
  LINK = "https://blog.example/2026/12/30/prova.html"

  def setup
    @cartella = Dir.mktmpdir
    Dir.mkdir(File.join(@cartella, "_posts"))
    File.write(File.join(@cartella, "_config.yml"), <<~YAML)
      url: "https://blog.example"
      baseurl: ""
      mastodon:
        - username: luca
          instance: social.example
    YAML
    @rete = ReteFinta.new
    @ora = 0
    nuova_esecuzione
  end

  def teardown = FileUtils.remove_entry(@cartella)

  def nuova_esecuzione
    @uscita = StringIO.new
    @segnali = File.join(@cartella, "segnali")
    File.write(@segnali, "")
    @annuncio = Annuncio.new(
      cartella: @cartella, rete: @rete, uscita: @uscita, dormi: ->(s) { @ora += s }, orologio: -> { @ora },
      ambiente: { "MASTODON_TOKEN" => CHIAVE, "GITHUB_TOKEN" => "g", "GITHUB_REPOSITORY" => "io/blog",
                  "RUNNER_TEMP" => @cartella, "GITHUB_OUTPUT" => @segnali }
    )
  end

  def scrivi_post(campi, nome: FILE, corpo: "Testo.\n")
    contenuto = "---\n#{campi}---\n#{corpo}"
    File.write(File.join(@cartella, nome), contenuto)
    @rete.file[nome] = contenuto.dup
  end

  def segnali = File.read(@segnali)

  def esegui_tutto
    @annuncio.attendi
    @annuncio.annuncia
    @annuncio.salva
    @annuncio.aggiorna
  end

  def articolo(campi, nome = FILE) = Articolo.new(nome, "---\n#{campi}---\nTesto\n")

  # --- Quali articoli ---

  def test_solo_mastodon_true_senza_mastodon_url
    assert articolo("mastodon: true\n").da_annunciare?
    assert articolo("mastodon: true\nmastodon_url:\n").da_annunciare?
    ["title: a\n", "mastodon: false\n", "mastodon: \"true\"\n", "mastodon: true\nmastodon_url: https://x/1\n",
     "mastodon: true\npublished: false\n"].each { |campi| refute articolo(campi).da_annunciare?, campi }
    refute Articolo.new(FILE, "senza intestazione\nmastodon: true\n").da_annunciare?
  end

  def test_senza_articoli_non_chiama_nessuno
    scrivi_post("title: Vecchio\n")
    @annuncio.attendi
    assert_empty @rete.richieste
    assert_includes segnali, "pronti=false"
  end

  def test_intestazione_rotta_non_blocca_gli_altri
    scrivi_post("title: \"aperta\n", nome: "_posts/2026-12-29-rotta.markdown")
    scrivi_post("title: Buono\nmastodon: true\n")
    @annuncio.attendi
    assert_includes segnali, "pronti=true"
  end

  # --- Indirizzo ---

  def test_indirizzo
    assert_equal LINK, articolo("date: 2026-12-30 10:00:00 +0100\n").indirizzo("https://blog.example")
    assert_equal LINK, articolo("title: a\n").indirizzo("https://blog.example")
    # Le 00:30 italiane sono ancora il giorno prima per GitHub Pages.
    assert_equal "https://blog.example/2026/12/29/prova.html",
                 articolo("date: 2026-12-30 00:30:00 +0100\n").indirizzo("https://blog.example")
    assert_raises(Errore) { articolo("permalink: /x/\n").indirizzo("https://blog.example") }
  end

  # --- Testo ---

  def test_ordine_dei_campi
    assert_equal "Mio", articolo("title: T\ndescription: D\nmastodon_testo: Mio\n").testo
    assert_equal "D", articolo("title: T\ndescription: D\nmastodon_testo: \"\"\n").testo
    assert_equal "T", articolo("title: T\n").testo
  end

  def test_limite_di_caratteri
    esatto = "a" * 475
    assert_equal "#{esatto}\n\n#{LINK}", Testo.componi(esatto, LINK, 500, 23)
    ["parola " * 100, "a" * 476, "👨‍👩‍👧 " * 300, "https://a.it " * 60].each do |lungo|
      composto = Testo.componi(lungo.strip, LINK, 500, 23)
      assert_operator Testo.lunghezza(composto, 23), :<=, 500
      assert composto.end_with?("…\n\n#{LINK}"), composto
    end
  end

  # --- mastodon_url nell'intestazione ---

  def test_aggiunge_solo_quella_riga
    url = "https://social.example/@luca/1"
    corpo = "---\nTesto è così\n\n---\nmastodon_url:\n"
    assert_equal "---\ntitle: \"A\"\n\nmastodon_url: #{url}\n#{corpo}", Intestazione.aggiungi("---\ntitle: \"A\"\n\n#{corpo}", url)
    assert_equal "---\r\ntitle: A\r\nmastodon_url: #{url}\r\n---\r\nTesto", Intestazione.aggiungi("---\r\ntitle: A\r\n---\r\nTesto", url)
    assert_equal "---\nmastodon_url: #{url}\ntitle: A\n#{corpo}", Intestazione.aggiungi("---\nmastodon_url:\ntitle: A\n#{corpo}", url)
    # Un campo a blocco in fondo non deve assorbire la riga nuova.
    blocco = "---\nmastodon_testo: |\n  Uno\n  Due\n#{corpo}"
    assert_equal blocco.sub("Due\n", "Due\nmastodon_url: #{url}\n"), Intestazione.aggiungi(blocco, url)
  end

  # --- Percorso completo ---

  def test_percorso_completo
    scrivi_post("title: T\ndescription: \"Ciao $(whoami) `id`\"\nmastodon: true\n")
    @rete.online_dopo = 3
    esegui_tutto
    invio = @rete.richieste.find { |r| r[:indirizzo].end_with?("/api/v1/statuses") }
    assert_equal({ status: "Ciao $(whoami) `id`\n\n#{LINK}", visibility: "public", language: "it" }, invio[:dati])
    assert_equal Digest::SHA256.hexdigest(LINK), invio[:intestazioni]["Idempotency-Key"]
    assert_equal "---\ntitle: T\ndescription: \"Ciao $(whoami) `id`\"\nmastodon: true\n" \
                 "mastodon_url: https://social.example/@luca/100\n---\nTesto.\n", @rete.file[FILE]
    assert_equal 1, @rete.quante("post", "/pages/builds")
    refute_includes @uscita.string, CHIAVE
    con_chiave = @rete.richieste.select { |r| r[:intestazioni].to_s.include?(CHIAVE) }
    assert_equal [invio], con_chiave
  end

  def test_prova_non_scrive_nulla
    scrivi_post("title: T\nmastodon: true\nmastodon_testo: \"::error::finto\"\n")
    @annuncio.prova
    assert_includes @uscita.string, "| ::error::finto\n| \n| #{LINK}"
    assert @rete.richieste.all? { |r| r[:metodo] == "get" && r[:intestazioni].empty? }
  end

  def test_pagina_mai_online
    scrivi_post("title: T\nmastodon: true\n")
    @rete.online_dopo = 10_000
    assert_raises(Errore) { @annuncio.attendi }
    assert_operator @ora, :<=, 600
    assert_operator @ora, :>=, 570
    refute_includes segnali, "pronti=true"
    assert_empty @rete.post
  end

  # --- Mai due annunci ---

  def test_risposta_persa_non_crea_un_doppione
    scrivi_post("title: T\nmastodon: true\n")
    @rete.risposta_persa = true
    esegui_tutto
    assert_equal 1, @rete.post.size
  end

  def test_guasto_momentaneo
    scrivi_post("title: T\nmastodon: true\n")
    @rete.guasti_post = 2
    esegui_tutto
    assert_equal 1, @rete.post.size
  end

  def test_esecuzione_ripetuta_dopo_un_commit_fallito
    scrivi_post("title: T\nmastodon: true\n")
    @rete.codice_put = 403
    @annuncio.attendi
    @annuncio.annuncia
    assert_raises(Errore) { @annuncio.salva }
    assert_match(/^::error::.*mastodon_url: https:\/\/social\.example\/@luca\/100$/, @uscita.string)
    refute_includes segnali, "salvati"

    @rete.instance_variable_get(:@chiavi).clear # passata più di un'ora
    @rete.codice_put = 200
    nuova_esecuzione
    esegui_tutto
    assert_equal 1, @rete.post.size
    assert_includes @rete.file[FILE], "mastodon_url: https://social.example/@luca/100\n"
  end

  def test_se_non_puo_controllare_non_pubblica
    scrivi_post("title: T\nmastodon: true\n")
    @annuncio.attendi
    @rete.codice_lettura_post = 401
    assert_raises(Errore) { @annuncio.annuncia }
    assert_empty @rete.post
  end

  def test_indirizzo_simile_non_e_lo_stesso_articolo
    @rete.post << { url: "https://social.example/@luca/1", content: "<a href=\"#{LINK}?x\">x</a>" }
    scrivi_post("title: T\nmastodon: true\n")
    esegui_tutto
    assert_equal 2, @rete.post.size
  end

  # --- Scrittura su main e Pages ---

  def test_modifica_contemporanea_conservata
    scrivi_post("title: T\nmastodon: true\n")
    @rete.conflitti = 1
    esegui_tutto
    assert_includes @rete.file[FILE], "mastodon_url: https://social.example/@luca/100\n---\nTesto.\nRiga aggiunta nel frattempo.\n"
  end

  def test_due_articoli_e_nome_accentato
    altro = "_posts/2026-12-30-perché no.md"
    scrivi_post("title: T\nmastodon: true\n")
    scrivi_post("title: U\nmastodon: true\n", nome: altro)
    esegui_tutto
    assert_equal 2, @rete.post.size
    assert_includes @rete.file[altro], "mastodon_url: https://social.example/@luca/"
  end

  def test_pages_rifiuta
    @rete.codice_pages = 403
    assert_raises(Errore) { @annuncio.aggiorna }
  end

  def test_senza_chiave
    @annuncio.instance_variable_set(:@ambiente, { "MASTODON_TOKEN" => "" })
    assert_raises(Errore) { @annuncio.annuncia }
    assert_empty @rete.richieste
  end

  # --- La richiesta vera, verso un server finto su questo computer ---

  def test_richiesta_http
    server = TCPServer.new("127.0.0.1", 0)
    ricevuta = Thread.new do
      s = server.accept
      testa = +""
      testa << s.gets until testa.end_with?("\r\n\r\n")
      corpo = s.read(testa[/content-length: (\d+)/i, 1].to_i)
      s.write("HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:1/\r\nContent-Length: 3\r\nConnection: close\r\n\r\nè!")
      s.close
      [testa, corpo.force_encoding("UTF-8")]
    end
    risposta = Rete.new.chiedi("post", "http://127.0.0.1:#{server.addr[1]}/x", intestazioni: { "Idempotency-Key" => "k" }, dati: { status: "è\n" })
    testa, corpo = ricevuta.value
    assert_equal [302, "è!"], risposta.to_a # il reindirizzamento non viene seguito
    assert_match(/idempotency-key: k/i, testa)
    assert_equal({ "status" => "è\n" }, JSON.parse(corpo))
    server.close
    assert_raises(Rete::NonRaggiungibile) { Rete.new.chiedi("get", "http://127.0.0.1:#{server.addr[1]}/x") rescue raise(Rete::NonRaggiungibile) }
  end
end
