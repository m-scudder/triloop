# Athevia Website

Public marketing and support website for Athevia — adaptive training for running, cycling and swimming.

## Pages

- `/` — homepage: the training week as a route along a 3D coast
- `/privacy/` — privacy policy for App Store Connect
- `/support/` — public support page for App Store Connect
- `/dashboard/` — private authenticated analytics dashboard backed by Supabase

## App Store download URL

Set `STORE` near the end of `index.html` (and its copy in `docs/index.html`):

```js
const STORE='',
```

While it is empty, the page shows Athevia as coming soon and collects launch emails. At launch, set it to `https://apps.apple.com/app/id6814065390`: both forms become "Download on the App Store" buttons.

## Launch waitlist

The signup form calls the Supabase function `join_waitlist()`, defined in `../supabase/migrations/20261224202026_launch_waitlist.sql`. Emails go to the `launch_waitlist` table, which visitors cannot read. View or export them in the Supabase Table Editor.

The Athevia Supabase project must be running, not paused, for signups to work.

## Hosting on Cloudflare

The site is served from `docs/` by a static-assets Worker named `athevia-website`, set up in `cloudflare.config.ts`.

```sh
cd website
npm install
npx cf auth login   # first time only
npm run deploy
```

- Home: `https://athevia.whomayank.com/`
- Privacy: `https://athevia.whomayank.com/privacy/`
- Support: `https://athevia.whomayank.com/support/`

Pushing to `main` deploys the site: Cloudflare runs `npm run deploy`. The Worker's root directory is `website`, and its build watch path is `website/*`, so changes to the app don't redeploy the site. `npx cf auth login` is only needed to deploy by hand.

### Old website repository

The site used to live in the `athevia-website` repository, which is now archived and keeps the site's earlier commit history. Nothing deploys from it. It published to `https://m-scudder.github.io/athevia-website/`, and that old copy may stay online until GitHub Pages is turned off there. App Store Connect uses the `athevia.whomayank.com` privacy and support URLs, the app has no links to the old address, and the dashboard's server code accepts only the new one.

## Content and screenshots

The homepage is `index.html`, with its styles and script inside, and `assets/scene.js`, the 3D coast (three.js r158). `assets/poster.jpg` and `assets/dawn.jpg` are stills of the coast, for browsers without 3D and for the last section. `assets/app-*.jpg` are simulator screenshots in the Night Ink look. `assets/og.jpg` is the link preview. Privacy, support and 404 use `assets/styles.css`. The Archivo font is self-hosted in `assets/fonts/`.

The week on the page is a real first week from the app. A missed session holds that sport for the next week, as `WeeklyAnalyser` does in the app, and the others can move up.

`docs/` is the publishing source. The root homepage, assets, privacy and support pages mirror it so either Pages source serves a complete site. Keep both copies in sync when editing.

Preview with `python -m http.server 8000 --directory docs`, then open `http://localhost:8000/`.


## Analytics dashboard

The analytics dashboard lives at `/dashboard/` and is served from `docs/dashboard/`.

The dashboard is connected to a JWT-protected Supabase Edge Function. Only users present in the server-side `analytics_admins` allowlist can read analytics or athlete plan data. Athlete drill-downs are derived from the latest immutable cloud backup revision and expose plan structure/completion without exposing GPS routes or free-form health text. See [ANALYTICS_DASHBOARD.md](ANALYTICS_DASHBOARD.md) for the architecture and security contract.
