# VertexStock Auto PWA

This is a static, mobile-first inventory app under `docs/`. It uses IndexedDB
for part records and the movement audit trail, stores resized JPEG photos as
local data URLs, and has no backend, account, network API, or subscription.
There are no seeded/demo inventory records.

## Deploy on GitHub Pages

1. Commit and push this repository to GitHub.
2. Open **Settings → Pages** for the repository.
3. Under **Build and deployment**, choose **Deploy from a branch**.
4. Choose the `main` branch and `/docs` folder, then save.
5. Wait for the Pages deployment and open the published HTTPS URL once while
   online. The service worker precaches the app shell; after that, the app
   opens offline on that device.

All app and service-worker URLs are relative, so a project site such as
`https://owner.github.io/repository/` works without a custom base-path build.
For a branch named something other than `main`, choose that branch in Pages.
GitHub Pages is static hosting; it does not store or synchronize inventory.

## Install on iPhone

1. Open the published HTTPS address directly in **Safari** (not an in-app
   browser) and let the first page load finish.
2. Tap **Share → Add to Home Screen**.
3. Keep the displayed name or change it, enable **Open as Web App** when the
   option is shown, then tap **Add**.
4. Launch VertexStock Auto from its new Home Screen icon. Safari standalone
   mode, safe-area padding, a dark status bar, and the touch icon are configured.

The first successful online load is needed to install the offline shell.
Inventory remains on that browser installation; clearing Safari website data,
removing the app, or device loss can remove it. Export and store JSON or CSV
backups somewhere separate from the phone regularly. A backup should be
exported before importing, since confirmed import replaces the local inventory
and movement log.

## Install on Android

Open the HTTPS Pages site in Chrome and use **Install app** / **Add to Home
screen** from the browser menu. Visit once online so the service worker caches
all app files.

## Local preview

Serve `docs/` from a local HTTP server (service workers do not run from `file:`
URLs), open its address, then use the Inventory screen. No build step or
package installation is required.

## Separate pages and source

- `index.html`: overview dashboard.
- `inventory.html`: searchable/filterable stock register.
- `part.html?id=...`: an individual part and its movement timeline.
- `part-form.html` and `movement.html`: independent add/edit and stock-action forms.
- `backups.html`: separate JSON/CSV import and export page.
- `styles.css`: shared mobile UI, manifest and iOS metadata.
- `js/db.js`: IndexedDB schema and atomic stock/audit transactions.
- `js/shared.js`: shared navigation, localization, and offline setup.
- `js/dashboard.js`, `js/inventory.js`, `js/part-detail.js`,
  `js/part-form.js`, `js/movement-page.js`, `js/backups-page.js`: page-specific
  behavior.
- `js/backup.js`: full-fidelity JSON and CSV import/export.
- `js/i18n.js`: Arabic (default), French, and English labels.
- `sw.js`: same-origin app-shell cache for offline launch.

To change the brand name, update the page title and iOS title in `index.html`,
the web-app `name`/`short_name` in `manifest.json`, and the `appName`
translation values in `js/i18n.js`.

Part status is stock-only (`in_stock`, `reserved`, `checked_out`); this app does
not implement online listings, a shopping cart, payment, or customer checkout.

## Supabase account setup

1. Create a free Supabase project.
2. Open **SQL Editor**, paste [`supabase-setup.sql`](./supabase-setup.sql), and run it.
3. In Supabase open **Project Settings → API** and copy the Project URL and public `anon` key.
4. Paste those values into `js/supabase-config.js`.
5. In Supabase open **Authentication → Providers → Email**, enable Email,
   turn **Confirm email** off, and save. New accounts can then sign in without
   an email verification step.
6. Deploy the PWA again. The app requires sign-in and isolates each account's
   parts and movements.

After the SQL setup and email-confirmation setting are configured, each signed-in
page synchronizes on opening, when connectivity returns, and after local inventory
changes. **Backups → Cloud sync** remains available for a manual refresh.
Internet is required for synchronization; the PWA remains usable from local
IndexedDB while offline.

Existing users created before disabling confirmation may still be unconfirmed.
Confirm those users manually in **Authentication → Users**; changing this
setting does not necessarily confirm previously registered accounts.

The login screen reads Supabase's public Auth settings and shows whether email
confirmation is still enabled. The app cannot change this project-level setting
using the public client key.
