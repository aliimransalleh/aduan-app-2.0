# Aduan App 2.0 — Reusable Geo-Located Asset Complaint Platform

A council-agnostic evolution of the MBSP E-Aduan prototype: same geo-matched citizen
complaint (Aduan) mechanics — citizens report issues against nearby CAFM assets, and the
report becomes a structured, SLA-tracked work order alongside IoT-sourced alerts in a
command-centre dashboard — but with branding and CAFM registry data pulled out into
config/seed instead of being hardcoded to one municipality. Any local council (or other
operator) stands up its own instance by swapping the seed data, not the code.

**Live:**
- Citizen app — https://aduan-app.my-agriconnect.workers.dev/
- Dashboard — https://aduan-app.my-agriconnect.workers.dev/dashboard

## How it's built

```
public/index.html       Citizen app — full-screen map + swipeable registry carousel →
                         complaint type → photo → submit → live status tracking
public/dashboard.html   Command-centre dashboard — live work-order queue, SLA
                         countdowns, filters, status drawer, asset registry tree
public/vendor/          MapLibre GL 4.7.1 (vendored, not a CDN dependency)
worker/index.js         Cloudflare Worker API (/api/complaints, .../:id, .../:id/advance)
                         — the only thing that holds the Supabase key
wrangler.toml           Worker + static-assets config
```

Both front ends are static, self-contained HTML/CSS/JS (no build step, no framework) that
call the Worker's `/api/*` endpoints. The Worker is the only piece with database
credentials — it talks to Supabase's REST API server-side and never exposes the key to
the browser.

The citizen app's first step is a store-locator-style picker: a real vector map fills the
screen with the council's registered assets as pins, and the CAFM registry rides a
swipeable carousel over it. Swiping a card flies the map to that asset; confirming one
enters the per-asset complaint flow. The shell is sized in `dvh` with safe-area insets, so
it fits one screen exactly on any phone without the page scrolling.

### Basemap

MapLibre GL (vendored in `public/vendor/`, not a CDN) rendering
[OpenFreeMap](https://openfreemap.org/)'s `positron` style. OpenFreeMap needs no API key,
is free for commercial use, sets no rate limits, and can be self-hosted — which is why it
was picked over the alternatives:

- **OSM's standard raster tiles** are fine for a prototype but OSMF's tile usage policy
  rules them out for a real deployment.
- **CARTO** basemaps now return watermarked "API KEY REQUIRED" tiles without an account.
- **MapTiler / Stadia / Thunderforest** have decent free tiers but require an API key,
  cap monthly views, and generally restrict commercial use — awkward for a template
  handed to different councils.

The muted `positron` style is deliberate: it keeps the basemap quiet so the asset pins and
the cards carry the screen. To change it, or to point at a self-hosted tile server, edit
the single `MAP_STYLE` constant in `public/index.html`.

### Backend (Supabase)

Project: **Smart City App** (`mqpmklocxrufdtctkcga`) — the same Supabase project as the
original MBSP prototype, but this app's tables live in their own **`aduan2` Postgres
schema** (not `public`) so the two products don't collide. PostgREST is configured to
expose both schemas (`pgrst.db_schemas = 'public, aduan2'`); the Worker sends an
`Accept-Profile` / `Content-Profile: aduan2` header on every request so it only ever
talks to this app's tables. If this app ever needs its own Supabase project, moving out
is just re-running `supabase/migrations/*` against a fresh project and dropping the
profile headers from `worker/index.js`.

CAFM registry hierarchy: `areas → zones → cafm_assets.street → cafm_assets`. Assets carry
real `lat`/`lon` coordinates, which is what the citizen map and the distance sorting run
on. (The older `map_x`/`map_y` percentage columns are retained as a fallback for assets
with no surveyed coordinate; a real rollout populates lat/lon from the council's GIS.)
Each asset carries a fixed `contractor` (the vendor already under contract for that asset
— not a free-text field on the ticket). Work orders are handed to a named internal `staff`
member (`assigned_staff_id`), who decides whether the asset's on-file contractor also
needs to attend (`contractor_required`) and is the one who closes the ticket out.

The seed migrations (`0003`, `0005`, `0007`) populate a **fictional demo town**
("Bandar Meranti") — not a real municipality — so this repo can be handed to any council
as a starting point without carrying another council's data. To stand up a real
deployment: replace those three seed migrations with the operating council's actual
areas/zones/assets/staff/contractors, and swap the placeholder council name and mark in
`public/index.html` / `public/dashboard.html` (search for "Pihak Berkuasa Tempatan").

Business logic lives in Postgres functions, callable via PostgREST RPC, so any future
client (not just these two apps) gets the same behaviour for free:

- `submit_complaint(...)` — merges into an existing open ticket on the same asset +
  complaint type if one exists (increments `report_count`); otherwise inserts a new row.
- `assign_staff(id, staffId, contractorRequired?)` — hands a ticket to an internal staff
  member; if the ticket was still unassigned this also advances it to the pipeline's
  "Assigned"/"Dispatched" stage in the same call, so a ticket can't sit "Assigned" with
  nobody actually assigned.
- `advance_status(id)` — moves a ticket to the next stage in its status pipeline
  (`acknowledged → assigned/dispatched → in_progress → resolved`), server-side, so the
  Worker doesn't need to know the pipeline rules.

RLS is currently wide open (anon read/write) since there's no auth layer yet — fine for
a demo, **not** production-safe as-is (see Known gaps below).

## Local development

```bash
npm install
npm run dev        # wrangler dev — serves the Worker + static assets locally
```

You'll need `SUPABASE_URL` and `SUPABASE_ANON_KEY` available locally — copy
`.dev.vars.example` to `.dev.vars` and fill them in (this file is gitignored).

## Deploying

```bash
npx wrangler secret put SUPABASE_URL
npx wrangler secret put SUPABASE_ANON_KEY
npm run deploy
```

Requires a Cloudflare API token with the "Edit Cloudflare Workers" template permissions
(`dash.cloudflare.com` → My Profile → API Tokens), exported as `CLOUDFLARE_API_TOKEN`.
A GitHub Actions workflow (`.github/workflows/deploy.yml`) auto-deploys on push to
`master` once `CLOUDFLARE_API_TOKEN` is set as a repo secret.

## Known gaps / not yet production-ready

- **No rate limiting or spam protection** on the public submit endpoint.
- **No auth** — RLS on `aduan_work_orders` allows anon read/write. Fine for a controlled
  demo link, not for a public rollout.
- **No multi-tenancy** — this is a single-council-per-deployment template, not a shared
  SaaS. Each council gets its own deployment (own `aduan2`-equivalent schema/project,
  own seed data), not a shared instance with a council selector.
- **Photos** are capped client-side (~1000px, JPEG q0.72, ~900KB) and stored inline as a
  `photo_data_url` column — fine for a prototype's data volume, would move to object
  storage (R2 / Supabase Storage) before any real launch.
- **Basemap tiles come from OpenFreeMap's public service.** That is licensed for this use
  (no key, commercial OK, no rate limit), so it's rollout-safe as-is — but it's still a
  third-party dependency, and a council that wants no external calls at all should
  self-host. Protomaps `.pmtiles` in R2 behind this same Worker is the natural route,
  and it stays inside R2's free tier for a Malaysia-sized extract.
- Deployed on the `workers.dev` subdomain — no custom domain configured yet.

## Provenance

Forked from the MBSP E-Aduan prototype (`Smart City/mbsp-aduan-app`) as of its
"Assign work orders to named staff, move contractor onto the asset" commit. See that
project's README/git history for the original architecture note and the reasoning
behind each schema decision (dedup logic, CAFM registry, staff-vs-contractor split).
