HOT DOG SHOP BAR OLYMPICS — V3
================================

WHAT CHANGED IN V3
------------------
1. Step 4 is now Schedule & Assignments (planning view).
   - Each game has its own row/section.
   - Stations/boards/tables/courts are grouped by game.
   - Recommended, automatic, and manual assignments remain available.

2. Step 5 is now Live Tournament (execution view).
   - Each game has its own row/section.
   - Shows current station status, current matchup, queue, result entry, and QR access.
   - Result Review Queue remains separate and easy to monitor.

3. TV mode rebuilt around game rows.
   - Darts, Pool, Shuffleboard, Cornhole, and Beer Pong each appear separately.
   - Each station shows NOW PLAYING and UP NEXT.
   - Works from local state or Live Cloud state.

4. Payouts expanded.
   - Top 8 template added.
   - Unlimited Main Payout rows using + Add Another Position.
   - Existing percentage/fixed payout logic, side pots, game awards, and payout tracking retained.

5. New Step 9 — QR & Player Access.
   - Tournament QR.
   - Permanent station QR codes.
   - Team QR codes / team live schedule pages.
   - Printable station and team QR packs.
   - Live Cloud configuration and sync controls.

6. V3 Live Cloud / phone scoring.
   - Supabase-ready shared state.
   - Player phones can submit scores from a hosted V3 URL.
   - Submissions appear in the organizer Result Review Queue.
   - Organizer must approve/reject results before they become official.
   - TV and player views can read the live tournament state.

FILES
-----
index.html            Main application.
cloud_config.js       Public Supabase project URL + anon key for hosted use.
supabase_setup.sql    Run once in Supabase SQL Editor.
V3_TEST_CHECKLIST.txt Suggested test sequence.

LOCAL TESTING
-------------
Open index.html in Chrome or Edge. Local V3 works without Supabase.
Your tournament is saved in browser localStorage. PDF rule uploads remain in IndexedDB.

LIVE CLOUD SETUP
----------------
1. Create a Supabase project.
2. Open the Supabase SQL Editor.
3. Run the full contents of supabase_setup.sql once.
4. Find your Supabase Project URL and anon/public key.
5. Edit cloud_config.js:

   window.BAR_OLYMPICS_CLOUD = {
     enabled: true,
     url: 'https://YOURPROJECT.supabase.co',
     anonKey: 'YOUR_ANON_PUBLIC_KEY'
   };

   IMPORTANT: NEVER put a service_role key in this file.

6. Host index.html and cloud_config.js together on the same public HTTPS website.
   A static host such as GitHub Pages, Cloudflare Pages, Netlify, or similar is suitable.

7. Open the hosted organizer app.
8. In Step 9:
   - Choose Live Cloud — Supabase.
   - Generate Tournament Code + Organizer Secret.
   - Click Publish / Sync Now.
   - Enter the hosted app URL under Public Access if it is not already in Setup.

9. Generate/print QR codes.

HOW THE LIVE QR SYSTEM WORKS
----------------------------
STATION QR:
A permanent QR identifies a station such as Darts Board 2. When scanned, the hosted
app loads the shared tournament and resolves whichever match is currently assigned to
that station. The same printed QR can therefore be reused throughout the event.

MATCH QR:
A QR from a specific task opens that task's scoring page directly.

TEAM QR:
A team QR opens the team's mobile page showing active matches and upcoming assignments.

RESULT FLOW:
Player submits score -> Supabase submission queue -> organizer review queue -> organizer
approves/rejects -> official tournament state syncs -> standings/schedule/TV refresh.

SECURITY MODEL
--------------
The Supabase anon/public key is intentionally client-side. Direct table access is revoked.
The browser calls SECURITY DEFINER RPC functions instead.

The Organizer Secret is NOT placed in cloud_config.js and should remain only on the
organizer's browser/device. It is required for publishing tournament state, reading
pending submissions, and reviewing submissions.

Player score submissions are never automatically official. The organizer must approve
them. This limits the impact of accidental or malicious score submissions.

V3 still uses a lightweight event-oriented security model rather than player accounts.
For a public commercial deployment, the next hardening step would be per-team tokens,
rate limiting, audit history, and optionally opponent confirmation.

MIGRATION
---------
V3 checks for prior V3/V2 browser state and can reuse it. Earlier tournament data may
need the round robin regenerated if scheduling tasks were created by an older build.

NOTES
-----
- QR images use QuickChart and therefore need internet access to render.
- Live Cloud requires the app to be hosted publicly over HTTPS for phones to access it.
- Static hosting alone is enough for the frontend; Supabase provides the shared backend.

V4 NOTIFICATION ADDITIONS
-------------------------
V4 adds player email/mobile contacts, per-player SMS/email opt-ins, Step 10 Notifications, automatic Up Next / Report Now / Schedule Changed triggers, local simulated delivery logging, and a deployable Supabase Edge Function for Twilio SMS and Resend email.

See NOTIFICATIONS_SETUP.md and V4_TEST_CHECKLIST.txt.


V4.1 PLAYOFF BRACKET UPDATE
===========================
V4.1 adds three playoff modes:
1. Auto Seeded - existing standings-based seeding.
2. Fixed Pool Qualifiers - predefine every first-round slot as Pool A #1, Pool B #2, Wildcard #1, etc. This is the FIFA-style pool-to-knockout workflow.
3. Manual Team Placement - place registered teams directly into fixed bracket slots.

Fixed qualifier workflow:
- Choose bracket size: 4 / 8 / 16 / 32.
- Choose Fixed Pool Qualifiers.
- In Step 7 / Playoffs, select the source for every first-round slot.
- Example: Match 1 = Pool A #1 vs Pool D #2.
- Lock Bracket Structure when the path is finalized.
- After pool play, click Generate / Populate Bracket. The current pool standings determine which actual team occupies each qualifier slot.
- The qualifier source remains labeled above the team in the live bracket.

The bracket path is independent of overall seeding. A team qualifying as Pool B #2 remains in the Pool B #2 slot even if its overall record is stronger than another pool winner.
