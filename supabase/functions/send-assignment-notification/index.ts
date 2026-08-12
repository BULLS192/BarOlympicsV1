import { createClient } from 'npm:@supabase/supabase-js@2'

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors })
  try {
    const body = await req.json()
    const code = String(body.code || '').trim().toUpperCase()
    const adminKey = String(body.admin_key || '')
    const teamId = String(body.team_id || '')
    const taskId = String(body.task_id || '')
    const trigger = String(body.trigger || 'update')
    const message = String(body.message || '')
    if (!code || !adminKey || !teamId || !message) throw new Error('Missing required fields')

    const url = Deno.env.get('SUPABASE_URL')!
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
    const sb = createClient(url, serviceKey, { auth: { persistSession: false } })

    const { data: tournament, error: tErr } = await sb
      .from('bar_olympics_tournaments')
      .select('admin_key,payload')
      .eq('code', code)
      .single()
    if (tErr || !tournament) throw new Error('Tournament not found')
    if (tournament.admin_key !== adminKey) throw new Error('Organizer authentication failed')

    const payload: any = tournament.payload || {}
    const team = (payload.teams || []).find((t: any) => t.id === teamId)
    if (!team) throw new Error('Team not found')
    const settings = payload.notificationSettings || {}
    const contacts = (team.contacts || []).filter((c: any) => c && (c.phone || c.email))

    const results: any[] = []
    const twilioSid = Deno.env.get('TWILIO_ACCOUNT_SID') || ''
    const twilioToken = Deno.env.get('TWILIO_AUTH_TOKEN') || ''
    const twilioFrom = Deno.env.get('TWILIO_FROM_NUMBER') || ''
    const twilioService = Deno.env.get('TWILIO_MESSAGING_SERVICE_SID') || ''
    const resendKey = Deno.env.get('RESEND_API_KEY') || ''
    const emailFrom = Deno.env.get('RESEND_FROM_EMAIL') || ''

    for (const c of contacts) {
      if (settings.sms !== false && c.sms !== false && c.phone) {
        if (!twilioSid || !twilioToken || (!twilioFrom && !twilioService)) {
          results.push({ channel: 'sms', to: c.phone, ok: false, error: 'Twilio secrets not configured' })
        } else {
          const params = new URLSearchParams({ To: c.phone, Body: message })
          if (twilioService) params.set('MessagingServiceSid', twilioService)
          else params.set('From', twilioFrom)
          const auth = btoa(`${twilioSid}:${twilioToken}`)
          const r = await fetch(`https://api.twilio.com/2010-04-01/Accounts/${twilioSid}/Messages.json`, {
            method: 'POST', headers: { Authorization: `Basic ${auth}`, 'Content-Type': 'application/x-www-form-urlencoded' }, body: params,
          })
          const data = await r.json().catch(() => ({}))
          results.push({ channel: 'sms', to: c.phone, ok: r.ok, id: data.sid, status: data.status, error: r.ok ? undefined : (data.message || `HTTP ${r.status}`) })
        }
      }

      if (settings.email !== false && c.emailOpt !== false && c.email) {
        if (!resendKey || !emailFrom) {
          results.push({ channel: 'email', to: c.email, ok: false, error: 'Resend secrets not configured' })
        } else {
          const r = await fetch('https://api.resend.com/emails', {
            method: 'POST',
            headers: { Authorization: `Bearer ${resendKey}`, 'Content-Type': 'application/json', 'User-Agent': 'Hot-Dog-Shop-Bar-Olympics/4.0' },
            body: JSON.stringify({ from: emailFrom, to: [c.email], subject: `${payload.settings?.tName || 'Bar Olympics'} — Board Assignment`, text: message }),
          })
          const data = await r.json().catch(() => ({}))
          results.push({ channel: 'email', to: c.email, ok: r.ok, id: data.id, error: r.ok ? undefined : (data.message || `HTTP ${r.status}`) })
        }
      }
    }

    await sb.from('bar_olympics_notifications').insert({
      tournament_code: code, team_id: teamId, task_id: taskId || null, trigger_type: trigger,
      message, provider_results: results,
      status: results.length && results.every(r => r.ok) ? 'sent' : results.some(r => r.ok) ? 'partial' : 'failed',
    })

    return new Response(JSON.stringify({ ok: true, results }), { status: 200, headers: { ...cors, 'Content-Type': 'application/json' } })
  } catch (e) {
    return new Response(JSON.stringify({ error: e instanceof Error ? e.message : String(e) }), { status: 400, headers: { ...cors, 'Content-Type': 'application/json' } })
  }
})
