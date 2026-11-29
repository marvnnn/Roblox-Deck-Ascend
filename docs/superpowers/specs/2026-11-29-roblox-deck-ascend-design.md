# Roblox Deck Ascend — Documento de Design

Data: 2026-11-29
Status: aprovado em 2026-11-29

## 1. Intenção

Um roguelike de construção de baralho (deckbuilder) para Roblox, jogável **solo ou em cooperativo**, em que o jogador sobe uma torre de fantasia lutando com cartas. Referência de **gênero**: Slay the Spire 2 — usamos as mecânicas do gênero, mas cartas, personagens, inimigos, nomes, arte e mundo são **originais**.

**Por que Roblox:** a plataforma é social e muito jogada no celular. O jogo precisa de partidas curtas, de jogar com amigos e de visuais que os outros vejam (é daí que vem a receita).

**Como vai ganhar dinheiro:** visuais + conveniência. **Nunca vender poder.**

## 2. Objetivos, não-objetivos e anti-objetivos

**Objetivos**
- Combate por cartas divertido por si só, em solo e com 2–4 amigos.
- Partidas de ~25–30 min (3 andares de ~8–10 min).
- Motivo para voltar: coleção de lendárias, desbloqueios e passe de temporada.
- Receita com Robux por visuais e conveniência.

**Não-objetivos (por enquanto)**
- PvP.
- Troca de cartas entre jogadores.
- Lançar com todos os personagens e conteúdos — começamos pela versão mínima.

**Anti-objetivos (seria fracasso mesmo funcionando)**
- Vender cartas ou vantagens de combate (pay-to-win).
- Um jogador lento ou ausente travar o grupo.
- Copiar nomes, cartas, arte ou personagens de Slay the Spire.
- Cliente decidir o resultado de qualquer coisa (dano, recompensas, compras) — tudo é decidido no servidor.

## 3. Mundo

**A Torre Partida** — uma torre que atravessa as nuvens e muda de forma toda vez que alguém entra. Diz a lenda que quem chega ao topo realiza um desejo. Cada andar é um bioma (ex.: floresta encantada → minas de cristal → céu de tempestade).

**Personagens**
- **Guerreira** — muita vida, defesa, golpes pesados; protege o grupo.
- **Mago** — feitiços de área e combos; muito dano, frágil.
- **Ladino** — cartas baratas, veneno, muitas jogadas por turno.
- **Suporte (bardo/clérigo)** — depois do lançamento; desbloqueável jogando ou com Robux (conveniência).

## 4. Como o jogo funciona

### 4.1 Lobby
Saguão no pé da torre. Jogadores se encontram, mostram seus visuais, formam grupo (1–4) e entram na torre. Escolha de personagem acontece aqui.

### 4.2 Partida
- **3 andares.** Cada andar tem um mapa com caminhos ramificados e nós: **luta, luta de elite, evento, loja, fogueira** e termina num **chefe**.
- **Navegação em 3D, andando:** entre as lutas, os jogadores andam com seus avatares por um cenário 3D da torre. Ao fim de cada nó, chegam a uma bifurcação com **portais/portas**, cada um mostrando o que vem a seguir (ícone de luta, elite, evento, loja, fogueira ou chefe). Para escolher, o jogador **anda até um portal**.
- **Escolha de caminho no cooperativo:** cada jogador vota ficando em cima de um portal; quando todos estão em um portal (ou acaba um tempo de ~20 s), vence o portal com mais jogadores. O grupo inteiro segue junto.
- **Empate → pedra, papel e tesoura.** Os jogadores dos portais empatados escolhem cada um o seu gesto (botões na tela, ~10 s; quem não escolher recebe um gesto aleatório) e o resultado aparece com animação/emote do avatar. Regra para qualquer número de jogadores: se aparecem **exatamente dois gestos** diferentes, quem fez o gesto perdedor sai da disputa; se aparecem um só ou os três, repete. Acaba quando todos que restam estão no mesmo portal — esse portal vence.
- Ao entrar num nó de luta, a tela muda para o **combate em 2D**; ao vencer, os jogadores voltam ao cenário 3D na próxima bifurcação.
- Baralho inicial fraco por personagem; o jogador melhora durante a partida.
- **Após cada luta:** cada jogador escolhe 1 de 3 cartas (ou pula) e ganha ouro. Itens passivos (**relíquias**, que ajudam o jogador durante a partida) vêm de **elites, chefes**, eventos e loja. Recompensas são individuais — ninguém disputa.
- **Fogueira:** curar ou melhorar uma carta.
- **Loja (nó do mapa):** gasta **Ouro** para comprar cartas, relíquias, poções ou remover uma carta do baralho. Cada jogador compra com o próprio Ouro.

### 4.2.1 Moedas
- **Ouro — moeda da partida.** Ganho em lutas e eventos, gasto nas lojas do mapa. **Zera ao fim da partida.**
- **Moeda permanente (nome provisório: Cristais).** Ganha jogando (fim de partida, chefes, missões, passe) e guardada entre partidas. Compra visuais: danças/emotes, versos de carta, skins 2D, molduras, efeitos. Nunca compra poder.
- **Robux:** compra Cristais, visuais exclusivos, conveniência e o passe de temporada.
- **Elites e chefes dão relíquia** a cada jogador.
- **Chefes dos andares 1 e 2:** cada jogador escolhe 1 de 3 **lendárias** para o resto da partida (além da relíquia).
- **Chefe final:** cada jogador ganha **1 lendária permanente**, que entra na coleção e pode aparecer em partidas futuras.
- **Fim:** todos mortos = partida perdida; desbloqueios conquistados permanecem.

### 4.3 Combate
- **Apresentação em tela 2D (só interface):** personagens e monstros aparecem como ilustrações na interface, com vida, escudo e intenções; as cartas ficam na parte de baixo da tela. Não há arena 3D nem avatares na luta.
- Por turnos: **fase dos jogadores → fase dos inimigos**.
- Inimigos mostram a **intenção** (o que vão fazer) antes da fase dos jogadores.
- Cada jogador tem energia por turno, compra cartas e joga ataques, defesas e habilidades.
- **Fase dos jogadores é simultânea e livre:** qualquer um joga qualquer carta a qualquer momento; cada carta resolve **na hora**, na ordem em que o servidor a recebe. Um jogador pode jogar duas antes do outro jogar uma.
- Cada jogador aperta **"Pular"** quando não quer mais jogar no turno. **O turno só acaba quando todos os jogadores vivos clicaram em "Pular"**; aí os inimigos agem. Não há tempo limite normal.
- **Proteção contra ausente (proposta):** se um jogador ficar ~2 min sem fazer nada no turno, o jogo aperta "Pular" por ele, para não travar o grupo.
- **Indicador do que os colegas estão fazendo** (ex.: "Ana está mirando no Ogro") para combinar jogadas.
- Algumas cartas afetam colegas (dar escudo, energia, cura).
- **No cooperativo, o ataque de um monstro atinge todos os jogadores vivos, com o mesmo valor para cada um** (ex.: intenção "⚔ 8" = 8 de dano em cada jogador, reduzido pelo escudo de cada um).
- Inimigos escalam com o número de jogadores (ex.: mais vida).
- **Morte:** o jogador fica fora do resto da luta, assistindo e mandando emotes. Se o grupo vencer, ele **volta com 1 de vida**. Se todos morrerem, a partida acaba.

### 4.4 Progressão entre partidas
- Coleção de lendárias (do chefe final).
- Desbloqueio de personagens e cartas jogando.
- Níveis de dificuldade crescentes (depois da versão mínima).

## 5. Monetização (visual + conveniência)

- **Visuais (Robux):** versos de carta, efeitos de ataque na interface, ilustrações alternativas (skins 2D) dos personagens, emotes, molduras de retrato/perfil. Como a luta é 2D, esses itens precisam ser desenhados para a interface; nas lutas em grupo todos veem os visuais dos colegas. No lobby (3D), o avatar do jogador exibe emotes e molduras/títulos.
- **Conveniência (Robux):** desbloquear personagem na hora, espaços extras de baralho salvo, opções extras de perfil.
- **Passe de temporada:** trilha grátis + trilha paga, temporadas de algumas semanas com tema visual.
- **Cristais** (moeda permanente, ganha jogando ou comprada com Robux) compram visuais, danças e emotes; alguns visuais são exclusivos de Robux ou do passe. O Ouro da partida nunca é vendido.
- **Regra fixa:** nada vendido altera números de combate.

## 6. Abordagens consideradas

**Ferramentas**
- *Só Roblox Studio* — simples, mas sem versionamento real nem uso do GitHub.
- **Rojo + VS Code + GitHub (escolhido)** — código Luau em arquivos versionados, sincronizado com o Studio pelo Rojo; mapas/modelos/UI visual seguem no Studio. Permite que o Claude escreva e teste o código.
- *roblox-ts* — descartado: camada extra sem ganho para o projeto.

**Escopo**
- *Jogo inteiro de uma vez* — meses até algo jogável; não valida se o combate é divertido.
- **Versão mínima jogável primeiro (escolhido)** — prova o combate antes de investir em lobby, loja e conteúdo.

## 7. Versão mínima jogável (MVP)

Inclui:
- **1 personagem: Mago**, com ~20 cartas no total (baralho inicial + recompensas).
- **1 andar** com caminhos ramificados percorridos a pé em 3D (cenário simples com portais): lutas, 1 elite, 1 fogueira, 1 chefe.
- ~4 inimigos comuns, 1 elite, 1 chefe, com intenções visíveis.
- **Combate completo** em solo e cooperativo (2–4 jogadores, mesmo personagem permitido), com turno livre, botão "Pular" (turno acaba quando todos pularem), proteção contra ausente, morte e retorno com 1 de vida.
- Escolha de caminho por portais com desempate em pedra, papel e tesoura.
- **Ouro e 1 loja** no andar.
- Recompensa de carta após luta e escolha de 1 de 3 lendárias no chefe.
- Lobby simples (formar grupo e entrar). Interface que funcione no celular e no PC.
- Servidor decide tudo; cliente só envia intenções ("jogar carta X no alvo Y") e mostra o resultado.

Fica fora do MVP: outros personagens, andares 2–3, eventos, coleção permanente, salvamento de progresso, Cristais, monetização, passe de temporada, lobby decorado.

**Critério de sucesso do MVP:** um grupo de amigos joga o andar inteiro, entende o combate sem explicação longa e quer jogar de novo.

## 8. Restrições técnicas

- Luau no Roblox; projeto Rojo na pasta `Roblox-Deck-Ascend`, versionado no GitHub (`marvnnn/Roblox-Deck-Ascend`).
- **Servidor autoritativo:** baralho, mão, energia, dano, recompensas e compras existem só no servidor. RemoteEvents validam tipo, dono, turno, energia e frequência de cada pedido.
- Jogadas simultâneas resolvidas em fila no servidor, uma por vez, na ordem de chegada.
- Tratar jogador que sai no meio da partida (sai do grupo; a luta continua sem ele).

## 9. Decisões que ficam com quem construir

- Números de balanceamento: energia por turno, tamanho da mão, vida, dano, ouro.
- Texto e efeito exato de cada carta, inimigo e chefe do MVP (originais, no tema).
- Formato do mapa (quantidade de colunas e nós).
- Estrutura de pastas do projeto Rojo e ferramentas auxiliares (ex.: Wally, Selene, StyLua, framework de testes).
- Visual da interface, desde que funcione em celular e PC.

## 10. Decisões tomadas por Claude (revisar)

- Partidas de ~25–30 min em 3 andares.
- "Pular" automático após ~2 min sem ação (proteção contra ausente).
- Pedra, papel e tesoura: ~10 s para escolher, gesto aleatório se não escolher, regra de eliminação para 3+ jogadores.
- Nome provisório "Cristais" para a moeda permanente; loja vende cartas, relíquias, poções e remoção de carta.
- Loja do mapa entra no MVP; 6 relíquias simples (elite, chefe e loja dão relíquia).
- Mago como personagem do MVP.
- No MVP, o jogador que sai da partida simplesmente sai do grupo (sem reconexão).
- Ninguém entra numa partida já começada.
- O lobby e a navegação pela torre são 3D (com avatares); só a luta é 2D. Por isso os visuais de avatar (emotes, efeitos, títulos) também aparecem durante a partida.
- Escolha de caminho por portais com tempo de ~20 s e maioria de jogadores.

## 11. Pendências para depois
- Aprovar nomes definitivos de moedas, cartas e inimigos.
