# Aufgaben (gepflegt von Claude, umgesetzt vom Entwicklungs-Agenten – derzeit Antigravity)

CI auf GitHub (`.github/workflows/ci.yml`) führt bei jedem Push `scripts/test-all.sh` aus – ein Pull Request wird nur mit grünem Lauf gemergt.

Status: `offen` → `in Arbeit (Agent)` → `zur Prüfung` → `erledigt` (nur Claude setzt `erledigt`) oder `zurück an Agent` (mit Befund).
Reihenfolge = Priorität. Abhängigkeiten stehen bei der Aufgabe. Regeln und Definition of Done: siehe `AGENTS.md`.

**Nächste Aufgabe:** T-104 (Offline-Sync), danach die Stufe-A-Arbeiten T-120 bis T-127 (Betriebssicherheit, siehe [`docs/SCALING.md`](SCALING.md)) – sie sollen vor dem zweiten Kunden fertig sein. T-117 (Gerätetest) läuft parallel bei Ahmed.

## Erledigt

| ID | Inhalt | Nachweis |
| --- | --- | --- |
| T-001 | Grundschema, RLS, Bestandsjournal, Outbox (`db/001`, `db/002`) | `db/tests/001_rls_test.sql` (T1–T11) |
| T-002 | Großhandel: Kunden, Preislisten, Rechnungen, Kreditlimit (`db/003`) | `db/tests/003_wholesale_test.sql` (W0–W7) |
| T-003 | Lizenzserver + Verwaltungsportal | `license-server/test/` (10 Tests) |
| T-004 | Login mit Gerätezertifikat, PIN, Refresh-Rotation (`db/004`, `backend/src/core`) | `backend/test-core/` (16), `db/tests/004_auth_test.sql` (A1–A6) |
| T-101 | Produkt-API: Suche, Barcode/GTIN-Scan, Gebinde, Preisrecht, Audit (`db/005`) – PR #1 | `db/tests/005_product_barcode_test.sql` (P1–P4), NestJS-Integrationstests |
| T-102 | Benutzerverwaltung, Filialrechte, TOTP-2FA mit Replay-Schutz (`db/006`) – PR #3 | `db/tests/006_…`, `backend/test-core/totp.test.ts`, NestJS-Integrationstest |
| T-103 | Expo-App: Freischaltung (Gerätetyp, Code, Polling), Anmeldung (Passwort/PIN/2FA), ar/fr/en mit RTL ohne Neustart, nur HTTPS – PR #4 | `app/test/` (12 Tests), App-Typprüfung in CI |
| T-105 | B2B-Verkauf: Auftrag mit Kreditprüfung, Teillieferung + Lager, Rechnung je Lieferung, Gutschrift, Dokumente fr+ar (`db/008`) – PR #6 | `db/tests/008_sales_flow_test.sql` (S1–S9), Dokument- und Integrationstests |
| T-108 | 2FA-Fehlversuche zählen, 2FA-Selbsteinrichtung, letzter Inhaber geschützt, gemischte Filialen (`db/007`) – PR #5 | `db/tests/007_…` (O1–O7), Kern- und Integrationstests, Gleichzeitigkeitstest |
| T-109 | App-Grundgerüst: `GET /me`, Sitzung mit Token-Erneuerung (einmal, gemeinsam), Abmelden, Startseite nach Rechten, Lizenzbanner, Filialauswahl – PR #7 | `app/test/session.test.ts` (10 Tests), NestJS-Integrationstest „T-109“ |
| T-110 | Produkte in der App: Bestandsliste je Filiale (`GET /stores/:id/stock`), Detail mit Chargen/Gebinden, Kamera-Scan, Anlegen/Ändern – PR #8 | `app/test/products.test.ts` (7 Tests), NestJS-Integrationstest „T-110“ |
| T-111 | Kunden: API (Matricule fiscal Pflicht, Nummer automatisch, Saldo/Limit, Audit) und App (Liste, Detail, Anlegen/Ändern) – PR #9 | `app/test/customers.test.ts` (6 Tests), NestJS-Integrationstest „T-111“ |
| T-112 | Aufträge in der App: Erfassung per Scan, Bestätigen mit Kreditlimit (Übersteuern nur Inhaber), Kommissionierung/Teillieferung, Rechnung, Drucken/PDF teilen; Auftrags- und Rechnungslisten – PR #10 | `app/test/orders.test.ts` (9 Tests), NestJS-Integrationstest „T-112“; Arabisch im PDF: Gerätetest T-117 |
| T-113 | Lager in der App: Wareneingang (Gebinde, MHD, Charge – Charge legt der Server an), Inventur je Regal mit Differenzbuchung, Verlust mit Pflicht-Begründung, Warnungen – PR #11 | `app/test/warehouse.test.ts` (4 Tests), NestJS-Integrationstest „T-113“ |
| T-114 | Zahlungen (bar, Scheck, Überweisung, Traite …), Storno nur als Gegenbuchung, Kontoauszug mit Anfangs-/Schlusssaldo und Druckdokument fr+ar (`db/009`) – PR #12 | `db/tests/009_payments_test.sql` (Z1–Z6), `backend/test-core/statement-document.test.ts`, `app/test/payments.test.ts`, NestJS-Integrationstest „T-114“ |
| T-115 | Kasse: lückenlose Bonnummer je Kasse (auch bei gleichzeitigen Verkäufen), Filialpreis brutto, Rabatt bis Kassierer-Limit sonst Freigabe durch Filialleitung (Passwort/PIN, Sperre nach Fehlversuchen), bar/Karte mit Rückgeld, Bon 80 mm fr+ar, Storno als Gegenbon (`db/010`) – PR #13 | `db/tests/010_pos_test.sql` (K1–K6), Kern-Tests Bon/Freigabe, `app/test/pos.test.ts`, NestJS-Integrationstest „T-115“ (10 parallele Verkäufe) |
| T-116 | Benutzer (Rollen-/Filialregeln, 2FA zurücksetzen), eigene 2FA-Einrichtung, Geräte (Filiale, Umbenennen, Sperren); lokale Gerätesperre wirkt sofort im Guard (`db/011`) – PR #15 | `db/tests/011_device_revocation_test.sql`, `app/test/users.test.ts`, NestJS-Integrationstest „T-116“ |
| T-118 | Großhandelspreis ohne Preisliste: Nettopreis aus dem TTC-Preis zurückgerechnet (keine doppelte TVA) – `db/012`, PR #17 | `db/tests/012_…` (N1–N3), angepasste Tests 003/008/T-105 |
| T-119 | Artikel-Import aus Excel/CSV (Vorlage, Spaltennamen fr/en/ar, Fehler je Zeile, Prüfen gegen die DB, alles oder nichts, Aktualisieren per Artikelnummer, Karton + Barcode) und Pflege von Kartons/Barcodes in der App – PR #18 | `app/test/product-import.test.ts`, NestJS-Integrationstest „T-119“ |
| T-107 | Einkaufspreise nur mit `report.finance`, Literalsuche, Konfliktmeldungen, Audit beim Anlegen – PR #2 | NestJS-Integrationstest „T-107“ |

---

## Plan App (Stand 2026-11-03)

Das Backend ist bis auf Kasse und Zahlungen fertig; die App kann bisher nur freischalten und anmelden. Reihenfolge nach Nutzen für den ersten Kunden (Großhändler). Jede Aufgabe enthält die nötigen Backend-Endpunkte gleich mit. Gemeinsame Regeln für alle App-Aufgaben:
- Logik in `app/src/core` (reines TypeScript, mit Node getestet); Bildschirme bleiben dünn.
- Texte nur über i18n (ar/fr/en), Beträge mit 3 Stellen, Schreibrichtung aus `useLanguage()`.
- Rechte kommen vom Server (`GET /me`); die App blendet aus, was die Rolle nicht darf – der Server prüft trotzdem.

## T-109 · App-Grundgerüst nach der Anmeldung
**Status:** erledigt (PR #7) · **Abhängig von:** T-103

- Backend: `GET /api/v1/me` → Benutzer, Rolle, Rechte-Liste, Filialen (Name, Code), Lizenzstatus.
- App: Sitzung mit automatischem Token-Erneuern (`/auth/refresh` vor Ablauf und bei 401, einmal), Abmelden (`/auth/logout`, Sitzung löschen).
- Startseite nach Rolle mit Kacheln nur für erlaubte Bereiche; Filialauswahl, wenn mehrere Filialen.
- Lizenzbanner auf jeder Seite (Warnung gelb, Nur-Lesen rot), schreibende Aktionen im Nur-Lesen-Modus ausgegraut.

Abnahmekriterien:
1. Test: abgelaufenes Access-Token → genau ein Refresh, danach Wiederholung der Anfrage; zweites 401 → Abmelden.
2. Test: Kacheln je Rolle (Kassierer sieht weder Aufträge noch Benutzer).
3. Integrationstest `GET /me` für alle vier Rollen.

## T-110 · Produkte, Scan und Bestand
**Status:** erledigt (PR #8) · **Abhängig von:** T-109

- Backend: `GET /api/v1/stores/:id/stock?q=&cursor=` (Produkt, Bestand, Mindestbestand, nächstes MHD); Einkaufspreis nur mit `report.finance` (wie T-107).
- App: Produktsuche, Kamera-Scan (`expo-camera`, EAN-13/EAN-8/Code128/QR) → `GET /products/by-barcode`, Produktdetail mit Bestand und Gebinden; Produkt anlegen/ändern für Rollen mit `product.write`.

Abnahmekriterien:
1. Test: Scan eines Karton-GTIN zeigt Faktor und Menge je Scan.
2. Test: unbekannter Barcode → Angebot „Produkt anlegen“ mit vorausgefülltem Barcode.
3. Integrationstest Bestandsliste: Kassierer sieht keinen Einkaufspreis, fremde Filiale → 403.

## T-111 · Kunden (Großhandel)
**Status:** erledigt (PR #9) · **Abhängig von:** T-109

- Backend: `GET/POST/PATCH /api/v1/customers` (Suche Name/Nummer/Matricule fiscal, Recht `customer.manage` zum Schreiben), `GET /customers/:id` mit offenem Saldo (`v_customer_balance`), Kreditlimit, Zahlungsziel, Kundengruppe/Preisliste.
- App: Kundenliste mit Suche, Kundendetail (Saldo, Limit, letzte Aufträge/Rechnungen), anlegen/ändern.

Abnahmekriterien:
1. Test: Geschäftskunde ohne Matricule fiscal → 400 mit verständlicher Meldung.
2. Test: Lagerist kann lesen, aber nicht ändern; Kassierer hat keinen Zugriff.

## T-112 · Aufträge, Lieferung und Rechnung in der App
**Status:** erledigt (PR #10) – Kriterium 3 (PDF Arabisch) im Gerätetest T-117 · **Abhängig von:** T-110, T-111

- Backend: `GET /api/v1/sales-orders?status=&customerId=&cursor=`, `GET /api/v1/invoices?customerId=&status=&cursor=`.
- App: Auftrag erfassen (Kunde wählen, Produkte scannen/suchen, Mengen, Preisvorschau), bestätigen (Kreditlimit-Meldung; Inhaber: Übersteuern mit Begründung), Kommissionierung/Lieferung per Scan (Teillieferung), Rechnung erzeugen.
- Lieferschein und Rechnung anzeigen, drucken und teilen (`expo-print` erzeugt PDF aus dem HTML des Servers, `expo-sharing`).

Abnahmekriterien:
1. Test: doppelt gesendete Lieferung (gleiche `clientOpId`) bucht einmal – auch bei Netzabbruch in der App.
2. Test: Kreditlimit-Antwort (409 `CREDIT_LIMIT`) zeigt Betrag/Limit; Übersteuern nur für Inhaber sichtbar.
3. Gerätetest: PDF der Rechnung zeigt Arabisch korrekt verbunden.

## T-113 · Lager: Wareneingang, Inventur, Verlust
**Status:** erledigt (PR #11) · **Abhängig von:** T-110

- App: Wareneingang per Scan (Menge, MHD, Charge), Inventur (Zählliste je Regal, Differenzbuchung), Verlust mit Pflicht-Begründung – über `/sync/push`.
- MHD-/Mindestbestand-Warnungen aus `/stores/:id/stock-alerts` als Liste.

Abnahmekriterien:
1. Test: Inventurdifferenz bucht `inventory_count` mit Vorzeichen.
2. Test: Verlust ohne Begründung wird in der App verhindert (Server lehnt ohnehin ab).

## T-114 · Zahlungen und offene Posten
**Status:** erledigt (PR #12) · **Abhängig von:** T-111

- Backend: `POST /api/v1/customers/:id/payments` (bar, Scheck, Überweisung, Traite; Bezug auf Rechnung optional; Recht `payment.record`), `GET /customers/:id/statement` (Kontoauszug: Rechnungen, Gutschriften, Zahlungen, Saldo).
- App: Zahlung erfassen, Kontoauszug anzeigen/drucken.

Abnahmekriterien:
1. Test: Zahlung senkt Saldo; Zahlungen sind unveränderlich (Storno nur als Gegenbuchung).
2. Test: Kontoauszug-Summe = `customer_open_balance`.

## T-115 · Kasse (Abholverkauf)
**Status:** erledigt (PR #13) – Bondrucker (ESC/POS) folgt mit Hardware · **Abhängig von:** T-110

- Backend: Kassenverkauf auf `app.sales`/`sale_lines`/`payments` (fortlaufende Bonnummer je Kasse, idempotent über `client_op_id`, Lagerbuchung), Storno nur als Gegenbuchung mit Recht `sale.void`.
- App: Kassenbildschirm (Scan, Menge, Rabatt bis Kassierer-Limit, Bar/Karte, Rückgeld), Bon als HTML → Bondrucker (ESC/POS) folgt mit Hardware.

Abnahmekriterien:
1. Test: Bonnummern lückenlos je Kasse, auch bei gleichzeitigen Verkäufen.
2. Test: Rabatt über Limit nur mit Freigabe (`discount.approve`).

## T-116 · Benutzer, 2FA und Geräte in der App
**Status:** erledigt (PR #15) · **Abhängig von:** T-109

- App: Benutzer anlegen/ändern/deaktivieren (Regeln aus T-102/T-108), eigene 2FA einrichten (QR aus `otpauthUri`), Geräte des Mandanten anzeigen und sperren (`app.revoke_device`, Backend-Endpunkt ergänzen).

## T-118 · Großhandelspreis ohne Preisliste (Entscheidung Ahmed)
**Status:** erledigt (PR #17) – Variante (a), `db/012`

Befund aus T-115: `products.sale_price` ist laut Schema ein Bruttopreis (TTC, so rechnet die Kasse). `app.price_for` (db/003) nimmt ihn für Großhandelsaufträge ohne Preisliste aber als **Netto**preis – die TVA käme doppelt hinzu (z. B. 1,350 TTC → Rechnung 1,350 HT + 19 %).

Optionen: (a) Fallback rechnet aus dem Bruttopreis netto zurück (`round(sale_price × 10000 / (10000 + tax_rate_bp))`), (b) eigenes Feld „Großhandelspreis HT“ am Produkt, (c) Aufträge ohne Preisliste ablehnen.
Umsetzung als neue Migration; SQL-Test 008 (S2) und Integrationstests anpassen.

## T-117 · Gerätetest der App (Ahmed)
**Status:** offen · **parallel**

- Expo Go auf einem Android-Gerät, App aus `app/` mit `npx expo start` laden, Freischaltung gegen einen Test-Kundenserver, Anmeldung, Sprachwechsel ar/fr/en.
- Ergebnis (Fotos/Fehlermeldungen) an Claude; Befunde werden als Aufgaben erfasst.

## T-104 · Offline-Sync in der App
**Status:** offen · **Abhängig von:** T-109, T-113

- Lokale SQLite (verschlüsselt): Produkte, Barcodes, Bestand der eigenen Filiale, Sync-Queue.
- Buchungen offline erfassen (`client_op_id` = UUID v7), Push in Stapeln ≤ 500, Pull mit Cursor, WebSocket für Live-Updates.
- Abgelehnte Buchungen (`rejected`) sichtbar mit Grund.

Abnahmekriterien:
1. Test: 200 Buchungen offline, Verbindung wieder da → alle genau einmal auf dem Server (Idempotenz).
2. Test: zwei Geräte buchen offline auf dasselbe Produkt → Endbestand = Summe beider.

## T-106 · TTN/El Fatoora-Anbindung (vorbereiten)
**Status:** blockiert – offizielle TEIF-Spezifikation und Testzugang fehlen (Ahmed besorgt)

- Erst wenn Spezifikation vorliegt: TEIF-XML-Erzeugung, Signatur, Versand an TTN-Testumgebung, Statusrückmeldung in `sales_invoices.ttn_status`.
- Bis dahin: nur Schnittstelle `TtnClient` mit Fake-Implementierung für Tests.

---

# Betriebssicherheit und Skalierung (T-120 ff.)

Begründung, Stufenmodell und Prioritäten: [`docs/SCALING.md`](SCALING.md).
Befunde der Sicherheitsprüfung: [`docs/SECURITY.md`](SECURITY.md).

**Stufe A (T-120 bis T-127) soll vor dem zweiten Kunden fertig sein.** T-104
bleibt davor, weil der Pilotkunde den Offline-Sync fachlich braucht.

## T-120 · Rate Limit auf dem Kundenserver
**Status:** offen · **Schwere:** hoch · **Stufe:** A

Der Lizenzserver hat einen Begrenzer, der Kundenserver keinen. `POST /auth/challenge`
ist unbegrenzt; bei 10 000 offenen Einträgen antwortet der Challenge-Speicher mit 429
für **alle** Geräte im Laden. Jemand im WLAN kann damit die Anmeldung lahmlegen.

- Begrenzung je Absender-IP **und** je Gerät für `/auth/challenge`, `/auth/login`, `/auth/refresh`.
- Der Challenge-Speicher darf nie mehr als eine feste Zahl Einträge **je Gerät** halten.
- Anmeldeversuche mit unbekannter E-Mail zählen gegen die IP, nicht ins Leere.

Abnahmekriterien:
1. Test: 200 Challenge-Anfragen von einer IP → ab Grenze 429, ein **anderes** Gerät kann sich weiterhin anmelden.
2. Test: 50 Anmeldeversuche mit unbekannter E-Mail → Begrenzung greift, Antwortzeit bleibt gleich (kein Aufzählen).
3. Grenzen konfigurierbar, Vorgaben im Installer dokumentiert.

## T-121 · Security-Header und Body-Limit
**Status:** offen · **Schwere:** mittel · **Stufe:** A

- `helmet` oder gleichwertig: HSTS, `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`.
- Body-Limit **bewusst setzen**. Heute gilt die Express-Vorgabe von 100 kB, während der Import per Zod 5000 Zeilen (~2,5 MB) erlaubt. Eines von beidem ist falsch.

Abnahmekriterien:
1. Test: Antwort trägt alle vier Header.
2. Test: Import mit der **größten erlaubten** Zeilenzahl geht durch; eine Zeile mehr wird mit 413 abgewiesen, nicht mit einem Absturz.

## T-122 · Verschlüsselte Tagessicherung mit Rückspielprobe
**Status:** offen · **Schwere:** hoch · **Stufe:** A

Eine Sicherung, die nie zurückgespielt wurde, ist keine Sicherung.

- Täglich `pg_dump`, verschlüsselt, auf die externe SSD; zwei Platten im Wechsel.
- `keys/store-jwt.key` gehört **in die Sicherung** (sonst sind alle 2FA-Geheimnisse verloren, siehe T-126).
- **Wöchentlich automatisch** in eine Wegwerf-Datenbank zurückspielen und prüfen, dass die Migrationsprüfsummen und ein paar Kennzahlen stimmen.
- Alter der letzten erfolgreichen Sicherung und der letzten erfolgreichen Probe lokal sichtbar.

Abnahmekriterien:
1. Test: Sicherung erstellen, in leere DB zurückspielen, Rechnungssummen und Bestand stimmen überein.
2. Test: beschädigte Sicherungsdatei → Probe schlägt fehl und meldet es, statt stillzuschweigen.

## T-123 · Installer für den Kundenserver
**Status:** offen · **Schwere:** hoch · **Stufe:** A · **Abhängig von:** T-122

Ein Befehl richtet einen Laden ein: PostgreSQL, Rollen und Passwörter erzeugen,
Migrationen anwenden, Dienst einrichten, TLS im LAN, USV-Abschaltung (`nut` oder
`apcupsd`), Sicherung einschalten, 4G-Fernwartung absichern.

Abnahmekriterien:
1. Auf einem frischen Linux läuft die Einrichtung ohne Handgriffe durch und die App meldet sich von einem Gerät an.
2. Kein Geheimnis im Repo; alle erzeugt und mit Modus 0600 abgelegt.
3. Bei leerer USV fährt der Server herunter, bevor der Strom ausgeht.

## T-124 · Abhängigkeits-Scans und Lockfiles
**Status:** offen · **Schwere:** mittel · **Stufe:** A

- `npm audit` in `scripts/test-all.sh`, Schwelle `high`.
- Dependabot oder gleichwertig für `backend/` und `app/`.
- `app/` hat **keine** `package-lock.json` → Installationen sind nicht reproduzierbar. Nachziehen.
- `license-server/` und `shared/` bleiben ohne Pakete (Regel 9).

Abnahmekriterien:
1. CI schlägt bei einer bekannten Lücke der Stufe `high` fehl.
2. `npm ci` funktioniert in `backend/` **und** `app/`.

## T-125 · Strukturierte Logs
**Status:** offen · **Schwere:** mittel · **Stufe:** A

Heute nutzen drei Dateien überhaupt einen Logger. Das Format jetzt festlegen, damit
T-129 später nichts umbauen muss.

- JSON je Zeile: Zeitstempel, Stufe, Ereignis, `tenant_id`, `device_id`, Dauer, Fehlercode.
- **Niemals** personenbezogene Daten, Tokens, Passwörter, Beträge einzelner Kunden.
- Lokaler Ringpuffer mit fester Größe, damit die Platte nicht vollläuft.

Abnahmekriterien:
1. Test: eine fehlgeschlagene Anmeldung erzeugt genau einen Eintrag, ohne E-Mail und ohne Token.
2. Test: Ringpuffer überschreibt alte Einträge statt zu wachsen.

## T-126 · Secret Rotation: JWT und TOTP entkoppeln
**Status:** offen · **Schwere:** mittel · **Stufe:** A

Heute wird der TOTP-Schlüssel aus dem privaten JWT-Schlüssel abgeleitet
(`deriveTotpKey`). Folge: Der JWT-Schlüssel lässt sich **nie** drehen, und geht er
verloren, sind alle gespeicherten 2FA-Geheimnisse unlesbar. Dazu ist der Standardpfad
relativ – ein anderer Arbeitsordner erzeugt stillschweigend einen neuen Schlüssel.

- Eigener TOTP-Schlüssel, unabhängig vom JWT-Schlüssel, beide drehbar.
- Pfad als **Pflicht-Umgebungsvariable**, absolut; fehlt sie, startet der Dienst nicht.
- Fehlt eine erwartete Schlüsseldatei, **Abbruch mit klarer Meldung** statt neuem Schlüssel.
- Der Inhaber kann 2FA eines Mitarbeiters zurücksetzen (mit Audit-Eintrag).

Abnahmekriterien:
1. Test: JWT-Schlüssel drehen → alte Access-Tokens ungültig, gespeicherte 2FA-Geheimnisse **weiterhin** nutzbar.
2. Test: Start ohne gesetzten Pfad schlägt fehl; Start mit fehlender Datei bricht ab und erzeugt keinen neuen Schlüssel.

## T-127 · Rechteprüfung explizit machen
**Status:** offen · **Schwere:** niedrig, aber strukturell · **Stufe:** A

4 von 54 Routen haben keinen Rechte-Dekorator (`GET license/status`, `GET /me`,
`POST /me/2fa/setup`, `POST /me/2fa/confirm`). Sie sind heute korrekt, weil sie nur
auf `ctx.userId` arbeiten – aber ihre Sicherheit entsteht daraus, dass **nichts**
dasteht. Eine neue Route in `me.controller.ts` wäre still für alle Rollen offen.

- Sprechender Marker `@AnyRole()` für „jeder angemeldete Nutzer, nur eigene Daten".
- Test, der **jede** Route ohne `@RequirePermission`, `@Public` oder `@AnyRole` durchfallen lässt – dieselbe Idee wie `db/tests/000_isolation_invariants_test.sql`, nur für die API.

Abnahmekriterien:
1. Test zählt alle Routen und meldet jede ohne Marker namentlich.
2. Eine testweise eingefügte Route ohne Marker lässt die CI fehlschlagen.

## T-128 · Outbox: Wiederholung, Giftschlange, Altersmetrik
**Status:** offen · **Schwere:** mittel · **Stufe:** B

Der Worker holt Ereignisse mit `SKIP LOCKED` ab, aber es gibt keinen
Wiederholungspfad mit wachsendem Abstand, keine Ablage für dauerhaft
fehlschlagende Ereignisse und keine Kennzahl „Alter des ältesten unverarbeiteten
Ereignisses". Fällt der Worker aus, merkt es niemand. Voraussetzung für Webhooks
(TTN) und für T-129.

Abnahmekriterien:
1. Test: ein Ereignis, dessen Verarbeitung dreimal scheitert, landet in der Giftschlange und blockiert die anderen nicht.
2. Test: Altersmetrik ist abfragbar und steigt, wenn der Worker steht.

## T-129 · Gesundheitsmeldung an den Lizenzserver
**Status:** offen · **Schwere:** hoch ab Stufe B · **Abhängig von:** T-125, T-128

Jeder Kundenserver meldet stündlich: Version, freier Speicherplatz, Alter der
letzten erfolgreichen Sicherung **und Rückspielprobe**, Alter des ältesten
unverarbeiteten Outbox-Ereignisses, Fehlerzahl seit der letzten Meldung.
**Keine Geschäftsdaten.** Im Portal eine Liste, die rote Läden oben zeigt.

Abnahmekriterien:
1. Test: Meldung enthält keine personenbezogenen Daten und keine Beträge.
2. Test: bleibt die Meldung aus, erscheint der Laden nach einer Schwelle als „nicht erreichbar".

## T-130 · Flottenaktualisierung mit Staffelung und Rücksprung
**Status:** offen · **Schwere:** hoch ab Stufe B · **Abhängig von:** T-123, T-129

Ab etwa 50 Läden kann niemand mehr Server einzeln anfassen. Signierte Pakete,
gestaffelte Verteilung (ein Laden → 10 % → alle), Gesundheitsprüfung nach der
Aktualisierung und **automatischer Rücksprung** auf die vorherige Version, wenn sie
fehlschlägt. Damit ist auch der Punkt „Rollback" erledigt: Migrationen bleiben nur
vorwärts (Regel 8), zurückgesprungen wird auf Anwendungsebene.

Abnahmekriterien:
1. Test: Aktualisierung mit absichtlich fehlerhafter Gesundheitsprüfung springt zurück und meldet es.
2. Test: ein nicht signiertes Paket wird abgelehnt.
3. Die Verteilung bricht ab, wenn in der ersten Staffel ein Laden rot wird.

## T-131 · Inventur gegen Zeitstempel statt Ladezeitpunkt
**Status:** offen · **Schwere:** mittel · **Stufe:** B

Die Zählung rechnet gegen den Bestand **beim Laden der Liste**. Wird währenddessen
gebucht, stimmt die Differenz nicht. Bisher mit „außerhalb der Öffnungszeiten
zählen" umgangen – das trägt bei 4 000 Läden nicht.

Abnahmekriterien:
1. Test: während einer offenen Zählung wird gebucht → die Differenz berücksichtigt die Buchung korrekt.
2. Test: zwei Geräte zählen gleichzeitig verschiedene Regale → keine gegenseitige Beeinflussung.

## T-132 · CSV-Import mengenbasiert
**Status:** offen · **Schwere:** niedrig · **Stufe:** B

Der Import verarbeitet 5000 Zeilen **einzeln** mit `SAVEPOINT` je Zeile, rund 15 000
Hin- und Rückwege. Die Fehlertoleranz je Zeile muss bleiben, der Weg dorthin nicht.

Abnahmekriterien:
1. Test: 5000 Zeilen in deutlich unter einer Minute, Fehler weiterhin zeilengenau gemeldet.
2. Test: eine fehlerhafte Zeile bricht die übrigen nicht ab (Verhalten unverändert).

## T-133 · Cloud-Spiegel aus der Outbox
**Status:** offen · **Stufe:** B/C · **Abhängig von:** T-128 · **Entscheidung Ahmed offen**

Der lokale Server schiebt seine Outbox-Ereignisse zusätzlich an einen zentralen
Spiegel, **nur Lesen, je Mandant getrennt verschlüsselt, freiwillig abschaltbar**.
Löst drei Dinge auf einmal: Sicherung außer Haus, Berichte über mehrere Filialen,
und den offenen Weg in die Cloud, ohne das Datenmodell anzufassen. Begründung in
`docs/SCALING.md`, Abschnitt 4.

Abnahmekriterien:
1. Test: ein Mandant kann die Daten eines anderen im Spiegel weder lesen noch entschlüsseln.
2. Test: Spiegel abgeschaltet → der Laden arbeitet unverändert weiter.
3. Test: Verbindung tagelang weg → nach Rückkehr ist der Spiegel vollständig, ohne Doppelungen.

## T-134 · Zweiter Lizenzserver
**Status:** offen · **Stufe:** C

Heute die einzige Stelle, deren dauerhafter Ausfall **alle** Kunden nach 14 Tagen in
den Nur-Lesen-Modus schickt.

Abnahmekriterien:
1. Test: Ausfall des ersten Servers → Kundenserver gleichen beim zweiten ab, ohne Eingriff.
2. Der Signierschlüssel bleibt offline; der zweite Server bekommt kein eigenes Signierrecht.

---

## Prüfprotokoll (Claude)

| Datum | Aufgabe | Ergebnis | Befund |
| --- | --- | --- | --- |
| 2026-11-01 | T-001 … T-004 | erledigt | Ausgangsstand: 33 SQL-Prüfungen, 26 Node-Tests grün |
| 2026-11-02 | T-101 (PR #1) | erledigt | CI 16/16 grün, 0 übersprungen (inkl. 11 NestJS-Integrationstests). Alle 5 Kriterien erfüllt. Befund Einkaufspreis-Sichtbarkeit → T-107. Positiv: Startreihenfolge-Fehler in Lizenz/Auth behoben. |
| 2026-11-02 | T-107 (PR #2) | erledigt | CI grün, alle 4 Kriterien erfüllt, Constraint-Name gegen DB verifiziert. Keine Befunde. |
| 2026-11-02 | T-102 (PR #3) | erledigt (nachträglich geprüft) | Ohne vorherige Prüfung gemergt. CI grün, alle 3 Kriterien erfüllt. Befunde: 2FA ohne Fehlversuch-Zählung durchprobierbar, Einrichtung durch Ersteller, letzter Inhaber, gemischte Filialen → T-108. |
| 2026-11-03 | T-103 (PR #4) | zurück an Agent | CI grün, aber nur Logik getestet. Blockierend: keine Zufallsquelle für Schlüsselerzeugung auf dem Gerät, RTL erst nach Neustart, App-Typprüfung fehlt in CI. Dazu i18n, Fehlerbehandlung, HTTPS. |
| 2026-11-03 | T-109 (PR #7) | erledigt (von Claude umgesetzt) | CI 21/21. Lizenzbanner bisher auf der Startseite; jeder neue Bildschirm (T-110 ff.) übernimmt ihn und graut im Nur-Lesen-Modus Schreibaktionen aus. |
| 2026-11-03 | T-110 (PR #8) | erledigt (von Claude umgesetzt) | CI fand: fremde Filiale lieferte für Mandant B eine Liste mit Bestand 0 → jetzt 404. Neu: gemeinsame Sitzung (`src/device/session.ts`), Lizenzbanner auf jeder Seite. Kamera nur auf echtem Gerät prüfbar (T-117). |
| 2026-11-03 | T-111 (PR #9) | erledigt (von Claude umgesetzt) | Lesen mit `sales.order` (Lagerist), Schreiben mit `customer.manage`, Kassierer 403. Kundengruppen/Preislisten nur anzeigen; Pflege folgt im Backoffice. |
| 2026-11-03 | T-112 (PR #10) | erledigt (von Claude umgesetzt) | Wiederholte Sendung nutzt dieselbe clientOpId nur bei gleichem Inhalt (sonst würde der Server still den alten Vorgang liefern). Entwürfe können noch nicht storniert/geändert werden; Gutschrift nur über API → später Backoffice. |
| 2026-11-03 | T-113 (PR #11) | erledigt (von Claude umgesetzt) | Inventur rechnet gegen den Bestand beim Laden der Liste (Hinweis: außerhalb der Öffnungszeiten zählen); Zählliste max. 100 Positionen je Laden → Regal-Filter nutzen. Einstandspreis beim Wareneingang folgt mit dem Belegleser. |
| 2026-11-04 | T-114 (PR #12) | erledigt (von Claude umgesetzt) | Neue Migration 009 (Prüfsumme eingetragen). Zahlung erfassen zusätzlich per RLS auf Inhaber/Filialleiter begrenzt. Offene Posten je Rechnung (Zuordnung Zahlung→Rechnung, Fälligkeit/Mahnung) folgt bei Bedarf. |
| 2026-11-04 | T-115 (PR #13) | erledigt (von Claude umgesetzt) | CI fand: Kassierer sieht Geräte ohne Filiale nicht (RLS), Bon nach Verkauf nicht gefunden – behoben. Neu entdeckt: Großhandelspreis-Fallback brutto/netto, siehe T-118. |
| 2026-11-05 | Kommentare (PR #14) | erledigt | Kommentarregeln aus AGENTS.md auf T-109–T-115 angewendet; falsch platzierte pull-Doku korrigiert. |
| 2026-11-05 | T-116 (PR #15) | erledigt (von Claude umgesetzt) | Befund: lokal gesperrtes Gerät blieb bis zu 15 min mit gültigem Access-Token nutzbar – Guard prüft jetzt jede Anfrage (db/011). |
| 2026-11-05 | UI-Bausteine (PR #16) | erledigt | Gemeinsame Komponenten, Kasse in Hook + Komponenten zerlegt (234 → 57 Zeilen), keine Verhaltensänderung. |
| 2026-11-05 | T-118 (PR #17) | erledigt | Entscheidung Ahmed: Variante (a). Bestehende Aufträge/Rechnungen bleiben unverändert (Preise werden beim Anlegen gespeichert). |
| 2026-11-05 | T-119 (PR #18) | erledigt (von Claude umgesetzt) | Auf Wunsch von Ahmed vor T-104. Nur CSV (Excel: „CSV UTF-8“); direktes .xlsx folgt mit dem Backoffice. Max. 5000 Zeilen je Datei. |
| 2026-11-03 | T-108 (PR #5) | erledigt (von Claude umgesetzt) | CI 18/18 grün. Lücke bei gemischten Filialen (RLS verbirgt fremde Zuordnungen) während der Umsetzung durch CI gefunden und behoben. |
| 2026-11-03 | T-105 (PR #6) | erledigt (von Claude umgesetzt) | CI 19/19 grün beim ersten Lauf. Dokumente als HTML statt PDF (Arabisch), begründet in PR. |
| 2026-11-03 | T-103 (PR #4) | erledigt (Befunde von Claude behoben) | CI 21/21 inkl. App-Typprüfung. Gerätetest offen (T-117). App-Plan T-109–T-117 angelegt. |
| 2026-12-06 | Sicherheitsprüfung (PR #21) | abgeschlossen | Gegen echte PostgreSQL geprüft, nicht aus dem Code gelesen. Angriffsseite in gutem Zustand: SQL-Injection, Authentifizierung, Rechte, Validierung, Output-Encoding, Least Privilege, Idempotenz und Audit-Log alle belegt. Neuer Invariantentest (I1–I8) prüft Regeln über **alle** Tabellen; gegen vier absichtlich eingebaute Lücken verifiziert. Befunde SEC-1 bis SEC-5 → T-120 ff. |
| 2026-12-20 | Skalierungsanalyse (PR #21) | abgeschlossen | Ahmed nennt als Ziel 100 000 **Mitarbeiter** über alle Läden ≈ 4 000 Läden. Kernbefund: die Last je Server bleibt unverändert winzig, das Risiko liegt in der Flotte (Aktualisierung, Überwachung, Sicherung, Rücksprung). 22 Punkte geprüft: 10 erledigt, 4 teilweise, 7 fehlen, 1 entfällt. Stufenmodell und Empfehlung zur Datenhaltung in `docs/SCALING.md`; Entscheidung Datenhaltung bleibt bei Ahmed (T-133). |
