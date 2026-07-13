/**
 * Edge Function: book-shift
 * EarlyEd Technologies
 *
 * Books a shift for the authenticated professional.
 * Calls the book_shift_atomic() stored procedure which handles:
 * - Idempotency
 * - Row locking
 * - Conflict detection (exclusion constraint)
 * - Credential validation
 * - Audit logging
 *
 * Security: Uses user JWT for authentication, service-role only for the DB call.
 * The stored procedure enforces all business rules.
 */

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'

const corsHeaders = {
  'Access-Control-Allow-Origin': Deno.env.get('ALLOWED_ORIGIN') || '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

interface BookShiftRequest {
  shift_id: string
  idempotency_key: string
}

interface BookShiftResult {
  success: boolean
  booking_id?: string
  idempotent?: boolean
  error?: string
  detail?: string
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  if (req.method !== 'POST') {
    return new Response(
      JSON.stringify({ error: 'Method not allowed' }),
      { status: 405, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  const authHeader = req.headers.get('Authorization')
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return new Response(
      JSON.stringify({ error: 'Missing or invalid Authorization header' }),
      { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  // User client — validates JWT, retrieves user identity
  const supabaseUser = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_ANON_KEY')!,
    { global: { headers: { Authorization: authHeader } } }
  )

  const { data: { user }, error: userError } = await supabaseUser.auth.getUser()
  if (userError || !user) {
    return new Response(
      JSON.stringify({ error: 'Unauthorized' }),
      { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  let body: BookShiftRequest
  try {
    body = await req.json()
  } catch {
    return new Response(
      JSON.stringify({ error: 'Invalid JSON body' }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  const { shift_id, idempotency_key } = body

  // Input validation
  const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
  if (!shift_id || !UUID_RE.test(shift_id)) {
    return new Response(
      JSON.stringify({ error: 'Invalid or missing shift_id' }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }
  if (!idempotency_key || idempotency_key.length < 10 || idempotency_key.length > 128) {
    return new Response(
      JSON.stringify({ error: 'Invalid or missing idempotency_key (10-128 chars)' }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  // Check the user has the 'professional' role (light check; stored proc does the full validation)
  const { data: roleData } = await supabaseUser
    .from('user_roles')
    .select('role')
    .eq('user_id', user.id)
    .eq('role', 'professional')
    .is('revoked_at', null)
    .single()

  if (!roleData) {
    return new Response(
      JSON.stringify({ error: 'Only professionals can book shifts' }),
      { status: 403, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  // Admin client — used only to call the SECURITY DEFINER stored procedure
  const supabaseAdmin = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
  )

  const { data: result, error: rpcError } = await supabaseAdmin
    .rpc('book_shift_atomic', {
      p_shift_id: shift_id,
      p_professional_id: user.id,
      p_idempotency_key: idempotency_key,
    })

  if (rpcError) {
    console.error('book_shift_atomic RPC error:', rpcError)
    return new Response(
      JSON.stringify({ error: 'Internal server error', detail: rpcError.message }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  const bookingResult = result as BookShiftResult

  if (!bookingResult.success) {
    const errorStatusMap: Record<string, number> = {
      'SHIFT_NOT_FOUND': 404,
      'SHIFT_NOT_AVAILABLE': 409,
      'SHIFT_FULL': 409,
      'PROFESSIONAL_NOT_ACTIVE': 403,
      'PROFESSIONAL_NOT_VERIFIED': 403,
      'BOOKING_CONFLICT': 409,
      'MISSING_REQUIRED_CREDENTIALS': 422,
      'CONCURRENT_BOOKING_ATTEMPT': 409,
    }
    const status = errorStatusMap[bookingResult.error || ''] || 400

    return new Response(
      JSON.stringify(bookingResult),
      { status, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  // Trigger notification asynchronously (fire-and-forget)
  const notificationPayload = {
    type: 'booking_confirmed',
    booking_id: bookingResult.booking_id,
    professional_id: user.id,
  }
  supabaseAdmin.functions.invoke('send-notification', { body: notificationPayload })
    .catch((err: Error) => console.error('Notification trigger failed:', err))

  return new Response(
    JSON.stringify(bookingResult),
    { status: bookingResult.idempotent ? 200 : 201, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
  )
})
