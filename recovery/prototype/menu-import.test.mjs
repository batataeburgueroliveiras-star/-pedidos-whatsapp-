import test from "node:test";
import assert from "node:assert/strict";
import { buildCoronelMenuImportPlan } from "./menu-import.mjs";

const sourceId = "9b4d38f7-f6b2-4d51-adaf-61522465c15d";
const targetId = "11111111-1111-4111-8111-111111111111";
const oldIds = [
 "10000000-0000-4000-8000-000000000001","20000000-0000-4000-8000-000000000001",
 "30000000-0000-4000-8000-000000000001","40000000-0000-4000-8000-000000000001",
 "50000000-0000-4000-8000-000000000001","60000000-0000-4000-8000-000000000001"
];
const newIds = Array.from({length:12},(_,i) => "aaaaaaaa-aaaa-4aaa-8aaa-" + String(i+1).padStart(12,"0"));
function fixture() {
 const restaurant = {id:sourceId,nome:"Coronel Gastrobar",slug:"coronel-gastrobar",horario:"18h–23h",telefone:"(00) 0000-0000",whatsapp:"5500000000000",pix_chave:"NAO-COPIAR",tempo_preparo_min:35,pedido_minimo:20,taxa_padrao:5,aberto:true};
 const catalog = {
  categorias:[{id:oldIds[0],restaurante_id:sourceId,nome:"Hambúrgueres",ordem:1,ativo:true}],
  grupos_adicionais:[{id:oldIds[1],restaurante_id:sourceId,nome:"Ponto da carne",descricao:"Escolha",ativo:true}],
  produtos:[{id:oldIds[2],restaurante_id:sourceId,categoria_id:oldIds[0],nome:"Burger teste",preco:29.9,is_combo:false}],
  adicionais:[{id:oldIds[3],restaurante_id:sourceId,grupo_id:oldIds[1],nome:"Mal passado",preco:0}],
  produto_grupos_adicionais:[{restaurante_id:sourceId,produto_id:oldIds[2],grupo_id:oldIds[1],obrigatorio:true,minimo:1,maximo:1}],
  produto_adicionais_excluidos:[{produto_id:oldIds[2],adicional_id:oldIds[3]}],
  combo_itens:[{id:oldIds[4],restaurante_id:sourceId,combo_produto_id:oldIds[2],produto_id:oldIds[2],quantidade:1,ordem:0}],
  prato_dia_dias:[],cupons:[],
  taxas_entrega:[{id:oldIds[5],restaurante_id:sourceId,bairro:"Centro",valor:4,ativo:true}],
  configuracoes_som:[{restaurante_id:sourceId,arquivo_path:sourceId + "/som-pedidos"}]
 };
 return {restaurant,catalog};
}
function idFactory() { let i=0; return () => newIds[i++]; }

test("remapeia IDs, referências, obrigatoriedade e caminho do áudio",() => {
 const {restaurant,catalog}=fixture();
 const plan=buildCoronelMenuImportPlan({sourceRestaurant:restaurant,targetRestaurantId:targetId,sourceCatalog:catalog,makeId:idFactory()});
 const cat=plan.tables.categorias[0], group=plan.tables.grupos_adicionais[0], product=plan.tables.produtos[0], addon=plan.tables.adicionais[0];
 assert.equal(product.categoria_id,cat.id);
 assert.equal(addon.grupo_id,group.id);
 assert.equal(plan.tables.produto_grupos_adicionais[0].produto_id,product.id);
 assert.equal(plan.tables.produto_grupos_adicionais[0].grupo_id,group.id);
 assert.equal(plan.tables.produto_grupos_adicionais[0].obrigatorio,true);
 assert.equal(plan.tables.produto_adicionais_excluidos[0].adicional_id,addon.id);
 assert.equal(plan.tables.combo_itens[0].combo_produto_id,product.id);
 assert.equal(plan.tables.taxas_entrega[0].restaurante_id,targetId);
 assert.equal(plan.tables.configuracoes_som[0].arquivo_path,targetId + "/som-pedidos");
 assert.deepEqual(plan.storageObjects,[{bucket:"pedidos-order-sounds",sourcePath:sourceId + "/som-pedidos",targetPath:targetId + "/som-pedidos"}]);
 assert.equal(plan.restaurant.pix_chave,"");
 assert.equal(plan.restaurant.aberto,false);
 const sourceUuids=new Set([sourceId,...oldIds]);
 for (const table of ["categorias","grupos_adicionais","produtos","adicionais","combo_itens","taxas_entrega"]) {
  for (const row of plan.tables[table]) assert.equal(sourceUuids.has(row.id),false);
 }
});

test("não importa a linha Sushi vazia",() => {
 const {restaurant,catalog}=fixture();
 assert.throws(() => buildCoronelMenuImportPlan({sourceRestaurant:{...restaurant,nome:"Sushi",slug:"sushi2"},targetRestaurantId:targetId,sourceCatalog:catalog,makeId:idFactory()}),/Coronel Gastrobar/);
});

test("rejeita linha de catálogo vinculada a outro restaurante",() => {
 const {restaurant,catalog}=fixture(); catalog.produtos[0].restaurante_id="371cf108-b24b-4dcf-8a6a-e47d38c9b3cc";
 assert.throws(() => buildCoronelMenuImportPlan({sourceRestaurant:restaurant,targetRestaurantId:targetId,sourceCatalog:catalog,makeId:idFactory()}),/restaurante de origem divergente/);
});

test("rejeita referência de categoria que não foi exportada",() => {
 const {restaurant,catalog}=fixture(); catalog.produtos[0].categoria_id="70000000-0000-4000-8000-000000000001";
 assert.throws(() => buildCoronelMenuImportPlan({sourceRestaurant:restaurant,targetRestaurantId:targetId,sourceCatalog:catalog,makeId:idFactory()}),/produtos.categoria_id/);
});

test("rejeita referência de grupo de adicional ausente",() => {
 const {restaurant,catalog}=fixture(); catalog.adicionais[0].grupo_id="70000000-0000-4000-8000-000000000001";
 assert.throws(() => buildCoronelMenuImportPlan({sourceRestaurant:restaurant,targetRestaurantId:targetId,sourceCatalog:catalog,makeId:idFactory()}),/adicionais.grupo_id/);
});

test("rejeita colisão de UUIDs gerados e reuso de UUID de origem",() => {
 const {restaurant,catalog}=fixture();
 const same=() => oldIds[0];
 assert.throws(() => buildCoronelMenuImportPlan({sourceRestaurant:restaurant,targetRestaurantId:targetId,sourceCatalog:catalog,makeId:same}),/Colisão ou reutilização/);
});

test("aceita tabelas vazias atuais sem inventar registros",() => {
 const {restaurant,catalog}=fixture();
 catalog.produto_adicionais_excluidos=[];
 const plan=buildCoronelMenuImportPlan({sourceRestaurant:restaurant,targetRestaurantId:targetId,sourceCatalog:catalog,makeId:idFactory()});
 assert.equal(plan.counts.cupons,0);
 assert.equal(plan.counts.prato_dia_dias,0);
 assert.equal(plan.counts.produto_adicionais_excluidos,0);
});
