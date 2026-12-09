# Auditoria técnica — base para SUSHI multi-restaurante

Data da inspeção: 2026-12-09. Escopo: somente leitura em GitHub, Vercel e Supabase. Nenhuma alteração em produção.

## 1. Recuperação da aplicação

- A implantação READY do projeto Vercel `sushi2-pedidos-whatsapp` foi recuperada por seus 36 fragmentos.
- Os fragmentos e os assets originais do PWA estão versionados nesta branch.
- `restore.sh` foi executado em sandbox isolado: recompôs o HTML (153.132 bytes), validou o gzip, recriou os 36 arquivos `app-part-XX.bin` e restaurou `manifest.json`, `icon.svg` e `sw.js`.
- SHA-256 do HTML recomposto: `072a28163b95339257eaceadaa76dc18eedd0724b1ad4ad4c47e66fe4b1a68d7`.
- Os três scripts inline passaram em `node --check`.
- Limite: isso recupera o artefato de implantação, não o projeto original com módulos-fonte, testes e histórico. A biblioteca Supabase JS é carregada de CDN.

## 2. Aplicação e identificação do restaurante

- O cliente lê o parâmetro de URL `restaurante`, usando `sushi2` como padrão.
- O manifesto PWA mantém `start_url: ./?restaurante=sushi2` e o nome/identidade Gushi.
- A interface dinâmica não é suficiente para isolamento. A camada de banco precisa validar o restaurante em todas as consultas, escritas, RPCs e eventos realtime.

## 3. RLS do SUSHI

- Foram encontradas 46 políticas em 23 tabelas, com RLS habilitado.
- 11 políticas públicas contêm o slug literal `sushi2`: adicionais, categorias, combo_itens, cupons, grupos_adicionais, prato_dia_dias, produto_adicionais_excluidos, produto_grupos_adicionais, produtos, restaurantes e taxas_entrega.
- As mesmas 46 políticas existem no CORONEL, mas não há slug literal do CORONEL nas expressões dessas políticas.
- A migração precisa substituir as condições fixas por resolução segura do restaurante, garantindo que o cliente público só leia dados públicos do slug escolhido e que usuários autenticados só acessem o restaurante associado ao seu perfil ativo.
- Não basta filtrar no JavaScript: as condições precisam ser impostas no PostgreSQL/RLS.

## 4. RPCs de pedido — diferenças concretas

### SUSHI
- `criar_pedido(jsonb)` seleciona explicitamente o restaurante `sushi2` e rejeita outro slug.
- `consultar_pedido(text,text)` também rejeita slug diferente de `sushi2`.
- O fluxo de criação tem validações de produto, adicionais, limites de grupos, cupom, taxa de entrega, idempotência e snapshot histórico.

### CORONEL
- `criar_pedido(jsonb)` resolve o restaurante pelo campo `restaurante` do JSON, com padrão `coronel-gastrobar`.
- `consultar_pedido(text,text)` resolve pelo parâmetro `p_restaurante`.
- A lógica de validação e gravação é muito semelhante, mas não idêntica.

### Decisão técnica necessária
Criar uma versão unificada dessas RPCs que resolva o restaurante por slug, valide que o slug existe e mantenha todas as verificações de preço/itens/limites/idempotência. Não copiar uma função sobre a outra sem preservar as diferenças de pagamento e dados históricos.

## 5. Pagamentos

- A RPC do SUSHI aceita `pix_online` e `cartao_online` além dos métodos presenciais; a RPC do CORONEL aceita apenas métodos presenciais no trecho comparado.
- O SUSHI possui Edge Functions Asaas: checkout, status, recuperação e webhook.
- O checkout auditado identifica pagamentos por pedido e cliente, usa `SUPABASE_SERVICE_ROLE_KEY`, consulta/grava tabelas de pagamento e tenta configurar webhook Asaas.
- O código de checkout contém ambiente Asaas sandbox e referências explícitas à marca SUSHI/domínios SUSHI. Isso não pode ser reutilizado como multi-restaurante sem separar credenciais/configuração por estabelecimento e restringir cada leitura/escrita ao restaurante e pedido corretos.
- Não foram exibidos nem copiados segredos. A migração precisa validar configuração e ambiente do provedor antes de habilitar pagamentos reais.

## 6. Diferenças de banco já conhecidas

- Os dois bancos têm 23 tabelas operacionais de base, mas constraints e ações de foreign key não são idênticas.
- O SUSHI possui restrições adicionais de unicidade/validação em tabelas operacionais; o CORONEL tem constraints adicionais ligadas a tabelas Asaas.
- Os dois bancos têm dados e usuários Auth distintos. Os usuários do CORONEL não podem ser simplesmente assumidos como existentes no SUSHI.
- Dados do CORONEL previamente contados: 138 produtos, 19 categorias, 64 registros de taxas de entrega e 14 pedidos. Esses registros devem ser migrados com IDs/relacionamentos preservados ou mapeados e reconciliados.

## 7. Plano de implementação seguro

1. Manter esta recuperação como baseline imutável e criar um projeto de desenvolvimento separado.
2. Preparar migrações SQL versionadas para constraints, índices, funções e RLS; revisar todas antes de executar.
3. Adaptar o frontend para resolver slug e identidade do estabelecimento sem confiar apenas em parâmetros de URL.
4. Tornar as funções Asaas multi-restaurante com configuração isolada, validação de propriedade do pedido e webhook idempotente.
5. Testar com dados sintéticos de dois restaurantes, incluindo tentativa cruzada de leitura, atualização, cancelamento, pedido, realtime e pagamento.
6. Importar uma cópia de teste dos dados CORONEL e validar contagens, somatórios, vínculos e histórico.
7. Executar teste ponta a ponta em homologação com contas separadas.
8. Somente após aprovação formal, planejar janela de corte, backup, migração real, validação pós-corte e eventual aposentadoria do app antigo.

## 8. Limite de autorização

Esta auditoria não autoriza nem realizou migração, alteração de políticas, execução de SQL em produção, mudança de credenciais, publicação ou exclusão. Os aplicativos atuais devem permanecer ativos até a validação completa e autorização específica do corte.
