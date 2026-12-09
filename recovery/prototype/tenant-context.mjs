/**
 * Tenant context primitives — isolated prototype.
 * This module does not authorize access or connect to Supabase.
 * Server-side RLS/RPC checks remain mandatory.
 */
const SLUG_PATTERN = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export function normalizeTenantSlug(input) {
  if (typeof input !== "string") throw new TypeError("Restaurant identifier must be text.");
  const slug = input.trim().toLowerCase();
  if (slug.length < 2 || slug.length > 63 || !SLUG_PATTERN.test(slug)) {
    throw new Error("Invalid restaurant identifier.");
  }
  return slug;
}

export function validateTenantRecord(value) {
  if (!value || typeof value !== "object") throw new TypeError("Invalid restaurant response.");
  if (typeof value.id !== "string" || !UUID_PATTERN.test(value.id)) {
    throw new Error("Invalid restaurant UUID.");
  }
  const slug = normalizeTenantSlug(value.slug);
  if (typeof value.name !== "string" || !value.name.trim()) throw new Error("Missing restaurant name.");
  return Object.freeze({ id: value.id, slug, name: value.name.trim() });
}

/** Cache partitioning only; it is not an authorization boundary. */
export function tenantCacheKey(tenant, resource) {
  if (!tenant || typeof tenant.id !== "string" || !UUID_PATTERN.test(tenant.id)) {
    throw new Error("Unvalidated tenant cannot partition cache.");
  }
  if (!resource || !/^[a-z0-9:_-]{1,80}$/i.test(resource)) throw new Error("Invalid cache resource.");
  return `tenant:${tenant.id}:${resource}`;
}

/** Fail closed when a server response is outside the active tenant. */
export function assertTenantMatch(expected, actualRestaurantId) {
  if (typeof actualRestaurantId !== "string" || actualRestaurantId !== expected.id) {
    throw new Error("Response does not belong to the active restaurant.");
  }
}

/** URL slug selects a public catalog; it never grants staff permissions. */
export function requestedTenantSlug(params, fallback = "sushi2") {
  return normalizeTenantSlug(params.get("restaurante") ?? fallback);
}
