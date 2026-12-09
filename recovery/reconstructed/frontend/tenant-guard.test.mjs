import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { Script } from "node:vm";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const directory = dirname(fileURLToPath(import.meta.url));
const htmlPath = join(directory, "index.html");
const html = readFileSync(htmlPath, "utf8");

function sectionBetween(start, end) {
  const from = html.indexOf(start);
  assert.notEqual(from, -1, "Início da seção não encontrado: " + start);
  const to = html.indexOf(end, from + start.length);
  assert.notEqual(to, -1, "Fim da seção não encontrado: " + end);
  return html.slice(from, to);
}

test("o perfil atual deve pertencer ao UUID do restaurante carregado pela rota", () => {
  const code = sectionBetween("async function currentProfile()", "async function logout()");
  assert.match(code, /profile\.restaurante_id\s*!==\s*selectedRestaurantId/);
  assert.match(code, /await client\.auth\.signOut\(\)/);
  assert.match(code, /lastProfileValidationError/);
});

test("o login repassa a mensagem específica de outro restaurante", () => {
  const profileCode = sectionBetween("async function currentProfile()", "async function login(email,password)");
  const loginCode = sectionBetween("async function login(email,password)", "async function logout()");
  assert.match(profileCode, /lastProfileValidationError\s*=\s*'Esta conta pertence a outro restaurante/);
  assert.match(profileCode, /await client\.auth\.signOut\(\)/);
  assert.match(loginCode, /lastProfileValidationError\s*\|\|/);
});

test("a aplicação do perfil repete a validação antes de carregar pedidos e equipe", () => {
  const code = sectionBetween("async function applyRemoteProfile(p)", "async function bootRemote()");
  assert.match(code, /p\.restaurante_id\s*!==\s*S\.restaurantId/);
  assert.doesNotMatch(code, /selectedRestaurantId/);
  assert.ok(code.indexOf("p.restaurante_id!==selectedRestaurantId") < code.indexOf("PedidosDB.loadStaff"));
  assert.ok(code.indexOf("p.restaurante_id!==selectedRestaurantId") < code.indexOf("PedidosDB.loadOrders"));
});

test("dados locais e códigos de acompanhamento são particionados por slug", () => {
  assert.match(html, /const TENANT_STORAGE=String\(window\.PedidosDB\?\.restaurantSlug/);
  assert.match(html, /MKEY='pedidos-whatsapp:'\+TENANT_STORAGE\+':orders'/);
  assert.match(html, /CKEY='pedidos-whatsapp:'\+TENANT_STORAGE\+':customer'/);
  assert.match(html, /const codeKey='pedidos-whatsapp:'\+TENANT_STORAGE\+':tracking:'\+d\.tk/);
  assert.match(html, /function migrateLegacyGushiStorage\(\)/);
  assert.match(html, /if\(TENANT_STORAGE!=='sushi2'\)return/);
  assert.match(html, /\['bc-meus',MKEY\]/);
  assert.match(html, /\['pedidos-whatsapp:cliente-v1',CKEY\]/);
});

test("o payload de pedido continua enviando o slug para validação no servidor", () => {
  const code = sectionBetween("async function commitRemote(d)", "async function requestOnlinePayment()");
  assert.match(code, /restaurante:PedidosDB\.restaurantSlug/);
  assert.match(code, /PedidosDB\.createOrder\(payload\)/);
});

test("todos os scripts inline do HTML continuam sintaticamente válidos", () => {
  const scripts = [...html.matchAll(/<script(?:\s[^>]*)?>([\s\S]*?)<\/script>/gi)]
    .map(match => match[1].trim())
    .filter(Boolean);
  assert.ok(scripts.length >= 2, "HTML deveria conter os dois scripts inline da aplicação");
  scripts.forEach((source,index) => new Script(source,{filename:"inline-script-"+index+".js"}));
});


test("loadCatalog uses the tenant-scoped public RPC instead of direct catalog table reads", () => {
  const code = sectionBetween("async function loadCatalog()", "let lastProfileValidationError=");
  assert.match(code, /client\.rpc\('public_catalog_by_slug',\{p_slug:RESTAURANT_SLUG\}\)/);
  assert.match(code, /products\.some\(p=>p\.restaurante_id!==restaurant\.id\)/);
  assert.doesNotMatch(code, /\.from\('(categorias|produtos|grupos_adicionais|adicionais|produto_grupos_adicionais|taxas_entrega|cupons|combo_itens|prato_dia_dias)'/);
});

test("shared sound helper reuses the restaurant UUID already resolved by the catalog", () => {
  const code = sectionBetween("async function sharedSoundRestaurantId()", "async function refreshSharedSound");
  assert.match(code, /db\.getRestaurantId\(\)/);
  assert.doesNotMatch(code, /\.from\('restaurantes'\)/);
  assert.match(html, /getRestaurantId:\(\)=>selectedRestaurantId/);
});
