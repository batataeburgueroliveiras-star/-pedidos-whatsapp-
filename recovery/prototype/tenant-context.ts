/**
 * Tenant context primitives — isolated prototype.
 *
 * This module deliberately does not connect to Supabase or authorize access.
 * Server-side RLS/RPC checks remain mandatory. Do not treat a URL slug as proof
 * of identity or permission.
 */

export type RestaurantTenant = Readonly<{
  id: string;
  slug: string;
  name: string;
}>;

const SLUG_PATTERN = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export function normalizeTenantSlug(input: unknown): string {
  if (typeof input !== "string") {
    throw new TypeError("O identificador do restaurante precisa ser texto.");
  }

  const slug = input.trim().toLowerCase();
  if (slug.length < 2 || slug.length > 63 || !SLUG_PATTERN.test(slug)) {
    throw new Error("Identificador de restaurante inválido.");
  }

  return slug;
}

export function validateTenantRecord(value: unknown): RestaurantTenant {
  if (!value || typeof value !== "object") {
    throw new TypeError("Resposta de restaurante inválida.");
  }

  const record = value as Record<string, unknown>;
  if (typeof record.id !== "string" || !UUID_PATTERN.test(record.id)) {
    throw new Error("UUID de restaurante inválido.");
  }

  const slug = normalizeTenantSlug(record.slug);
  if (typeof record.name !== "string" || !record.name.trim()) {
    throw new Error("Nome do restaurante ausente.");
  }

  return Object.freeze({
    id: record.id,
    slug,
    name: record.name.trim(),
  });
}

/**
 * Tenant cache partitioning prevents a browser from reusing one restaurant's
 * catalog/cart/admin state under another slug. It is not an authorization rule.
 */
export function tenantCacheKey(
  tenant: Pick<RestaurantTenant, "id">,
  resource: string,
): string {
  if (!tenant || typeof tenant.id !== "string" || !UUID_PATTERN.test(tenant.id)) {
    throw new Error("Tenant não validado para particionar o cache.");
  }
  if (!resource || !/^[a-z0-9:_-]{1,80}$/i.test(resource)) {
    throw new Error("Nome de recurso inválido para o cache.");
  }
  return `tenant:${tenant.id}:${resource}`;
}

/**
 * Fail closed if a response carries an unexpected tenant id.
 * Call this after fetching records from server-side tenant-scoped RPCs.
 */
export function assertTenantMatch(
  expected: Pick<RestaurantTenant, "id">,
  actualRestaurantId: unknown,
): void {
  if (typeof actualRestaurantId !== "string" || actualRestaurantId !== expected.id) {
    throw new Error("Resposta fora do contexto do restaurante atual.");
  }
}

/**
 * Read the requested slug from a URLSearchParams-like object.
 * The returned slug is only a lookup selector; it grants no permissions.
 */
export function requestedTenantSlug(
  params: Pick<URLSearchParams, "get">,
  fallback = "sushi2",
): string {
  const candidate = params.get("restaurante") ?? fallback;
  return normalizeTenantSlug(candidate);
}
