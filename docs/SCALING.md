# Skalierung, Stabilität und Betriebssicherheit

Analyse vom 20.12.2026 gegen `main` (Migrationen 001–012, 54 Endpunkte).
Ergänzt `docs/SECURITY.md`, das die Angriffsseite behandelt. Dieses Dokument
behandelt die Frage: **was bricht zuerst, wenn wir wachsen.**

## 1. Was „100.000 Mitarbeiter" wirklich bedeutet

Ahmed zählt Mitarbeiter über alle Läden, nicht Mandanten. Bei rund 25 Personen je
Laden heißt das:

| Mitarbeiter | Läden | Server zu betreiben |
| ---: | ---: | ---: |
| 600 (heute geplant) | 30 | 30 |
| 1 000 | ~40 | ~40 |
| 10 000 | ~400 | ~400 |
| 100 000 | ~4 000 | ~4 000 |

**Daraus folgt die wichtigste Erkenntnis dieser Analyse:**

Der **einzelne Server wird nie das Problem**. Ein Laden mit 25 Mitarbeitern, 10
gleichzeitigen Geräten, 50 000 Artikeln und ein paar tausend Buchungen am Tag
langweilt eine PostgreSQL 16 auf einem i5 mit 16 GB. Auch bei 100 000
Mitarbeitern insgesamt bleibt die Last **je Installation** genau dieselbe wie
heute, weil jeder Laden seinen eigenen Server hat. Es gibt keine gemeinsame
Datenbank, die unter der Summe zusammenbricht.

Was wächst, ist **die Anzahl der Kisten**. Und genau da liegt das Risiko:

- Bei 4 000 Servern und nur 1 % Störungen pro Woche sind das **40 Vorfälle
  wöchentlich**.
- Eine Aktualisierung von Hand ist ab etwa 50 Läden nicht mehr machbar.
- Ohne Fernüberwachung erfährt man vom Ausfall eines Servers durch einen
  **wütenden Anruf**, nicht durch eine Meldung.
- 4 000 Sicherungen, die niemand prüft, sind 4 000 Sicherungen, die im Ernstfall
  vielleicht nicht funktionieren.

Die Liste, die Ahmed geschickt hat, liest sich wie eine Checkliste für eine
Cloud-Anwendung. Übersetzt auf diese Architektur bedeutet sie: **die Hälfte der
Punkte sind Flottenprobleme, keine Serverprobleme.** Danach ist dieses Dokument
sortiert.

## 2. Die 22 Punkte, gegen den Code geprüft

Nicht geschätzt, sondern im Code nachgesehen. Belege in `docs/SECURITY.md`
und in den unten genannten Dateien.

### Erledigt (10)

| Punkt | Stand |
| --- | --- |
| **SQL Injection** | Jede Abfrage nutzt `$1, $2, …`. Zwei dynamische `UPDATE` (`devices.service.ts`, `users.service.ts`) setzen nur **fest im Code stehende** Spaltennamen zusammen, Werte immer über Platzhalter. Kein Feldname aus der Anfrage erreicht den SQL-Text. In SQL nutzt `format()` nur `%I`/`%L` mit Werten aus dem Schemakatalog. |
| **Authentication** | Zwei unabhängige Faktoren: Gerätezertifikat (Ed25519, Besitznachweis per Einmal-Challenge) **und** Passwort bzw. Kassen-PIN. scrypt-Hashing, Sperre nach 5 Fehlversuchen, kein Aufzählen von Konten (immer ein Hash geprüft), TOTP-Zeitschritt wird verbraucht, Refresh-Token rotierend mit Sperrung der ganzen Kette bei Wiederverwendung. |
| **Authorization** | 50 von 54 Routen mit `@RequirePermission`. RLS als zweite Linie. Fünf Trennschichten, mit 8 Invarianten gegen eine echte Datenbank verifiziert. |
| **Input Validation** | Zod auf allen 54 Endpunkten, mit engen Grenzen (`max(100)`, `max(500)`, Regex für PIN und TOTP). |
| **Output Encoding** | `escapeHtml` auf **jedem** nutzerkontrollierten Wert in allen drei Dokument-Renderern geprüft: `party()` schützt Name, Adresse und Matricule fiscal, `label` im Kontoauszug schützt Belegnummer und Zahlart. Die Helfer `both()`/`inline()` bekommen ausschließlich feste Beschriftungen. Keine ungeschützte Einsetzung gefunden. |
| **Least Privilege** | `app_user` ohne SUPERUSER, BYPASSRLS, CREATEROLE, CREATEDB. `app.installation` (enthält das Lizenz-Token) für `app_user` **vollständig gesperrt**. Vier Rollen, Code prüft Rechte statt Rollennamen. |
| **Idempotency Key** | `client_op_id` (UUID v7) auf jeder schreibenden Operation, zusätzlich an einen Inhalts-Fingerabdruck gebunden, damit ein Wiederholungsversuch mit **anderem** Inhalt nicht still den alten Vorgang zurückgibt. |
| **Audit Logging** | Audit-Log, Bestandsjournal, ausgestellte Rechnungen, Zahlungen und abgeschlossene Bons per Trigger gegen `UPDATE`/`DELETE` geschützt. Korrekturen nur als Gegenbuchung. Ein Mitarbeiter kann Spuren nicht beseitigen, nur neue erzeugen. |
| **Live Daten** | WebSocket prüft das Access-Token mit derselben Funktion wie der Guard, lädt die Filialen frisch aus der Datenbank und ordnet den Socket nur Räumen der eigenen Filialen zu. |
| **Error Hygiene** | Kurze Meldungen ohne interne Details, SQL-Fehler bleiben innen. Eigene Geschäftscodes SN402 (Kreditlimit), SN403 (Freigabe nötig), SN409 (Konflikt), SN422 (fachlich ungültig). |

### Teilweise (4)

| Punkt | Was da ist | Was fehlt |
| --- | --- | --- |
| **Race Conditions** | `pg_advisory_xact_lock` für Barcode-Eindeutigkeit und „letzter Inhaber", `FOR UPDATE` an 6 Stellen im Verkaufsfluss, `FOR UPDATE SKIP LOCKED` für die Outbox, `ON CONFLICT` für alle Upserts. | Die Inventur rechnet gegen den Bestand **beim Laden der Liste** (in `docs/TASKS.md` notiert). Zählt jemand, während gebucht wird, stimmt die Differenz nicht. Bisher mit „außerhalb der Öffnungszeiten zählen" umgangen – das trägt nicht bei 4 000 Läden. |
| **N+1 Queries** | Listen-Endpunkte arbeiten mit JOIN (13 in `sales.service.ts`, 4 in `products` und `pos`). Zusatzdaten über eine Sammelabfrage mit `= ANY($1)` statt je Zeile. | Der CSV-Import läuft **5 000 Zeilen einzeln** mit `SAVEPOINT` je Zeile. Das ist Absicht (eine fehlerhafte Zeile soll den Rest nicht abbrechen), kostet aber rund 15 000 Hin- und Rückwege. Bei großen Katalogen dauert ein Import Minuten. |
| **Background Jobs** | Outbox-Worker mit `claim_outbox_events` und `SKIP LOCKED`, Stapel von 200, `setInterval`. Die richtige Grundlage, auch für Webhooks. | Kein Wiederholungspfad mit wachsendem Abstand, keine Giftschlange für dauerhaft fehlschlagende Ereignisse, keine Kennzahl „wie alt ist das älteste unverarbeitete Ereignis". Fällt der Worker aus, merkt es niemand. |
| **HTTPS Everywhere** | Die App spricht ausschließlich HTTPS (in T-103 erzwungen). Die API lauscht auf `127.0.0.1` und ist von außen nicht erreichbar. Keine Cookies, nur Bearer-Tokens, also kein CSRF. | Der TLS-Reverse-Proxy ist **nicht im Repo und nicht im Installer**. Heute richtet ihn jemand von Hand ein. Bei 4 000 Läden ist „von Hand" keine Antwort. Im LAN braucht es dazu eine eigene CA oder Let's Encrypt über DNS. |

### Fehlt (7)

| Punkt | Befund | Schwere |
| --- | --- | --- |
| **Rate Limits** | Der **Lizenzserver** hat einen Begrenzer (10 Freischaltungen/60 s, 10 Anmeldungen/15 min). Der **Kundenserver hat keinen**. `POST /auth/challenge` ist unbegrenzt; bei 10 000 offenen Einträgen antwortet der Challenge-Speicher mit `429` – **für alle**. Wer ihn füllt, sperrt die Anmeldung aller Geräte im Laden aus. Jemand im WLAN schafft das. | hoch |
| **Error Tracking** | Nur drei Dateien nutzen überhaupt einen Logger. Keine strukturierten Logs, keine Sammelstelle, keine Alarmierung. Bei 30 Servern ist das unangenehm, bei 4 000 ist man blind. | hoch (ab Stufe B) |
| **Dependency Scans** | Kein `npm audit`, kein Dependabot, kein CodeQL in der CI. Zudem hat nur `backend/` eine `package-lock.json`; `app/` hat keine, also sind Installationen nicht reproduzierbar. | mittel |
| **Backup** | Noch nicht gebaut. Zwei Sicherungs-SSDs sind im Hardware-Budget, aber es gibt kein Skript, keine Verschlüsselung und keine Rückspielprobe. Eine Sicherung, die nie zurückgespielt wurde, ist keine Sicherung. | hoch |
| **Rollback** | Migrationen sind bewusst nur vorwärts (Regel 8 in `AGENTS.md`, richtig so). Aber es gibt **kein Verfahren für eine schlechte Version**: keine Versionsnummer auf dem Server, keinen Weg zurück auf die vorherige, keine Staffelung der Verteilung. | hoch (ab Stufe B) |
| **Secret Rotation** | Der JWT-Schlüssel lässt sich **nicht drehen**, weil der TOTP-Schlüssel per `deriveTotpKey` daraus abgeleitet wird: ein neuer Schlüssel macht alle gespeicherten 2FA-Geheimnisse unlesbar. Dazu ist der Standardpfad **relativ** (`keys/store-jwt.key`) – startet der Dienst in einem anderen Arbeitsverzeichnis, wird stillschweigend ein neuer Schlüssel erzeugt und alle Sitzungen und 2FA sind weg. | mittel |
| **Webhooks** | Nicht gebaut. Wird für TTN/El Fatoora gebraucht und später für Zahlungsanbieter. Die Outbox ist die richtige Grundlage, der ausgehende Teil fehlt. | niedrig (bis TTN) |

### Entfällt in dieser Architektur (1)

**Spend Alerts.** Es gibt keinen Cloud-Verbrauch, der aus dem Ruder laufen kann –
die Server gehören den Kunden. Fachlich existiert die Entsprechung bereits als
Kreditlimit (SN402). **Sobald** ein Cloud-Spiegel kommt (Abschnitt 4), wird das
ein echter Punkt: dann kosten Speicher und Datenverkehr je Mandant Geld und
müssen in der Miete gedeckt sein.

### Zusammenfassung

10 erledigt · 4 teilweise · 7 fehlen · 1 entfällt.

Die Angriffsseite ist in gutem Zustand. **Die Betriebsseite ist die Lücke.**

## 3. Was sich am Systemdesign ändern muss

Drei Stufen. Jede nennt, was zuerst bricht.

### Stufe A · bis ~50 Läden (1 000 Mitarbeiter)

*Was zuerst bricht:* nichts Technisches. Der Pilotkunde deckt Fehler auf, der
Support läuft über Ahmeds Telefon.

Zu bauen, bevor der zweite Kunde kommt:

1. Rate Limit auf dem Kundenserver (SEC-1).
2. Security-Header und ein bewusst gesetztes Body-Limit (SEC-2).
3. Verschlüsselte Tagessicherung **mit automatischer Rückspielprobe**.
4. Installer: Server, Datenbank, TLS im LAN, USV-Abschaltung – ein Befehl.
5. `npm audit` und Dependabot in der CI, Lockfile für `app/`.
6. Strukturierte Logs (JSON) mit lokalem Ringpuffer. Noch keine Sammelstelle,
   aber das Format jetzt festlegen, damit später nichts umgebaut werden muss.

### Stufe B · 50 bis ~500 Läden (12 000 Mitarbeiter)

*Was zuerst bricht:* **die Aktualisierung von Hand und die Blindheit.** Ab hier
kann niemand mehr 200 Server einzeln anfassen, und ein Ausfall fällt erst beim
Anruf auf.

Neue Bausteine, die es heute nicht gibt:

1. **Flottenverwaltung.** Signierte Aktualisierungspakete, gestaffelte Verteilung
   (erst 1 Laden, dann 10 %, dann alle), **automatischer Rücksprung** wenn die
   Gesundheitsprüfung nach der Aktualisierung fehlschlägt. Das löst den Punkt
   Rollback.
2. **Gesundheitsmeldung.** Jeder Server meldet dem Lizenzserver stündlich:
   Version, freier Speicherplatz, Alter der letzten erfolgreichen Sicherung,
   Alter des ältesten unverarbeiteten Outbox-Ereignisses, Anzahl Fehler seit der
   letzten Meldung. **Keine Geschäftsdaten.** Das löst Error Tracking und
   Background-Job-Überwachung in einem.
3. **Fehlersammlung mit Zustimmung.** Fehler ohne personenbezogene Daten und ohne
   Tokens an eine zentrale Stelle. Der Kunde muss zustimmen, und es muss
   abschaltbar sein.
4. **Secret Rotation.** JWT-Schlüssel vom TOTP-Schlüssel entkoppeln, beide
   drehbar machen, beide in die Sicherung, und ein Weg für den Inhaber, 2FA eines
   Mitarbeiters zurückzusetzen.
5. **Inventur ohne Stillstand.** Zählung gegen einen Zeitstempel statt gegen den
   Bestand beim Laden, damit während der Öffnungszeiten gezählt werden kann.

### Stufe C · 500 bis 5 000 Läden (100 000+ Mitarbeiter)

*Was zuerst bricht:* **die Stückkosten je Laden.** Hardware beschaffen,
ausliefern, einrichten und im Störfall ersetzen – das wird zum Geschäft, nicht
mehr zur Nebensache. Bei 4 000 Läden und 40 Vorfällen pro Woche braucht es ein
Team, nicht ein Telefon.

Hier fällt die Entscheidung aus Abschnitt 4. Zusätzlich:

1. Selbstbedienung bei der Einrichtung: Der Kunde schaltet Geräte selbst frei,
   ohne dass Ahmed eingreift.
2. Mandantenfähiger Backoffice-Zugang für Ketten mit mehreren Filialen.
3. Ein zweiter Lizenzserver. Heute ist er eine einzelne Stelle, deren dauerhafter
   Ausfall nach 14 Tagen **alle** Kunden in den Nur-Lesen-Modus schickt.

## 4. Die offene Entscheidung: wo liegen die Daten

Ahmed hat diese Frage offen gelassen. Hier die Empfehlung mit Begründung.

### Empfehlung: on-premise bleiben, Cloud-Spiegel bauen, hybrid als Ziel

**Jetzt nicht in die Cloud gehen.** Drei Gründe:

1. **Die Kasse muss verkaufen, wenn die Leitung weg ist.** Das ist in Tunesien
   keine Randbedingung, sondern die wichtigste Eigenschaft des Produkts. Eine
   reine Cloud-Kasse steht bei jedem Ausfall still. Das verzeiht kein Händler.
2. **Der schwere Teil einer Hybrid-Architektur ist bereits gebaut.**
   `client_op_id`, Idempotenz, Outbox, Gegenbuchungen statt Änderungen – das ist
   genau die Grundlage, die man für Abgleich mit Konfliktauflösung braucht. Dieses
   Fundament wegzuwerfen wäre teuer.
3. **Kostenverteilung.** On-premise zahlt der Kunde die Hardware einmalig. Cloud
   zahlt Ahmed monatlich je Mandant – das muss in die Miete, und bei 4 000
   Mandanten ist es ein ernsthafter Posten mit eigenem Betriebsrisiko.

**Aber: den Cloud-Spiegel jetzt vorbereiten.** Der entscheidende Schritt ist
klein, weil die Outbox schon da ist: Der lokale Server schiebt seine
Outbox-Ereignisse zusätzlich zu einem zentralen Spiegel. Das erschlägt **drei
Probleme auf einmal**:

- **Sicherung außer Haus.** Verbrennt der Laden, sind die Daten trotzdem da.
- **Zentrale Auswertung.** Ketten mit mehreren Filialen bekommen Berichte über
  alle Läden, ohne dass die Server miteinander reden müssen.
- **Der Weg in die Cloud.** Ist der Spiegel vollständig und erprobt, kann man
  später die Richtung umdrehen, ohne das Datenmodell anzufassen.

Der Spiegel ist **Nur-Lesen und je Mandant getrennt verschlüsselt**. Er enthält
keine Entscheidungslogik, deshalb bleibt die Mandantentrennung aus Abschnitt 2
unberührt. Und er ist freiwillig: Ein Kunde, der seine Daten nicht außer Haus
haben will, schaltet ihn ab und verliert nur die Auswertung über mehrere Filialen.

### Wogegen diese Empfehlung spricht

Ehrlich benannt: Bei 4 000 Läden ist die Hardware-Logistik ein echtes Geschäft.
Wer das nicht will, muss in die Cloud – dann aber mit lokalem Zwischenspeicher
auf einem günstigen Gerät im Laden, damit die Kasse bei Ausfall weiterläuft. Das
ist technisch anspruchsvoller als beides einzeln. Die Entscheidung gehört an den
Anfang von Stufe C, nicht früher: Bis dahin ist der Spiegel erprobt und die
Zahlen zum Supportaufwand liegen vor, statt geschätzt zu werden.

### Was auf keinen Fall passieren darf

Ein **gemeinsamer Server für mehrere Mandanten**, um Hardware zu sparen. Die
RLS-Schicht würde das tragen (Abschnitt 2 belegt es), aber Schicht 1 – getrennte
Server – ist die tragende, und RLS nur die zweite Linie. Wer beide auf einmal
belastet, macht aus einem Fehler in einer Abfrage einen Datenschutzvorfall über
mehrere Kunden hinweg.

## 5. Plan

Reihenfolge nach Risiko, nicht nach Aufwand. Aufgaben in `docs/TASKS.md`.

| ID | Inhalt | Stufe | Warum zuerst |
| --- | --- | --- | --- |
| T-120 | Rate Limit auf dem Kundenserver | A | Einzige offene Lücke, die heute von außen ausnutzbar ist |
| T-121 | Security-Header und Body-Limit | A | Kleiner Aufwand, deckt eine ganze Klasse ab |
| T-122 | Verschlüsselte Sicherung mit Rückspielprobe | A | Datenverlust ist der einzige Fehler, der nicht reparierbar ist |
| T-123 | Installer für den Kundenserver inkl. TLS und USV | A | Ohne ihn skaliert gar nichts, und er macht T-122 erst zuverlässig |
| T-124 | `npm audit`, Dependabot, Lockfile für `app/` | A | Eine Stunde Arbeit, dauerhafter Nutzen |
| T-125 | Strukturierte Logs, Format festlegen | A | Später umzubauen ist teuer, jetzt ist es Formatarbeit |
| T-126 | Secret Rotation: JWT und TOTP entkoppeln | A | Blockiert sonst jede Schlüsseldrehung für immer |
| T-127 | Rechteprüfung explizit machen (`@AnyRole()` + Test) | A | Verhindert, dass eine neue Route still offen ist |
| T-128 | Outbox: Wiederholung, Giftschlange, Altersmetrik | B | Voraussetzung für Webhooks und für die Gesundheitsmeldung |
| T-129 | Gesundheitsmeldung an den Lizenzserver | B | Macht die Flotte sichtbar – Grundlage für alles Weitere |
| T-130 | Flottenaktualisierung mit Staffelung und Rücksprung | B | Ab ~50 Läden nicht mehr verschiebbar |
| T-131 | Inventur gegen Zeitstempel statt Ladezeitpunkt | B | Behebt die letzte offene Race Condition |
| T-132 | CSV-Import mengenbasiert statt zeilenweise | B | Aus Minuten werden Sekunden |
| T-133 | Cloud-Spiegel aus der Outbox, je Mandant verschlüsselt | B/C | Sicherung außer Haus, Kettenberichte und der offene Cloud-Weg in einem |
| T-134 | Zweiter Lizenzserver | C | Heute die einzige Stelle, deren Ausfall alle Kunden trifft |

T-120 bis T-127 sind die Stufe-A-Arbeit und sollten **vor dem zweiten Kunden**
fertig sein. T-104 (Offline-Sync) bleibt davor, weil es für den Pilotkunden
funktional nötig ist.
