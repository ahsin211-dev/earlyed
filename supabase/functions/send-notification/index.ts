/**
 * Edge Function: send-notification
 * EarlyEd Technologies
 *
 * Delivers notifications via email (Resend) and/or SMS (Twilio).
 * In-app notifications are written directly to the notifications table.
 *
 * Called internally from other Edge Functions (book-shift, stripe-webhook, etc.)
 * Not intended for direct client calls.
 *
 * Idempotency: notification_delivery_log tracks delivery attempts.
 */

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'

const supabase = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
)

const RESEND_API_KEY = Deno.env.get('RESEND_API_KEY')
const RESEND_FROM_EMAIL = Deno.env.get('RESEND_FROM_EMAIL') || 'noreply@earlyed.com.au'
const TWILIO_ACCOUNT_SID = Deno.env.get('TWILIO_ACCOUNT_SID')
const TWILIO_AUTH_TOKEN = Deno.env.get('TWILIO_AUTH_TOKEN')
const TWILIO_FROM_NUMBER = Deno.env.get('TWILIO_FROM_NUMBER')

interface NotificationPayload {
  notification_id?: string   // existing notification to deliver
  type: string
  recipient_id?: string
  title?: string
  body?: string
  reference_type?: string
  reference_id?: string
  metadata?: Record<string, unknown>
}

serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response('Method not allowed', { status: 405 })
  }

  // Internal function — no JWT validation (called by other Edge Functions)
  // Verify internal secret to prevent public abuse
  const internalSecret = req.headers.get('X-Internal-Secret')
  if (internalSecret !== Deno.env.get('INTERNAL_FUNCTION_SECRET')) {
    // Allow calls from same Supabase project (service-role calling invoke)
    const authHeader = req.headers.get('Authorization')
    if (!authHeader?.includes(Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '')) {
      return new Response('Forbidden', { status: 403 })
    }
  }

  let payload: NotificationPayload
  try {
    payload = await req.json()
  } catch {
    return new Response('Invalid JSON', { status: 400 })
  }

  let notificationId = payload.notification_id

  // If no existing notification_id, create the in-app notification
  if (!notificationId && payload.recipient_id) {
    const { data: notif, error } = await supabase
      .from('notifications')
      .insert({
        recipient_id: payload.recipient_id,
        type: payload.type,
        title: payload.title || '',
        body: payload.body || '',
        reference_type: payload.reference_type,
        reference_id: payload.reference_id,
        metadata: payload.metadata || {},
      })
      .select('id')
      .single()

    if (error) {
      console.error('Failed to create notification:', error)
      return new Response(JSON.stringify({ error: 'Failed to create notification' }), { status: 500 })
    }
    notificationId = notif.id
  }

  if (!notificationId || !payload.recipient_id) {
    return new Response(JSON.stringify({ error: 'Missing notification_id or recipient_id' }), { status: 400 })
  }

  // Look up user notification preferences
  const { data: prefs } = await supabase
    .from('notification_preferences')
    .select('email_enabled, sms_enabled')
    .eq('user_id', payload.recipient_id)
    .eq('event_type', payload.type)
    .single()

  // Defaults: email enabled, SMS disabled
  const emailEnabled = prefs?.email_enabled !== false
  const smsEnabled = prefs?.sms_enabled === true

  // Look up user contact info
  const { data: profile } = await supabase
    .from('profiles')
    .select('email, phone')
    .eq('id', payload.recipient_id)
    .single()

  const results: Array<{ channel: string; success: boolean; error?: string }> = []

  // Email delivery
  if (emailEnabled && profile?.email && RESEND_API_KEY) {
    const emailResult = await sendEmail(
      profile.email,
      payload.title || 'EarlyEd Notification',
      payload.body || '',
      notificationId
    )
    results.push({ channel: 'email', ...emailResult })
  }

  // SMS delivery (feature-flagged)
  if (smsEnabled && profile?.phone && TWILIO_ACCOUNT_SID) {
    const smsResult = await sendSms(
      profile.phone,
      payload.body || payload.title || '',
      notificationId
    )
    results.push({ channel: 'sms', ...smsResult })
  }

  return new Response(
    JSON.stringify({ notification_id: notificationId, deliveries: results }),
    { status: 200, headers: { 'Content-Type': 'application/json' } }
  )
})

async function sendEmail(
  to: string,
  subject: string,
  body: string,
  notificationId: string
): Promise<{ success: boolean; error?: string }> {
  const logId = await logDeliveryAttempt(notificationId, 'email', 'resend')

  try {
    const response = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${RESEND_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        from: RESEND_FROM_EMAIL,
        to: [to],
        subject,
        html: buildEmailHtml(subject, body),
      }),
    })

    const data = await response.json()

    if (!response.ok) {
      await updateDeliveryLog(logId, 'failed', null, data.message)
      return { success: false, error: data.message }
    }

    await updateDeliveryLog(logId, 'sent', data.id, null)
    return { success: true }
  } catch (err) {
    const errorMsg = err instanceof Error ? err.message : String(err)
    await updateDeliveryLog(logId, 'failed', null, errorMsg)
    return { success: false, error: errorMsg }
  }
}

async function sendSms(
  to: string,
  body: string,
  notificationId: string
): Promise<{ success: boolean; error?: string }> {
  const logId = await logDeliveryAttempt(notificationId, 'sms', 'twilio')

  // Truncate SMS to 160 chars
  const smsBody = body.length > 160 ? body.substring(0, 157) + '...' : body

  try {
    const response = await fetch(
      `https://api.twilio.com/2010-04-01/Accounts/${TWILIO_ACCOUNT_SID}/Messages.json`,
      {
        method: 'POST',
        headers: {
          'Authorization': `Basic ${btoa(`${TWILIO_ACCOUNT_SID}:${TWILIO_AUTH_TOKEN}`)}`,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: new URLSearchParams({
          To: to,
          From: TWILIO_FROM_NUMBER || '',
          Body: smsBody,
        }),
      }
    )

    const data = await response.json()

    if (!response.ok || data.error_code) {
      await updateDeliveryLog(logId, 'failed', null, data.message || data.error_message)
      return { success: false, error: data.message }
    }

    await updateDeliveryLog(logId, 'sent', data.sid, null)
    return { success: true }
  } catch (err) {
    const errorMsg = err instanceof Error ? err.message : String(err)
    await updateDeliveryLog(logId, 'failed', null, errorMsg)
    return { success: false, error: errorMsg }
  }
}

async function logDeliveryAttempt(
  notificationId: string,
  channel: string,
  provider: string
): Promise<string> {
  const { data } = await supabase
    .from('notification_delivery_log')
    .insert({
      notification_id: notificationId,
      channel,
      provider,
      status: 'pending',
    })
    .select('id')
    .single()
  return data?.id || ''
}

async function updateDeliveryLog(
  logId: string,
  status: string,
  providerId: string | null,
  errorMessage: string | null
): Promise<void> {
  await supabase
    .from('notification_delivery_log')
    .update({
      status,
      provider_id: providerId,
      error_message: errorMessage,
      delivered_at: status === 'delivered' || status === 'sent' ? new Date().toISOString() : null,
    })
    .eq('id', logId)
}

function buildEmailHtml(subject: string, body: string): string {
  return `
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${subject}</title>
</head>
<body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; background: #f8f9fa; margin: 0; padding: 24px;">
  <div style="max-width: 600px; margin: 0 auto; background: #ffffff; border-radius: 12px; overflow: hidden; box-shadow: 0 1px 3px rgba(0,0,0,0.1);">
    <div style="background: #0f7ea6; padding: 24px 32px;">
      <h1 style="color: #ffffff; margin: 0; font-size: 24px; font-weight: 600;">EarlyEd</h1>
      <p style="color: rgba(255,255,255,0.8); margin: 4px 0 0; font-size: 14px;">Connecting childcare professionals and organisations</p>
    </div>
    <div style="padding: 32px;">
      <h2 style="color: #1a1a2e; margin: 0 0 16px; font-size: 20px;">${subject}</h2>
      <p style="color: #4a5568; line-height: 1.6; margin: 0 0 24px;">${body}</p>
      <a href="${Deno.env.get('APP_URL') || 'https://app.earlyed.com.au'}"
         style="display: inline-block; background: #0f7ea6; color: #ffffff; padding: 12px 24px; border-radius: 8px; text-decoration: none; font-weight: 500;">
        Open EarlyEd
      </a>
    </div>
    <div style="padding: 16px 32px; background: #f8f9fa; border-top: 1px solid #e2e8f0;">
      <p style="color: #718096; font-size: 12px; margin: 0;">
        You received this email because you have an EarlyEd account.
        <a href="${Deno.env.get('APP_URL') || 'https://app.earlyed.com.au'}/settings/notifications" style="color: #0f7ea6;">
          Manage notification preferences
        </a>
      </p>
    </div>
  </div>
</body>
</html>`
}
