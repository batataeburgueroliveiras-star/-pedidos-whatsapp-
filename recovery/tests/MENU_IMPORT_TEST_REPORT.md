# Testes do preparador de importação CORONEL

**Runtime:** Node.js v22.16.0
**Comando:** node --test menu-import.test.mjs
**Origem dos dados dos testes:** fixtures sintéticas; sem conexão remota.

- 7 testes executados.
- 7 aprovados.
- 0 falhas.

Cobertura:
1. Remapeamento de todos os IDs/relacionamentos e flags obrigatorio/minimo/maximo.
2. Rejeição da linha errada chamada Sushi.
3. Rejeição de linha de catálogo com restaurante_id estrangeiro.
4. Rejeição de FK categoria ausente.
5. Rejeição de FK grupo adicional ausente.
6. Detecção de UUID gerado duplicado ou reutilizado da origem.
7. Tratamento das tabelas vazias encontradas no banco real.

O teste verifica transformação de fixtures, não integridade real de PostgreSQL, escrita na base ou cópia real de Storage.
