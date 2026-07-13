# WeWeb Project Setup Notes — EarlyEd Technologies

## Initial Configuration

### 1. Create WeWeb Project

- Log in to [WeWeb](https://editor.weweb.io/) using EarlyEd's WeWeb account
- Create a new project named "EarlyEd Platform"
- Select a blank template (not an existing SaaS template — build custom)
- Enable custom domain: `app.earlyed.com.au`

### 2. Install Supabase Plugin

- In WeWeb editor → Plugins → Supabase
- **URL:** Your Supabase project URL (`SUPABASE_URL`)
- **Anon Key:** Your Supabase anon key (`SUPABASE_ANON_KEY`)
- **NEVER** enter the service-role key here

### 3. Configure Authentication

- In WeWeb editor → Auth → Supabase Auth
- Enable email/password sign-in
- Enable magic link sign-in
- Set redirect URLs for email verification and password reset

### 4. Sentry Error Monitoring

- Install WeWeb Sentry plugin
- Enter your frontend DSN (`SENTRY_DSN_FRONTEND`)
- Configure environment: `production` or `staging`

### 5. PostHog Analytics

- Install PostHog plugin or add via custom code
- Use the public API key only (`POSTHOG_PUBLIC_KEY`)

---

## Page Structure

Import pages following the page inventory in `docs/10-weweb-component-inventory.md`.

Create pages in this order:
1. Authentication pages (login, register, verify, reset)
2. Role-specific onboarding wizards
3. Dashboard shells (professional, organisation, admin)
4. Individual feature pages per phase

---

## Role-Based Navigation (Implementation Notes)

WeWeb reads the JWT `app_metadata.roles` claim to show/hide navigation items:

```javascript
// In WeWeb Formula editor:
// Get current user's roles
const roles = wwLib.wwPlugins.supabase.user?.app_metadata?.roles || []

// Check if user has a specific role
const isProfessional = roles.includes('professional')
const isOrgOwner = roles.includes('org_owner')
const isPlatformAdmin = roles.includes('platform_admin')
```

**Important:** These checks are for UI rendering only. Backend RLS policies enforce actual access control.

---

## Calling Edge Functions

Use WeWeb's "Custom Action" with the Fetch API:

```javascript
// Example: Book a shift
const session = await wwLib.wwPlugins.supabase.supabaseClient.auth.getSession()
const token = session.data.session?.access_token

const response = await fetch(`${variables.supabaseUrl}/functions/v1/book-shift`, {
  method: 'POST',
  headers: {
    'Authorization': `Bearer ${token}`,
    'Content-Type': 'application/json',
  },
  body: JSON.stringify({
    shift_id: context.shiftId,
    idempotency_key: crypto.randomUUID(),
  }),
})

const result = await response.json()
if (!result.success) {
  // Handle error
  throw new Error(result.error)
}
```

---

## File Upload Pattern

Never upload files through WeWeb API calls. Use the signed upload URL pattern:

```javascript
// Step 1: Get signed upload URL from Edge Function
const authResponse = await fetch(`${variables.supabaseUrl}/functions/v1/authorize-upload`, {
  method: 'POST',
  headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({
    credential_id: context.credentialId,
    file_name: file.name,
    file_size: file.size,
    mime_type: file.type,
  }),
})
const { signedUploadUrl, documentId } = await authResponse.json()

// Step 2: Upload file directly to Supabase Storage
await fetch(signedUploadUrl, {
  method: 'PUT',
  headers: { 'Content-Type': file.type },
  body: file,
})

// Step 3: Confirm upload
await fetch(`${variables.supabaseUrl}/functions/v1/confirm-upload`, {
  method: 'POST',
  headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ document_id: documentId }),
})
```

---

## Realtime Messaging

```javascript
// Subscribe to new messages in a conversation
const channel = wwLib.wwPlugins.supabase.supabaseClient
  .channel(`conversation:${conversationId}`)
  .on(
    'postgres_changes',
    {
      event: 'INSERT',
      schema: 'public',
      table: 'messages',
      filter: `conversation_id=eq.${conversationId}`,
    },
    (payload) => {
      // Add new message to local state
      messages.value = [...messages.value, payload.new]
    }
  )
  .subscribe()

// Cleanup on component unmount
// In WeWeb: use onBeforeUnmount lifecycle hook
channel.unsubscribe()
```

---

## Environment Variables in WeWeb

Only these are safe in WeWeb variables:

| Variable | Value |
|---|---|
| `supabaseUrl` | `https://your-project-ref.supabase.co` |
| `supabaseAnonKey` | `eyJ...` (anon key only) |
| `posthogPublicKey` | `phc_...` |
| `sentryDsnFrontend` | `https://...@sentry.io/...` |
| `appName` | `EarlyEd` |
| `supportEmail` | `support@earlyed.com.au` |

**Never set in WeWeb variables:**
- `SUPABASE_SERVICE_ROLE_KEY`
- `STRIPE_SECRET_KEY`
- `STRIPE_WEBHOOK_SECRET`
- `RESEND_API_KEY`
- `TWILIO_AUTH_TOKEN`
