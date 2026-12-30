# BuildPro

BuildPro is a Flutter contractor-management app with a Node.js/Express REST API
and MySQL persistence. The mobile UI includes an explicitly labelled preview;
preview figures are presentation-only and are never submitted to the API.

## Run the Android app

1. Install Flutter dependencies with `flutter pub get`.
2. Start the API and MySQL database (see below).
3. Run the app with your API origin:

   ```powershell
   flutter run --dart-define=API_BASE_URL=https://your-api.example.com
   ```

The app requires HTTPS for a deployed API. For Android Emulator development,
use a trusted local HTTPS endpoint or configure a narrowly scoped development
network-security exception; do not enable cleartext traffic globally.

## Run the API

Requirements: Node.js 20+, MySQL 8.0+.

1. Create a database user with access to the `buildpro` database and apply
   `backend/database/schema.sql`.
2. Copy `backend/.env.example` to `backend/.env`; set a random `JWT_SECRET`
   (at least 32 characters) and the MySQL credentials.
3. From `backend/`, run `npm install`, then `npm start`.
4. Check `GET /api/health`.

The API stores passwords as bcrypt hashes and issues 12-hour bearer tokens.
Tokens are stored by the Android app using platform-backed secure storage.
Password reset delivery returns an explicit service-unavailable response until
an SMS/email provider is configured.

## API contract

- `POST /api/auth/register` — `{ "name", "mobile", "password" }`
- `POST /api/auth/login` — `{ "mobile", "password" }`
- `POST /api/auth/forgot-password` — currently reports that delivery is not configured
- `GET /api/dashboard` — live summary, sites, transactions, activity and alerts
- `GET /api/analytics` — monthly expense, purchase and attendance totals for the last 12 months
- `GET /api/modules/:slug` — up to 100 records for an authenticated module
- `POST /api/modules/:slug` — persist a module record as JSON

Supported module slugs are defined in `backend/src/routes/modules.js`. Each
record is scoped to its authenticated owner. The first implementation keeps
module-specific fields in a MySQL JSON column while indexing common fields
(module, date, amount and status) for dashboard summaries.

Dashboard figures are computed from persisted attendance, expense, rental,
payment and project records. No production statistics are hardcoded. Map tiles
and outbound document generation require provider credentials/integrations and
are not enabled by the preview UI.
