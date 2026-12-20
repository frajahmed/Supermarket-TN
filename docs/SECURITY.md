# Sicherheit (Systemdesign)

Geprüft gegen den Code am **06.12.2026**, Stand `main` nach PR #20, Migrationen 001–012.
Alle Aussagen in Abschnitt 2 bis 8 wurden gegen eine echte PostgreSQL 16 verifiziert, nicht
aus dem Code gelesen. Was fehlt, steht in Abschnitt 10 – ungeschminkt.

## 1. Bedrohungsmodell

Wer greift was an, nach Wahrscheinlichkeit sortiert:

| Angreifer | Will | Kommt heran über |
| --- | --- | --- |
| Mitarbeiter des Kunden | Rabatt geben, Verlust vertuschen, Kasse abschöpfen | eigenes, legitim angemeldetes Gerät |
| Ex-Mitarbeiter | weiter mitlesen, Daten mitnehmen | nicht zurückgegebenes Handy, alter Login |
| Jemand im WLAN des Ladens | Daten mitlesen, Anfragen fälschen | LAN, WLAN, offener Port |
| Gestohlenes Gerät | alles, was der Nutzer durfte | Gerät mit gültigem Zertifikat |
| Ein Mandant | Daten eines anderen Mandanten | nur falls je zwei Mandanten einen Server teilen |
| Angreifer aus dem Internet | Server übernehmen | 4G-Fernwartung, Lizenzserver |

Was **nicht** im Modell ist: ein Angreifer mit Root auf dem Kundenserver oder mit dem
Datenbankpasswort. Wer das hat, hat alles. Davor schützt nur der physische Zugang zum
Mini-PC und die verschlüsselte Sicherung.

## 2. Mandantentrennung – die wichtigste Zusage

Die Frage „kann Kunde A die Daten von Kunde B sehen?" wird durch **fünf** Schichten
beantwortet. Die erste ist die stärkste.

**Schicht 1 – getrennte Server.** Jeder Kunde hat seinen eigenen Mini-PC mit seiner eigenen
PostgreSQL-Instanz im eigenen Laden. Es gibt keine gemeinsame Datenbank. Kunde A kann Kunde B
nicht sehen, weil die Daten von B nicht auf dem Gerät von A existieren. Das ist keine
Zugriffsregel, die man falsch konfigurieren kann, sondern Physik.

**Schicht 2 – Gerätezertifikat an die Installation gebunden.** Jedes Zertifikat enthält die
`installationId` des Servers, für den es ausgestellt wurde. `auth-flow.ts` prüft bei jedem
Login `cert.inst !== installationId` und lehnt mit „Gerät gehört zu einem anderen Kunden" ab.
Ein Gerät von Kunde B kann sich an Server A also nicht anmelden, selbst mit gültigem
Zertifikat und korrektem Passwort.

**Schicht 3 – PostgreSQL Row Level Security.** Jede fachliche Tabelle trägt `tenant_id`, hat
`ENABLE` **und** `FORCE ROW LEVEL SECURITY` und eine Policy `tenant_id = app.current_tenant_id()`.
Die Anwendung verbindet sich als Rolle `app_user` **ohne** `BYPASSRLS` und **ohne** Superuser.
Jede fachliche Abfrage läuft über `DbService.withTenant()`, das den Kontext per
`set_config(..., true)` (= `SET LOCAL`) innerhalb einer Transaktion setzt. Nach `COMMIT` oder
`ROLLBACK` ist der Kontext weg – eine aus dem Pool wiederverwendete Verbindung trägt nie den
Mandanten der vorherigen Anfrage.

**Schicht 4 – Filialtrennung innerhalb eines Mandanten.** Bestandstabellen haben zusätzlich
`app.has_store_access(store_id)` in der Policy. Ein Lagerist der Filiale S1 kann in S2 weder
lesen noch buchen, auch nicht per manipulierter Anfrage. Die Filialzuordnung wird bei **jeder**
Anfrage frisch aus der Datenbank geladen, nicht aus dem Token – entzogene Rechte wirken sofort.

**Schicht 5 – Rechteprüfung im Code.** Der `AuthGuard` prüft `@RequirePermission(...)` gegen
`app.permissions`, nicht gegen Rollennamen.

### Was am 06.12.2026 verifiziert wurde

Neuer Test `db/tests/000_isolation_invariants_test.sql`. Er prüft nicht einzelne Tabellen,
sondern Regeln über **alle** Tabellen. Ergebnis:

| Prüfung | Ergebnis |
| --- | --- |
| I1 `app_user` ohne SUPERUSER, BYPASSRLS, CREATEROLE, CREATEDB | ok |
| I2 alle 37 Tabellen mit `tenant_id` haben ENABLE, FORCE und Policy | ok |
| I3 jede Tabelle hat `tenant_id` oder steht begründet in der Ausnahmeliste | ok |
| I4 jede `SECURITY DEFINER`-Funktion hat ein festes `search_path` | ok |
| I5 `app.installation` (enthält das Lizenz-Token) ist für `app_user` gesperrt | ok |
| I6 fremder Mandant sieht in 37 geprüften Tabellen keine einzige Zeile | ok |
| I7 ohne Mandantenkontext sind alle 37 Tabellen leer | ok |
| I8 `INSERT` mit fremder `tenant_id` wird von der Policy abgewiesen | ok |

Der Test wurde gegen vier **absichtlich eingebaute Lücken** geprüft und hat jede gefunden:

| Eingebaute Lücke | Gefangen von |
| --- | --- |
| neue Tabelle mit `tenant_id`, aber ohne RLS | I2 |
| neue Tabelle ganz ohne `tenant_id` | I3 |
| `app_user` bekommt `BYPASSRLS` | I1 |
| Policy auf `USING (true)` aufgeweitet (reines Leseleck) | I6 |

Damit fällt eine künftig hinzugefügte Tabelle ohne Schutz **automatisch** durch die CI, auch
wenn niemand daran denkt, einen Test dafür zu schreiben. Das ist der eigentliche Gewinn: die
Zusage hängt nicht mehr an Aufmerksamkeit.

### Die Ausnahmen, und warum sie keine sind

- `currencies`, `permissions`, `role_permissions`, `tax_rates`, `tenants` haben kein
  `tenant_id`. Es sind globale Stammdaten (Währungen, Rechtenamen, Steuersätze), für jeden
  Mandanten identisch. Sie haben RLS mit `FOR SELECT USING (true)`, aber kein `FORCE` – das
  betrifft nur den Tabelleneigentümer, nicht `app_user`.
- `app.installation` hat keine RLS. Sie beschreibt den Server selbst (eine Zeile,
  `installation_id`, `license_token`). `app_user` hat auf diese Tabelle **keine einzige
  Berechtigung**; sie ist nur über `SECURITY DEFINER`-Funktionen erreichbar. Das ist strenger
  als RLS, nicht schwächer.

Beide Listen stehen als Ausnahmeliste im Test. Wer eine Tabelle hinzufügt, muss sie dort
begründen – sonst schlägt I3 fehl.

### Die Grenze dieser Zusage

RLS schützt gegen einen **Fehler in einer Abfrage**: eine vergessene `WHERE tenant_id = …`
liefert trotzdem keine fremden Daten. RLS schützt **nicht** gegen einen kompromittierten
Serverprozess – der kann `set_config('app.tenant_id', …)` auf jeden Wert setzen. Deshalb ist
Schicht 1 (eigener Server je Kunde) die tragende Schicht und RLS die zweite Verteidigungslinie.

## 3. Anmeldung

Jede Anmeldung braucht **zwei** unabhängige Dinge. Nur Passwort reicht nicht.

1. **Freigeschaltetes Gerät.** Zertifikat (Ed25519, vom Lizenzserver signiert) plus
   Besitznachweis: der Server gibt eine Einmal-Challenge aus (60 s, nur einmal verwendbar), das
   Gerät signiert sie mit seinem privaten Schlüssel. Der private Schlüssel liegt in
   `expo-secure-store`, also in der Keychain bzw. im Android Keystore – nicht in
   `AsyncStorage`, nicht auslesbar durch andere Apps.
2. **Benutzer.** E-Mail plus Passwort (Inhaber, Filialleiter) oder Kassen-PIN (Kasse, Lager).

| Maßnahme | Umsetzung |
| --- | --- |
| Passwort-Hashing | scrypt über `shared/license-core.ts`, kein schnelles Hashverfahren |
| Keine Benutzer-Aufzählung | es wird **immer** ein Hash geprüft, auch bei unbekannter E-Mail (`DUMMY_HASH`) → gleiche Antwortzeit; Fehlermeldung immer „Anmeldung fehlgeschlagen" |
| Kontosperre | nach 5 Fehlversuchen zeitweise gesperrt, Antwort 423 |
| 2FA durchprobieren | ein falscher TOTP-Code zählt wie ein falsches Passwort, sonst wären 6 Stellen ohne Sperre durchprobierbar |
| TOTP-Replay | jeder Zeitschritt wird verbraucht (`consume_totp_step`), derselbe Code geht nicht zweimal |
| 2FA-Einrichtung | Geheimnis liegt verschlüsselt als „ausstehend", bis der Nutzer es mit einem gültigen Code bestätigt |
| PIN-Missbrauch | PIN nur für `cashier`/`stock_clerk` **und** nur auf Gerätetyp `pos`/`scanner`/`tablet` |
| Access-Token | 15 Minuten, Ed25519 von diesem Kundenserver signiert |
| Refresh-Token | 30 Tage, **rotierend**: jede Nutzung erzeugt ein neues |
| Token-Diebstahl | wird ein bereits benutztes Refresh-Token erneut vorgelegt, wird die **ganze Kette** gesperrt (`revokeRefreshFamily`) |
| Gerät sperren | wirkt bei der **nächsten Anfrage**, nicht erst nach 15 Minuten (Guard fragt `auth.device_is_revoked` bei jedem Request, db/011) |
| Nutzer deaktivieren | alle Refresh-Tokens dieses Nutzers werden sofort widerrufen |
| Letzter Inhaber | kann weder deaktiviert noch herabgestuft noch gelöscht werden, geprüft in der Datenbank mit Advisory-Lock gegen Wettläufe (db/007) |
| Rabattfreigabe an der Kasse | eigene Passwortprüfung des Freigebenden, Fehlversuche zählen wie beim Login, Rolle wird geprüft |

Der JWT-Schlüssel wird beim Erststart erzeugt und mit Modus `0600` abgelegt. Es gibt **keinen**
eingebauten Ersatzschlüssel – kein Standardgeheimnis, das in jeder Installation gleich wäre.

## 4. SQL-Injection

Systematisch geprüft, Ergebnis: **keine Injection-Fläche gefunden.**

- Jede Abfrage im Backend nutzt `$1, $2, …`-Platzhalter des `pg`-Treibers. Es gibt keine
  einzige Stelle, an der ein Wert in einen SQL-String eingesetzt wird.
- Zwei Stellen bauen SQL dynamisch zusammen: `devices.service.ts` (`UPDATE app.devices SET …`)
  und `users.service.ts` (`UPDATE app.users SET …`). Beide setzen nur **fest im Code stehende
  Spaltennamen** (`name`, `store_id`, `display_name`, `role`, …) zusammen; alle Werte gehen über
  `$n`. Kein Feldname aus der Anfrage erreicht den SQL-Text.
- In SQL verwendet `format()` ausschließlich `%I`/`%L` mit Werten aus dem Schemakatalog, nicht
  aus Benutzereingaben.
- Alle 54 Endpunkte validieren mit Zod, mit engen Grenzen (`max(100)`, `max(500)`,
  Regex für PIN und TOTP). Was nicht ins Schema passt, erreicht die Datenbank nie.
- Selbst bei einer Injection greift RLS: der Angreifer bleibt im eigenen Mandanten.

## 5. API, Rechte und Fehlermeldungen

- 54 Routen geprüft. 50 haben `@RequirePermission(...)` oder `@Public()`.
- Die 4 übrigen sind `GET license/status`, `GET /me`, `POST /me/2fa/setup`,
  `POST /me/2fa/confirm`. Alle vier brauchen ein gültiges Token (der Guard läuft) und arbeiten
  ausschließlich auf `ctx.userId`, also auf dem eigenen Profil. Korrekt, aber **implizit** –
  siehe SEC-3 in Abschnitt 10.
- Fehlermeldungen an den Nutzer sind kurz und ohne interne Details. `AuthError` wird in
  `auth.controller.ts` auf HTTP-Status abgebildet, SQL-Fehler gehen nie nach außen.
- Geschäftsfehler haben eigene Codes: SN402 Kreditlimit, SN403 Freigabe nötig, SN409
  Konflikt, SN422 fachlich ungültig.
- Unveränderlichkeit statt Löschen: Bestandsjournal nur anhängen, Korrekturen sind
  Gegenbuchungen; ausgestellte Rechnungen, Zahlungen, abgeschlossene Bons und das Audit-Log
  sind per Trigger gegen `UPDATE`/`DELETE` geschützt. Ein Mitarbeiter kann Spuren nicht
  beseitigen, nur zusätzliche Buchungen erzeugen – und die stehen im Audit-Log.

### WebSocket (Live-Bestand)

Der Client übergibt sein Access-Token im Handshake. Das Gateway prüft es mit demselben
`verify` wie der Guard, lädt die Filialen frisch aus der Datenbank und ordnet den Socket **nur**
den Räumen `t:<tenant>:s:<store>` der eigenen Filialen zu. Inhaber bekommen den Mandantenraum.
Ein Socket kann Events eines anderen Mandanten oder einer fremden Filiale nicht empfangen.

## 6. Transport und Betrieb

- Die API lauscht auf `127.0.0.1` und ist von außen nicht direkt erreichbar. TLS macht ein
  vorgeschalteter Reverse Proxy (Caddy/Traefik).
- Die App spricht ausschließlich HTTPS (in T-103 erzwungen).
- Keine Cookies, nur Bearer-Tokens → kein CSRF.
- CORS ist standardmäßig aus; der WebSocket nutzt `CORS_ORIGIN` mit `false` als Vorgabe.
- Keine Geheimnisse im Repo: keine `.key`, `.pem`, `.env`. Der Lizenz-Signierschlüssel liegt
  offline bei Ahmed.
- Logs ohne personenbezogene Daten und ohne Tokens.

## 7. App (Frontend)

- Gerätegeheimnisse und Tokens in `expo-secure-store` (Keychain/Keystore), nicht in
  `AsyncStorage` und nicht im Dateisystem.
- Die App ist kein Schutzmechanismus, sondern Bedienoberfläche: sie graut Schaltflächen nach
  Rechten aus, aber **jede** Prüfung findet zusätzlich im Backend und in der Datenbank statt.
  Eine manipulierte App gewinnt dadurch nichts.
- Schreibende Operationen tragen eine `client_op_id` und sind idempotent; eine doppelt
  gesendete Buchung wird einmal gezählt.

## 8. Lizenzserver

- Null externe Abhängigkeiten.
- Rate Limit vorhanden: 10 Freischaltungen je 60 s, 10 Anmeldungen je 15 min.
- Enthält keine Geschäftsdaten, nur Mietverträge und Gerätefreischaltungen.
- Keine Bindung an IP oder MAC. Nach Mietende oder 14 Tagen ohne Abgleich schaltet der
  Kundenserver auf Nur-Lesen. Kundendaten werden nie gelöscht.

## 9. Was die CI bei jedem Push erzwingt

`scripts/test-all.sh`, jeder übersprungene Test gilt als Fehler:

- SQL-Tests `db/tests/*.sql`, darunter der neue Invariantentest (I1–I8) und
  `001_rls_test.sql` (T1–T11: fremder Mandant, fremde Filiale, Journal unveränderlich,
  Kassierer ohne Wareneingang, Login-Lookup mandantengetrennt).
- `backend/test-core/` – Lizenz, Login, TOTP.
- NestJS-Integrationstests inklusive 401/403-Fälle je Endpunkt.
- App-Tests und Typprüfung.

## 10. Offene Lücken

Nach Schwere sortiert. Als Aufgaben erfasst.

### SEC-1 (hoch) · Kein Rate Limit auf dem Kundenserver → T-120

Der **Lizenzserver** hat einen Limiter, der **Kundenserver** keinen. Konkret:

- `POST /auth/challenge` ist unbegrenzt. Der Challenge-Speicher wirft bei 10 000 offenen
  Einträgen `429` – und zwar **für alle**. Wer ihn füllt, sperrt die Anmeldung aller Geräte im
  Laden aus. Jemand im WLAN schafft das.
- `POST /auth/login` mit **unbekannter** E-Mail erzeugt keinen Fehlversuch-Eintrag (es gibt
  keinen Nutzer, dem man ihn zuordnen könnte). Jeder Versuch kostet den Server eine
  scrypt-Prüfung. Das ist absichtlich teuer – und damit ein Hebel zur CPU-Erschöpfung.
- Die Kontosperre nach 5 Fehlversuchen schützt **ein Konto**, nicht den Server.

Gemildert durch das Gerätezertifikat: `verifyDevice` läuft **vor** der Passwortprüfung, ein
Angreifer ohne gültiges Zertifikat kommt nicht bis zum scrypt. `/auth/challenge` braucht
dagegen gar nichts.

### SEC-2 (mittel) · Keine Security-Header, Body-Limit nicht gesetzt → T-121

- Kein `helmet`: HSTS, `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy` fehlen.
  Sie gehören entweder in den Reverse Proxy (dann dokumentiert und in den Installer) oder in
  die Anwendung.
- `bodyParser: true` ohne `limit`. Express nimmt dann 100 kB. Der Artikel-Import erlaubt per
  Zod aber **5000 Zeilen** (grob 2,5 MB). Beides kann nicht stimmen: entweder scheitern große
  Importe in der Praxis, oder das Limit wurde nie bewusst gesetzt. Es braucht eine explizite,
  zur Zod-Grenze passende Zahl – und einen Test, der die größte erlaubte Datei durchschickt.

### SEC-3 (niedrig, aber strukturell) · Rechteprüfung nur implizit → T-122

Die vier Routen ohne Dekorator sind heute korrekt. Aber ihre Sicherheit entsteht daraus, dass
**nichts** dasteht. Eine neue Route in `me.controller.ts` wäre ohne Dekorator still für alle
Rollen offen. Vorschlag: ein sprechender Marker `@AnyRole()` plus ein Test, der jede Route ohne
Marker durchfallen lässt – dieselbe Idee wie der SQL-Invariantentest, nur für die API.

### SEC-4 (mittel) · Verlust von `store-jwt.key` sperrt alle 2FA aus → T-123

Der TOTP-Schlüssel wird aus dem privaten JWT-Schlüssel abgeleitet (`deriveTotpKey`). Das hält
die Anzahl der Geheimnisse klein, koppelt aber zwei Dinge:

- Geht `keys/store-jwt.key` verloren oder wird er neu erzeugt, sind **alle gespeicherten
  TOTP-Geheimnisse nicht mehr entschlüsselbar**. Jeder Nutzer mit 2FA ist ausgesperrt.
- Der Standardpfad ist **relativ** (`keys/store-jwt.key`). Startet der Dienst mit einem anderen
  Arbeitsverzeichnis, wird stillschweigend ein **neuer** Schlüssel erzeugt – alle Sitzungen und
  alle 2FA-Geheimnisse sind weg, ohne Fehlermeldung.

Nötig: absoluter Pfad als Pflicht-Umgebungsvariable, der Schlüssel in die verschlüsselte
Sicherung, und ein Weg für den Inhaber, 2FA eines Nutzers zurückzusetzen.

### SEC-5 (mittel) · Betriebsthemen noch nicht umgesetzt → gehört zum Installer

Noch offen, weil Installation und Datensicherung als Aufgabe noch nicht gebaut sind:
TLS im LAN einrichten, Datenbankpasswort erzeugen und ablegen, verschlüsselte Tagessicherung,
Zugriff auf die 4G-Fernwartung absichern, automatische Abschaltung bei leerer USV.

## 11. Was ausdrücklich nicht geschützt ist

Damit niemand mehr erwartet, als da ist:

- **Root auf dem Kundenserver.** Wer physischen Zugang zum Mini-PC oder das Datenbankpasswort
  hat, sieht alles. Dagegen hilft nur, den Server wegzuschließen.
- **Ein Inhaber gegen sich selbst.** Der Inhaber darf alles und kann Rechte vergeben. Das
  Audit-Log hält fest, was er getan hat, verhindert es aber nicht.
- **Belege außerhalb des Systems.** Ware, die nie erfasst wird, kann die Software nicht
  vermissen. Dafür ist die Inventur da.
- **Der Lizenzserver als einzelne Stelle.** Fällt er dauerhaft aus, gehen die Kundenserver nach
  14 Tagen in Nur-Lesen. Die Daten bleiben, die Arbeit stockt. Deshalb ist der Signierschlüssel
  offline gesichert.
