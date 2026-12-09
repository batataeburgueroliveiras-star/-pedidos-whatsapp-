import test from "node:test";
import assert from "node:assert/strict";
import {
  normalizeTenantSlug,
  validateTenantRecord,
  tenantCacheKey,
  assertTenantMatch,
  requestedTenantSlug,
} from "./tenant-context.js";

const A = {
  id: "11111111-1111-4111-8111-111111111111",
  slug: "tenant-alfa",
  name: "Tenant Alfa",
};
const B = {
  id: "22222222-2222-4222-8222-222222222222",
  slug: "tenant-beta",
  name: "Tenant Beta",
};

test("normalizes valid tenant slug", () => {
  assert.equal(normalizeTenantSlug(" Tenant-Alfa "), "tenant-alfa");
});

test("rejects malformed tenant slug", () => {
  for (const value of ["", "../tenant", "tenant/alfa", "tenant alfa", null, 42]) {
    assert.throws(() => normalizeTenantSlug(value));
  }
});

test("validates and freezes server tenant record", () => {
  const tenant = validateTenantRecord(A);
  assert.equal(tenant.id, A.id);
  assert.equal(Object.isFrozen(tenant), true);
  assert.throws(() => validateTenantRecord({ ...A, id: "not-a-uuid" }));
});

test("partitions cache by tenant UUID", () => {
  assert.notEqual(tenantCacheKey(A, "catalog"), tenantCacheKey(B, "catalog"));
  assert.equal(tenantCacheKey(A, "catalog"), `tenant:${A.id}:catalog`);
});

test("fails closed on cross-tenant response", () => {
  assert.doesNotThrow(() => assertTenantMatch(A, A.id));
  assert.throws(() => assertTenantMatch(A, B.id));
  assert.throws(() => assertTenantMatch(A, null));
});

test("reads URL slug but does not infer authorization", () => {
  assert.equal(requestedTenantSlug(new URLSearchParams("restaurante=tenant-beta")), "tenant-beta");
  assert.equal(requestedTenantSlug(new URLSearchParams()), "sushi2");
});
