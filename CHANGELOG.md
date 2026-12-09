# Changelog

## 2.10.2
- Tagebuch-Ansicht: Hat ein Tag eine Tour mit Fotos, bleibt die Tour die grosse Karte – der Tagebuch-Eintrag erscheint als schlanke Zeile darunter (vorher verdrängte das Tagebuch-Foto die Tour)

## 2.10.1
- Fehler behoben: Nach „Datum ändern“ blieb der Eintrag am alten Tag als Kopie stehen
- Eintrag löschen entfernt Fotos nur noch, wenn kein anderer Eintrag sie verwendet
- Story: Collage aus 2–4 Fotos und „Als Serie teilen“ (mehrere Story-Bilder auf einmal)

## 2.10.0
- Neue persönliche Sticker in 3D: Helm mit verspiegeltem Iridium-Visier (geschlossen) bzw. hochgeklappt mit Gesicht, orange-schwarz-weisser Lederkombi, schwarze Handschuhe (Peace, OK, Daumen hoch) – plus 3D-Gipfel, Gipfelkreuz, Wanderschuh, Töff, Pass, Sonne und Bass

## 2.9.0
- Story-Editor neu: Titel frei eingeben, Farbe/Grösse/GROSS wählen und mit dem Finger verschieben (oder Oben/Mitte/Unten); Sticker ebenfalls verschiebbar
- Datum, Schritte und jede andere Angabe einzeln ein-/ausblendbar, HOWEVERTO.ME optional, Bild wählbar (auch ohne Foto)
- Text in der Story bearbeiten und „Text vorschlagen“
- Tagebuch: Eintrag löschen und Datum ändern (rückwirkend verschieben, bestehender Eintrag am Zieltag wird ergänzt), „Text vorschlagen“

## 2.8.0
- Headset: Sobald sich das gewählte Bluetooth-Headset (z. B. im Helm) verbindet, startet das Radio oder die Motorrad-Tour (Einstellungen → Moto-Start). Ist die App geschlossen, erscheint eine Benachrichtigung mit „▶ Radio“ / „🏍 Moto-Tour“
- Headset getrennt → Radio stoppt (spielt nicht aus dem Handy-Lautsprecher weiter)

## 2.7.0 (Durchsicht)
- Schneller: Tagebuch lädt nur noch geänderte Touren neu, Tour-Statistiken werden zwischengespeichert (flüssiger bei vielen/langen Touren und während der Aufzeichnung)
- Upload: Fotos werden für die Webseite auf max. 2000 px verkleinert (im Hintergrund) – deutlich schnellerer Upload; eine Verbindung für alle Anfragen
- Ortsnamen: Anfragen an OpenStreetMap nacheinander (max. 1/s) – vorher kamen oft keine Orte zurück, darum waren Texte und Tags oft allgemein
- Textvorschlag erwähnt Rundtour bzw. Zielort
- Motorrad-Aufzeichnung: passende Benachrichtigung, GPS-Einstellungen fürs Tempo
- Kleinere Aufräumarbeiten

## Plugin 1.9.1
- Lightbox-Fix bremst die Seite nicht mehr (gebündelt statt bei jeder Änderung)
- Startseiten-Karte: Daten dürfen 10 Min. im Browser zwischengespeichert werden; Revisionen/Autosaves leeren den Karten-Cache nicht mehr

## 2.6.3
- Fotos werden beim Hinzufügen auf max. 2500 px verkleinert (spart grob drei Viertel Speicher, Webseite bekommt ohnehin max. 2000 px)
- Tagebuch: Galerie-Fotos werden jetzt ebenfalls als Kopie in die App geholt (vorher nur verknüpft) – auch bei älteren Einträgen beim nächsten Öffnen

## 2.6.2
- Touren ohne Foto erscheinen im Tagebuch als schlanke Zeile statt als grosse Karte
- Kalender: Tag mit Touren/Einträgen wird gefiltert angezeigt (× zum Aufheben, „Eintrag“ für einen schnellen Tagebuch-Eintrag); leerer Tag öffnet direkt einen neuen Eintrag

## 2.6.1
- Fotos sortieren: in der Tour gedrückt halten und ziehen – das erste Foto ist das Beitragsbild, die Reihenfolge gilt auch für die Galerie auf der Webseite (nach „Beitrag aktualisieren“)
- „Mit Webseite abgleichen“ findet auch Beiträge, die später geschrieben wurden (Suche nach Ortsnamen im Titel, ±60 Tage)

## 2.6.0
- Tags für die Webseite: neues Feld „Tags“ in der Tour; „Texte vorschlagen“ füllt es automatisch (Gipfel/Orte, Wandern/Motorrad/Urlaub, Berge, Schweiz)
- Beim Hochladen/Aktualisieren werden die Tags gesetzt; fehlende Tags legt die App auf der Webseite an

## 2.5.1
- Fehler behoben: Nach dem Hochladen zeigte das Tagebuch einen veralteten Stand der Tour (ohne Titel, Strecke, „privat“). Die Liste lädt sich jetzt bei jeder Änderung automatisch neu
- Abgleich mit der Webseite liest jede Tour frisch, statt einen alten Stand zurückzuspeichern; bei Verbindungsfehlern wird keine Verknüpfung mehr gelöscht
- Gelöschtes und erneut übernommenes Training wird wieder korrekt gespeichert

## 2.5.0
- GPX über „Teilen → Unterwegs“: aus Samsung Health (oder jeder anderen App) die GPX-Datei direkt an die App schicken – sie wird automatisch der passenden Tour (gleiche Zeit) zugeordnet, sonst als neue Tour angelegt
- Texte vorschlagen öffnet nicht mehr automatisch das Instagram-Fenster (Knopf „Instagram-Text“ bleibt)

## 2.4.5
- Nach dem Übernehmen eines Samsung-Health-Trainings ohne Strecke fragt die App direkt nach der GPX-Datei – danach erscheinen Karte und Höhenprofil sofort
- Bestätigung mit Distanz und Aufstieg, wenn eine GPX-Datei übernommen wurde
- „0 Schritte“ wird nicht mehr angezeigt; Gesamtzeit nur, wenn sie von der Gehzeit abweicht

## 2.4.4
- Samsung-Health-Trainings bringen jetzt ihre GPS-Strecke mit (Health Connect, beim ersten Mal fragt Android nach der Freigabe) – inkl. Höhenkorrektur swisstopo
- Fehlende Distanz/Kalorien werden aus den Einzelmessungen während des Trainings ergänzt
- Hinweis, wenn ein Training keine Strecke hat (dann GPX über ⋮ hinzufügen)
- Textvorschlag: keine Leerzeile mehr zwischen Zwischenüberschrift und Absatz

## 2.4.3
- Samsung-Health-Training übernehmen: Bei einem Training geht es jetzt direkt weiter zur Tour (Text, Fotos, Beitrag erstellen) – vorher blieb man in der Liste hängen
- Schon übernommene Trainings sind antippbar und öffnen ihre Tour
- Mehrere Trainings: zurück ins Tagebuch mit Hinweis

## 2.4.2
- Samsung-Health-Import: Auch Trainings älter als ca. 30 Tage vor der ersten Freigabe lassen sich jetzt importieren (neue Erlaubnis „Vergangene Daten lesen“ in Health Connect)
- Hinweis mit Knopf „Ältere Daten freigeben“, solange die Erlaubnis fehlt

## Plugin 1.9.0
- Beiträge aus der App bekommen unten automatisch den Block „Aktuellste“ (3 neueste Beiträge) und „Kategorien“ – im Stil deiner eigenen Beiträge

## 2.4.1
- Fehler behoben: Eine gelöschte Tour kam wieder. Android hatte beim Wiederherstellen der App den alten Widget-Klick („MOTO“/„Start“) nochmals ausgeführt und so eine neue Tour angelegt
- Gelöschte Touren können auch durch ein verspätetes Speichern der Aufzeichnung nicht mehr zurückkommen

## 2.4.0
- Eingebautes Radio: „Radio sunshine live“ läuft direkt in der App – ohne Radio-App und ohne Play-Taste
- Startet mit der Motorrad-Tour (Widget „🏍 MOTO“), spielt bei gesperrtem Bildschirm weiter, Play/Stopp in der Benachrichtigung
- Radio-Leiste in der Aufzeichnung mit laufendem Titel; stoppt beim Beenden der Tour
- Verbindet sich nach Funklöchern und Tunnels selbst neu
- Sender wählbar (u. a. sunshine live Schweiz, Techno, House, Classics), Qualität „Sparsam“ für mobile Daten, eigene Stream-Adresse möglich
- Die bisherige Lösung (Radio-App öffnen + Play) bleibt als Alternative

## Plugin 1.8.0
- Alle bestehenden Beiträge zeigen ihre Bildergalerie im Unterwegs-Stil („Bilder von unterwegs · N Momente“, Diashow, Lightbox)
- Neuer Shortcode `[unterwegs_galerie ids="…"]` für Beiträge ohne Elementor
- Weltkarte „Wo ich schon war“: neue Touren bekommen automatisch einen Punkt und eine Kachel

## 2.3.1
- Moto-Start: Radio automatisch abspielen – die App drückt nach einstellbarer Zeit „Play“ (wie die Play-Taste am Kopfhörer)

## 2.3.0
- Widget zeigt Prüfungen: 📍 GPS und 🔋 Hintergrund (grün = bereit, gelb = Handlungsbedarf); Tipp darauf öffnet die Prüfung
- Neue Seite „Bereit für die Tour?“ mit „Beheben“-Knöpfen (GPS, Standort-Freigabe, Akku-Optimierung, Mitteilungen)
- Moto-Start: Knopf „🏍 MOTO“ im Widget startet eine Motorrad-Tour und öffnet deine gewählten Apps (z. B. Radio und Blitzer)
- Moto-Start-Apps in den Einstellungen wählen, sortieren und testen
- Widget ist jetzt zweizeilig (4×2)

## 2.2.0
- Schutz vor Überschreiben: Vor dem Aktualisieren prüft die App, ob der Beitrag in WordPress geändert wurde, und fragt nach (nur Daten aktualisieren / Text aus WordPress holen / überschreiben)
- Neue Einstellung pro Tour: „Text nur in WordPress bearbeiten“ – danach schickt die App nur noch Tourdaten und Fotos

## 2.1.0
- Neuer Bildschirm „Mit Webseite abgleichen“ (Menü ⋮ im Tagebuch): Vorschläge werden in der Tour gespeichert und gehen nicht mehr verloren
- Einzeln bestätigen (✓), verwerfen (✕), anderen Beitrag wählen oder alle auf einmal verknüpfen
- Touren mit Vorschlag zeigen „🔍 Beitrag gefunden“, auch in der Tour selbst

## 2.0.5
- Sicherung wird zuverlässig gemerkt (Rückfrage, wenn Android den Erfolg nicht meldet) – keine falsche Erinnerung mehr

## 2.0.4
- „Entwurf gespeichert“ hat jetzt einen Schliessen-Knopf; Ansehen/Bearbeiten schliessen das Fenster

## 2.0.3
- Filter-Chips neu gebaut: kein Überlauf und kein Abschneiden mehr (auch bei grosser Schrift)

## 2.0.2
- Einzelne Tour in der Zeitleiste als grosse Beitrags-Karte: Vorschaubild, Datum, Titel, Zahlen, Status
- Filter-Chips werden nicht mehr abgeschnitten

## 2.0.1
- Zwischenüberschriften werden sauber vom Absatz getrennt, auch ohne Leerzeile; **fett** in Überschriften entfernt
- Plugin 1.7.4: Text im Beitrag nicht mehr eingerückt (Theme-Abstand aufgehoben)

## 2.0.0
- Tagebuch und Touren in einer Zeitleiste: jeder Tag mit Eintrag, Fotos und Touren
- Filter: Wandern, Motorrad, Urlaub, Einträge, Auf der Webseite, Privat
- Jede Tour zeigt, ob sie online, Entwurf, mit eigenem Beitrag verknüpft oder privat ist (Status wird beim Herunterziehen aktualisiert)
- Ein „Neu“-Knopf für alles: schreiben, aufzeichnen, Samsung Health, GPX
- Neue Seite „Statistik“: Kilometer, Höhenmeter, Zeit, Schritte, Monatsbalken, Rekorde und alle Strecken auf einer Karte
- Galerie in der Tour zeigt zuerst nur Fotos aus der Tourzeit (umschaltbar auf ganzen Tag)
- GPX-Massenimport (z. B. 60 Relive-Dateien): Fortschritt, Duplikate erkennen, Art automatisch (Motorrad/Wandern), Höhen korrigieren
- Abgleich mit der Webseite: bestehende Beiträge finden und verknüpfen – die App ergänzt nur die Strecke, Text und Gestaltung bleiben
- Neue Beiträge alter Touren bekommen das Datum der Tour

## 1.9.1
- GPX zu einer Tour hinzufügen übernimmt Distanz, Höhenmeter und Zeit der echten Strecke; Schritte werden aus der Kadenz der GPX-Datei berechnet (Samsung Health)

## 1.9.0
- Längere Textvorschläge mit Zwischenüberschriften (## Überschrift) und **fett** im Beitrag
- Plugin 1.7.3: Steckbrief, Karte und Galerie sind gleich breit wie Text und Info-Leiste
- Plugin 1.7: Galerie im Bento-Look mit Einblend-Animation, Diashow im Story-Stil, Unschärfe-Hintergrund, Filmstreifen und „Auf der Karte zeigen“
- Plugin 1.6: eigene Bildergalerie mit Lightbox (Wischen, Pfeile, Bildunterschriften); Galerien auf der ganzen Seite öffnen nur noch einmal
- Beiträge sehen jetzt aus wie die eigenen: zweifarbige Überschrift, Tour-Steckbrief, schwarze Info-Leiste, grosser Anfangsbuchstabe, Fotogalerie (Plugin 1.5)
- Kategorien werden automatisch gesetzt: Wanderung / Motorrad Touren / Urlaub und Schweiz
- Neue Felder „Untertitel“ und „Highlight“ in der Tour

## 1.7.0
- Sicherung: Touren, Tagebuch, Fotos und Einstellungen als ZIP speichern, an Google Drive senden und wiederherstellen (Einstellungen → Sicherung)
- Erinnerung, wenn die letzte Sicherung älter als 7 Tage ist

## 1.6.0
- Startbildschirm-Widget „Unterwegs“: Tour mit einem Tipp starten, zeigt während der Aufzeichnung Distanz und Höhenmeter

## 1.5.0
- Neue Auswahl „Art“ pro Tour: Wandern, Motorrad oder Urlaub (für die Karte auf der Startseite)
- Plugin 1.4: veröffentlichte Touren erscheinen automatisch in der Karte auf der Startseite
- Projekt kann direkt in Android Studio geöffnet werden (Ordner android/ im Repository)
- Versionsnummer kommt aus pubspec.yaml (Name + Build)

## 1.4.0
- App-Versionierung: Version und Build in den Einstellungen
- Update-Prüfung: Die App meldet sich, wenn eine neue Version bereitsteht, und zeigt, was neu ist
- Unten wird nichts mehr von der Android-Navigationsleiste abgeschnitten
- Touren löschen per Menü oder Wischen, optional auch den Beitrag auf der Webseite
- Samsung-Health-Training direkt in einer Tour übernehmen
- „Neue Tour“ fragt: aufzeichnen, aus Samsung Health oder GPX importieren

## 1.3.0
- Design wie howeverto.me (Orange/Schwarz, Roboto Condensed)
- Eigene Sticker mit Töff-Helm für Stimmungen und Story-Bilder

## 1.2.0
- Import von Trainings aus Samsung Health (Health Connect)
- Import von GPX-Dateien, auch mehrere auf einmal (Relive, Komoot, Strava)
- Textvorschläge: ausführlich für die Webseite, kurz für Instagram mit max. 5 Hashtags

## 1.1.0
- Tagebuch mit Stimmung, Fotos des Tages aus der Galerie und Schritten
- Story-Bild zum Teilen in WhatsApp-Status und Instagram
- App-Sperre mit Fingerabdruck

## 1.0.0
- GPS-Tracking, Fotos mit Standort, Tourdaten, Upload als Beitrag auf howeverto.me
