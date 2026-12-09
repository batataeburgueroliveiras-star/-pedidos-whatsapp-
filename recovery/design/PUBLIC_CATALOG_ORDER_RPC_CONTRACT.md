# Contratos de RPC e frontend — SUSHI multi-restaurante

**Estado:** especificação de integração, ainda não conectada ao frontend nem ao banco ativo.

## 1. Contexto do restaurante

- Rota pública: \`?restaurante=sushi2\` ou \`?restaurante=coronel-gastrobar\`.
- O frontend normaliza o slug e solicita um catálogo público.
- O backend resolve slug -> restaurante_id dentro do banco.
- Para equipe, o login por e-mail/senha autentica o usuário; o backend busca \`perfis.id = auth.uid()\`, exige \`ativo = true\`, e deriva \`restaurante_id\` do próprio perfil.
- O slug na rota é comparado à associação do perfil para bloquear navegação acidental entre restaurantes; nunca é usado como substituto do vínculo autenticado.

## 2. RPC pública de catálogo

Nome sugerido: \`public_catalog_by_slug(p_slug text)\`.

Comportamento mínimo:
1. Normaliza e valida o slug.
2. Busca um único restaurante ativo/publicável e retorna campos públicos selecionados; nunca retorna \`pix_chave\` privada, credenciais, dados de equipe ou configurações internas.
3. Filtra categorias/produtos/adicionais/grupos/cupons/taxas/combo_itens/prato_dia_dias exclusivamente pelo restaurante encontrado.
4. Valida vínculos produto/grupo/adicional dentro do mesmo restaurante.
5. Retorna a estrutura que o frontend consegue normalizar para os modelos existentes.
6. Slug desconhecido/inativo retorna não encontrado, sem fallback para outro restaurante.
7. A função não retorna pedidos, clientes, endereços ou pagamentos.

A função pode ser SECURITY DEFINER para ler tabelas cujos SELECT serão removidos de anon, mas deve ficar em schema não exposto quando possível, usar search_path vazio, qualificar todas as relações, validar o slug, retornar campos explicitamente selecionados e ter EXECUTE somente para anon/authenticated conforme necessidade pública.

## 3. RPC de criação de pedido

Nome sugerido: \`public_create_order(p_restaurante_slug text, p_payload jsonb, p_idempotency_key text)\`.

Regras:
- Resolver o restaurante no banco pelo slug, sem aceitar \`restaurante_id\` confiável do navegador.
- Carregar produtos ativos/disponíveis do tenant; nunca aceitar preço, subtotal, taxa ou total enviados pelo navegador como autoridade.
- Validar categoria/produto, grupo/adicional, vínculo do produto, flag obrigatório, mínimo e máximo de seleção, itens de combo e exclusões de adicionais.
- Recalcular preços, promoções, descontos/cupons, modalidade, taxas de entrega, pedido mínimo, troco e total com dados atuais do restaurante.
- Validar horário e modalidade no servidor com as regras existentes.
- Criar cliente/pedido/itens/adicionais/endereço/pagamento numa única transação.
- Gravar snapshot de nome/preço e dados relevantes no pedido para preservar o histórico após mudanças do cardápio.
- Usar idempotência para evitar dois pedidos por retry/reenvio da mesma finalização.
- Responder somente o necessário ao cliente: código de acompanhamento, identificador opaco/token e resumo mínimo.

## 4. RPC de rastreamento

Nome sugerido: \`public_track_order(p_restaurante_slug text, p_codigo text)\`.

- Resolver slug para o restaurante.
- Buscar somente pedido com \`restaurante_id\` desse restaurante e código válido.
- Retornar status, itens/snapshots e estimativa permitida, sem expor telefone completo, endereço completo, observações privadas, eventos internos ou dados de pagamentos desnecessários.
- Rate limit e token opaco/segredo de rastreamento precisam ser avaliados; código curto sozinho não deve virar autorização para PII.

## 5. RPCs autenticadas

- \`staff_change_order_status\`: exige JWT, perfil ativo, tenant derivado do perfil, função permitida, transição válida e pedido do mesmo tenant. Preserva bloqueio de pedido online enquanto o pagamento não estiver confirmado.
- \`admin_save_config\`, \`admin_save_fee\`, \`admin_save_coupons\`: exigem admin ativo e operam somente no \`restaurante_atual()\`; não recebem restaurante_id arbitrário.
- \`admin_invite_staff\`: valida JWT do chamador, admin ativo, função permitida e vincula o perfil ao restaurante do admin. Não aceita que o navegador envie um tenant de destino diferente.
- \`admin_provision_restaurant_owner\`: fluxo privilegiado separado, executado apenas por proprietário/plataforma ou ferramenta segura, nunca a partir de um admin comum de restaurante.

## 6. Pagamentos

A integração atual do SUSHI usa configuração singleton, uma chave Asaas e escopo de domínio SUSHI. O modelo alvo exige:
- configuração de provedor/ambiente por restaurante;
- segredo/credencial guardado somente no servidor;
- associação explícita \`restaurante_id\` em tentativa/evento;
- service role consultando pedido e pagamento sempre com tenant explícito;
- webhook autenticado pela configuração/segredo da conta correta;
- idempotência por tenant + referência/evento do provedor;
- conferência do valor, moeda, pedido, tenant e estado antes de atualizar pedido;
- testes de evento duplicado, atrasado, inválido, de outro tenant, valor divergente, estorno e pagamento após cancelamento.

Não habilitar cobrança real do CORONEL no primeiro corte. Homologar apenas sandbox depois de adaptar o modelo.

## 7. Mudanças necessárias no frontend recuperado

- Resolver tenant slug antes de iniciar \`bootRemote()\`.
- Trocar consultas diretas de catálogo (\`categorias\`, \`produtos\`, \`grupos_adicionais\`, \`adicionais\`, \`cupons\`, \`taxas_entrega\`, \`combo_itens\`, \`prato_dia_dias\`, vínculos e exclusões) pela RPC \`public_catalog_by_slug\`.
- Login deve chamar o guard de tenant e preencher perfil/sessão somente após confirmar o restaurante.
- Queries operacionais do painel precisam filtrar explicitamente \`restaurante_id\` e ainda depender das policies RLS.
- Criar pedido e rastrear pedido devem chamar RPCs tenant-aware.
- Realtime: canal e filtros incluem restaurante; dados continuam protegidos por RLS.
- Cache/localStorage/sessionStorage: chave por \`restaurante_id\`; mudança de tenant invalida carrinho, dados carregados e subscriptions.
- Sons/Storage: caminho por UUID do restaurante; cada upload deve ser autorizado para a pasta do próprio tenant.
- Não reutilizar estado do SUSHI para CORONEL quando alternar rota em uma aba já aberta.

## 8. Critérios de aceite de frontend

- URL de Gushi continua carregando apenas Gushi e o login atual não perde compatibilidade.
- URL do CORONEL carrega o catálogo CORONEL, sem produto Gushi.
- Conta CORONEL não autentica em rota Gushi e vice-versa.
- Recarregar a página mantém o tenant correto; logout limpa os dados protegidos.
- Abrir duas abas de restaurantes diferentes não compartilha carrinho, cache ou subscriptions.
- Nenhuma consulta direta pública consegue ler pedidos, clientes, perfis ou pagamentos.
- Testes de pedido, adicionais obrigatórios/opcionais, combo, cupom, taxas, retirada/entrega e status passam para ambos.

## 9. Status real do código

Os módulos \`tenant-auth.mjs\` e \`menu-import.mjs\` são protótipos isolados. Não estão importados pelo HTML publicado; nenhum contrato RPC acima foi criado no banco ativo; nenhuma função Edge ou pagamento foi alterado.
