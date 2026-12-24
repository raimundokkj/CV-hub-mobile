#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Construtor do CV Hub (gakuran.lua).

Os módulos ficam em src/ e são concatenados NA ORDEM DEFINIDA EM MODULES
para gerar o script final gakuran.lua (arquivo único carregado pelo loader).

Importante:
  * A ordem dos módulos é obrigatória: o script compartilha os mesmos `local`
    entre as seções (o build só adiciona comentários de cabeçalho entre eles).
  * Não altere gakuran.lua diretamente: edite os arquivos em src/ e rode:
        python build.py
    ou, para reconstruir automaticamente a cada alteração:
        python build.py --watch

Uso:
    python build.py                 gera gakuran.lua
    python build.py --watch         vigia src/ e reconstrói ao salvar
    python build.py --check         falha se gakuran.lua estiver desatualizado
    python build.py --list          lista os módulos na ordem do build
    python build.py -o outro.lua    grava em outro arquivo
"""

from __future__ import annotations

import argparse
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SRC_DIR = ROOT / "src"
DEFAULT_OUTPUT = ROOT / "gakuran.lua"

# ---------------------------------------------------------------------------
# MANIFESTO DE MÓDULOS (a ordem aqui é a ordem do script final)
# ---------------------------------------------------------------------------
# Cada item: (caminho relativo dentro de src/, descrição curta)
# Para adicionar um módulo novo: crie o arquivo em src/ e inclua-o na posição
# correta desta lista (respeitando as dependências de `local` do script).
MODULES: list[tuple[str, str]] = [
    ("00_header.lua", "Cabeçalho de documentação do script (visão geral, FOV, detecção e teclas)."),

    # --- Funções auxiliares de topo (fora do CVHubMain) ---------------------
    ("core/rturn_settings.lua", "Tuneis globais da virada do R (TURN_SPEED, SIDE_ANGLE, HIT_DELAY, RETURN_EARLY)."),
    ("ui/mobile_layout.lua", "Layout responsivo/touch do menu (escala, posição e tamanho da janela)."),
    ("ui/mobile_bar.lua", "Barra rápida de controles mobile (TUDO / PARRY / COUNTER / APB / DSYNC)."),
    ("combat/crit_timing.lua", "Timing do crit (M2): CombatConfig, StyleCritWindup e resolução do windup."),
    ("combat/crit_latency.lua", "Calibração de latência, lead de input e diagnóstico interno."),
    ("combat/input_binds.lua", "Resolução e comparação de binds (teclas e botões do mouse)."),
    ("combat/m1_prediction.lua", "Hitbox real do golpe (tamanho, altura, estilo, passo e velocidade)."),
    ("combat/block_gate.lua", "Condições do jogo pra levantar a guarda e o motivo quando não deixa."),
    ("features/esp.lua", "ESP/HUD: vida, estilo e cooldown do M2/R dos jogadores + HUD próprio."),
    ("ui/load_error.lua", "Limpeza de avisos antigos de erro de carregamento na tela."),
    ("ui/photo_icon.lua", "Ícone/foto embutida em base64 e aplicação via EditableImage."),

    # --- Corpo principal (dentro de CVHubMain) ------------------------------
    ("main/entry.lua", "Abertura de CVHubMain e limpeza de uma instância anterior."),
    ("core/config.lua", "Tabela CONFIG com todas as opções padrão do script."),
    ("core/config_io.lua", "Auto-save/auto-load do CONFIG em CVHub_config.lua."),
    ("core/services.lua", "Serviços do Roblox, identidade de thread e buffer de logs."),
    ("core/dev_console.lua", "Bloqueio do console do Roblox (F9) e função log()."),
    ("core/game_modules.lua", "Require seguro dos módulos do jogo (Block, M2, CombatConfig etc.)."),
    ("core/network.lua", "Canais de rede/broadcast do jogo (CombatBroadcastURE etc.)."),
    ("core/state.lua", "Estado compartilhado, lista de conexões e utilitário track()."),
    ("core/parry_log.lua", "Console do parry: registro dos golpes com o motivo e gravação em arquivo."),
    ("combat/auto_tune.lua", "Auto tune: antecedência pelo ping, tempo do crit e alcance por estilo."),
    ("core/helpers.lua", "Helpers gerais: serverNow, ping, personagem, HRP, distância e msToSec."),
    ("combat/anim_timing.lua", "Helpers de animação/timing do M1 (estilo, attack speed, windup, combo)."),
    ("features/fov.lua", "Cálculo de FOV/câmera (getFovFrame, isInFOV) e validação de personagens."),
    ("features/lok_speed.lua", "Lok Speed: puxa a câmera para o atacante fora do FOV do Parry."),
    ("features/lok_speed_blatant.lua", "Lok Speed Blatante: gira o personagem para o atacante fora do FOV."),
    ("combat/parry.lua", "Block/Auto Parry: releaseBlock, pressBlock e fila de hits (addHit)."),
    ("combat/m1_hold.lua", "Solta o M1 do jogador enquanto um golpe chega antes do soco dele."),
    ("combat/counter.lua", "Auto Counter: agenda o M2 e envia input real/módulo do jogo."),
    ("combat/ap_breaker.lua", "AP Breaker: animações falsas de M1 para enganar o parry inimigo."),
    ("features/dsync.lua", "DSync: hook de CFrame/HumanoidRootPart para dessincronizar a posição."),
    ("combat/counter_exec.lua", "Execução/verificação da tentativa de counter (estimar, disparar, verificar)."),
    ("features/rturn.lua", "Virada do R: controla a rotação do personagem e o timing por estilo."),
    ("combat/detection.lua", "Detecção de golpes (M1Windup, StyleCritWindup, animações e atributos)."),
    ("combat/parry_eval.lua", "Decide se um golpe pega em mim e a hora do contato."),
    ("combat/parry_result.lua", "Resultado de cada golpe: console, auto tune e hora de soltar a guarda."),
    ("combat/network_events.lua", "Handlers de eventos de rede (perfect block, broadcasts)."),
    ("combat/main_loop.lua", "Loop principal (Heartbeat): expira hits, solta block, agenda counter etc."),
    ("features/range_indicator.lua", "Indicadores visuais de range e FOV no chão (discos e cones)."),
    ("features/character_watch.lua", "Observação de personagens/jogadores (hooks de animação, atributos e reset)."),
    ("core/controls.lua", "Setters de estado dos toggles (AutoParry, AutoCounter, DSync etc.)."),
    ("features/whitelist.lua", "Whitelist do Auto Parry e do Counter (marcados por UserId)."),
    ("core/keys.lua", "Teclas globais (F6/F7/F8/F10/F11, RightShift, captura de teclas)."),

    # --- Menu (UI) ----------------------------------------------------------
    ("ui/menu_theme.lua", "Tema do menu: THEME, applyTheme, getGuiParent e construtor new()."),
    ("ui/menu_icons.lua", "Tabela UI do menu e ícones desenhados em código."),
    ("ui/menu_layout.lua", "Estrutura visual: janela, lateral, busca, abas, subabas e colunas."),
    ("ui/menu_widgets.lua", "Peças do menu: toggle, slider, dropdown, keybind, status, help e botão."),
    ("ui/menu_custom.lua", "Helpers de customização do tema (cores RGB, presets e prévia)."),
    ("ui/pages_parry.lua", "Página PARRY (Auto Parry, FOV, range, miss chance, facing, Lok Speed)."),
    ("ui/pages_counter.lua", "Página COUNTER (Auto Counter, delay, FOV, range e teclas)."),
    ("ui/pages_rturn.lua", "Página VIRADA R (velocidade, tempo de volta e lead)."),
    ("ui/pages_breaker.lua", "Página AP BREAKER (toggle, intervalo e status)."),
    ("ui/pages_dsync.lua", "Página DSYNC (toggle, tecla, offset e status)."),
    ("ui/pages_visual.lua", "Página VISUAL (ESP, vida própria, anéis e cone)."),
    ("ui/pages_console.lua", "Página CONSOLE (golpes com o motivo, resumo e filtro)."),
    ("ui/pages_custom.lua", "Página CUSTOM (presets, prévia e cores RGB do tema)."),
    ("ui/pages_settings.lua", "Página SETTINGS (atalhos, auto save, mobile, debug e unload)."),
    ("ui/window.lua", "Interação da janela: arrastar, minimizar/ocultar e botão flutuante."),
    ("ui/parry_overlay.lua", "Janelinha do console do parry na tela."),
    ("ui/mobile_responsive.lua", "Inicialização do layout mobile e da barra de controles touch."),
    ("ui/refresh_stats.lua", "Refresh global da UI e estatísticas periódicas."),

    # --- Finalização --------------------------------------------------------
    ("core/cleanup.lua", "API pública e limpeza/unload (api.Destroy e liberação de recursos)."),
    ("main/exit.lua", "Fechamento de CVHubMain e bootstrap com fallback visual de erro."),
]

RULE = "-- " + "=" * 76

BUILD_HEADER = "\n".join(
    [
        RULE,
        "-- CV Hub — arquivo gerado automaticamente por build.py",
        "-- NÃO EDITE ESTE ARQUIVO DIRETAMENTE: altere os módulos em src/ e rode:",
        "--     python build.py",
        RULE,
        "",
    ]
) + "\n"


class BuildError(Exception):
    """Erro amigável de build (módulo ausente, vazio ou inválido)."""


def _normalize_newlines(text: str) -> str:
    return text.replace("\r\n", "\n").replace("\r", "\n")


def load_module(rel: str) -> str:
    path = SRC_DIR / rel
    if not path.is_file():
        raise BuildError(f"Módulo não encontrado: src/{rel}")
    try:
        text = path.read_text(encoding="utf-8")
    except UnicodeDecodeError as exc:
        raise BuildError(f"src/{rel} não está em UTF-8 válido: {exc}") from exc
    text = _normalize_newlines(text)
    if not text.strip():
        raise BuildError(f"Módulo vazio: src/{rel}")
    if not text.endswith("\n"):
        text += "\n"
    return text


def _banner(index: int, total: int, rel: str, description: str) -> str:
    lines = [
        RULE,
        f"-- [{index:02d}/{total:02d}] src/{rel}",
    ]
    if description:
        lines.append(f"-- {description}")
    lines.append(RULE)
    return "\n".join(lines) + "\n"


def assemble(with_banners: bool = True) -> bytes:
    """Monta o script final em UTF-8 com quebras de linha CRLF."""
    total = len(MODULES)
    parts: list[str] = []

    def last_chunk_tail() -> str:
        for part in reversed(parts):
            if part:
                return part[-2:]
        return ""

    if with_banners:
        parts.append(BUILD_HEADER)

    seen: set[str] = set()
    for index, (rel, description) in enumerate(MODULES, start=1):
        if rel in seen:
            raise BuildError(f"Módulo duplicado no manifesto: {rel}")
        seen.add(rel)

        text = load_module(rel)
        if with_banners:
            if parts and not last_chunk_tail() == "\n\n":
                parts.append("\n")
            parts.append(_banner(index, total, rel, description))
        parts.append(text)

    text = "".join(parts)
    return text.replace("\n", "\r\n").encode("utf-8")


def _atomic_write(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    try:
        tmp.write_bytes(data)
        os.replace(tmp, path)
    finally:
        if tmp.exists():
            try:
                tmp.unlink()
            except OSError:
                pass


def build(output: Path) -> bool:
    """Gera o arquivo final. Retorna True se o conteúdo mudou."""
    data = assemble(with_banners=True)
    output = output.resolve()
    old = output.read_bytes() if output.is_file() else None
    if old == data:
        return False
    _atomic_write(output, data)
    return True


def _module_line_count(rel: str) -> int:
    return load_module(rel).count("\n")


def cmd_list() -> int:
    total = len(MODULES)
    print(f"{total} módulos em src/ (ordem de montagem):\n")
    for index, (rel, description) in enumerate(MODULES, start=1):
        lines = _module_line_count(rel)
        print(f"  {index:02d}. {rel:<32} {lines:>4} linhas")
        if description:
            print(f"      {description}")
    return 0


def cmd_check(output: Path) -> int:
    data = assemble(with_banners=True)
    output = output.resolve()
    if not output.is_file():
        print(f"[check] {output.name} não existe. Rode: python build.py")
        return 1
    if output.read_bytes() != data:
        print(f"[check] {output.name} está desatualizado. Rode: python build.py")
        return 1
    print(f"[check] {output.name} está atualizado ({len(MODULES)} módulos).")
    return 0


def _timestamp() -> str:
    return time.strftime("%H:%M:%S")


def watch(output: Path, interval: float = 0.4) -> int:
    watched = [SRC_DIR / rel for rel, _ in MODULES]
    watched.append(Path(__file__).resolve())

    def snapshot() -> dict[Path, tuple[int, int]]:
        snap: dict[Path, tuple[int, int]] = {}
        for path in watched:
            try:
                st = path.stat()
                snap[path] = (st.st_mtime_ns, st.st_size)
            except FileNotFoundError:
                snap[path] = (-1, -1)
        return snap

    def rebuild() -> None:
        try:
            changed = build(output)
            status = "atualizado" if changed else "sem mudanças"
            print(f"[{_timestamp()}] build ok ({len(MODULES)} módulos, {output.name} {status})", flush=True)
        except BuildError as exc:
            print(f"[{_timestamp()}] ERRO: {exc}", file=sys.stderr, flush=True)

    before = snapshot()
    rebuild()
    print(f"Vigiando {len(MODULES)} módulos em src/... (Ctrl+C para sair)", flush=True)
    try:
        while True:
            time.sleep(interval)
            after = snapshot()
            if after != before:
                before = after
                rebuild()
    except KeyboardInterrupt:
        print("\nWatch encerrado.")
        return 0


def make_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Monta gakuran.lua a partir dos módulos em src/.",
    )
    parser.add_argument(
        "-o",
        "--output",
        type=Path,
        default=DEFAULT_OUTPUT,
        help=f"arquivo de saída (padrão: {DEFAULT_OUTPUT.name})",
    )
    parser.add_argument(
        "-w",
        "--watch",
        action="store_true",
        help="vigia src/ e reconstrói automaticamente ao salvar",
    )
    parser.add_argument(
        "-c",
        "--check",
        action="store_true",
        help="verifica se o arquivo de saída está atualizado (não grava)",
    )
    parser.add_argument(
        "-l",
        "--list",
        action="store_true",
        help="lista os módulos na ordem de montagem",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        try:
            sys.stdout.reconfigure(encoding="utf-8", errors="replace")
            sys.stderr.reconfigure(encoding="utf-8", errors="replace")
        except (OSError, ValueError):
            pass

    args = make_parser().parse_args(argv)
    output: Path = args.output

    try:
        if args.list:
            return cmd_list()
        if args.check:
            return cmd_check(output)
        if args.watch:
            return watch(output)
        t0 = time.perf_counter()
        changed = build(output)
        elapsed = (time.perf_counter() - t0) * 1000
        data = output.read_bytes() if output.is_file() else b""
        lines = data.count(b"\n")
        status = "gerado" if changed else "já estava atualizado"
        print(
            f"OK: {output.name} {status} | {len(MODULES)} módulos | "
            f"{lines} linhas | {len(data) / 1024:.1f} KB | {elapsed:.0f} ms"
        )
        return 0
    except BuildError as exc:
        print(f"ERRO: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
