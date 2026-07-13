/**
 * Edge Function: generate-signed-url
 * EarlyEd Technologies
 *
 * Generates a short-lived signed URL for accessing a credential document.
 * Authorization is enforced server-side. Every access is audit-logged.
 *
 * Authorized requestors:
 * - Professional who owns the credential
 * - Compliance reviewers
 * - Platform administrators
 *
 * Organisations are NOT permitted to download raw credential documents.
 * They can only see credential status (approved/rejected/expired).
 */

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'

const corsHeaders = {
  'Access-Control-Allow-Origin': Deno.env.get('ALLOWED_ORIGIN') || '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

// Signed URL expiry: 15 minutes for sensitive credential documents
const SIGNED_URL_EXPIRY_SECONDS = 900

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

  // User client — respects RLS, validates JWT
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

  let body: { document_id: string }
  try {
    body = await req.json()
  } catch {
    return new Response(
      JSON.stringify({ error: 'Invalid JSON body' }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  const { document_id } = body
  const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
  if (!document_id || !UUID_RE.test(document_id)) {
    return new Response(
      JSON.stringify({ error: 'Invalid or missing document_id' }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  // Admin client — used after authorization is confirmed
  const supabaseAdmin = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
  )

  // Check authorization:
  // 1. User owns the document (professional)
  // 2. User is a compliance reviewer or platform admin
  const { data: docRecord, error: docError } = await supabaseAdmin
    .from('credential_documents')
    .select(`
      id,
      storage_path,
      storage_bucket,
      file_name,
      deleted_at,
      credentials!inner (
        professional_id,
        status
      )
    `)
    .eq('id', document_id)
    .is('deleted_at', null)
    .single()

  if (docError || !docRecord) {
    return new Response(
      JSON.stringify({ error: 'Document not found' }),
      { status: 404, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  if (!docRecord.storage_path) {
    return new Response(
      JSON.stringify({ error: 'Document file is not available' }),
      { status: 404, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  // Authorization check
  const credential = (docRecord as any).credentials
  const isOwner = credential.professional_id === user.id

  const { data: userRoles } = await supabaseAdmin
    .from('user_roles')
    .select('role')
    .eq('user_id', user.id)
    .is('revoked_at', null)

  const roles = (userRoles || []).map((r: any) => r.role)
  const isReviewer = roles.includes('compliance_reviewer') || roles.includes('platform_admin')

  if (!isOwner && !isReviewer) {
    // Log unauthorized access attempt
    await supabaseAdmin.from('audit_logs').insert({
      actor_id: user.id,
      action: 'document_access_denied',
      resource_type: 'credential_document',
      resource_id: document_id,
      metadata: {
        reason: 'not_owner_or_reviewer',
        document_id,
      },
    })

    return new Response(
      JSON.stringify({ error: 'Access denied' }),
      { status: 403, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  // Generate signed URL
  const { data: signedUrlData, error: signedUrlError } = await supabaseAdmin
    .storage
    .from(docRecord.storage_bucket)
    .createSignedUrl(docRecord.storage_path, SIGNED_URL_EXPIRY_SECONDS)

  if (signedUrlError || !signedUrlData?.signedUrl) {
    console.error('Failed to generate signed URL:', signedUrlError)
    return new Response(
      JSON.stringify({ error: 'Failed to generate document access URL' }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }

  // Audit log the access
  await supabaseAdmin.from('audit_logs').insert({
    actor_id: user.id,
    action: 'document_accessed',
    resource_type: 'credential_document',
    resource_id: document_id,
    metadata: {
      storage_path: docRecord.storage_path,
      file_name: docRecord.file_name,
      access_type: isOwner ? 'owner' : 'reviewer',
      expires_in_seconds: SIGNED_URL_EXPIRY_SECONDS,
    },
  })

  return new Response(
    JSON.stringify({
      url: signedUrlData.signedUrl,
      file_name: docRecord.file_name,
      expires_in: SIGNED_URL_EXPIRY_SECONDS,
    }),
    { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
  )
})
