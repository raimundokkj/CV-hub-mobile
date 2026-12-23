--[[
=====================================================================
  (Gakuran) — AUTO PARRY + AUTO COUNTER  (client-side, "safe" mode)
=====================================================================
  O que este script faz:
   * AUTO PARRY  -> usa o próprio módulo cliente do jogo
                    (CombatSystemClient.Combat.Base.Block):
                    chama Block.Block() / Block.Unblock(), que são
                    exatamente as funções que o bind de F (BlockInput)
                    do jogo chama. Nada de FireServer na mão.
   * AUTO COUNTER-> dispara o M2 do jogador quando um inimigo começa o
                    crit (M2) dele: tenta a tecla R (input real) e, se
                    não confirmar, chama o próprio M2.OnM2Activated() do
                    jogo (com a identidade do thread ajustada para 2).
                    O delay é configurado em MILISSEGUNDOS (CounterDelayMs).
   * VIRADA DO R (tuneis no topo do arquivo): ao apertar R, desliga o
                     Humanoid.AutoRotate e gira o HumanoidRootPart no eixo Y
                     com velocidade máxima TURN_SPEED (graus/s, por frame com
                     dt no RenderStepped, nunca instantâneo): vira SIDE_ANGLE
                     graus para o lado do inimigo mais próximo, espera
                     HIT_DELAY - RETURN_EARLY segundos e volta a encarar o
                     inimigo recalculando o ângulo todo frame até o hit; no
                     fim religa o AutoRotate. Tuneis: TURN_SPEED,
                     SIDE_ANGLE, HIT_DELAY, RETURN_EARLY.

  FOV (campo de visão):
   * ParryFOV e CounterFOV vão de 30 a 360 graus (direção da câmera).
     Se o inimigo (M1 ou crit/M2) estiver fora do FOV, o parry/counter
     correspondente não é ativado. 360 = qualquer direção.
   * No momento de prender o Block, o range/FOV só é revalidado para M1;
     o crit (M2) costuma ter dash/lunge e windup longo, então range/FOV
     do crit são checados no início dele.

  Como detecta os golpes (só escuta os eventos que o servidor já
  manda para todo mundo — não modifica nada do jogo):
   * "M1Windup" (CombatBroadcastURE) -> traz o instante exato (tempo
     de servidor) em que o M1 do inimigo vai acertar.
   * "StyleCritWindup" (CombatBroadcastURE) -> traz os coeficientes de
     velocidade/remap do crit (preSpeed, postSpeed, clipThreshold). O
     contato real acontece em clipThreshold / preSpeed segundos depois
     do início (já com o piso CritWindupFloor aplicado pelo servidor).
   * Fallback: atributo "M2Cooldown" no personagem do inimigo (para
     estilos sem FX temporal do crit ou se o pacote unreliable se perder),
     calculando o windup pelas mesmas funções do CombatConfig do jogo.

  Regras do jogo que o script respeita (extraídas do cliente):
   * Janela de perfect block = 0.125s após o Block.Activated chegar
     no servidor (CombatConfig.Block.PerfectBlockWindow).
   * Block.lua já tem throttle (0.033s), cooldown (BlockCooldown),
     checagens de Equip/Ragdoll/Stunned/GuardBroken/ParryAttackLockout,
     etc. Então só chamamos Block.Block() perto do golpe.
   * M2.OnM2Activated() já recusa se estiver Blocking, em cooldown,
     stunado, etc.

  Teclas (mude em CONFIG):
   * F7 = liga/desliga Auto Parry
   * F8 = liga/desliga Auto Counter
   * F6 = liga/desliga os dois
=====================================================================
]]

