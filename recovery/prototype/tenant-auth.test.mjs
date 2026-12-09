import test from "node:test";
import assert from "node:assert/strict";
import { authenticateForRestaurant, normalizeLoginEmail } from "./tenant-auth.mjs";

const sushiId = "371cf108-b24b-4dcf-8a6a-e47d38c9b3cc";
const coronelId = "9b4d38f7-f6b2-4d51-adaf-61522465c15d";
const userId = "a1c0f4d2-0c2a-4e7b-9b73-2c2b8c5f1055";

function mockClient({ profile, restaurant, signInError = null, profileError = null, restaurantError = null } = {}) {
  const calls = { signIn: [], signOut: 0, lookups: [] };
  const client = {
    auth: {
      async signInWithPassword(input) { calls.signIn.push(input); return { data: { user: { id: userId } }, error: signInError }; },
      async getUser() { return { data: { user: { id: userId, email: "owner@example.test" } }, error: null }; },
      async signOut() { calls.signOut += 1; return { error: null }; }
    },
    from(table) {
      const query = { table, selected: null, field: null, value: null };
      calls.lookups.push(query);
      const builder = {
        select(columns) { query.selected = columns; return builder; },
        eq(field, value) { query.field = field; query.value = value; return builder; },
        async maybeSingle() {
          if (table === "perfis") return { data: profile, error: profileError };
          if (table === "restaurantes") return { data: restaurant, error: restaurantError };
          throw new Error("Tabela inesperada");
        }
      };
      return builder;
    }
  };
  return { client, calls };
}

const profileFor = (restaurantId, active = true) => ({
  id: userId,
  restaurante_id: restaurantId,
  nome: "Administrador de teste",
  usuario: "owner@example.test",
  funcao: "admin",
  ativo: active
});
const restaurantFor = (id, slug, nome) => ({ id, slug, nome });

test("normaliza e valida e-mail", () => {
  assert.equal(normalizeLoginEmail("  ADMIN@EXAMPLE.TEST "), "admin@example.test");
  assert.throws(() => normalizeLoginEmail("não-é-email"), /e-mail válido/i);
});

test("autentica por e-mail/senha e confirma o tenant no banco", async () => {
  const { client, calls } = mockClient({
    profile: profileFor(coronelId),
    restaurant: restaurantFor(coronelId, "coronel-gastrobar", "Coronel Gastrobar")
  });
  const result = await authenticateForRestaurant({
    client,
    email: " ADMIN@EXAMPLE.TEST ",
    password: "senha-de-teste",
    requestedSlug: "Coronel-Gastrobar"
  });
  assert.equal(calls.signIn[0].email, "admin@example.test");
  assert.equal(calls.signIn[0].password, "senha-de-teste");
  assert.equal(result.restaurant.id, coronelId);
  assert.equal(result.restaurant.slug, "coronel-gastrobar");
  assert.equal(result.profile.funcao, "admin");
  assert.equal(calls.signOut, 0);
  assert.deepEqual(calls.lookups.map(x => x.table), ["perfis", "restaurantes"]);
  assert.equal(calls.lookups[0].value, userId);
  assert.equal(calls.lookups[1].value, coronelId);
});

test("rejeita conta sem perfil e encerra sessão", async () => {
  const { client, calls } = mockClient({ profile: null });
  await assert.rejects(
    authenticateForRestaurant({ client, email: "owner@example.test", password: "x", requestedSlug: "coronel-gastrobar" }),
    /perfil ativo/i
  );
  assert.equal(calls.signOut, 1);
});

test("rejeita perfil inativo", async () => {
  const { client, calls } = mockClient({
    profile: profileFor(coronelId, false),
    restaurant: restaurantFor(coronelId, "coronel-gastrobar", "Coronel Gastrobar")
  });
  await assert.rejects(
    authenticateForRestaurant({ client, email: "owner@example.test", password: "x", requestedSlug: "coronel-gastrobar" }),
    /perfil ativo/i
  );
  assert.equal(calls.signOut, 1);
});

test("não permite login CORONEL na rota SUSHI", async () => {
  const { client, calls } = mockClient({
    profile: profileFor(coronelId),
    restaurant: restaurantFor(coronelId, "coronel-gastrobar", "Coronel Gastrobar")
  });
  await assert.rejects(
    authenticateForRestaurant({ client, email: "owner@example.test", password: "x", requestedSlug: "sushi2" }),
    /não pertence ao restaurante selecionado/i
  );
  assert.equal(calls.signOut, 1);
});

test("não aceita registro de restaurante divergente do perfil", async () => {
  const { client, calls } = mockClient({
    profile: profileFor(sushiId),
    restaurant: restaurantFor(coronelId, "coronel-gastrobar", "Coronel Gastrobar")
  });
  await assert.rejects(
    authenticateForRestaurant({ client, email: "owner@example.test", password: "x", requestedSlug: "coronel-gastrobar" }),
    /não pertence ao restaurante selecionado/i
  );
  assert.equal(calls.signOut, 1);
});

test("falha de senha encerra eventual sessão anterior e não consulta perfil", async () => {
  const { client, calls } = mockClient({ signInError: new Error("invalid login") });
  await assert.rejects(
    authenticateForRestaurant({ client, email: "owner@example.test", password: "x", requestedSlug: "sushi2" }),
    /E-mail ou senha inválidos/i
  );
  assert.equal(calls.lookups.length, 0);
  assert.equal(calls.signOut, 1);
});

test("mantém a conta Gushi na própria rota", async () => {
  const { client, calls } = mockClient({
    profile: profileFor(sushiId),
    restaurant: restaurantFor(sushiId, "sushi2", "Gushi")
  });
  const result = await authenticateForRestaurant({
    client,
    email: "owner@example.test",
    password: "x",
    requestedSlug: "sushi2"
  });
  assert.equal(result.restaurant.slug, "sushi2");
  assert.equal(calls.signOut, 0);
});

test("slug malicioso é rejeitado antes de autenticar", async () => {
  const { client, calls } = mockClient();
  await assert.rejects(
    authenticateForRestaurant({ client, email: "owner@example.test", password: "x", requestedSlug: "../coronel" })
  );
  assert.equal(calls.signIn.length, 0);
});
