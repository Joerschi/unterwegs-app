# Unterwegs – Wander-App für howeverto.me

Android-App für Wanderungen: zeichnet die Route mit GPS auf (auch bei ausgeschaltetem Bildschirm), nimmt Fotos mit Standort auf, berechnet Distanz, Höhenmeter und Gehzeit und erstellt daraus einen Beitrag auf howeverto.me.

## App installieren

**APK herunterladen:** https://github.com/Joerschi/unterwegs-app/releases/latest/download/unterwegs.apk

Die Datei auf dem Handy öffnen. Android fragt einmal, ob der Browser Apps installieren darf: erlauben.
Bei jeder Änderung am Code baut GitHub automatisch eine neue Version (Reiter *Actions*).

## Versionen

- Die Versionsnummer steht in `pubspec.yaml` (`version: 1.4.0+1`); die Build-Nummer setzt GitHub automatisch (fortlaufend).
- Für eine neue Version: Nummer in `pubspec.yaml` erhöhen und oben in `CHANGELOG.md` einen Abschnitt `## x.y.z` ergänzen. Der Text erscheint im Release und in der App bei „Was ist neu“.
- Die App prüft beim Start, ob es eine neuere Version gibt (Einstellungen → Über die App).

## Webseite verbinden

1. Plugin installieren: Ordner `wordpress-plugin/unterwegs-touren` als ZIP unter *Plugins → Installieren → Plugin hochladen* hochladen und aktivieren.
2. Anwendungspasswort erstellen: *Benutzer → Profil → Anwendungspasswörter*.
3. In der App oben rechts (⚙) Adresse, Benutzername und Anwendungspasswort eintragen und testen.

## Funktionen

**Tagebuch (privat, nur auf dem Handy)**
- Ein Eintrag pro Tag: Text, Stimmung, Fotos aus der Galerie (die App zeigt die Fotos des Tages) oder der Kamera
- Touren des Tages und Schritte aus Samsung Health (über Health Connect)
- Suche, Kalender, Story-Bild zum Teilen in WhatsApp-Status oder Instagram-Story
- App-Sperre mit Fingerabdruck

**Touren**

- GPS-Tracking als Vordergrund-Dienst, mit Pause/Weiter
- Fotos mit Standort, Bildunterschrift, Titelbild
- Karte: swisstopo-Landeskarte oder OpenStreetMap
- Höhen werden in der Schweiz nach der Tour mit dem swisstopo-Höhenmodell korrigiert
- Schwierigkeit nach SAC-Skala (T1–T6)
- Upload als Entwurf oder direkt veröffentlicht; erneutes Hochladen aktualisiert den Beitrag
- Plugin zeigt Steckbrief, Karte mit Fotos, Höhenprofil und GPX-Download (`[unterwegs_tour]`)

## Tipps

- Akku-Optimierung für „Unterwegs“ ausschalten (Einstellungen → Apps → Unterwegs → Akku → Nicht eingeschränkt). Sonst kann Android die Aufzeichnung bei langen Touren beenden.
- Mitteilungen erlauben, dann siehst du während der Aufzeichnung die Benachrichtigung.
