# Teste da versão mínima (v0.1)

## Como abrir

1. No terminal, na pasta do projeto: `rojo serve`
2. Abra o Roblox Studio com um lugar vazio (Baseplate). Apague a peça `Baseplate`.
3. No Studio: aba **Plugins → Rojo → Connect**.
4. **Play** (solo) ou **Test → Clients and Servers** com 2–3 jogadores (cooperativo).
5. Deixe a janela **Output** aberta: qualquer texto vermelho é bug; copie e mande.

Anote em cada item: ✅ funcionou, ❌ não funcionou (o que aconteceu).

## 0. Básico

- [ ] O Output mostra `[Roblox Deck Ascend] servidor pronto` e nenhum erro vermelho.
- [ ] Aparece o lobby: chão verde, torre ao fundo, plataforma azul "Portal da Torre".

## 1. Solo

- [ ] Ficar na plataforma inicia a contagem de 10 s; sair dela cancela.
- [ ] Ao fim, o personagem vai para a sala com 2 portais "⚔ Luta" e o painel de votação no topo.
- [ ] Entrar num portal abre a tela de combate 2D.
- [ ] Tocar **Faísca** e depois o inimigo tira 6 de vida e gasta 1 de energia.
- [ ] Cartas sem alvo (Barreira Arcana) são jogadas com um toque.
- [ ] **Pular** faz os inimigos agirem (vida/escudo mudam) e começa o turno 2 com 5 cartas e 3 de energia.
- [ ] Vencer mostra 3 cartas; escolher (ou Pular) volta à sala com novos portais.
- [ ] **Loja**: comprar carta gasta Ouro; remover carta funciona uma vez; "Sair da loja" volta à sala.
- [ ] **Fogueira**: Descansar cura; Melhorar carta mostra o baralho e a carta ganha "+".
- [ ] **Elite** dá uma relíquia (aparece no rodapé das telas de escolha).
- [ ] **Chefe** dá relíquia e a escolha de lendária; depois aparece "👑 Vitória!" e você volta ao lobby em ~8 s.
- [ ] Morrer de propósito (só pular) mostra "💀 Derrota" e volta ao lobby.

## 2. Cooperativo (2 e 3 jogadores)

- [ ] Todos na plataforma entram juntos no mesmo grupo.
- [ ] Vida dos inimigos maior que no solo.
- [ ] Jogadores jogam cartas fora de ordem (um joga duas antes do outro jogar uma).
- [ ] O turno só acaba quando **todos** apertam Pular.
- [ ] O ataque do monstro tira o mesmo valor de todos (menos o escudo de cada um).
- [ ] Escudo Compartilhado / Transferir Mana / Toque Curativo funcionam num aliado.
- [ ] "🎯 escolhendo alvo / mirando em …" aparece para os colegas.
- [ ] Jogador caído vê a luta, manda reações (👍😂😱❤) e volta com 1 de vida se o grupo vencer.
- [ ] Empate de portal (1×1 e 1×1×1) abre pedra-papel-tesoura; o emoji aparece sobre a cabeça; repete até ter vencedor.
- [ ] Ninguém escolhe gesto em 10 s → o jogo escolhe sozinho.
- [ ] Fechar um cliente no meio do turno: o resto continua.
- [ ] Fechar um cliente na tela de recompensa: o resto continua.
- [ ] Ficar 2 min parado no combate → "Pular" automático.

## 3. Celular

- [ ] **Test → Device** em um iPhone na horizontal: nada cortado, botões fáceis de tocar.

## Resultado

(preencher)
