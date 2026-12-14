# KIWi Consortium – Interaktive Datenbank

Vue 3 App, die die SQLite-Datenbank `kiwi.db` im Browser lädt und durchsuchbar macht.

Online: [https://db.projekt-kiwi.at](https://db.projekt-kiwi.at) (Projekt-Website: [https://projekt-kiwi.at](https://projekt-kiwi.at))

## Starten

```bash
npm install
npm run dev
```

Im Browser: [http://localhost:5173](http://localhost:5173)

## Filter

- **Schulstufe** – Volksschule, Sekundarstufe I, Sekundarstufe II  
- **Trägerorganisation** – FH OÖ, RISC, RISE2REALITY, SCCH  
- **Workshop** – nur Schulen anzeigen, die einen bestimmten Workshop anbieten  
- **Suche** – Freitext nach Schulname oder Ansprechperson (Name/E-Mail)

Klicken auf eine Schule zeigt Ansprechpersonen und zugeordnete Workshops.

## Build

```bash
npm run build
npm run preview   # Vorschau des Builds
```

Die Datei `public/kiwi.db` wird beim Build nach `dist/` übernommen.

## Partner-Portal (Supabase)

Der Tab „Partner-Portal“ lässt Konsortialpartner mit einem gemeinsamen Login (Benutzername `kiwi`) einloggen, ihre Organisation wählen und ihre Workshop-Termine selbst eintragen. Backend: Supabase (Postgres mit Row Level Security), Schema in `supabase/migrations/`.

```bash
cp .env.example .env.local   # URL und Publishable Key eintragen
npm run dev
```

Für den Build auf GitHub Pages müssen die Repository-Variablen `VITE_SUPABASE_URL` und `VITE_SUPABASE_PUBLISHABLE_KEY` gesetzt sein (siehe `.github/workflows/deploy-pages.yml`). Ohne sie zeigt der Tab einen Hinweis, der Rest der App läuft normal.
