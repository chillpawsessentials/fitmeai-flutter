import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';
import { corsHeaders, jsonResponse, requireAuth } from '../_shared/cors.ts';

function isPrivateOrDisallowedHost(hostname: string): boolean {
  const lower = hostname.toLowerCase();
  if (
    lower === 'localhost' ||
    lower === '127.0.0.1' ||
    lower === '0.0.0.0' ||
    lower === '::1' ||
    lower.endsWith('.local') ||
    lower.endsWith('.internal')
  ) {
    return true;
  }
  const ipv4 = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(lower);
  if (ipv4) {
    const [a, b] = [Number(ipv4[1]), Number(ipv4[2])];
    if (a === 10 || a === 127 || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168) || (a === 169 && b === 254)) {
      return true;
    }
  }
  return false;
}

async function checkRobotsTxt(targetUrl: URL): Promise<{ allowed: boolean; note?: string }> {
  try {
    const robotsUrl = `${targetUrl.protocol}//${targetUrl.host}/robots.txt`;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 5000);
    const res = await fetch(robotsUrl, {
      headers: { 'User-Agent': 'FitMeAI-ProductAnalyzer/1.0 (+https://fitmeai.app)' },
      signal: controller.signal,
    });
    clearTimeout(timer);
    if (!res.ok) {
      return { allowed: true };
    }
    const text = await res.text();
    const lines = text.split(/\r?\n/);
    let inRelevantAgent = false;
    for (const rawLine of lines) {
      const line = rawLine.split('#')[0].trim();
      if (!line) continue;
      const lower = line.toLowerCase();
      if (lower.startsWith('user-agent:')) {
        const agent = lower.slice('user-agent:'.length).trim();
        inRelevantAgent = agent === '*' || agent.includes('fitmeai');
      } else if (inRelevantAgent && lower.startsWith('disallow:')) {
        const rule = line.slice('disallow:'.length).trim();
        if (rule === '/' || (rule.length > 0 && targetUrl.pathname.startsWith(rule))) {
          return {
            allowed: false,
            note: `Website robots.txt disallows automated access for path "${rule}".`,
          };
        }
      }
    }
    return { allowed: true };
  } catch {
    return { allowed: true };
  }
}

function decodeHtml(str: string): string {
  return str
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&nbsp;/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function extractMeta(html: string, key: string): string | null {
  const re = new RegExp(
    `<meta[^>]+(?:property|name)=["']${key}["'][^>]+content=["']([^"']+)["'][^>]*>|<meta[^>]+content=["']([^"']+)["'][^>]+(?:property|name)=["']${key}["'][^>]*>`,
    'i',
  );
  const m = re.exec(html);
  return m ? decodeHtml(m[1] ?? m[2] ?? '') : null;
}

function detectCategory(text: string, fallback: 'dress' | 'top'): 'dress' | 'top' {
  const lower = text.toLowerCase();
  if (/\b(dress|gown|sundress|maxi dress|midi dress|mini dress|wrap dress|shirtdress|slip dress)\b/.test(lower)) {
    return 'dress';
  }
  if (/\b(blouse|top|shirt|camisole|cami|tee|t-shirt|sweater|cardigan|bodysuit|tank|tunic)\b/.test(lower)) {
    return 'top';
  }
  return fallback;
}

function detectFabricAndStretch(text: string): {
  composition: Array<{ material: string; percentage?: number }>;
  stretch: 'none' | 'low' | 'medium' | 'high' | 'unknown';
} {
  const materials = [
    'elastane', 'spandex', 'lycra', 'cotton', 'polyester', 'viscose',
    'rayon', 'modal', 'silk', 'linen', 'wool', 'cashmere', 'nylon', 'polyamide', 'tencel', 'lyocell',
  ];
  const composition: Array<{ material: string; percentage?: number }> = [];
  const pctRegex = /(\d{1,3})\s*%\s*([a-zA-Z]+)/g;
  let m: RegExpExecArray | null;
  while ((m = pctRegex.exec(text)) !== null) {
    const pct = Number(m[1]);
    const mat = m[2].toLowerCase();
    if (pct > 0 && pct <= 100 && materials.includes(mat)) {
      if (!composition.some((c) => c.material === mat)) {
        composition.push({ material: mat, percentage: pct });
      }
    }
  }

  let stretch: 'none' | 'low' | 'medium' | 'high' | 'unknown' = 'unknown';
  const elastane = composition.find((c) => ['elastane', 'spandex', 'lycra'].includes(c.material));
  if (elastane?.percentage !== undefined) {
    if (elastane.percentage >= 8) stretch = 'high';
    else if (elastane.percentage >= 3) stretch = 'medium';
    else stretch = 'low';
  } else if (/\b(high stretch|4-way stretch|super stretch|stretchy rib)\b/i.test(text)) {
    stretch = 'high';
  } else if (/\b(slight stretch|stretch blend|subtle stretch)\b/i.test(text)) {
    stretch = 'low';
  } else if (/\b(non-stretch|no stretch|woven linen|100%\s*silk|100%\s*cotton|100%\s*linen)\b/i.test(text)) {
    stretch = 'none';
  }

  return { composition, stretch };
}

function detectCutFit(text: string): 'slim' | 'tailored' | 'regular' | 'relaxed' | 'oversized' | 'unknown' {
  const lower = text.toLowerCase();
  if (/\b(oversized|boyfriend fit|boxy fit)\b/.test(lower)) return 'oversized';
  if (/\b(relaxed fit|loose fit|flowy|draped)\b/.test(lower)) return 'relaxed';
  if (/\b(slim fit|bodycon|fitted|form-fitting|hugging)\b/.test(lower)) return 'slim';
  if (/\b(tailored|structured|sheath)\b/.test(lower)) return 'tailored';
  if (/\b(regular fit|classic fit|standard fit)\b/.test(lower)) return 'regular';
  return 'unknown';
}

function parseSizeChartTables(html: string): Array<Record<string, unknown>> {
  const tables = html.match(/<table[\s\S]*?<\/table>/gi) ?? [];
  const parsedRows: Array<Record<string, unknown>> = [];

  for (const table of tables) {
    const tableLower = table.toLowerCase();
    if (!/(bust|chest|waist|hip)/.test(tableLower)) continue;

    const usesCm = /\bcm\b|centimeter/i.test(table);
    const factor = usesCm ? 1.0 : 2.54; // Default US inches to cm unless cm explicitly stated

    const trMatches = table.match(/<tr[\s\S]*?<\/tr>/gi) ?? [];
    if (trMatches.length < 2) continue;

    const parseCells = (tr: string) =>
      (tr.match(/<t[hd][^>]*>[\s\S]*?<\/t[hd]>/gi) ?? []).map((cell) =>
        decodeHtml(cell.replace(/<[^>]+>/g, ' '))
      );

    const headers = parseCells(trMatches[0]).map((h) => h.toLowerCase());
    const sizeIdx = headers.findIndex((h) => /size|us|uk|eu/.test(h));
    const bustIdx = headers.findIndex((h) => /bust|chest/.test(h));
    const waistIdx = headers.findIndex((h) => /waist/.test(h));
    const hipsIdx = headers.findIndex((h) => /hip/.test(h));
    const shoulderIdx = headers.findIndex((h) => /shoulder/.test(h));
    const lengthIdx = headers.findIndex((h) => /length/.test(h));

    if (sizeIdx < 0 || (bustIdx < 0 && waistIdx < 0 && hipsIdx < 0)) continue;

    const parseRange = (raw: string | undefined): [number | null, number | null] => {
      if (!raw) return [null, null];
      const nums = (raw.match(/\d+(?:\.\d+)?/g) ?? []).map(Number).filter((n) => n > 5 && n < 250);
      if (nums.length === 0) return [null, null];
      if (nums.length === 1) return [Number((nums[0] * factor).toFixed(1)), Number((nums[0] * factor).toFixed(1))];
      return [
        Number((Math.min(nums[0], nums[1]) * factor).toFixed(1)),
        Number((Math.max(nums[0], nums[1]) * factor).toFixed(1)),
      ];
    };

    for (let i = 1; i < trMatches.length; i++) {
      const cells = parseCells(trMatches[i]);
      const sizeLabel = cells[sizeIdx]?.trim();
      if (!sizeLabel || sizeLabel.length > 16) continue;
      const [bustMin, bustMax] = parseRange(bustIdx >= 0 ? cells[bustIdx] : undefined);
      const [waistMin, waistMax] = parseRange(waistIdx >= 0 ? cells[waistIdx] : undefined);
      const [hipsMin, hipsMax] = parseRange(hipsIdx >= 0 ? cells[hipsIdx] : undefined);
      const [shoulderVal] = parseRange(shoulderIdx >= 0 ? cells[shoulderIdx] : undefined);
      const [lengthVal] = parseRange(lengthIdx >= 0 ? cells[lengthIdx] : undefined);

      if (bustMin !== null || waistMin !== null || hipsMin !== null) {
        parsedRows.push({
          size_label: sizeLabel.toUpperCase(),
          size_order: parsedRows.length,
          measurement_basis: /garment/i.test(table) ? 'garment_flat' : 'body_chart',
          bust_min_cm: bustMin,
          bust_max_cm: bustMax,
          waist_min_cm: waistMin,
          waist_max_cm: waistMax,
          hips_min_cm: hipsMin,
          hips_max_cm: hipsMax,
          shoulder_cm: shoulderVal,
          garment_length_cm: lengthVal,
          source: 'extracted',
        });
      }
    }
    if (parsedRows.length > 0) break;
  }

  return parsedRows;
}

// ============================================================================
// MASLA 2 (a) — Pre-loaded brand size-chart fallback.
// When a store blocks the page fetch or loads its chart dynamically, the
// function falls back to the verified chart stored in brand_size_charts
// for that brand + category. It NEVER fabricates a chart: rows are
// returned only when they exist in the table.
// ============================================================================

function brandFromHostname(hostname: string): string {
  return hostname.toLowerCase().replace(/^www\./, '').split('.')[0] ?? '';
}

// Mechanical display-name derivation from the product URL slug, used only
// in fallback paths where the page could not be read at all (so the card
// does not show "Manual Entry Required" next to a real chart).
// Examples: ".../limited-edition-printed-midi-dress-p08004856.html"
//   -> "Limited Edition Printed Midi Dress".
// Falls back to "<Brand> Women's Dress/Top" for unusable slugs.
function deriveProductNameFromUrl(
  parsedUrl: URL,
  brand: string,
  category: 'dress' | 'top',
): string {
  const segments = parsedUrl.pathname.split('/').filter(Boolean);
  const last = segments[segments.length - 1] ?? '';
  let rawSlug = last;
  try {
    rawSlug = decodeURIComponent(last);
  } catch {
    rawSlug = last;
  }
  const slug = rawSlug
    .replace(/\.[a-z0-9]+$/i, '') // strip file extension, e.g. .html
    .replace(/-p\d+$/i, '') // strip Zara-style product code suffix, e.g. -p08004856
    .replace(/[_-]+/g, ' ')
    .trim();
  const brandLabel = brand
    ? brand.charAt(0).toUpperCase() + brand.slice(1)
    : 'Unknown Brand';
  if (!slug || /^(dress|top|product|item)$/i.test(slug)) {
    return `${brandLabel} ${category === 'dress' ? "Women's Dress" : "Women's Top"}`;
  }
  return slug
    .split(' ')
    .map((w) => (w ? w.charAt(0).toUpperCase() + w.slice(1) : w))
    .join(' ');
}

async function lookupBrandSizeChart(
  userClient: SupabaseClient,
  brand: string,
  category: 'dress' | 'top',
): Promise<Array<Record<string, unknown>>> {
  const normalizedBrand = brand.trim().toLowerCase();
  if (!normalizedBrand) return [];
  try {
    const { data, error } = await userClient
      .from('brand_size_charts')
      .select(
        'size_label, size_order, measurement_basis, bust_min_cm, bust_max_cm, waist_min_cm, waist_max_cm, hips_min_cm, hips_max_cm, shoulder_cm, garment_length_cm',
      )
      .eq('brand', normalizedBrand)
      .eq('category', category)
      .order('size_order', { ascending: true });
    if (error || !data || data.length === 0) return [];
    // Rows are shaped exactly like parseSizeChartTables() output.
    // source 'extracted': product_size_charts only allows ('extracted',
    // 'manual') and these rows were not typed in by the customer.
    return (data as Array<Record<string, unknown>>).map((row, index) => ({
      size_label: String(row.size_label ?? '').toUpperCase(),
      size_order: typeof row.size_order === 'number' ? row.size_order : index,
      measurement_basis: (row.measurement_basis as string | undefined) ?? 'body_chart',
      bust_min_cm: row.bust_min_cm ?? null,
      bust_max_cm: row.bust_max_cm ?? null,
      waist_min_cm: row.waist_min_cm ?? null,
      waist_max_cm: row.waist_max_cm ?? null,
      hips_min_cm: row.hips_min_cm ?? null,
      hips_max_cm: row.hips_max_cm ?? null,
      shoulder_cm: row.shoulder_cm ?? null,
      garment_length_cm: row.garment_length_cm ?? null,
      source: 'extracted',
    }));
  } catch {
    return [];
  }
}

// Persists a product + its brand-database chart rows exactly like the
// extracted path does, so the app and recommend-fit see the same shape.
// Returns the product row, or null (caller falls back to the old
// blocked response). A half-written product row is removed again.
async function persistProductWithBrandChart(
  userClient: SupabaseClient,
  userId: string,
  fields: {
    sourceUrl: string;
    canonicalUrl: string;
    brand: string;
    productName: string;
    category: 'dress' | 'top';
    extractionNotes: string;
    robotsAllowed: boolean;
  },
  chartRows: Array<Record<string, unknown>>,
): Promise<Record<string, unknown> | null> {
  const { data: productRow, error: prodErr } = await userClient
    .from('products')
    .insert({
      user_id: userId,
      source_url: fields.sourceUrl,
      canonical_url: fields.canonicalUrl,
      brand: fields.brand,
      product_name: fields.productName,
      category: fields.category,
      image_url: null,
      fabric_composition: [],
      fabric_stretch: 'unknown',
      cut_fit: 'unknown',
      available_sizes: chartRows.map((r) => String(r.size_label)),
      extraction_status: 'complete',
      extraction_notes: fields.extractionNotes,
      robots_allowed: fields.robotsAllowed,
    })
    .select()
    .single();
  if (prodErr || !productRow) return null;

  const { error: chartErr } = await userClient
    .from('product_size_charts')
    .insert(
      chartRows.map((row) => ({
        ...row,
        product_id: (productRow as Record<string, unknown>).id,
        user_id: userId,
      })),
    );
  if (chartErr) {
    await userClient
      .from('products')
      .delete()
      .eq('id', (productRow as Record<string, unknown>).id)
      .eq('user_id', userId);
    return null;
  }
  return productRow as Record<string, unknown>;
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
  const { user, userClient } = auth;

  let body: { url?: string; category_hint?: 'dress' | 'top' };
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: 'Invalid JSON request body.' }, 400);
  }

  const rawUrl = (body.url ?? '').trim();
  const categoryHint: 'dress' | 'top' = body.category_hint === 'top' ? 'top' : 'dress';
  let parsedUrl: URL;
  try {
    parsedUrl = new URL(rawUrl);
    if (!['http:', 'https:'].includes(parsedUrl.protocol)) {
      throw new Error('Only HTTP/HTTPS URLs are supported.');
    }
  } catch {
    return jsonResponse({ error: 'Please enter a valid http:// or https:// product URL.' }, 400);
  }

  if (isPrivateOrDisallowedHost(parsedUrl.hostname)) {
    return jsonResponse({ error: 'Local or private network URLs are not permitted.' }, 400);
  }

  // 1. Respect robots.txt
  const robots = await checkRobotsTxt(parsedUrl);
  if (!robots.allowed) {
    // MASLA 2 (a): the store is never fetched, so using our own stored
    // brand chart does not violate robots.txt — no site access happens.
    const hostnameBrand = brandFromHostname(parsedUrl.hostname);
    const dbChart = await lookupBrandSizeChart(userClient, hostnameBrand, categoryHint);
    if (dbChart.length > 0) {
      const notes =
        `Size chart loaded from FitMeAI's verified brand chart database for ${hostnameBrand.toUpperCase()} (${categoryHint === 'dress' ? "women's dress" : "women's top"}). ` +
        'The store does not allow automated access, so product details could not be read from the page.';
      const productRow = await persistProductWithBrandChart(
        userClient,
        user.id,
        {
          sourceUrl: rawUrl,
          canonicalUrl: parsedUrl.toString(),
          brand: hostnameBrand,
          productName: deriveProductNameFromUrl(parsedUrl, hostnameBrand, categoryHint),
          category: categoryHint,
          extractionNotes: notes,
          robotsAllowed: false,
        },
        dbChart,
      );
      if (productRow) {
        return jsonResponse({
          product: productRow,
          size_chart: dbChart,
          extraction_status: 'complete',
          extraction_notes: notes,
        });
      }
    }
    return jsonResponse({
      extraction_status: 'blocked',
      robots_allowed: false,
      source_url: rawUrl,
      brand: parsedUrl.hostname.replace(/^www\./, '').split('.')[0],
      product_name: 'Manual Entry Required',
      category: categoryHint,
      available_sizes: [],
      size_chart: [],
      extraction_notes: robots.note ?? 'Automated access is disallowed by this website. Please enter the size chart manually.',
    }, 200);
  }

  // 2. Fetch product page responsibly
  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 12_000);
    const pageRes = await fetch(parsedUrl.toString(), {
      headers: {
        'User-Agent': 'FitMeAI-ProductAnalyzer/1.0 (Consumer Fit Assistant)',
        'Accept': 'text/html,application/xhtml+xml',
        'Accept-Language': 'en-US,en;q=0.9',
      },
      redirect: 'follow',
      signal: controller.signal,
    });
    clearTimeout(timer);

    if (pageRes.status === 403 || pageRes.status === 429 || pageRes.status === 401) {
      // MASLA 2 (a): Zara's live failure — HTTP 403 with no page to read.
      const hostnameBrand = brandFromHostname(parsedUrl.hostname);
      const dbChart = await lookupBrandSizeChart(userClient, hostnameBrand, categoryHint);
      if (dbChart.length > 0) {
        const notes =
          `Size chart loaded from FitMeAI's verified brand chart database for ${hostnameBrand.toUpperCase()} (${categoryHint === 'dress' ? "women's dress" : "women's top"}). ` +
          `The store returned HTTP ${pageRes.status} (automated access restricted), so product details could not be read from the page.`;
        const productRow = await persistProductWithBrandChart(
          userClient,
          user.id,
          {
            sourceUrl: rawUrl,
            canonicalUrl: parsedUrl.toString(),
            brand: hostnameBrand,
            productName: deriveProductNameFromUrl(parsedUrl, hostnameBrand, categoryHint),
            category: categoryHint,
            extractionNotes: notes,
            robotsAllowed: true,
          },
          dbChart,
        );
        if (productRow) {
          return jsonResponse({
            product: productRow,
            size_chart: dbChart,
            extraction_status: 'complete',
            extraction_notes: notes,
          });
        }
      }
      return jsonResponse({
        extraction_status: 'blocked',
        robots_allowed: true,
        source_url: rawUrl,
        brand: parsedUrl.hostname.replace(/^www\./, '').split('.')[0],
        product_name: 'Manual Entry Required',
        category: categoryHint,
        available_sizes: [],
        size_chart: [],
        extraction_notes: `Store returned HTTP ${pageRes.status} (automated access restricted). Please enter the product size chart manually.`,
      }, 200);
    }

    if (!pageRes.ok) {
      return jsonResponse({
        extraction_status: 'blocked',
        robots_allowed: true,
        source_url: rawUrl,
        brand: parsedUrl.hostname.replace(/^www\./, '').split('.')[0],
        product_name: 'Page Unavailable',
        category: categoryHint,
        available_sizes: [],
        size_chart: [],
        extraction_notes: `Could not retrieve product page (HTTP ${pageRes.status}). Please verify the URL or use Manual Size Chart Input.`,
      }, 200);
    }

    const html = (await pageRes.text()).slice(0, 800_000);
    const lowerHtml = html.toLowerCase();

    if (/cf-browser-verification|verify you are human|g-recaptcha|hcaptcha|turnstile/i.test(lowerHtml)) {
      return jsonResponse({
        extraction_status: 'blocked',
        robots_allowed: true,
        source_url: rawUrl,
        brand: parsedUrl.hostname.replace(/^www\./, '').split('.')[0],
        product_name: 'Manual Entry Required',
        category: categoryHint,
        available_sizes: [],
        size_chart: [],
        extraction_notes: 'This website uses bot/CAPTCHA protection. FitMeAI never bypasses security gates — please enter the size chart manually.',
      }, 200);
    }

    // Extract JSON-LD Product if present
    let jsonLdProduct: Record<string, unknown> | null = null;
    const ldMatches = html.match(/<script[^>]+type=["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi) ?? [];
    for (const block of ldMatches) {
      try {
        const inner = block.replace(/<script[^>]*>|<\/script>/gi, '').trim();
        const parsed = JSON.parse(inner);
        const candidates = Array.isArray(parsed) ? parsed : [parsed];
        for (const item of candidates) {
          if (item && typeof item === 'object' && String(item['@type'] ?? '').toLowerCase().includes('product')) {
            jsonLdProduct = item;
            break;
          }
        }
        if (jsonLdProduct) break;
      } catch {
        // Ignore malformed JSON-LD blocks
      }
    }

    const ogTitle = extractMeta(html, 'og:title');
    const titleTagMatch = /<title[^>]*>([\s\S]*?)<\/title>/i.exec(html);
    // A title that decodes to nothing (e.g. a bot-shell page titled "&nbsp;")
    // must fall through to the next source, and finally to the URL slug name.
    const cleanName = (v: string | null | undefined): string | null => {
      if (!v) return null;
      const d = decodeHtml(v);
      return d ? d : null;
    };
    const productName =
      cleanName(typeof jsonLdProduct?.name === 'string' ? jsonLdProduct.name : null) ??
      cleanName(ogTitle) ??
      cleanName(titleTagMatch ? titleTagMatch[1] : null) ??
      deriveProductNameFromUrl(parsedUrl, brandFromHostname(parsedUrl.hostname), categoryHint);

    let brand: string | null = null;
    if (jsonLdProduct?.brand) {
      if (typeof jsonLdProduct.brand === 'string') brand = decodeHtml(jsonLdProduct.brand);
      else if (typeof (jsonLdProduct.brand as Record<string, unknown>).name === 'string') {
        brand = decodeHtml(String((jsonLdProduct.brand as Record<string, unknown>).name));
      }
    }
    brand = brand ?? extractMeta(html, 'og:site_name') ?? parsedUrl.hostname.replace(/^www\./, '').split('.')[0];

    let imageUrl: string | null = extractMeta(html, 'og:image');
    if (!imageUrl && typeof jsonLdProduct?.image === 'string') imageUrl = jsonLdProduct.image;
    else if (!imageUrl && Array.isArray(jsonLdProduct?.image) && typeof jsonLdProduct.image[0] === 'string') {
      imageUrl = jsonLdProduct.image[0];
    }

    const plainText = decodeHtml(html.replace(/<script[\s\S]*?<\/script>|<style[\s\S]*?<\/style>|<[^>]+>/g, ' '));
    const category = detectCategory(`${productName} ${plainText.slice(0, 3000)}`, categoryHint);
    const { composition, stretch } = detectFabricAndStretch(plainText);
    const cutFit = detectCutFit(plainText);
    let sizeChart = parseSizeChartTables(html);
    // MASLA 2 (a): page fetched but no structured chart table in the HTML
    // (many stores load charts dynamically) — fall back to the stored
    // brand chart for the detected brand + category.
    let chartFromBrandDb = false;
    if (sizeChart.length === 0) {
      const brandName = brand ?? brandFromHostname(parsedUrl.hostname);
      const dbChart = await lookupBrandSizeChart(userClient, brandName, category);
      if (dbChart.length > 0) {
        sizeChart = dbChart;
        chartFromBrandDb = true;
      }
    }
    const availableSizes = sizeChart.map((r) => String(r.size_label));

    const extractionStatus = sizeChart.length > 0 ? 'complete' : 'partial';
    const extractionNotes = sizeChart.length > 0
      ? (chartFromBrandDb
        ? `Size chart loaded from FitMeAI's verified brand chart database for ${(brand ?? brandFromHostname(parsedUrl.hostname)).toUpperCase()} (${category === 'dress' ? "women's dress" : "women's top"}). The product page did not include a structured size chart table.`
        : `Extracted ${sizeChart.length} size chart rows from product page.`)
      : 'Product details retrieved, but no structured product-specific size chart table was found in the page HTML (many stores load charts dynamically). Please add the size chart manually before running fit analysis.';

    // Persist product & any extracted chart rows for this user
    const { data: productRow, error: prodErr } = await userClient
      .from('products')
      .insert({
        user_id: user.id,
        source_url: rawUrl,
        canonical_url: parsedUrl.toString(),
        brand,
        product_name: productName,
        category,
        image_url: imageUrl,
        fabric_composition: composition,
        fabric_stretch: stretch,
        cut_fit: cutFit,
        available_sizes: availableSizes,
        extraction_status: extractionStatus,
        extraction_notes: extractionNotes,
        robots_allowed: true,
      })
      .select()
      .single();

    if (prodErr || !productRow) {
      return jsonResponse({ error: 'Failed to store analyzed product.' }, 500);
    }

    if (sizeChart.length > 0) {
      await userClient.from('product_size_charts').insert(
        sizeChart.map((row) => ({
          ...row,
          product_id: productRow.id,
          user_id: user.id,
        })),
      );
    }

    return jsonResponse({
      product: productRow,
      size_chart: sizeChart,
      extraction_status: extractionStatus,
      extraction_notes: extractionNotes,
    });
  } catch (err) {
    return jsonResponse({
      extraction_status: 'blocked',
      robots_allowed: true,
      source_url: rawUrl,
      brand: parsedUrl.hostname.replace(/^www\./, '').split('.')[0],
      product_name: 'Retrieval Failed',
      category: categoryHint,
      available_sizes: [],
      size_chart: [],
      extraction_notes: `Network error retrieving page (${err instanceof Error ? err.message : 'timeout'}). You can still enter the size chart manually.`,
    }, 200);
  }
});
