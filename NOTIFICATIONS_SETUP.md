# V4 Live Notifications Setup

V4 can simulate assignment notifications locally. For real SMS/email, enable the existing Supabase Live Cloud mode and deploy the included Edge Function.

## 1. Update the database
Run `supabase_setup.sql` in the Supabase SQL Editor. V4 adds the `bar_olympics_notifications` delivery-log table.

## 2. Configure the public app
Set the Supabase Project URL and anon/public key in `cloud_config.js`, then host the whole V4 folder over HTTPS. Never put a Supabase service-role key, Twilio auth token, or Resend API key in `cloud_config.js`.

## 3. Deploy the Edge Function
The function source is at:
`supabase/functions/send-assignment-notification/index.ts`

Using Supabase CLI from the project folder:

```bash
supabase functions deploy send-assignment-notification
```

## 4. Add provider secrets in Supabase
Required for SMS via Twilio:
- `TWILIO_ACCOUNT_SID`
- `TWILIO_AUTH_TOKEN`
- Either `TWILIO_FROM_NUMBER` or `TWILIO_MESSAGING_SERVICE_SID`

Required for email via Resend:
- `RESEND_API_KEY`
- `RESEND_FROM_EMAIL` (a verified sender/domain)

Example CLI pattern:

```bash
supabase secrets set TWILIO_ACCOUNT_SID=... TWILIO_AUTH_TOKEN=... TWILIO_FROM_NUMBER=... RESEND_API_KEY=... RESEND_FROM_EMAIL="Bar Olympics <updates@yourdomain.com>"
```

## 5. Player registration
Registration accepts comma-separated player names, emails, and mobile numbers in matching order. After adding a team, use **Edit Contacts** to correct individual details and independently opt each player into SMS and/or Email.

Use international/E.164 mobile formatting where possible, such as `+17135551234`.

## 6. Notification triggers
Step 10 controls these automatic triggers:
- **Up Next**: fires when a task is queued to a station.
- **Report Now**: fires when the organizer calls the queued match onto the station.
- **Schedule Changed**: fires when a task is manually assigned/reassigned.

The notification is sent to both teams, and to every player on each team who has an eligible contact method and has opted into that channel.

## 7. Testing
Keep Live Cloud disabled to test without sending real messages. The Step 10 delivery log will show `simulated`.

With Live Cloud enabled and the Edge Function deployed, use **Send Test Notification** in Step 10. The delivery log shows `sent` or a provider error returned by the function.

## Production notes
- Obtain participant consent before sending SMS/email updates.
- SMS carrier registration and messaging requirements can vary by country/use case; configure your Twilio account appropriately before a public event.
- Keep all provider credentials as Supabase project secrets; they should never be shipped to browsers.
