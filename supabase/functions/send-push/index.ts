// ============================================================================
// Faiz-ul-Kitab ERP — send-push Edge Function (TEMPLATE, not deployed)
// ============================================================================
// Sends Firebase Cloud Messaging (FCM HTTP v1) push notifications to
// the device tokens registered in public.device_tokens
// (supabase/phase7_parts/c_audit_push.sql).
//
// STATUS: template only. Nothing calls this yet, and it must NOT be
// deployed until Firebase is connected — see docs/PUSH_SETUP.md for
// the full step-by-step (create Firebase project, google-services.json,
// rebuild with --dart-define=PUSH_ENABLED=true, then deploy this).
//
// SECRETS (set in Supabase Dashboard -> Edge Functions -> Secrets;
// NEVER commit real values to GitHub):
//   FCM_SERVICE_ACCOUNT_JSON  The whole Firebase service-account JSON
//                             (Firebase Console -> Project settings ->
//                             Service accounts -> Generate new private
//                             key). Placeholder only in this file.
//   FCM_PROJECT_ID            Optional; defaults to project_id inside
//                             the service-account JSON.
//   PUSH_TRIGGER_SECRET       A long random string you invent. Every
//                             caller must send it as the
//                             `x-push-secret` header. This is what
//                             stops strangers from sending pushes to
//                             your madrasa through this endpoint.
//   SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY
//                             Provided automatically by Supabase in
//                             Edge Functions; used to read/prune
//                             device_tokens (bypasses RLS — that is
//                             why the trigger secret matters).
//
// REQUEST (POST, JSON):
//   {
//     "type": "notice" | "fee_due" | "result" | "leave_decision",
//     "title": "optional override",
//     "body": "optional override",
//     "user_ids": ["uuid", ...],   // specific users, and/or
//     "roles": ["parent", ...],    // everyone with these profile roles
//     "data": { "notice_id": "..." }  // optional extra payload
//   }
// At least one of user_ids / roles is required. Default Urdu+English
// title/body per type are used when title/body are omitted.
//
// RESPONSE: { sent, failed, pruned_tokens }
// Tokens FCM reports as UNREGISTERED are deleted from device_tokens.
// ============================================================================

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";

interface PushRequest {
  type: "notice" | "fee_due" | "result" | "leave_decision";
  title?: string;
  body?: string;
  user_ids?: string[];
  roles?: string[];
  data?: Record<string, string>;
}

const DEFAULT_MESSAGES: Record<PushRequest["type"], { title: string; body: string }> = {
  notice: {
    title: "نیا نوٹس / New notice",
    body: "ادارے کی طرف سے نیا نوٹس شائع ہوا ہے۔ ایپ کھول کر دیکھیں۔",
  },
  fee_due: {
    title: "فیس یاد دہانی / Fee reminder",
    body: "آپ کی فیس کی آخری تاریخ قریب ہے۔ براہ کرم جلد ادائیگی کریں۔",
  },
  result: {
    title: "نتائج شائع / Results published",
    body: "امتحان کے نتائج شائع ہو گئے ہیں۔ ایپ میں دیکھیں۔",
  },
  leave_decision: {
    title: "چھٹی کا فیصلہ / Leave decision",
    body: "آپ کی چھٹی کی درخواست پر فیصلہ ہو گیا ہے۔ ایپ میں دیکھیں۔",
  },
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

// --- Supabase REST helpers (service role) -----------------------------------

function supabaseHeaders(): Record<string, string> {
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  return {
    apikey: serviceKey,
    Authorization: `Bearer ${serviceKey}`,
    "Content-Type": "application/json",
  };
}

async function supabaseSelect(pathAndQuery: string): Promise<unknown[]> {
  const base = Deno.env.get("SUPABASE_URL") ?? "";
  const res = await fetch(`${base}/rest/v1/${pathAndQuery}`, {
    headers: supabaseHeaders(),
  });
  if (!res.ok) {
    throw new Error(`Supabase select failed (${res.status}): ${await res.text()}`);
  }
  return await res.json() as unknown[];
}

async function deleteDeviceToken(token: string): Promise<void> {
  const base = Deno.env.get("SUPABASE_URL") ?? "";
  await fetch(
    `${base}/rest/v1/device_tokens?token=eq.${encodeURIComponent(token)}`,
    { method: "DELETE", headers: supabaseHeaders() },
  ).catch(() => {}); // best effort pruning
}

/// Resolves the request's audience to FCM tokens.
async function resolveTokens(req: PushRequest): Promise<string[]> {
  const userIds = new Set<string>(req.user_ids ?? []);

  if (req.roles && req.roles.length > 0) {
    const roles = req.roles.map((r) => r.trim().toLowerCase()).filter(Boolean);
    if (roles.length > 0) {
      const profiles = await supabaseSelect(
        `profiles?select=id&role=in.(${roles.join(",")})`,
      ) as { id: string }[];
      for (const profile of profiles) userIds.add(profile.id);
    }
  }
  if (userIds.size === 0) return [];

  const rows = await supabaseSelect(
    `device_tokens?select=token&user_id=in.(${[...userIds].join(",")})`,
  ) as { token: string }[];
  return [...new Set(rows.map((r) => r.token).filter(Boolean))];
}

// --- FCM HTTP v1 auth: OAuth2 access token from the service account --------

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

function base64UrlEncode(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function getFcmAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(
    new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })),
  );
  const claims = base64UrlEncode(new TextEncoder().encode(JSON.stringify({
    iss: sa.client_email,
    scope: FCM_SCOPE,
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })));
  const unsigned = `${header}.${claims}`;

  // PEM -> PKCS#8 DER -> WebCrypto key.
  const pemBody = sa.private_key
    .replace(/-----BEGIN PRIVATE KEY-----/, "")
    .replace(/-----END PRIVATE KEY-----/, "")
    .replace(/\s/g, "");
  const der = Uint8Array.from(atob(pemBody), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der.buffer as ArrayBuffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );
  const jwt = `${unsigned}.${base64UrlEncode(new Uint8Array(signature))}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  if (!res.ok) {
    throw new Error(`FCM OAuth failed (${res.status}): ${await res.text()}`);
  }
  const data = await res.json() as { access_token: string };
  return data.access_token;
}

// --- Send one message ---------------------------------------------------------

type SendResult = "sent" | "failed" | "unregistered";

async function sendToToken(
  projectId: string,
  accessToken: string,
  token: string,
  title: string,
  body: string,
  data: Record<string, string>,
): Promise<SendResult> {
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token,
          notification: { title, body },
          data,
          android: { priority: "high" },
        },
      }),
    },
  );
  if (res.ok) return "sent";
  const text = await res.text();
  // Dead token (app uninstalled / token rotated): prune it.
  if (res.status === 404 || text.includes("UNREGISTERED")) {
    return "unregistered";
  }
  console.error(`FCM send failed (${res.status}): ${text}`);
  return "failed";
}

// --- Entry point ---------------------------------------------------------------

Deno.serve(async (request: Request) => {
  if (request.method !== "POST") {
    return jsonResponse({ error: "POST only" }, 405);
  }

  // Auth check: shared trigger secret. Fail closed when unset.
  const expectedSecret = Deno.env.get("PUSH_TRIGGER_SECRET") ?? "";
  if (!expectedSecret) {
    return jsonResponse(
      { error: "PUSH_TRIGGER_SECRET is not set; refusing to send." },
      500,
    );
  }
  if (request.headers.get("x-push-secret") !== expectedSecret) {
    return jsonResponse({ error: "Unauthorized" }, 401);
  }

  const serviceAccountJson = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON") ?? "";
  if (!serviceAccountJson) {
    return jsonResponse(
      { error: "FCM_SERVICE_ACCOUNT_JSON is not set; see docs/PUSH_SETUP.md." },
      500,
    );
  }

  let payload: PushRequest;
  try {
    payload = await request.json() as PushRequest;
  } catch {
    return jsonResponse({ error: "Invalid JSON body" }, 400);
  }
  const defaults = DEFAULT_MESSAGES[payload.type];
  if (!defaults) {
    return jsonResponse(
      { error: "type must be notice | fee_due | result | leave_decision" },
      400,
    );
  }
  if (
    !(payload.user_ids && payload.user_ids.length > 0) &&
    !(payload.roles && payload.roles.length > 0)
  ) {
    return jsonResponse(
      { error: "Provide user_ids and/or roles for the audience." },
      400,
    );
  }

  try {
    const serviceAccount = JSON.parse(serviceAccountJson) as ServiceAccount;
    const projectId =
      Deno.env.get("FCM_PROJECT_ID") ?? serviceAccount.project_id;
    const title = payload.title?.trim() || defaults.title;
    const body = payload.body?.trim() || defaults.body;
    const data: Record<string, string> = {
      type: payload.type,
      ...(payload.data ?? {}),
    };

    const tokens = await resolveTokens(payload);
    if (tokens.length === 0) {
      return jsonResponse({ sent: 0, failed: 0, pruned_tokens: 0 });
    }

    const accessToken = await getFcmAccessToken(serviceAccount);
    let sent = 0;
    let failed = 0;
    let pruned = 0;
    for (const token of tokens) {
      const result = await sendToToken(
        projectId,
        accessToken,
        token,
        title,
        body,
        data,
      );
      if (result === "sent") sent++;
      else if (result === "failed") failed++;
      else {
        pruned++;
        await deleteDeviceToken(token);
      }
    }
    return jsonResponse({ sent, failed, pruned_tokens: pruned });
  } catch (error) {
    console.error("send-push failed:", error);
    return jsonResponse({ error: "Push send failed; see function logs." }, 500);
  }
});
