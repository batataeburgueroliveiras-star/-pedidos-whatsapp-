const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const TABLES = ["categorias","produtos","grupos_adicionais","adicionais","produto_grupos_adicionais","combo_itens","prato_dia_dias","cupons","taxas_entrega","configuracoes_som"];
const ID_TABLES = ["categorias","produtos","grupos_adicionais","adicionais","combo_itens","prato_dia_dias","cupons","taxas_entrega"];

function uuid(value,label) {
  if (typeof value !== "string" || !UUID.test(value)) throw new Error(label + ": UUID inválido.");
}
function rowsFor(snapshot,table) {
  const value = snapshot[table] ?? [];
  if (!Array.isArray(value)) throw new Error(table + ": esperado array.");
  return value;
}
function assertTenant(rows,sourceId,table) {
  rows.forEach((row,i) => {
    if (row?.restaurante_id !== sourceId) throw new Error(table + "[" + i + "]: restaurante de origem divergente.");
  });
}
function mapIds(rows,table,makeId,reserved) {
  const result = new Map();
  rows.forEach((row,i) => {
    uuid(row?.id,table + "[" + i + "].id");
    if (result.has(row.id)) throw new Error(table + ": ID de origem duplicado.");
    const next = makeId(table,row.id,i);
    uuid(next,table + "[" + i + "].novo_id");
    if (reserved.has(next)) throw new Error("Colisão ou reutilização de UUID ao importar " + table + ".");
    reserved.add(next);
    result.set(row.id,next);
  });
  return result;
}
function mappedId(map,value,label) {
  if (value == null) return null;
  const next = map.get(value);
  if (!next) throw new Error(label + ": referência não encontrada no mapeamento.");
  return next;
}

/**
 * Produz somente um plano de transformação de catálogo CORONEL.
 * Não conecta ao Supabase nem grava dados. As FKs e IDs são remapeados
 * antes de existir uma futura transação de importação.
 */
export function buildCoronelMenuImportPlan({sourceRestaurant,targetRestaurantId,sourceCatalog,makeId}) {
  if (!sourceRestaurant || sourceRestaurant.slug !== "coronel-gastrobar") {
    throw new Error("A origem precisa ser Coronel Gastrobar; a linha Sushi não pode ser importada.");
  }
  uuid(sourceRestaurant.id,"sourceRestaurant.id");
  uuid(targetRestaurantId,"targetRestaurantId");
  if (sourceRestaurant.id === targetRestaurantId) throw new Error("Origem e destino não podem ser o mesmo restaurante.");
  if (typeof makeId !== "function") throw new TypeError("Informe uma função para gerar novos UUIDs.");
  if (!sourceCatalog || typeof sourceCatalog !== "object") throw new TypeError("Snapshot de cardápio inválido.");

  const source = Object.fromEntries(TABLES.map(table => [table,rowsFor(sourceCatalog,table)]));
  TABLES.filter(table => table !== "produto_adicionais_excluidos").forEach(table => assertTenant(source[table],sourceRestaurant.id,table));
  if (source.configuracoes_som.length > 1) throw new Error("Configuração de som duplicada.");

  // Reservar IDs antigos também impede que o gerador reutilize acidentalmente qualquer UUID da origem.
  const reserved = new Set([targetRestaurantId,sourceRestaurant.id]);
  ID_TABLES.forEach(table => source[table].forEach(row => reserved.add(row.id)));
  const ids = Object.fromEntries(ID_TABLES.map(table => [table,mapIds(source[table],table,makeId,reserved)]));

  const out = {
    categorias: source.categorias.map(r => ({...r,id:ids.categorias.get(r.id),restaurante_id:targetRestaurantId})),
    grupos_adicionais: source.grupos_adicionais.map(r => ({...r,id:ids.grupos_adicionais.get(r.id),restaurante_id:targetRestaurantId})),
    produtos: source.produtos.map(r => ({...r,id:ids.produtos.get(r.id),restaurante_id:targetRestaurantId,categoria_id:mappedId(ids.categorias,r.categoria_id,"produtos.categoria_id")})),
    adicionais: source.adicionais.map(r => ({...r,id:ids.adicionais.get(r.id),restaurante_id:targetRestaurantId,grupo_id:mappedId(ids.grupos_adicionais,r.grupo_id,"adicionais.grupo_id")})),
    produto_grupos_adicionais: source.produto_grupos_adicionais.map(r => ({...r,restaurante_id:targetRestaurantId,produto_id:mappedId(ids.produtos,r.produto_id,"produto_grupos_adicionais.produto_id"),grupo_id:mappedId(ids.grupos_adicionais,r.grupo_id,"produto_grupos_adicionais.grupo_id")})),
    produto_adicionais_excluidos: (sourceCatalog.produto_adicionais_excluidos ?? []).map(r => ({...r,produto_id:mappedId(ids.produtos,r.produto_id,"produto_adicionais_excluidos.produto_id"),adicional_id:mappedId(ids.adicionais,r.adicional_id,"produto_adicionais_excluidos.adicional_id")})),
    combo_itens: source.combo_itens.map(r => ({...r,id:ids.combo_itens.get(r.id),restaurante_id:targetRestaurantId,combo_produto_id:mappedId(ids.produtos,r.combo_produto_id,"combo_itens.combo_produto_id"),produto_id:mappedId(ids.produtos,r.produto_id,"combo_itens.produto_id")})),
    prato_dia_dias: source.prato_dia_dias.map(r => ({...r,id:ids.prato_dia_dias.get(r.id),restaurante_id:targetRestaurantId,produto_id:mappedId(ids.produtos,r.produto_id,"prato_dia_dias.produto_id")})),
    cupons: source.cupons.map(r => ({...r,id:ids.cupons.get(r.id),restaurante_id:targetRestaurantId})),
    taxas_entrega: source.taxas_entrega.map(r => ({...r,id:ids.taxas_entrega.get(r.id),restaurante_id:targetRestaurantId})),
    configuracoes_som: source.configuracoes_som.map(r => ({...r,restaurante_id:targetRestaurantId}))
  };

  const storageObjects = [];
  out.configuracoes_som.forEach(config => {
    if (!config.arquivo_path) return;
    const prefix = sourceRestaurant.id + "/";
    if (typeof config.arquivo_path !== "string" || !config.arquivo_path.startsWith(prefix)) {
      throw new Error("configuracoes_som.arquivo_path: caminho fora da pasta do restaurante.");
    }
    const suffix = config.arquivo_path.slice(prefix.length);
    if (!suffix || suffix.split("/").some(part => !part || part === "." || part === "..")) {
      throw new Error("configuracoes_som.arquivo_path: caminho inválido.");
    }
    const targetPath = targetRestaurantId + "/" + suffix;
    storageObjects.push({bucket:"pedidos-order-sounds",sourcePath:config.arquivo_path,targetPath});
    config.arquivo_path = targetPath;
  });

  // O novo tenant nasce fechado e sem copiar segredo/chave Pix.
  const restaurant = {
    nome:sourceRestaurant.nome,
    slug:sourceRestaurant.slug,
    horario:sourceRestaurant.horario ?? "",
    telefone:sourceRestaurant.telefone ?? "",
    whatsapp:sourceRestaurant.whatsapp ?? "",
    pix_chave:"",
    tempo_preparo_min:sourceRestaurant.tempo_preparo_min ?? 25,
    pedido_minimo:sourceRestaurant.pedido_minimo ?? 0,
    taxa_padrao:sourceRestaurant.taxa_padrao ?? 0,
    aberto:false
  };
  const counts = Object.fromEntries(Object.entries(out).map(([table,values]) => [table,values.length]));
  return Object.freeze({restaurant,targetRestaurantId,tables:Object.freeze(out),storageObjects:Object.freeze(storageObjects),counts:Object.freeze(counts)});
}
