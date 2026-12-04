import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import { corsHeaders, jsonResponse, requireAuth } from '../_shared/cors.ts';

interface CvAnalysisInput {
  userId: string;
  heightCm: number;
  weightKg: number | null;
  frontPhotoSignedUrl: string;
  sidePhotoSignedUrl: string;
}

interface CvAnalysisOutput {
  provider: string;
  bustCm?: number;
  waistCm?: number;
  hipsCm?: number;
  shoulderWidthCm?: number;
  inseamCm?: number;
  uncertainty: Record<string, string>;
}

interface BodyMeasurementProvider {
  readonly name: string;
  isConfigured(): boolean;
  analyze(input: CvAnalysisInput): Promise<CvAnalysisOutput>;
}

/**
 * Adapter for an external computer-vision body measurement microservice
 * (e.g., self-hosted MediaPipe/SMPL-X/3D pose estimator or commercial CV API).
 * Configured strictly via server-side environment secrets:
 *   BODY_CV_SERVICE_URL
 *   BODY_CV_SERVICE_KEY
 */
class ExternalHttpCvProvider implements BodyMeasurementProvider {
  readonly name = 'external_cv_service';
  private readonly url = Deno.env.get('BODY_CV_SERVICE_URL') ?? '';
  private readonly apiKey = Deno.env.get('BODY_CV_SERVICE_KEY') ?? '';

  isConfigured(): boolean {
    return this.url.trim().length > 0;
  }

  async analyze(input: CvAnalysisInput): Promise<CvAnalysisOutput> {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 30_000);
    try {
      const headers: Record<string, string> = {
        'Content-Type': 'application/json',
      };
      if (this.apiKey.trim().length > 0) {
        headers['Authorization'] = `Bearer ${this.apiKey.trim()}`;
      }

      const res = await fetch(this.url, {
        method: 'POST',
        headers,
        signal: controller.signal,
        body: JSON.stringify({
          height_cm: input.heightCm,
          weight_kg: input.weightKg,
          front_image_url: input.frontPhotoSignedUrl,
          side_image_url: input.sidePhotoSignedUrl,
        }),
      });

      if (!res.ok) {
        const text = await res.text();
        throw new Error(`CV service returned HTTP ${res.status}: ${text.slice(0, 200)}`);
      }

      const data = await res.json();
      return {
        provider: data.provider ?? this.name,
        bustCm: typeof data.bust_cm === 'number' ? data.bust_cm : undefined,
        waistCm: typeof data.waist_cm === 'number' ? data.waist_cm : undefined,
        hipsCm: typeof data.hips_cm === 'number' ? data.hips_cm : undefined,
        shoulderWidthCm: typeof data.shoulder_width_cm === 'number' ? data.shoulder_width_cm : undefined,
        inseamCm: typeof data.inseam_cm === 'number' ? data.inseam_cm : undefined,
        uncertainty: typeof data.uncertainty === 'object' && data.uncertainty !== null
          ? data.uncertainty
          : { general: 'Computer vision estimates typically carry +/- 1.5 to 3.0 cm variance.' },
      };
    } finally {
      clearTimeout(timeout);
    }
  }
}

/** Encode raw bytes as base64 (chunked so large photos do not overflow the stack). */
function bytesToBase64(bytes: Uint8Array): string {
  let binary = '';
  const chunkSize = 0x8000;
  for (let i = 0; i < bytes.length; i += chunkSize) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunkSize));
  }
  return btoa(binary);
}

/** Accept a parsed measurement only when it is a finite number inside the sane range. */
function validateCm(value: unknown, min: number, max: number): number | undefined {
  return typeof value === 'number' && Number.isFinite(value) && value >= min && value <= max
    ? value
    : undefined;
}

/**
 * Gemini vision provider: estimates body measurements from the front and
 * side photographs using the Gemini multimodal model (gemini-3.5-flash-lite).
 * Configured strictly via the server-side environment secret:
 *   GEMINI_API_KEY
 * Never fabricates measurements: any API error, empty response, or
 * unparseable output throws, and the handler surfaces the failure
 * (status 'analysis_error' + requires_manual_entry) instead of guessing.
 */
class GeminiVisionProvider implements BodyMeasurementProvider {
  readonly name = 'gemini_vision';
  private readonly apiKey = Deno.env.get('GEMINI_API_KEY') ?? '';
  private static readonly MODEL_URL =
    'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent';

  isConfigured(): boolean {
    return this.apiKey.trim().length > 0;
  }

  async analyze(input: CvAnalysisInput): Promise<CvAnalysisOutput> {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 60_000);
    try {
      // 1. Download both photos as bytes (signed URLs are short-lived, server-side only)
      const [frontBytes, sideBytes] = await Promise.all([
        this.fetchImageBytes(input.frontPhotoSignedUrl, 'front', controller.signal),
        this.fetchImageBytes(input.sidePhotoSignedUrl, 'side', controller.signal),
      ]);

      const weightLine = input.weightKg !== null
        ? `The person's weight is ${input.weightKg} kg.`
        : 'Weight is not known.';

      const prompt = [
        'You are a body measurement estimator for a clothing-fit app.',
        `The person in these two full-body photographs (first: front view, second: side view) is ${input.heightCm} cm tall. ${weightLine}`,
        'Use the known height as the real-world scale anchor to estimate the person\'s body measurements in centimetres.',
        'Reply with strict JSON only, no other text, no markdown, in exactly this shape:',
        '{"bust_cm": number, "waist_cm": number, "hips_cm": number, "shoulder_width_cm": number, "inseam_cm": number, "notes": string}',
        'Use null for any measurement you cannot estimate reliably from the photos.',
        'In "notes", write one short sentence about your uncertainty (for example which measurement is least certain and why).',
      ].join('\n');

      // 2. One request with both images + prompt. Key goes in the header, never the URL.
      const res = await fetch(GeminiVisionProvider.MODEL_URL, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': this.apiKey.trim(),
        },
        signal: controller.signal,
        body: JSON.stringify({
          contents: [
            {
              parts: [
                { inlineData: { mimeType: 'image/jpeg', data: bytesToBase64(frontBytes) } },
                { inlineData: { mimeType: 'image/jpeg', data: bytesToBase64(sideBytes) } },
                { text: prompt },
              ],
            },
          ],
          generationConfig: { responseMimeType: 'application/json' },
        }),
      });

      if (!res.ok) {
        const text = await res.text();
        throw new Error(`Gemini API returned HTTP ${res.status}: ${text.slice(0, 200)}`);
      }

      const data = await res.json();
      const text = (data.candidates?.[0]?.content?.parts ?? [])
        .map((p: { text?: string }) => p.text ?? '')
        .join('')
        .trim();

      if (!text) {
        throw new Error('Gemini API returned no text in the response.');
      }

      // 3. Parse + validate. Out-of-range or non-numeric values become undefined, never invented.
      const parsed = this.parseMeasurements(text);
      const notes = typeof parsed.notes === 'string' && parsed.notes.trim().length > 0
        ? parsed.notes.trim()
        : 'AI estimates from photos; typically carry +/- 2-3 cm variance.';

      return {
        provider: this.name,
        bustCm: validateCm(parsed.bust_cm, 50, 180),
        waistCm: validateCm(parsed.waist_cm, 40, 170),
        hipsCm: validateCm(parsed.hips_cm, 55, 190),
        shoulderWidthCm: validateCm(parsed.shoulder_width_cm, 25, 70),
        inseamCm: validateCm(parsed.inseam_cm, 45, 110),
        uncertainty: { general: notes },
      };
    } finally {
      clearTimeout(timeout);
    }
  }

  private async fetchImageBytes(url: string, label: string, signal: AbortSignal): Promise<Uint8Array> {
    const res = await fetch(url, { signal });
    if (!res.ok) {
      throw new Error(`Could not download ${label} photo for analysis (HTTP ${res.status}).`);
    }
    return new Uint8Array(await res.arrayBuffer());
  }

  private parseMeasurements(text: string): Record<string, unknown> {
    const cleaned = text
      .trim()
      .replace(/^```(?:json)?\s*/i, '')
      .replace(/\s*```\s*$/i, '')
      .trim();
    try {
      return JSON.parse(cleaned) as Record<string, unknown>;
    } catch {
      // Fall back to the first {...} block in case of surrounding prose.
      const start = cleaned.indexOf('{');
      const end = cleaned.lastIndexOf('}');
      if (start >= 0 && end > start) {
        try {
          return JSON.parse(cleaned.slice(start, end + 1)) as Record<string, unknown>;
        } catch {
          // fall through to the error below
        }
      }
      throw new Error('Gemini API response was not valid JSON.');
    }
  }
}

function getBodyMeasurementProvider(): BodyMeasurementProvider {
  const gemini = new GeminiVisionProvider();
  if (gemini.isConfigured()) return gemini;
  return new ExternalHttpCvProvider();
}

serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  const auth = await requireAuth(req);
  if ('error' in auth) return auth.error;
  const { user, userClient, adminClient } = auth;

  // 1. Verify profile, mandatory height, and explicit photo consent
  const { data: profile, error: profileErr } = await userClient
    .from('profiles')
    .select('height_cm, weight_kg, photo_consent_granted, photo_consent_granted_at')
    .eq('id', user.id)
    .single();

  if (profileErr || !profile) {
    return jsonResponse({ error: 'Customer profile not found. Please save height first.' }, 400);
  }
  if (!profile.photo_consent_granted) {
    return jsonResponse({
      error: 'Explicit consent is required before processing body photographs.',
      code: 'consent_required',
    }, 403);
  }
  if (!profile.height_cm || Number(profile.height_cm) <= 0) {
    return jsonResponse({
      error: 'Height is mandatory for body measurement scaling.',
      code: 'height_required',
    }, 400);
  }

  // 2. Verify front and side photos exist in private storage
  const { data: photos, error: photosErr } = await userClient
    .from('body_photos')
    .select('photo_type, storage_path')
    .eq('user_id', user.id);

  if (photosErr) {
    return jsonResponse({ error: 'Failed to inspect uploaded photos.' }, 500);
  }

  const frontPhoto = photos?.find((p) => p.photo_type === 'front');
  const sidePhoto = photos?.find((p) => p.photo_type === 'side');

  if (!frontPhoto || !sidePhoto) {
    return jsonResponse({
      error: 'Both front-facing and side-facing full-body photographs are required.',
      code: 'photos_incomplete',
      has_front: Boolean(frontPhoto),
      has_side: Boolean(sidePhoto),
    }, 400);
  }

  // 3. Check whether a real computer-vision measurement model is configured
  const provider = getBodyMeasurementProvider();
  if (!provider.isConfigured()) {
    return jsonResponse({
      status: 'provider_not_configured',
      message:
        'Automated AI body measurement analysis is not yet configured on the server. ' +
        'FitMeAI never fabricates body measurements. Please enter your verified bust, waist, hips, and shoulder measurements manually.',
      requires_manual_entry: true,
      supported_measurements: ['bust_cm', 'waist_cm', 'hips_cm', 'shoulder_width_cm', 'inseam_cm'],
      uncertainty: {
        status: 'No computer-vision body measurement model (BODY_CV_SERVICE_URL) is configured.',
      },
    }, 200);
  }

  // 4. Generate short-lived (60s) signed URLs for the server-side CV service only
  const { data: frontSigned, error: frontSignErr } = await adminClient.storage
    .from('body-photos')
    .createSignedUrl(frontPhoto.storage_path, 60);
  const { data: sideSigned, error: sideSignErr } = await adminClient.storage
    .from('body-photos')
    .createSignedUrl(sidePhoto.storage_path, 60);

  if (frontSignErr || sideSignErr || !frontSigned?.signedUrl || !sideSigned?.signedUrl) {
    return jsonResponse({ error: 'Could not generate secure temporary access for photos.' }, 500);
  }

  try {
    const result = await provider.analyze({
      userId: user.id,
      heightCm: Number(profile.height_cm),
      weightKg: profile.weight_kg ? Number(profile.weight_kg) : null,
      frontPhotoSignedUrl: frontSigned.signedUrl,
      sidePhotoSignedUrl: sideSigned.signedUrl,
    });

    // Deactivate previous active records and save unverified CV estimates for user review
    await userClient
      .from('body_measurements')
      .update({ is_active: false })
      .eq('user_id', user.id)
      .eq('is_active', true);

    const { data: inserted, error: insertErr } = await userClient
      .from('body_measurements')
      .insert({
        user_id: user.id,
        bust_cm: result.bustCm ?? null,
        waist_cm: result.waistCm ?? null,
        hips_cm: result.hipsCm ?? null,
        shoulder_width_cm: result.shoulderWidthCm ?? null,
        inseam_cm: result.inseamCm ?? null,
        height_cm: Number(profile.height_cm),
        weight_kg: profile.weight_kg ? Number(profile.weight_kg) : null,
        measurement_source: 'cv_model',
        model_provider: result.provider,
        uncertainty_notes: result.uncertainty,
        is_verified_by_user: false,
        is_active: true,
      })
      .select()
      .single();

    if (insertErr) {
      return jsonResponse({ error: 'Failed to save analyzed measurements.' }, 500);
    }

    return jsonResponse({
      status: 'analyzed',
      measurement: inserted,
      requires_user_confirmation: true,
    });
  } catch (err) {
    return jsonResponse({
      status: 'analysis_error',
      error: err instanceof Error ? err.message : 'Body measurement service error.',
      requires_manual_entry: true,
    }, 502);
  }
});
