# Roblox Deck Ascend

Roguelike de construção de baralho para Roblox, jogável **solo ou em grupo (até 4 jogadores)**. O grupo sobe a **Torre Partida**, um mundo de fantasia que muda a cada partida, lutando com cartas.

- **Combate em 2D por cartas.** Todos jogam ao mesmo tempo, em qualquer ordem, e o turno acaba quando todos apertam **Pular**.
- **Navegação em 3D.** Entre as lutas, os jogadores andam com seus avatares e votam no caminho ficando em cima de um portal. Se der empate, decidem no **pedra, papel e tesoura**.
- **Morte no cooperativo.** Quem cai assiste à luta e volta com 1 de vida se o grupo vencer.
- **Ao longo do caminho:** lutas, elites, loja, fogueira e chefe. Elites e chefes dão **relíquias**, e o chefe também dá uma **carta lendária**.

> **Status:** versão mínima jogável (MVP) em teste: 1 andar, o personagem Mago, 19 cartas, 6 inimigos e 6 relíquias. Monetização, salvamento de progresso e outros personagens vêm depois.

---

## Como rodar o jogo

### O que você precisa
- [Roblox Studio](https://create.roblox.com/)
- [Git](https://git-scm.com/)
- [Rokit](https://github.com/rojo-rbx/rokit), que instala as outras ferramentas (Rojo, Lune, StyLua, Selene) nas versões do projeto

### 1. Baixar o projeto e as ferramentas
```bash
git clone https://github.com/marvnnn/Roblox-Deck-Ascend.git
cd Roblox-Deck-Ascend
git checkout mvp          # enquanto o MVP não estiver na main
rokit install             # instala as versões listadas em rokit.toml
rojo plugin install       # instala o plugin do Rojo no Roblox Studio
```

### 2. Ligar o Rojo
O Rojo sincroniza os arquivos da pasta `src/` com o Studio em tempo real.
```bash
rojo serve
```
Deixe esse terminal aberto. Ele mostra `Rojo server listening` na porta **34872**.

### 3. Abrir no Studio
1. Abra o Roblox Studio, clique em **New** e escolha **Baseplate**.
2. No **Explorer**, apague `Workspace → Baseplate`. O jogo cria o próprio cenário.
3. Na aba **Plugins**, clique em **Rojo → Connect** (endereço `localhost`, porta `34872`).
4. Abra **View → Output**. Os erros aparecem ali.

### 4. Jogar
- **Solo:** aperte **Play** (F5). Ande até a plataforma azul **"Portal da Torre"** e espere 10 segundos.
- **Em grupo:** aba **Test → Clients and Servers**, escolha **2 Players** ou mais e clique em **Start**. Leve todos até a plataforma.
- **Celular:** aba **Test → Device**, escolha um telefone na horizontal e aperte Play.

Se tudo estiver certo, o Output mostra `[Roblox Deck Ascend] servidor pronto`.

A lista completa do que testar está em [`docs/PLAYTEST.md`](docs/PLAYTEST.md).

### Gerar um arquivo do jogo, sem o Studio aberto
```bash
rojo build -o build/game.rbxl
```
Abra `build/game.rbxl` no Studio.

---

## Como jogar

| Ação | Como |
|---|---|
| Entrar na torre | Ficar na plataforma azul do lobby por 10 s (até 4 jogadores entram juntos) |
| Escolher o caminho | Andar até um portal (⚔ Luta, 💀 Elite, 🪙 Loja, 🔥 Fogueira, 👑 Chefe) |
| Jogar uma carta | Tocar na carta e, se ela tiver alvo, tocar no inimigo ou no aliado |
| Terminar o turno | Apertar **Pular**; os monstros agem quando todos tiverem pulado |
| Desempate | Escolher ✊ ✋ ✌ em até 10 s |

- **Ataques dos monstros** atingem todos os jogadores vivos com o mesmo valor.
- **Quem fica 2 minutos parado** no combate pula o turno automaticamente.
- **Quem não escolhe em 60 s** na recompensa, loja ou fogueira recebe a escolha padrão.

---

## Desenvolvimento

### Testes
As regras do jogo (`src/shared/Core` e `src/shared/Data`) não usam nenhuma API do Roblox. Por isso dá para testá-las fora do Studio com o Lune:
```bash
lune run tests/run
```
Para adicionar um teste, crie `tests/<nome>.spec.luau` e inclua o nome na lista `SPECS` de `tests/run.luau`.

### Formatação e verificação
```bash
stylua src tests     # formata
selene src           # procura erros comuns
```

### Estrutura
```
src/
  shared/            → ReplicatedStorage.Shared (servidor e cliente)
    Core/            regras puras: Combat, Deck, Run, MapGen, Vote, Rps, Rewards, Shop, Rng
    Data/            conteúdo e balanceamento: Cards, Enemies, Relics, Config
    Net/             RemoteEvents, validação e limite de frequência
  server/            → ServerScriptService.Server
    Services/        NetService, PartyService (lobby), TowerService (partidas)
    World/           RoomBuilder (lobby e salas de portais gerados por código)
  client/            → StarterPlayerScripts.Client
    Ui/              telas 2D: combate, recompensa, loja, fogueira, desempate, HUD
tests/               testes em Lune
docs/                design, plano e checklist de teste
```

### Regras do código
- **Servidor autoritativo.** O cliente só envia intenções, como "jogar a carta X no alvo Y". Vida, dano, ouro e recompensas são decididos no servidor.
- **Balanceamento centralizado.** Os números ficam em `src/shared/Data/Config.luau`.
- **Textos do jogo em português.** Cartas, inimigos, nomes e arte são originais.

### Documentos
- [Design do jogo](docs/superpowers/specs/2026-11-29-roblox-deck-ascend-design.md)
- [Plano da versão mínima](docs/superpowers/plans/2026-11-29-mvp.md)
- [Checklist de teste](docs/PLAYTEST.md)
