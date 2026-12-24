# Estrutura modular do CV Hub

O `gakuran.lua` continua sendo **um arquivo único** para o executor/loader, mas
agora ele é **gerado** a partir dos módulos em `src/` pelo `build.py`.

> **Não edite `gakuran.lua` diretamente.** Edite o módulo correspondente em
> `src/` e rode `python build.py`. O build só acrescenta comentários de
> cabeçalho entre os módulos — nenhuma linha de código é alterada.

## Como usar

```bash
python build.py            # gera gakuran.lua
python build.py --watch    # vigia src/ e reconstrói ao salvar (Ctrl+C para sair)
python build.py --check    # retorna erro se gakuran.lua estiver desatualizado
python build.py --list     # lista os módulos na ordem de montagem
python build.py -o outro.lua
```

Requisito: Python 3.9+ (somente biblioteca padrão).

## Organização

```text
src/
├── 00_header.lua              # cabeçalho de documentação do script
├── main/
│   ├── entry.lua              # abre CVHubMain e limpa instância anterior
│   └── exit.lua               # fecha CVHubMain + bootstrap/fallback de erro
├── core/                      # base do script
│   ├── rturn_settings.lua     # tuneis TURN_SPEED, SIDE_ANGLE, ...
│   ├── config.lua             # tabela CONFIG (opções padrão)
│   ├── config_io.lua          # auto-save/auto-load em CVHub_config.lua
│   ├── services.lua           # serviços do Roblox, identidade de thread, logs
│   ├── dev_console.lua        # bloqueio do F9 e log()
│   ├── game_modules.lua       # require seguro dos módulos do jogo
│   ├── parry_log.lua          # console do parry (CVHub_parry_log.txt)
│   ├── network.lua            # canais de broadcast/rede
│   ├── state.lua              # estado compartilhado + track()
│   ├── helpers.lua            # serverNow, ping, personagem, distância...
│   ├── controls.lua           # setters dos toggles
│   ├── keys.lua               # teclas globais / captura de teclas
│   └── cleanup.lua            # api.Destroy / unload
├── combat/                    # lógica de combate
│   ├── crit_timing.lua        # timing do M2 (crit) pelo jogo/evento
│   ├── crit_latency.lua       # latência, lead de input e diagnóstico
│   ├── input_binds.lua        # binds de teclado/mouse
│   ├── m1_prediction.lua      # hitbox real do golpe (altura, estilo, passo)
│   ├── block_gate.lua         # o jogo deixa levantar a guarda? (e o motivo)
│   ├── auto_tune.lua          # antecedência, tempo do crit e alcance aprendidos
│   ├── parry_eval.lua         # decide se o golpe pega em mim e quando
│   ├── parry_result.lua       # resultado de cada golpe (console e auto tune)
│   ├── anim_timing.lua        # estilo, attack speed, windup e combo
│   ├── parry.lua              # levantar/soltar a guarda e fila de golpes
│   ├── m1_hold.lua            # solta o meu M1 quando um golpe chega antes do meu soco
│   ├── counter.lua            # agenda do Auto Counter
│   ├── ap_breaker.lua         # animações falsas de M1
│   ├── counter_exec.lua       # execução/verificação do counter
│   ├── detection.lua          # M1Windup, StyleCritWindup, animações...
│   ├── network_events.lua     # handlers dos eventos de rede
│   └── main_loop.lua          # loop principal (Heartbeat)
├── features/                  # recursos do script
│   ├── whitelist.lua          # whitelist do parry e do counter
│   ├── esp.lua                # ESP/HUD
│   ├── fov.lua                # cálculo de FOV/câmera
│   ├── lok_speed.lua          # Lok Speed (câmera)
│   ├── lok_speed_blatant.lua  # Lok Speed Blatante (gira o personagem)
│   ├── dsync.lua              # DSync (hook de CFrame)
│   ├── rturn.lua              # Virada do R
│   ├── range_indicator.lua    # discos/cones de range e FOV
│   └── character_watch.lua    # observação de personagens
└── ui/                        # interface
    ├── mobile_layout.lua      # layout responsivo/touch
    ├── mobile_bar.lua         # barra rápida mobile
    ├── load_error.lua         # limpeza de aviso de erro antigo
    ├── photo_icon.lua         # foto/ícone embutido (base64)
    ├── menu_theme.lua         # THEME, applyTheme, new()
    ├── menu_icons.lua         # tabela UI do menu + ícones desenhados
    ├── menu_layout.lua        # janela, lateral, busca, abas, subabas, colunas
    ├── menu_widgets.lua       # toggle, slider, dropdown, keybind, status, help
    ├── menu_custom.lua        # helpers de cores/presets
    ├── pages_parry.lua        # página PARRY
    ├── pages_counter.lua      # página COUNTER
    ├── pages_rturn.lua        # página VIRADA R
    ├── pages_breaker.lua      # página AP BREAKER
    ├── pages_dsync.lua        # página DSYNC
    ├── pages_visual.lua       # página VISUAL
    ├── pages_console.lua      # página CONSOLE
    ├── parry_overlay.lua      # janelinha do console na tela
    ├── pages_custom.lua       # página CUSTOM
    ├── pages_settings.lua     # página SETTINGS
    ├── window.lua             # arrastar, minimizar, botão flutuante
    ├── mobile_responsive.lua  # inicialização mobile
    └── refresh_stats.lua      # refresh global e estatísticas
```

## Ordem importa

Os módulos são concatenados **na mesma ordem da lista `MODULES` do
`build.py`** e formam um único chunk Lua/Luau. Por isso:

- os `local` de um módulo continuam visíveis nos módulos seguintes (é assim
  que o script original funciona e evita o limite de locals do Luau);
- não reordene módulos nem separe um bloco que compartilha `local` sem revisar
  as dependências;
- os módulos são **fragmentos**, não módulos `return { ... }` independentes.

## Como adicionar um módulo

1. Crie o arquivo na pasta mais adequada dentro de `src/` (ex.:
   `src/features/meu_recurso.lua`).
2. Abra `build.py` e adicione `("features/meu_recurso.lua", "Descrição curta.")`
   na posição correta da lista `MODULES`.
3. Rode `python build.py` (ou `python build.py --watch`).
4. Use `python build.py --check` antes de commitar para garantir que o
   `gakuran.lua` gerado está em dia.

## Compatibilidade

- `gakuran.lua` gerado mantém o mesmo código e o mesmo carregamento do loader
  em `README.md` (que usa `loadstring(game:HttpGet(...))`).
- Os scripts `auto-push.*` continuam vigiando `gakuran.lua`; depois de rodar o
  build, o push automático detecta a mudança normalmente.
