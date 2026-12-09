import { normalizeTenantSlug, validateTenantRecord } from "./tenant-context.mjs";

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export function normalizeLoginEmail(value) {
  if (typeof value !== "string") throw new TypeError("E-mail precisa ser texto.");
  const email = value.trim().toLowerCase();
  if (email.length > 254 || !EMAIL_PATTERN.test(email)) {
    throw new Error("Informe um e-mail válido.");
  }
  return email;
}

async function signOutQuietly(client) {
  try {
    await client.auth.signOut();
  } catch {
    // Preserve the original authentication/tenant error.
  }
}

/**
 * Authenticates by email/password and proves that the authenticated profile
 * belongs to the restaurant selected by the URL. The URL slug never grants
 * access: perfil.restaurante_id + RLS remain the authority.
 *
 * This module is a frontend guard. PostgreSQL RLS and server RPC checks are
 * still mandatory and must enforce the same restaurant boundary.
 */
export async function authenticateForRestaurant({ client, email, password, requestedSlug }) {
  if (!client?.auth?.signInWithPassword || !client?.auth?.getUser || !client?.auth?.signOut) {
    throw new TypeError("Cliente de autenticação inválido.");
  }
  if (typeof password !== "string" || password.length === 0) {
    throw new Error("Informe a senha.");
  }

  const expectedSlug = normalizeTenantSlug(requestedSlug);
  const normalizedEmail = normalizeLoginEmail(email);
  const signIn = await client.auth.signInWithPassword({ email: normalizedEmail, password });

  if (signIn?.error || !signIn?.data?.user?.id) {
    await signOutQuietly(client);
    throw new Error("E-mail ou senha inválidos.");
  }

  try {
    const authResult = await client.auth.getUser();
    if (authResult?.error || !authResult?.data?.user?.id) {
      throw new Error("Não foi possível validar a sessão.");
    }
    const user = authResult.data.user;
    if (user.id !== signIn.data.user.id) {
      throw new Error("A sessão autenticada não corresponde à tentativa de login.");
    }

    const profileResult = await client
      .from("perfis")
      .select("id,restaurante_id,nome,usuario,funcao,ativo")
      .eq("id", user.id)
      .maybeSingle();
    if (profileResult?.error) throw new Error("Não foi possível validar o perfil.");
    const profile = profileResult?.data;
    if (!profile || profile.id !== user.id || profile.ativo !== true) {
      throw new Error("Esta conta não possui um perfil ativo.");
    }

    const restaurantResult = await client
      .from("restaurantes")
      .select("id,nome,slug")
      .eq("id", profile.restaurante_id)
      .maybeSingle();
    if (restaurantResult?.error) throw new Error("Não foi possível validar o restaurante.");
    const restaurantRow = restaurantResult?.data;
    const restaurant = validateTenantRecord(restaurantRow ? {
      id: restaurantRow.id,
      slug: restaurantRow.slug,
      name: restaurantRow.nome
    } : null);

    if (restaurant.id !== profile.restaurante_id || restaurant.slug !== expectedSlug) {
      throw new Error("Esta conta não pertence ao restaurante selecionado.");
    }

    return Object.freeze({
      user: Object.freeze({ id: user.id, email: user.email ?? normalizedEmail }),
      profile: Object.freeze({
        id: profile.id,
        restaurante_id: profile.restaurante_id,
        nome: profile.nome,
        usuario: profile.usuario,
        funcao: profile.funcao
      }),
      restaurant
    });
  } catch (error) {
    await signOutQuietly(client);
    throw error;
  }
}
