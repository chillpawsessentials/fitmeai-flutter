import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import { corsHeaders, jsonResponse, requireAuth } from '../_shared/cors.ts';

interface SizeChartRow {
  size_label: string;
  measurement_basis: string;
  bust_min_cm: number | null;
  bust_max_cm: number | null;
  waist_min_cm: number | null;
  waist_max_cm: number | null;
  hips_min_cm: number | null;
  hips_max_cm: number | null;
  shoulder_cm: number | null;
}

function evaluateMetric(
  label: string,
  userVal: number | null,
  minVal: number | null,
  maxVal: number | null,
  stretchAllowanceCm: number,
  garmentEaseCm: number,
  isGarmentFlat: boolean,
) {
  if (userVal === null || (minVal === null && maxVal === null)) {
    return null;
  }
  const low = (minVal ?? maxVal!) - (isGarmentFlat ? garmentEaseCm : 0);
  const high = (maxVal ?? minVal!) - (isGarmentFlat ? garmentEaseCm : 0) + stretchAllowanceCm;
  const mid = (low + high) / 2;

  let status = 'ideal';
  let penalty = 0;
  if (userVal < low) {
    const diff = low - userVal;
    status = diff > 4 ? 'too_loose' : 'relaxed';
    penalty = diff * 6;
  } else if (userVal > high) {
    const diff = userVal - high;
    status = diff > 3 ? 'too_tight' : 'snug';
    penalty = diff * 9; // Tightness penalizes more than slight looseness
  } else {
    penalty = Math.abs(userVal - mid) * 1.2;
  }

  return {
    metric: label,
    user_cm: userVal,
    chart_min_cm: minVal,
    chart_max_cm: maxVal,
    diff_from_mid_cm: Number((userVal - mid).toFixed(1)),
    status,
    penalty,
  };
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

  let body: { product_id?: string };
  try {
    body = await req.json();
  } catch {
    return jsonResponse({ error: 'Invalid JSON request body.' }, 400);
  }

  if (!body.product_id) {
    return jsonResponse({ error: 'product_id is required.' }, 400);
  }

  const { data: product, error: prodErr } = await userClient
    .from('products')
    .select('*')
    .eq('id', body.product_id)
    .eq('user_id', user.id)
    .single();

  if (prodErr || !product) {
    return jsonResponse({ error: 'Product not found.' }, 404);
  }

  const { data: chartRows } = await userClient
    .from('product_size_charts')
    .select('*')
    .eq('product_id', product.id)
    .eq('user_id', user.id)
    .order('size_order', { ascending: true });

  const { data: measurements } = await userClient
    .from('body_measurements')
    .select('*')
    .eq('user_id', user.id)
    .eq('is_active', true)
    .order('created_at', { ascending: false })
    .limit(1);

  const activeBody = measurements?.[0] ?? null;
  const missingInfo: string[] = [];

  if (!activeBody || (!activeBody.bust_cm && !activeBody.waist_cm && !activeBody.hips_cm)) {
    missingInfo.push('Customer body measurements (bust, waist, and/or hips) are missing.');
  }
  if (!chartRows || chartRows.length === 0) {
    missingInfo.push('Product-specific size chart is missing.');
  }
  if (product.fabric_stretch === 'unknown') {
    missingInfo.push('Fabric stretch level is unknown.');
  }
  if (product.cut_fit === 'unknown') {
    missingInfo.push('Garment cut/intended fit is unknown.');
  }

  if (!activeBody || !chartRows || chartRows.length === 0 || (!activeBody.bust_cm && !activeBody.waist_cm && !activeBody.hips_cm)) {
    const insufficient = {
      user_id: user.id,
      product_id: product.id,
      measurement_id: activeBody?.id ?? null,
      recommended_size: null,
      alternative_size: null,
      fit_feel: 'unknown',
      compatibility_score: null,
      confidence_level: 'insufficient',
      reasoning:
        'FitMeAI cannot recommend a size without both your verified body measurements and a product-specific size chart. ' +
        'Please complete the missing details listed below.',
      size_evaluations: [],
      measurement_comparison: [],
      missing_information: missingInfo,
    };

    const { data: saved } = await userClient
      .from('fit_recommendations')
      .insert(insufficient)
      .select()
      .single();

    return jsonResponse({ recommendation: saved ?? insufficient });
  }

  const stretchAllowanceMap: Record<string, number> = {
    none: 0.0,
    low: 1.5,
    medium: 3.5,
    high: 6.0,
    unknown: 1.0,
  };
  const cutEaseMap: Record<string, number> = {
    slim: 2.0,
    tailored: 3.0,
    regular: 4.5,
    relaxed: 7.0,
    oversized: 10.0,
    unknown: 4.0,
  };

  const stretchAllowance = stretchAllowanceMap[product.fabric_stretch] ?? 1.0;
  const garmentEase = cutEaseMap[product.cut_fit] ?? 4.0;

  const evaluations = (chartRows as SizeChartRow[]).map((row) => {
    const isFlat = row.measurement_basis === 'garment_flat';
    const checks = [
      evaluateMetric('Bust', activeBody.bust_cm ? Number(activeBody.bust_cm) : null, row.bust_min_cm, row.bust_max_cm, stretchAllowance, garmentEase, isFlat),
      evaluateMetric('Waist', activeBody.waist_cm ? Number(activeBody.waist_cm) : null, row.waist_min_cm, row.waist_max_cm, stretchAllowance, garmentEase, isFlat),
      evaluateMetric('Hips', product.category === 'dress' && activeBody.hips_cm ? Number(activeBody.hips_cm) : null, row.hips_min_cm, row.hips_max_cm, stretchAllowance, garmentEase, isFlat),
      evaluateMetric('Shoulder', activeBody.shoulder_width_cm ? Number(activeBody.shoulder_width_cm) : null, row.shoulder_cm, row.shoulder_cm, stretchAllowance * 0.3, 1.0, isFlat),
    ].filter((c): c is NonNullable<typeof c> => c !== null);

    const avgPenalty = checks.length > 0
      ? checks.reduce((sum, c) => sum + c.penalty, 0) / checks.length
      : 100;
    const score = Math.max(0, Math.min(100, Number((100 - avgPenalty).toFixed(1))));

    let feel: 'tight' | 'regular' | 'relaxed' = 'regular';
    const tightCount = checks.filter((c) => c.status === 'too_tight' || c.status === 'snug').length;
    const looseCount = checks.filter((c) => c.status === 'too_loose' || c.status === 'relaxed').length;
    if (tightCount > looseCount) feel = 'tight';
    else if (looseCount > tightCount) feel = 'relaxed';

    return {
      size_label: row.size_label,
      score,
      fit_feel: feel,
      comparisons: checks,
    };
  });

  evaluations.sort((a, b) => b.score - a.score);
  const best = evaluations[0];
  const alt = evaluations.length > 1 ? evaluations[1] : null;

  const matchedMetricsCount = best.comparisons.length;
  let confidence: 'high' | 'medium' | 'low' = 'low';
  if (matchedMetricsCount >= 3 && missingInfo.length === 0 && best.score >= 78) confidence = 'high';
  else if (matchedMetricsCount >= 2 && best.score >= 60) confidence = 'medium';

  const reasoning =
    `Size ${best.size_label} scored ${best.score}% compatibility across ${matchedMetricsCount} body-to-product measurement comparisons ` +
    `(${product.category === 'dress' ? 'bust, waist, and hips weighted for dresses' : 'bust, waist, and shoulders weighted for tops'}), ` +
    `accounting for ${product.fabric_stretch} stretch and ${product.cut_fit} cut. Expected feel: ${best.fit_feel}.`;

  const recPayload = {
    user_id: user.id,
    product_id: product.id,
    measurement_id: activeBody.id,
    recommended_size: best.size_label,
    alternative_size: alt?.size_label ?? null,
    fit_feel: best.fit_feel,
    compatibility_score: best.score,
    confidence_level: confidence,
    reasoning,
    size_evaluations: evaluations,
    measurement_comparison: best.comparisons,
    missing_information: missingInfo,
  };

  const { data: savedRec, error: saveErr } = await userClient
    .from('fit_recommendations')
    .insert(recPayload)
    .select()
    .single();

  if (saveErr || !savedRec) {
    return jsonResponse({ error: 'Failed to save recommendation.' }, 500);
  }

  await userClient.from('analysis_history').insert({
    user_id: user.id,
    product_id: product.id,
    recommendation_id: savedRec.id,
    source_url: product.source_url,
    brand: product.brand,
    product_name: product.product_name,
    category: product.category,
    recommended_size: savedRec.recommended_size,
    confidence_level: savedRec.confidence_level,
  });

  return jsonResponse({ recommendation: savedRec });
});
