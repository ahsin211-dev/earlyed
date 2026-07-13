/**
 * Edge Function: verify-credential
 * EarlyEd Technologies
 *
 * Allows compliance reviewers and platform admins to approve or reject
 * credential submissions. Calls the review_credential() stored procedure.
 *
 * Only users with compliance_reviewer or platform_admin roles may call this endpoint.
 */

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'

const corsHeaders = {
  'Access-Control-Allow-Origin': Deno.env.get('ALLOWED_ORIGIN') || '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

interface VerifyCredentialRequest {
  credential_id: string
  decision: 'approved' | 'rejected' | 'requested_info'
  reason?: string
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
  if (!authHeader?.startsWith('Bearer ')) {
    return new Response(
      JSON.stringify({ error: 'Unauthorized' }),
      { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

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

  let body: VerifyCredentialRequest
  try {
    body = await req.json()
  } catch {
    return new Response(
      JSON.stringify({ error: 'Invalid JSON body' }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  const { credential_id, decision, reason } = body

  const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
  if (!credential_id || !UUID_RE.test(credential_id)) {
    return new Response(
      JSON.stringify({ error: 'Invalid or missing credential_id' }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  const validDecisions = ['approved', 'rejected', 'requested_info']
  if (!decision || !validDecisions.includes(decision)) {
    return new Response(
      JSON.stringify({ error: `Invalid decision. Must be one of: ${validDecisions.join(', ')}` }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  if (decision === 'rejected' && (!reason || reason.trim().length < 10)) {
    return new Response(
      JSON.stringify({ error: 'A reason (minimum 10 characters) is required when rejecting a credential' }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  const supabaseAdmin = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
  )

  const { data: result, error: rpcError } = await supabaseAdmin.rpc('review_credential', {
    p_credential_id: credential_id,
    p_reviewer_id: user.id,
    p_decision: decision,
    p_reason: reason || null,
  })

  if (rpcError) {
    console.error('review_credential RPC error:', rpcError)
    return new Response(
      JSON.stringify({ error: 'Internal server error' }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  if (!result.success) {
    const statusMap: Record<string, number> = {
      'UNAUTHORIZED': 403,
      'CREDENTIAL_NOT_FOUND': 404,
      'INVALID_DECISION': 400,
    }
    return new Response(
      JSON.stringify(result),
      {
        status: statusMap[result.error] || 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      }
    )
  }

  // Trigger notification to professional
  const { data: credData } = await supabaseAdmin
    .from('credentials')
    .select('professional_id, credential_types(name)')
    .eq('id', credential_id)
    .single()

  if (credData) {
    const notifTitle = decision === 'approved'
      ? `Credential approved: ${(credData as any).credential_types?.name}`
      : decision === 'rejected'
        ? `Credential rejected: ${(credData as any).credential_types?.name}`
        : `Additional information requested: ${(credData as any).credential_types?.name}`

    const notifBody = decision === 'approved'
      ? 'Your credential has been verified and approved.'
      : decision === 'rejected'
        ? `Your credential was not approved. Reason: ${reason}`
        : `Your reviewer has requested more information: ${reason}`

    await supabaseAdmin.from('notifications').insert({
      recipient_id: credData.professional_id,
      type: `credential_${decision}`,
      title: notifTitle,
      body: notifBody,
      reference_type: 'credential',
      reference_id: credential_id,
    })
  }

  return new Response(
    JSON.stringify(result),
    { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
  )
})
