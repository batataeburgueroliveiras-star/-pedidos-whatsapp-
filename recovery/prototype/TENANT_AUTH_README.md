# Login vinculado ao restaurante — protótipo isolado

Este módulo demonstra o fluxo de sessão por e-mail e senha e validação de tenant.
Ele NÃO foi conectado ao frontend publicado, NÃO altera Supabase e NÃO substitui
RLS ou autorização de RPC/Edge Functions.

Contrato:
1. A rota fornece o slug solicitado (\`?restaurante=...\`).
2. Supabase Auth valida e-mail e senha por \`signInWithPassword\`.
3. O \`auth.uid()\` precisa possuir perfil ativo em \`perfis\` (perfil.id = auth.uid()).
4. \`perfis.restaurante_id\` é usado para buscar \`restaurantes.id\`.
5. O slug retornado pelo banco precisa corresponder ao solicitado; divergência encerra a sessão.
6. O cliente nunca escolhe o UUID do tenant para obter acesso.

A implementação final ainda depende de RLS tenant-aware, RPC pública de catálogo
por slug, RPCs operacionais com validação de pertencimento e adaptação de
Realtime/Storage/cache. Este módulo é uma defesa adicional no cliente, não a
fronteira de segurança.
