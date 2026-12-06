---
name: cheap-fanout
description: >-
  Usa este skill cuando el trabajo sea ANCHO Y SUPERFICIAL — muchas unidades independientes que
  no necesitan razonamiento frontier por unidad: investigación web (leer/resumir muchas fuentes),
  ediciones mecánicas en lote (mismo cambio en N archivos), búsqueda/auditoría amplia (barrer
  módulos por un patrón), resumen/extracción a gran escala. Dispara agentes baratos de OpenCode Go
  y/o Codex CLI (suscripción ChatGPT) en paralelo con bin/cheap-fanout; el orquestador planea,
  rutea, revisa y sintetiza. Triggers: "en paralelo", "fan out", "muchos archivos/fuentes",
  "barre/audita todo el repo", "resume estas N páginas", "cheap-fanout", "codex", "go-budget",
  cuota o modelos de OpenCode Go. NO para razonamiento frontier por unidad, una tarea secuencial
  profunda, ni cuando un resultado barato malo sea caro de detectar y no lo vayas a revisar.
---

# cheap-fanout

Orquestación en **tres niveles**: el frontier planea, hace spot-check y da el veredicto final;
el subteniente (un modelo rápido de Go; otro de familia distinta como segundo revisor) pre-revisa el lote; los baratos
absorben el ancho a centavos.

> **Si los precios de este archivo te llegan como `analiza.14`, `las.40` o palabras sueltas**, el
> cargador sustituyó cada `$N` por el argumento N con el que invocaste `/cheap-fanout …`. Por eso
> aquí **los precios van como números y "USD", nunca `$` pegado a un dígito**. Si ves la
> corrupción igual, relee el archivo desde disco: `~/.claude/skills/cheap-fanout/SKILL.md`.

> **Material de referencia bajo demanda** en `reference/` junto a este archivo
> (`~/.claude/skills/cheap-fanout/reference/` si lo instalaste con `install.sh`): catálogo completo
> y mediciones, cascada anti-bots, Codex, Kimi y troubleshooting. No los cargues de entrada;
> ábrelos solo cuando un caso lo pida.

**Regla de oro del ahorro:** los tokens del orquestador (el recurso escaso) solo en **planear +
revisar + síntesis final**. El ancho siempre barato. Si te sorprendes a punto de lanzar muchos
subagentes *caros* para búsqueda/lote → para y usa este flujo.

Aquí **tú ejecutas** los agentes en el mismo loop y **tú integras** el resultado — no le entregas
prompts al usuario para que él los corra a mano. (Si en esta máquina existe un skill `/cheap-orq`,
ése es el que hace lo segundo; no los confundas.)

## Roles

| Nivel | Quién | Hace | Nunca hace |
|---|---|---|---|
| **Orquestador** | Claude/tú (frontier: Fable 5.2 = II 65, Opus 5.5 = 59, Sonnet 5.5 = 55; AA v5.0.1, esfuerzo máx.) | Descompone, rutea, **spot-check**, veredicto y síntesis **final** | El ancho; re-revisar lo ya limpio |
| **Subteniente** | `deepseek-v4.1-flash` (casi no pesa en la bolsa de Go; 41s, 8/8 el 2026-12-06) y, en lotes de alto impacto, `codex:gpt-6.1-terra` en paralelo (II 51, 17s, cuota ChatGPT); `codex:gpt-6.2-sol` (II 57) si el impacto es muy alto y `codex:gpt-6.2-astra` (II 62) si es crítico; `kimi-k3.1-pro` (II 47, 54s) o `minimax-m4` si el material es sensible | Pre-revisa el lote entero en 1 request (1M ctx); borrador de síntesis; cruza unidades | El ancho; planear/rutear; la unidad difícil ordinaria (ésa va a `claude-haiku-5-5`) |
| **Casi-frontier** | `codex:gpt-6.2-sol` (II 57) y, para la unidad más dura, `codex:gpt-6.2-astra` (II 62; suscripción ChatGPT); sin Codex, `kimi-k3.1-pro` o `minimax-m4` (II 47, 0 días de retención), por Go | 1-2 unidades quirúrgicas por sesión | El ancho |
| **Ejecutores** | `deepseek-v4.1-flash` (default), `hy4-flash` (el que menos pesa, para lo puramente mecánico), `glm-5.3-flash`, `minimax-m3.1-flash`, `gpt-6-luna`… (Go) y `codex:gpt-6-luna` (Codex CLI). Los gratuitos ya no aguantan un lote (~5 solicitudes al día por modelo) | El ancho: N unidades en paralelo | Decidir o preguntar nada |

## Flujo (6 pasos)

1. **Descomponer** en N unidades independientes. Ownership disjunto: dos jobs nunca tocan el mismo archivo.
2. **Rutear** cada unidad al mejor modelo barato (tabla abajo — decide TÚ, no un router LLM).
   La tabla de este archivo es la referencia de ruteo, pero **caduca**: la fuente de verdad de
   las reglas del plan es `opencode.ai/docs/go`, y la de precios, solicitudes estimadas y **límite
   por modelo** es la página pública `opencode.ai/go` (tabla *Est. requests / 5 hr*; la doc ya no
   trae esa tabla desde el 2026-11-20) y el endpoint de abajo. Si vas a rutear por precio en
   una decisión cara, o si un número te parece raro, reléela ahí (y no la confundas con
   `opencode.ai/docs/zen`, que cotiza los mismos modelos a precio de pago-por-uso). Lo que el
   proveedor sirve hoy **no** te lo dice `opencode models` de forma confiable —esa lista viene
   desfasada—: la lista autoritativa de lo que Go sirve es el endpoint público
   `curl https://opencode.ai/inference/go/v1/models` (sin llave; 38 ids el 2026-12-06, 32 de chat; trae además el límite mensual de cada modelo en `go.monthly_usage`) y la prueba
   final sigue siendo `opencode run -m <ruta> "Responde exactamente: PONG"` (la tabla de la doc aún
   lista modelos que responden `has been deprecated`).
3. **Disparar en paralelo** con `bin/cheap-fanout` (prompts autocontenidos + jobs.tsv).
   Para ediciones que escriben, corre cada job en un git worktree aislado o usa `--dir`.
4. **Recolectar** los `out_file` (revisa siempre `out_file.status`; 0 = OK).
5. **Pre-revisión** (lotes ≥3): un job `deepseek-v4.1-flash` —y, si el lote es de alto impacto,
   otro `codex:gpt-6.1-terra` en paralelo (`codex:gpt-6.2-sol` si es muy alto)— recibe, **por referencia**, no
   concatenados, las rutas de los pares prompt→`.out` y los lee con sus propias herramientas de
   archivo desde el cwd, y devuelve veredicto por unidad + datos de alto impacto + borrador de
   síntesis (plantilla abajo). Con 1-2 unidades, sáltatelo y revisa directo.
   **Por referencia, siempre:** concatenar prompts + `.out` en el prompt del job crece sin
   techo (172 KB medidos con un lote mediano) y el prompt viaja como argumento de la línea de
   comandos — en Windows topa en ~32 KB y mata el job (`Argument list too long`, exit 126; el
   helper ahora lo detecta antes y lo marca `.status=64`). Los agentes de opencode **SÍ leen
   archivos locales del cwd** — la nota de abajo de "solo tienen `webfetch`" habla de búsqueda
   web, no de archivos.
6. **Spot-check + síntesis final (TÚ):** verifica todas las DUDOSO/FALLO, 1-2 OK al azar y todo
   dato de alto impacto contra fuente primaria. Un falso-OK en la muestra invalida el veredicto
   del lote → revisión completa tuya. La síntesis final la escribes TÚ sobre el borrador (los
   baratos y el subteniente son materia prima, no la respuesta). En código: TÚ lees el diff y corres los tests.

## Paso 0 — scouts de contexto (opcional, antes de descomponer)

Cuando la tarea trae **ingesta masiva predecible**, dispara scouts baratos ANTES de tu análisis
profundo para que la lectura pesada nunca pase por tu ventana. Tú lees el prompt original SIEMPRE
primero; el micro-triage es tuyo y cuesta ≤200 tokens: `scouts: [lista de jobs] | skip`.

- **Disparadores** (si no se cumple ninguno → skip, que es el default): el prompt nombra ≥3
  fuentes/URLs concretas a leer · pide barrido de repo/módulos ("audita todo", "mapea") · el
  material a ingerir estimado supera ~30K tokens. NUNCA para prompts conceptuales o tarea
  secuencial profunda.
- **Contrato EXTRACTIVO del scout** (campos obligatorios): `{path/url, tamaño, afirmaciones con
  cita textual + línea/anchor, números con contexto, fuentes_que_cita, no_cubierto}`. El scout
  extrae; el juicio es tuyo. La salida del scout es materia prima con cita — cada afirmación sin
  cita se descarta en pre-revisión.
- **Cero contexto del caso en el prompt del scout:** ni la pregunta de decisión del usuario, ni
  cifras del caso (LOC, presupuesto, prisa), ni datos identificables del cliente. Si necesitas
  enfocar, usa lente temática neutra ("presta atención a X e Y"), nunca el framing de la decisión.
  Doble motivo: anti-eco (si el scout conoce tu pregunta, te la devuelve disfrazada de hallazgo y
  ya no puedes detectar la contaminación) y regla pericial (nada del cliente a servicios externos).
- **Consumo anti-anclaje:** esboza TU marco del problema (hipótesis + incógnitas) ANTES de abrir
  los digests; los digests entran después como materia prima no verificada, nunca como marco. Cap
  ~4K tokens de digest en tu ventana; el excedente se queda en archivos referenciados por ruta.
- **Lo que NO es paso 0:** baratos analizando/descomponiendo/debatiendo el prompt, u opinando qué
  hacer. Evidencia 2026: mezclar análisis débil contamina al fuerte (anclaje con amplificación
  6-10x) y no ahorra nada — el prompt corto ya era barato de leer. El instinto adversario va
  DESPUÉS, contra artefacto concreto (el subteniente, codex challenge), nunca antes del plan.

> ¿Decisión de alto impacto con incertidumbre real tuya? Eso no es fan-out: ver el skill
> **cheap-fanout-ultimate** (consejo multi-frontier, solo a petición explícita del usuario).

## Uso del helper

```bash
B=~/.claude/skills/cheap-fanout/bin/cheap-fanout
# JOBS.tsv — un job por línea, TAB:  <model>\t<prompt_file>\t<out_file>[\t<timeout>]
"$B" --parallel 6 jobs.tsv                        # investigación (solo lectura)
"$B" --dir /ruta/al/repo --parallel 6 jobs.tsv    # si leen/escriben un repo (corre los jobs DESDE ahí)
"$B" --timeout 3m jobs.tsv                        # cambia el plazo default del lote
~/.claude/skills/cheap-fanout/bin/go-budget   # gasto por modelo en sus tres ventanas (5h/7d/30d)
~/.claude/skills/cheap-fanout/bin/agy-budget  # cuota de Google (agy) por bolsa y ventana
```
- El `<model>` admite cuatro formas (verificadas 2026-11-20; `agy:` el 2026-11-26):
  - `deepseek-v4.1-flash` — sin prefijo ⇒ el helper le pone `opencode-go/` (plan Go).
  - `opencode/deepseek-v4.1-flash-free` — cualquier ruta `<provider>/<id>` de opencode pasa **tal
    cual** (aquí, un gemelo gratuito de Zen; ver *Modelos gratuitos*). Las rutas de Kimi directo
    (`kimi-code-plan-cn/*`, suscripción Moonshot) están **pausadas** desde el 2026-11-05: no las
    rutees; K3 va por Go (`kimi-k3`). El helper aún traduce `kimi-for-coding/*` por si se reactiva.
  - `codex` o `codex:<model>` — corre por `codex exec` con la suscripción ChatGPT. En jobs codex,
    `out_file` trae SOLO el mensaje final; la traza completa queda en `out_file.log`.
  - `agy:<id>` — corre por `agy -p` (Google Antigravity, cuota de Google AI Pro): workspace
    temporal aislado salvo `--dir`, solo lectura y sin AI credits forzados, `.status=65` si agy
    soft-deniega una acción. Requiere la atestación de telemetría apagada. **Reglas, ruteo y cuota:
    skill `google-fanout`** (nunca material del cliente por esta puerta).
- Concurrencia: en **Linux** el default 6 es razonable (medido 2026-08-09 hasta `--parallel 4`
  con lote mixto, 0 fallos). Los jobs codex no tocan el SQLite de opencode (corren
  `--ephemeral`): un lote mixto reparte mejor la concurrencia.

  **Lo que de verdad limita NO es la concurrencia sostenida, sino el ARRANQUE EN FRÍO**
  (diagnosticado 2026-09-11 sobre opencode 1.18.29; ver `Bugs/sqlite-arranque-en-frio.md`).
  Medido en esta máquina:

  | escenario | resultado |
  |---|---|
  | 16 `opencode` simultáneos, base ya creada y migrada | **16/16 OK** |
  | 6 arranques simultáneos sobre base FRÍA, ×5 ensayos | **15/30 murieron** |
  | lo mismo, precalentando la base antes | **0/30 murieron** |

  O sea: con la base caliente la concurrencia es inofensiva; la ventana de choque se abre solo
  cuando hay que CREAR o MIGRAR la base — primera corrida tras instalar, canal nuevo,
  `OPENCODE_DB` nuevo, o **el primer lote después de un upgrade que trae migraciones**. Por eso
  la receta ya no es "baja `--parallel` en Windows para siempre", sino **precalentar**, que el
  helper hace solo en pre-vuelo (`opencode db "SELECT 1"`, ~1s, cero tokens, con `flock` global
  para que dos lotes simultáneos tampoco se peleen). **Con opencode 2.x** la base la abre un solo
  servicio de fondo y `opencode db` ya no existe: el pre-vuelo hace `opencode service start`
  (idempotente) y la carrera entre jobs desaparece (12 jobs simultáneos, 12/12, el 2026-12-06). Si aun así un job choca, el helper lo
  reintenta con backoff exponencial + jitter — barato, porque el choque ocurre ANTES de llamar
  al modelo. Ajustes: `CHEAP_FANOUT_RETRIES` (3), `CHEAP_FANOUT_RETRY_BASE` (2s),
  `CHEAP_FANOUT_NO_WARMUP=1`.
- **Saturación del proveedor (desde el 2026-11-06).** Si un job de opencode termina con
  `Upstream request failed: [overloaded]` o `[prefill_cap_refused]` (lo que hizo DeepSeek el
  2026-11-05), el helper lo relanza entero tras 10s y luego 20s (+ jitter); si sigue saturado lo
  deja en **`.status=76`** para que lo relances en otro modelo. Los pasos que el job ya había hecho
  se vuelven a pagar. No reintenta timeouts (124/137): lento no es rechazado. Ajustes:
  `CHEAP_FANOUT_CAP_RETRIES` (2), `CHEAP_FANOUT_CAP_RETRY_BASE` (10s).

  **El choque tiene DOS caras y dan mensajes distintos** — si lo diagnosticas a mano, busca las
  dos: `database is locked` (perdió la conversión a WAL) y `Failed query: CREATE TABLE …` (dos
  procesos aplicaron la misma migración; el corredor de opencode hace check-then-act). Hay una
  **tercera, silenciosa**: `.status=0` con un `.out` que trae SOLO la cabecera `> build · <model>`
  (28 bytes). El helper marca esa como `.status=66` y también la reintenta.

  **`--print-logs --log-level DEBUG` NO sirve para este fallo:** el proceso muere antes de que
  exista el logger, así que no imprime ni una línea. Diagnostica por el contenido del `.out`.

  Los `.out` traen códigos ANSI (`\x1b[0m`) además de la cabecera: **cualquier detector tuyo debe
  limpiarlos primero** — un `grep '^Error:'` sobre el crudo no matchea nunca, porque la línea
  real es `\x1b[91m\x1b[1mError: \x1b[0mUnexpected error`.
- **Timeout por job (4ª columna, opcional).** El helper garantiza que termina: cada job corre bajo
  `timeout`, con **15m** por default y `--timeout T` para cambiar el default del lote. La 4ª
  columna manda sobre el default y es donde vive el criterio real, porque tus clases de job no
  comparten presupuesto de tiempo: un flash de investigación son ~20s, un asiento frontier son
  2-8min. Formatos: `90` (segundos), `30s`, `8m`, `1h`, o `none` para quitarle el límite a ese job.
  Al vencer: SIGTERM y, 15s después, SIGKILL; el `.status` queda en **124** (o 137 si necesitó
  KILL), se anexa una nota al `out_file` y el resumen final dice cuántos fueron por timeout.
  Un `jobs.tsv` de 3 columnas sigue funcionando igual — hereda el default.
  Plazos que uso: investigación barata `2m` · edición mecánica `5m` · asiento del consejo `8m`.
- Los agentes de opencode solo tienen `webfetch` (no buscador): para temas long-tail dale una URL
  de arranque. Los jobs codex NO tienen web search: nada de investigación web por codex.
  (Esto es sobre búsqueda **web**: los agentes de opencode SÍ leen archivos locales del cwd — es
  la base del modo por-referencia de la pre-revisión.)

## Páginas que bloquean bots — cascada de 3 escalones

El bloqueo es contra el **fetcher** (`webfetch` es un GET plano, sin JS ni rotación de IP), no
contra el modelo. Escala solo cuando el escalón previo falle: **1.** `webfetch` directo →
**2.** Jina Reader (`https://r.jina.ai/<URL>`: gratis, renderiza JS, **no es bypass**; si devuelve
cuerpo vacío o "requiring CAPTCHA", no falló el modelo) → **3.** ZenRows por GET con
`js_render=true&premium_proxy=true&response_type=markdown` (25 créditos por página, 200 al mes
gratis, ~75s por request ⇒ plazo `8m` y `--parallel 4`; la key va literal en el prompt file
temporal y **nunca** en el repo ni en este archivo). URL exacta, manejo de la key, números medidos
y lo que NO entra por esta puerta: `reference/bloqueo-bots.md`.

## Ruteo por caso — modelos verificados (OpenCode Go; releído 2026-12-06)

Precios en USD por 1M tokens (input/output). Cuota Go en requests estimados por ventana de 5h.
**`límite`** = los dólares mensuales que la bolsa del plan cubre si usaras SOLO ese modelo: fija
cuánto **pesa** cada dólar gastado en él (ver *Cuota Go*). **`II`** = Artificial Analysis
Intelligence Index **v5.0.2** (tercero independiente, releído en
`artificialanalysis.ai/leaderboards/models` el 2026-12-06; frente a la v5.0.1 del 2026-11-20 varios
valores se movieron un punto). **AA publica un valor por nivel de esfuerzo** (Haiku 5.5: 25 medium,
30 high, 37 max) y opencode no te dice cuál usa por default: cita el rango (los modelos nuevos solo
los leí a esfuerzo máximo). **El índice se reescala entre versiones** (v4.1.1 → v4.3.2 → v5.0.x):
compáralo solo dentro de la misma. **`seg`** = tiempo de pared medido en esta máquina el
2026-12-06 (domingo, off-peak, opencode 2.4.5) con el banco `test/bench-extraccion` (31 filas con
cita desde un archivo local), 2 corridas por modelo y hasta 20 procesos `opencode` simultáneos.

> **Lo que decide el ancho es el PESO en la bolsa, no el precio por token.** Peso de un job = su
> costo ÷ el límite del modelo. La misma extracción (2026-12-06), en % de la bolsa mensual:
> `hy4-flash` **0.002%** · `deepseek-v4.1-flash` **0.004%** (el doble en peak) · `glm-5.3` 0.020%
> (límite 200) · `longcat-2.5` 0.021% · `kimi-k3.1-pro` **0.10%** · `step-5` 0.12% · `minimax-m4`
> 0.15% · `qwen4-max` 0.25% · `glm-5.4` 0.30%. Sin re-medir desde el 2026-11-20: `glm-5.3-flash`
> 0.008% · `gpt-6-luna` 0.024% · `minimax-m3.1-flash` 0.027% · `claude-haiku-5-5` 0.016-0.046% ·
> `hy4` 0.066% · `gemini-4-argon` ~0.22% entonces y el doble desde el 2026-12-01. Los gratuitos
> pesan 0. Con 1% de la bolsa caben ~250 extracciones de DeepSeek o ~10 de K3.1 Pro.
>
> **La velocidad no es una propiedad fija del modelo.** El 2026-11-05 `deepseek-v4.1-flash` estuvo
> saturado (8 de 13 corridas de 117-216s, vencidas o con `[prefill_cap_refused]` / `[overloaded]`);
> el 2026-11-20 hizo 14-17s y el 2026-12-06, 15-18s. `kimi-k3.1-pro` venció a los 8 min el
> 2026-11-05 y el 2026-12-06 hizo 14-18s. El helper reintenta solo `[overloaded]` y
> `[prefill_cap_refused]` (ver *Uso del helper*); si un lote entero de DeepSeek da 124 o errores de
> capacidad, relánzalo en `hy4-flash` o `glm-5.3-flash`. **Los números de velocidad de AA son dato
> vivo y se mueven entre capturas**; los índices II no.

| Caso de uso | Primario | Fallback | Por qué |
|---|---|---|---|
| **Investigación web / fetch+resumen** | `deepseek-v4.1-flash` | `hy4-flash` · `glm-5.3-flash` · `minimax-m3.1-flash` · `gpt-6-luna` | 0.15/0.60 (doble en peak), 43,300 req/5h, **límite 100**, II 32, 1M ctx con imagen, caché 0.003, 0 días de retención (acuerdo ZDR mensual, vigente hasta el 2026-12-31). **DEFAULT del ancho**: 15-18s, 31/31, y el mejor índice entre los que casi no pesan. La prueba web con cita no se repitió desde el 2026-11-05 (`minimax-m3.1-flash` hizo 11-27s, 9/9) |
| **El ancho al mínimo peso** (lote enorme o bolsa apretada) | `hy4-flash` | `deepseek-v4.1-flash` · `glm-5.3-flash` | **Nuevo (2026-11-30).** 0.07/0.281 sin peak, 60,700 req/5h, límite 100, 0 días de retención, 1M ctx: pesa la mitad que DeepSeek. 18-19s y 31/31; 8/8 en la pre-revisión sembrada (35s). **Pero II 24** (DeepSeek 32): úsalo en extracción y mecánico puro, no en unidades con juicio. **Los gratuitos ya no sirven de ancho:** el 2026-12-06 `hy4-flash-free` y `subq-savant-1.4-free` se cortaron en la 6.ª solicitud del día (`Free usage limit reached`, que el helper deja en 77) |
| **Mecánico simple en lote** | `deepseek-v4.1-flash` | `hy4-flash` · `glm-5.3-flash` · `codex:gpt-6-luna` | `hy4-flash` es el más barato del pool (y más rápido que `mimo-v2.6-flash`, que tarda 77-83s); codex lee y escribe archivos (ver *Codex CLI*) |
| **Resumen/ingesta masiva o multimodal** | `glm-5.3-flash` | `minimax-m3.1-flash` (img/video) · `gpt-6-luna` o `claude-haiku-5-5` (PDF) · `gemini-4-argon` o `mimo-v2.6-flash` (audio) | Según el endpoint de Go: `glm-5.3-flash` ingiere texto+imagen+video, 1M ctx, II 28, 18-20s. PDF: `gpt-6-luna`, `claude-haiku-5-5`, `gemini-4-argon` y `glm-5.4` (caro). Audio: solo `gemini-4-argon` y `mimo-v2.6-*` (lentos) |
| **Contexto ultra-largo barato** (repo/paper completo) | `deepseek-v4.1-flash` | `hy4-flash` · `glm-5.3-flash` · `mimo-v2.6-flash` | 1M ctx y el caché de lectura más barato (0.003, igual que `hy4-flash`; `mimo-v2.6-flash` 0.0028 pero lento; `glm-5.3-flash` 0.03). Si da 124 o error de capacidad tras los reintentos del helper, relánzala en el fallback |
| **Código acotado con spec cerrada** | `glm-5.3-flash` | `gpt-6-luna` · `deepseek-v4.1-flash` · `claude-haiku-5-5` | II 28, 18-20s estables, 0 días de retención, peso 0.008%. `hy3` (24-30s, 256K ctx), `hy4` (53-81s) y `hy4-preview` quedaron dominados |
| **Código agentic multi-paso (>5 tools)** | `claude-haiku-5-5` | `kimi-k3.1-pro` · `deepseek-v4.1-flash` · `glm-5.3-flash` | II 30-37 según esfuerzo, 15-17s, 3,850 req/5h. **No medí agentic propio: la evidencia es el índice más la latencia.** Retiene 30 días: con material sensible, `kimi-k3.1-pro` (II 47, 0 días) |
| **Bug-fixing / SWE con repro claro** | `glm-5.3-flash` | `glm-5.3` · `kimi-k3.1-pro` · `claude-haiku-5-5` | AA: flash 28; `glm-5.3` (32 en la v5.0.1; la v5.0.2 no lo lista) tiene hoy **límite 200** y pesa 0.02% por job, pero tarda 28-34s |
| **Razonamiento algorítmico / semi-quirúrgico** | `kimi-k3.1-pro` | `minimax-m4` · `qwen4-max` · `glm-5.3` | II 47, empatado arriba de los abiertos del plan. 2.00/10.00, pero ahora con **588 req/5h y límite 60** (hasta noviembre: 147 y 15), así que pesa 0.10% por extracción, menos de la mitad que `qwen4-max` (II 43, 0.25%). 0 días de retención. 14-18s en la extracción, 54s y 8/8 en la pre-revisión sembrada. `minimax-m4` (**nuevo, 2026-12-03**; II 47, 0.80/3.10, 790 req/5h, límite 15) hizo 19s y 55s/8 de 8 y pesa 0.15%: es la segunda opinión de otra familia. `glm-5.4` (nuevo; II 42, 208s en la pre-revisión, 0.30-1.3%) y `step-5` (II 40; numera las filas en vez del formato pedido) no entran. Evidencia propia: 3 jobs por modelo |
| **Unidad difícil dentro del lote** (1-3 por lote) | `kimi-k3.1-pro` | `claude-haiku-5-5` · `minimax-m4` · `glm-5.3` | Diez puntos de II sobre Haiku (47 contra 30-37) y 0 días de retención, por ~0.1% de la bolsa por unidad. Ponle plazo de `5m`: el 2026-11-05 venció a los 8 min. `claude-haiku-5-5` (0.10/0.50, 15-17s, retiene 30 días) queda para material no sensible cuando importe la latencia. Calidad en una unidad realmente difícil: **sin medir** |
| **Unidad casi-frontier quirúrgica** (1-2 por sesión) | `codex:gpt-6.2-sol` | `codex:gpt-6.2-astra` · `kimi-k3.1-pro` · `gemini-4-argon` | **GPT-6.2 en Codex**: Sol marca II 57 con 17-180 mensajes/5h en Plus y Astra II 62 (6-50 mensajes/5h), por encima de Opus 5.5 (59). Codex no gasta Go ni tokens de Anthropic. `gemini-4-argon` (II 51; 142 req/5h, límite 15) **cuesta 4/20 desde el 2026-12-01** y **retiene hasta 55 días** |
| **Delicado / frontier** (arquitectura, seguridad, semántica, revisión y síntesis) | **orquestador (tú/Claude)** | — | NUNCA a un barato. AA v5.0.2 (esfuerzo máx.): Fable 5.2 = 65, GPT-6.2 Astra = 62, Gemini 4 Neon = 62, Opus 5.5 = 59, GPT-6.2 Sol = 57, Sonnet 5.5 = 55 |

**`glm-5.3` con límite 200 (lo vi el 2026-12-06).** Tras la promoción de 500 USD que venció el
2026-11-22, el endpoint y la consola lo dan a 200 USD y 2,640 req/5h, sin decir que sea promoción.
Pesa 0.02% por extracción y es de 0 días: buena unidad con juicio para material sensible si no
importa la latencia (28-34s; 90s en la pre-revisión). `go-budget` lee el límite vigente.

**Material sensible o del cliente:** solo modelos de **0 días de retención**: `glm-5.3-flash`,
`glm-5.3`, `glm-5.4`, `minimax-m3.1-flash`, `minimax-m4`, `kimi-k3`, `kimi-k3.1-pro`, `qwen4-max`,
`step-5`, `hy4`, `hy4-flash` y `deepseek-v4.1-flash` mientras siga vigente su acuerdo ZDR mensual
(hoy hasta el 2026-12-31; reléelo en la doc al cambiar de mes). **`longcat-2.5`** también es de 0
días según la doc, pero está alojado en China y la política propia de Meituan permite usar datos:
fuera de esta lista. `gemini-4-argon` retiene hasta 55 días; `gpt-6-luna` y `claude-haiku-5-5`, 30:
úsalos solo con material no sensible. Los jobs `codex:*` siguen los controles de datos de tu cuenta
ChatGPT (no medidos aquí): para pre-revisar material del cliente usa `kimi-k3.1-pro` o `minimax-m4`,
no `codex:*`. La tabla de arriba nombra a varios de ellos como fallback por velocidad, no por
privacidad.

### Qué pre-revisa el lote — medido el 2026-12-06 (y el 2026-11-20, 2026-11-06, 2026-11-05 y 2026-10-01)

Quinto lote (2026-12-06; el banco sembrado `test/bench-prerevision`: 8 unidades, 2 limpias y 6 con
una falla cada una): **los 8 candidatos de Go acertaron las 8 unidades, sin falsas alarmas**.
Tiempos y peso por pre-revisión: `step-5` 32s (0.22%), `hy4-flash` 35s (0.003%),
`deepseek-v4.1-flash` 41s (0.007%), `qwen4-max` 52s (0.48%), `kimi-k3.1-pro` 54s (0.18%),
`minimax-m4` 55s (0.19%), `glm-5.3` 90s (0.04%) y `glm-5.4` 208s (1.3%). Los dos gratuitos
(`hy4-flash-free`, `subq-savant-1.4-free`) no llegaron: ya habían agotado su tope diario.

Cuarto lote (2026-11-20; el mismo diseño de fallas): los 9 candidatos acertaron las 8 unidades.
Tiempos: `codex:gpt-6.1-terra` **17s**, `gpt-6-luna` (Go) 39s, `hy4-flash-free` 44s,
`codex:gpt-6.2-astra` 48s, `minimax-m3.1-flash` 52s, `codex:gpt-6.2-sol` 61s, `deepseek-v4.1-flash`
91s, `qwen4-max` 98s, `gemini-4-argon` 103s. **Ninguno de los dos lotes discrimina calidad**: la
elección sale del índice (Astra 6.2 = 62, Sol 6.2 = 57, Terra = 51, K3.1 Pro y MiniMax-M4 = 47,
Qwen4 Max 43, DeepSeek 32, Hy4 Flash 24) y de **qué presupuesto gasta**.

Tercer lote (2026-11-06; 5 unidades con 7 fallas sembradas): los 7 candidatos detectaron las 7.
Segundo lote (2026-11-05; 5 unidades reales con fallas conocidas): `gpt-6-luna` 86s,
`deepseek-v4.1-flash` 134s, `minimax-m3.1-flash` 163s (el más exhaustivo) y `kimi-k3` 196s las
detectaron; `claude-haiku-5-5` (203s) y `glm-5.3-flash` (215s) dieron **falsos OK**; `kimi-k3.1-pro`
venció a los 8 min. Lote del 2026-10-01 (19 unidades): `deepseek-v4.1-flash` 141s, K3 271s. Tablas y
detalle: `reference/catalogo-go.md`.

**Regla:** pre-revisor por default `deepseek-v4.1-flash` (cinco lotes sin falsos OK y casi no pesa
en la bolsa). En lotes de alto impacto lanza **`codex:gpt-6.1-terra` en paralelo** (17s, II 51, gasta
cuota ChatGPT y no Go; tiempo de pared = el del más lento) y cruza los dos veredictos; si el impacto
es muy alto, `codex:gpt-6.2-sol` (II 57; 17-180 mensajes/5h); si es crítico,
`codex:gpt-6.2-astra` (II 62, el más fuerte fuera de Anthropic; 6-50 mensajes/5h: un mensaje por
lote, no más). Si el material es sensible, `kimi-k3.1-pro` (Go, 0 días, II 47) o `minimax-m4` (II 47,
otra familia). `hy4-flash` también acertó 8/8, pero con II 24 no lo pongas a juzgar semántica.
**`kimi-k3` no pre-revisa**: es el más caro por token del plan (3/15) con límite 15; queda para el
asiento Kimi del consejo (`cheap-fanout-ultimate`).
`glm-5.3-flash` y `claude-haiku-5-5` **no sirven de pre-revisores** (dieron falsos OK el 2026-11-05)
y los lentos (`glm-5.4`, `glm-5.3`, `mimo-v2.6-pro`) tampoco: minutos de más sin mejor cobertura.
**Valida siempre que la salida traiga `===FIN===`** (la plantilla lo exige): el 2026-11-05 una revisión
semántica de 17K palabras dejó a `minimax-m3.1-flash` con status 0 y 7.5 KB de trazas **sin veredicto**
y a `kimi-k3` vencido a los 8 min. Sin `===FIN===` es un fallo aunque el `.status` sea 0: pasa al
siguiente pre-revisor (`codex:gpt-6.1-terra`; `gpt-6-luna` entregó en ~40-90s) o parte el lote en
unidades más chicas. Son **cinco lotes, cuatro chicos y los tres últimos sin discriminar**:
evidencia delgada. Si vas a depender de esto, repite la comparación con fallas semánticas, no de
tabla.

### El escalón de la unidad difícil (cambiado el 2026-12-06)

En un lote de ocho unidades casi siempre hay una o dos **más difíciles que el resto** —no de
frontier, pero más de lo que el ejecutor del ancho hace bien—. Desde el 2026-12-06 las cubre
`kimi-k3.1-pro`: II 47 (AA v5.0.2), 0 días de retención, 588 req/5h y límite 60, con 14-18s en la
extracción. Una unidad agentic larga de 1 USD gasta 1.7% de la bolsa (en Haiku, con límite 15,
gastaría 6.7%). `claude-haiku-5-5` (II 30-37, 15-17s, retiene 30 días) queda como alternativa rápida
para material no sensible. Si el lote trae muchas unidades difíciles, mándalas a
`codex:gpt-6.1-terra` (II 51, otra cuota).

> **Evidencia delgada.** El cambio sale del índice (47 contra 30-37), del límite nuevo y de 3 jobs
> sin cuelgues; el 2026-11-05 el mismo modelo venció a los 8 min en una revisión semántica larga.
> Sigue sin haber un comparativo mío de calidad en una unidad *genuinamente* difícil: los bancos de
> extracción y de pre-revisión no discriminan. **Cómo validarlo:** la próxima unidad difícil real,
> mándala a `kimi-k3.1-pro`, a `claude-haiku-5-5` y a `codex:gpt-6.1-terra` y compara.

### Catálogo completo del pool Go

Los 32 modelos de chat que sirve el endpoint (más 6 de decisión y embeddings que opencode no usa)
con cuota, límite, precio, contexto, índice II, velocidad y peso en la bolsa están en
`reference/catalogo-go.md` (releído el 2026-12-06). La tabla de arriba ya decide el ruteo: abre el
catálogo solo para un caso que no cubra o para un número exacto.

> **Precio ≠ cuota ≠ límite ≠ velocidad.** Son cuatro cosas. El ancho va a los de límite alto y buena
> velocidad: `deepseek-v4.1-flash` (43,300 req/5h, límite 100, 15-18s), `hy4-flash` (60,700,
> límite 100, 18-19s) y `glm-5.3-flash` (6,320, límite 60, 18-20s); `minimax-m3.1-flash` (3,880,
> límite 20) y `gpt-6-luna` (4,230, límite 15) son rápidos pero pesan 5-6x más por job. Los de
> <800 req/5h (`minimax-m4` 790, `kimi-k3.1-pro` 588, `qwen4-max` 463, `step-5` 426, `glm-5.4` 198,
> `qwen3.8-max` 162, `gemini-4-argon` 142, `kimi-k3` 98) son unidades quirúrgicas, nunca el ancho.
> **Muertos o cambiados hoy (no los rutees con el nombre viejo):** `longcat-2.5-free` (ahora es de
> pago: `longcat-2.5`), `step-5-preview` (ahora `step-5`), `beam-free` (ahora `beam-contributor`,
> que **entrena**: vetado), `kimi-k2.7-code`, `longcat-2.0`, `glm-5.2`, `opencode/glm-5.3-flash-free`,
> `opencode/minimax-m3.1-flash-free`, `deepseek-v4-flash`, `deepseek-v4-flash-vision-exp`,
> `kimi-k2.6`, `minimax-m2.7`, `mimo-v2.5`, `mimo-v2.5-pro`, `longcat-2.5-preview-free`,
> `space-bunny-free` y `step-5-preview-free`. Fuera desde el 2026-08-28: `glm-5.1`, `minimax-m2.5`,
> `qwen3.7-max`, `qwen3.6-plus`, `grok-4.5`. `opencode models` puede ir desfasado: la prueba real de
> que un modelo existe es `opencode run -m <ruta> "Responde exactamente: PONG"`.

### Peak/off-peak de DeepSeek (mecánica vigente)

Los dos modelos DeepSeek del plan (`v4.1-flash` y `v4-pro`) cuestan **el doble** en horas peak:
**01:00-04:00 y 06:00-10:00 UTC, lunes a viernes**; todo lo demás, fines de semana incluidos, es
off-peak. En hora de CDMX (UTC-6) el peak cae **domingo a jueves 19:00-22:00** y **lunes a viernes
00:00-04:00**. Un lote grande de `deepseek-v4.1-flash` corrido a las 20:00 de CDMX consume el doble de
límite que a las 10:00. Ningún otro modelo del pool lo hace (para un lote enorme en peak,
`glm-5.3-flash` cuesta lo mismo todo el día y `hy4-flash` pesa la mitad sin peak). Reconfirmado en
el endpoint el 2026-12-06 (campo `cost.multipliers`, factor 2). Ojo: opencode 1.x **no** aplicaba
el ×2 al `cost` que anotaba localmente (31 jobs de `deepseek-v4-pro` en peak del 2026-11-19); el
endpoint sí lo declara, así que `go-budget` hoy lo incluye. `v4-flash` y `v4-flash-vision-exp` ya no existen
(Zen marca `V4 Flash` deprecado el 2026-10-26). El límite de `v4.1-flash` subió de 60 a 100 USD el
2026-10-30 (changelog de opencode v2.2.4: *"Raised OpenCode Go limits for DeepSeek V4.1 Flash"*). El
2026-11-05 estuvo saturado y el 2026-11-06 ya respondía bien (ver el aviso de *Ruteo por caso*).

### Privacidad de los modelos Go (tabla vigente de la doc, 2026-12-06)

Casi todo el pool es **sin entrenamiento y 0 días de retención**. Las excepciones importan:

| Modelo | Entrenamiento | Retención |
|---|---|---|
| `muse-spark-1.3-contributor`, `muse-spark-1.2-contributor`, `iceman-contributor-free` | **Sí, entrena con tus datos** | **No es ZDR** |
| `beam-contributor` (nuevo, 2026-12-01; gratis) | **Sí, entrena con tus datos** | 30 días (términos de Reflection) |
| `subq-savant-1.4-free` (nuevo, 2026-12-06; gratis) | No | **No es ZDR**: retiene y el proveedor puede revisar las solicitudes |
| `gemini-4-argon` | No | **hasta 55 días** (monitoreo de abuso de Google; el 2026-11-05 la doc decía 0) |
| `grok-4.7`, `gpt-6-luna`, `gpt-5.6-luna`, `claude-haiku-5-5` | No | 30 días |
| DeepSeek (`v4.1-flash`, `v4-pro`) | No | 0 días* — *"el acuerdo ZDR se renueva cada mes; el vigente vale hasta el 31 de diciembre de 2026"* |
| Todos los demás (incluidos `kimi-k3.1-pro`, `minimax-m4`, `glm-5.4`, `step-5`, `hy4-flash` y `longcat-2.5`) | No | 0 días |

**Defensa del servidor.** El workspace bloquea por default los endpoints de pago que entrenan
(*"By default, paid endpoints that train on request data are blocked"*): verificado el 2026-11-05,
`iceman-contributor-free` responde con error en vez de servir; los `muse-spark-*` caen bajo la misma
regla según la doc, y desde el 2026-12-06 también `beam-contributor`. Se desbloquean con *Allow paid
endpoints that train on request data* en Settings › Privacy: **déjalo apagado**. Las regiones
permitidas por default son Europa y EE. UU.; DeepSeek y `longcat-2.5` piden *Global* en *Regions*
según la doc y en esta cuenta ya responden (si algún
día fallan con un error de región, es ese ajuste).

**LongCat — discrepancia que no pude cerrar.** La doc de OpenCode dice "sin entrenamiento, 0 días"
para sus rutas (y de `longcat-2.5`, de pago desde diciembre, añade *"Hosted in China"*), pero la
política de privacidad **propia** de Meituan (`longcat.chat/privacy`) permite usar datos
desidentificados para entrenar y optimizar modelos y exige guardar ciertos logs ≥6 meses. Úsalo
**solo vía OpenCode** y no con material sensible del cliente hasta confirmar el acuerdo; nunca
apuntes a la plataforma de Meituan directamente.

## Modelos vetados — decisión permanente de Antonio (2026-08-28; ampliada 2026-10-01, 2026-11-05 y 2026-12-06)

**Los modelos de esta tabla NO se usan, aunque los números inviten.** Es política del skill y el
helper la aplica sola (`bin/cheap-fanout` rechaza el job antes de lanzarlo). Están marcados 🚫 en
el catálogo a propósito, en vez de borrados, para que una relectura de la doc no los "redescubra"
por su cuota y los vuelva a meter al ruteo.

| Vetado | Por qué |
|---|---|
| `muse-spark-1.2-contributor` y `muse-spark-1.3-contributor` **y sus gemelos free** | Trato explícito "cuota gigante a cambio de tus datos": 12x menos en input que `muse-spark-1.3` (1.25/4.25) porque Meta usa lo que le mandes para entrenar. Entrena y no es ZDR. Que tenga la cuota más alta del pool (45,300 req/5h) es el anzuelo. **El 1.3 se añadió el 2026-10-01 por analogía exacta (mismo texto de la doc) y Antonio lo confirmó ese día** |
| `iceman-contributor-free` | **Veto del 2026-11-05, pedido por Antonio.** Mismo trato que muse-spark: gratis *"in exchange for permission to use your prompts and completions to improve the model"*, sin ZDR. El workspace ya lo bloquea por default (casilla de privacidad apagada); el veto lo rechaza además en el helper, por si alguien la enciende |
| `beam-contributor` | **Veto del 2026-12-06, por analogía exacta con iceman; Antonio lo confirmó ese día.** Gratis *"in exchange for permission to use your prompts and completions to train models"*, con 30 días de retención (Reflection). El workspace ya lo bloquea por default; el veto lo rechaza además en el helper |
| `grok-4.6` | Su **agentic coding regresó** frente a 4.5 y su time-to-first-token pasó de 8.7s a 31.2s; AA hoy lo marca "deprecated". Retiene datos 30 días |
| `grok-4.7` | **Ampliación del 2026-10-01, confirmada por Antonio ese día.** Mismo precio y "misma velocidad" que 4.6 según xAI; AA le mide un TTFT de **30 a 79s según la captura** (la mediana del leaderboard es ~4s) y yo medí 67.5s en una extracción que los rápidos hacen en 17s. Retiene 30 días. La familia Grok sigue fuera del ruteo |

**Con qué se cubren sus casos:** el volumen bruto que habría ido a muse-spark va a
`deepseek-v4.1-flash` (43,300 req/5h), `hy4-flash` (60,700), `glm-5.3-flash` y `minimax-m3.1-flash`
(0 días de retención los cuatro); el asiento quirúrgico que habría ido a grok va a
`codex:gpt-6.2-sol`, `kimi-k3.1-pro` o `minimax-m4`.

Dato nuevo sobre grok-4.7 (2026-11-05): AA v5.0.1 le da II 35 y 32.67-52.94s de
respuesta según esfuerzo; el veto se mantiene.

**Si alguna vez quieres saltarte el veto** (una prueba puntual, material 100% público): el helper
lo permite con `CHEAP_FANOUT_ALLOW_VETOED=1` en esa invocación. No lo pongas en tu perfil.

## Modelos gratuitos (limited time) — cuáles sí y cuáles no

Hay dos cosas distintas y se confunden: **gemelos free** (`opencode/<id>-free`, el mismo modelo gratis,
por la puerta Zen) y **modelos gratuitos por derecho propio**. La doc de Zen avisa de varios:
*"During its free period, collected data may be used to improve the model"*. Releído y probado con
`opencode run` el 2026-12-06 (los modelos free solo sirven desde OpenCode: otros clientes reciben
403). **Todos tienen un tope diario de solicitudes, por modelo, y es corto:** el 2026-12-06
`hy4-flash-free` y `subq-savant-1.4-free` respondieron `Free usage limit reached` en la 6.ª
solicitud del día, mientras los demás gratuitos seguían respondiendo. Un job agentic gasta 2-3
solicitudes: **un gratuito aguanta 2 jobs al día, no un lote**. Todos son "limited time" y
desaparecen sin aviso.

| Ruta | ¿Responde? | ¿Entrena con tus prompts? | Veredicto |
|---|---|---|---|
| `opencode/deepseek-v4.1-flash-free` | ✅ PONG el 2026-12-06 (9-19s, 31/31 el 2026-11-20) | **No**: *"Its provider follows a zero-retention policy and does not use your data for model training"* (frase igual el 2026-12-06) | **Sí.** El mismo caballo del ancho, gratis. **Es el gemelo del rescate automático** (ver abajo) |
| `hy4-flash-free` (Go) · `opencode/hy4-flash-free` | ✅ 17s, 31/31, y luego tope diario en la 6.ª solicitud | **No**; misma frase de Zen que DeepSeek | **Sí, pero solo para un par de jobs**: el ancho mínimo ahora es su gemelo de pago `hy4-flash`, que pesa 0.002% por job |
| `subq-savant-1.4-free` (Go) · `opencode/subq-savant-1.4-free` | ✅ 25-77s, 31/31, y luego tope diario | No entrena, pero **no es ZDR**: retiene y el proveedor puede revisar | Solo material público; 4M de contexto. AA no lo lista |
| `opencode/mimo-v2.6-flash-free` | ✅ 32-44s, 31/31 | **Ambiguo**: *"The team is using this time to collect feedback"* y no está entre las excepciones de privacidad de Zen | No para material del cliente |
| `beam-contributor` (Go; antes `beam-free`) | no probado | **Sí**, entrena; 30 días | **No. VETADO** (ver *Modelos vetados*) |
| `longcat-2.5-free` | ❌ ya no existe: pasó a pago (`longcat-2.5`) | — | **Muerto** |
| `opencode/glm-5.3-flash-free` | ❌ retirado el 2026-11-18 | — | **Muerto** (duró trece días como gemelo seguro) |
| `iceman-contributor-free` (Go) · `opencode/iceman-free` | ❌ lo **bloquea el servidor** (Go) | **Sí** ("collected data is retained and used to improve the model"), no ZDR | **No. VETADO** (ver *Modelos vetados*) |
| `opencode/big-pickle`, `opencode/flint-40b-free` | sin probar | **Puede** ("collected data may be used to improve the model") | No para material del cliente |
| `opencode/tidepool-alpha-free`, `opencode/seaglass-alpha-free` (stealth, nuevos) | sin probar | **Sí** ("collected data is retained and used to improve the model") | No |
| `opencode/tinsel-alpha-free` (stealth, nuevo) | sin probar | No entrena; **retiene 30 días**; solo ciertas regiones | Solo material público |
| `opencode/nemotron-3.5-lightning-free`, `nemotron-3.5-super-vl-free` | sin probar | NVIDIA: "Trial use only — do not submit personal or confidential data" | No |

**Consecuencia para el helper:** el rescate automático por cuota está **encendido para un solo
gemelo** desde el 2026-11-20, por decisión de Antonio: `SAFE_FREE_TWINS` en `bin/cheap-fanout` trae
`opencode/deepseek-v4.1-flash-free`. Si un job de `deepseek-v4.1-flash` choca con la cuota, el helper
lo relanza una vez en ese gemelo: mismo modelo, cero costo, sin entrenamiento. El job termina con
status 0, deja `<out>.rescued` y el resumen del lote lo cuenta (probado en vivo: 2 de 2 rescatados,
31/31, en 20s). Con la bolsa compartida esto vale más que antes, porque al agotarse ya no sirve
cambiar a otro modelo de pago. Límites del rescate: cubre **solo a DeepSeek** (cualquier otro modelo
sin cuota queda en `.status=77` y decides tú: el helper no cambia de modelo por ti); el gemelo tiene
tope diario (medido el 2026-12-06 en otros gratuitos: ~5 solicitudes, o sea 1-2 jobs), así que el
rescate salva unos cuantos jobs, no un lote; y es "limited time" (el gemelo de
GLM murió a los trece días: si este muere, el rescate deja de ocurrir sin romper nada). **En cada
relectura del catálogo confirma que la doc de Zen siga diciendo que no entrena; si cambia, sácalo de
`SAFE_FREE_TWINS`.** (Releído el 2026-12-06: sin cambios.) `opencode/hy4-flash-free` califica con la
misma frase como gemelo de `hy4-flash`, pero **Antonio decidió no agregarlo** (2026-12-06): con ~5 solicitudes al día aporta poco. `--on-quota off` apaga el rescate en una invocación;
`CHEAP_FANOUT_ALLOW_TRAINING_TWINS=1` lo extiende a cualquier gemelo, solo con material público.

## Cuota Go: una bolsa compartida, ponderada por modelo (doc del 2026-11-20)

Tercer esquema en tres meses. Hasta el 2026-08-28 había un pozo global en dólares; del 2026-10-01 al
2026-11-06 la doc definía un límite **independiente** por modelo; **desde la relectura del
2026-11-20 es una sola bolsa** que comparten todos los modelos de pago:

> *"The paid models you use on Go share one allowance. […] Switching models draws from the same
> allowance. If you reach a limit, you can use a free model or turn on Extra Usage."*
> *"Each model's monthly limit shows how much usage your plan covers if you use only that model over
> the month. For example, 1.50 USD of usage on a model with a 15 USD limit uses 10% of your monthly
> allowance. So does 6 USD on a model with a 60 USD limit."* — `opencode.ai/docs/go`

O sea: **consumo de la bolsa = suma de (dólares gastados en cada modelo ÷ límite de ese modelo)**.
El límite ya no es un carril propio: es el **peso** de cada dólar. Límites del plan Go hoy (endpoint,
campo `go.monthly_usage`, 2026-12-06): `glm-5.3` 200; `deepseek-v4.1-flash` y `hy4-flash` 100; 60
para `kimi-k3.1-pro`, `glm-5.3-flash`, `mimo-v2.6-flash`, `hy3`, `hy4`, `longcat-2.5`, `minimax-m3` y
`qwen3.7-plus`; 30 para `qwen3.8-flash` y `hy4-preview`; 20 para `minimax-m3.1-flash`; y 15 para el
resto (`gpt-6-luna`, `claude-haiku-5-5`, `gemini-4-argon`, `qwen4-max`, `minimax-m4`, `glm-5.4`,
`step-5`, `kimi-k3`, `qwen3.8-max`…). Un dólar en un modelo de 15 gasta 6.7% del mes; en DeepSeek, 1%.

Las tres ventanas son fracciones de la bolsa: **5 horas = 20%** (corre desde tu primer uso),
**semana = 50%** (se reinicia el **lunes 00:00 UTC**, domingo 18:00 de CDMX) y **mes = 100%** (se
reinicia con el periodo de pago). La doc ya no publica la tabla de límites ni de solicitudes: viven
en la página pública `opencode.ai/go` (tabla *Est. requests / 5 hr*, legible sin sesión), en la
consola y en el endpoint. La doc describe además un **endpoint de uso** (`rolling`, `weekly` y
`monthly`, cada uno con `percent` y `resetsAt`) que daría la cifra autoritativa; pide la API key de
Go y `go-budget` no lo usa.

**Consecuencias operativas (cambian respecto al skill anterior):**

- **Agotar la bolsa bloquea TODOS los modelos de pago.** "Cambiar de modelo siempre consigue
  presupuesto" **dejó de ser cierto**. Las salidas son `codex:*` o `agy:*` (con material que lo
  permita); los gratuitos sin entrenamiento solo cubren ~2 jobs por modelo al día.
- **Un job caro le quita presupuesto al ancho.** Una pre-revisión con `qwen4-max` (0.48% del mes,
  2.4% de la ventana de 5h) equivale a ~120 extracciones de DeepSeek; una con `glm-5.4`, 1.3% del
  mes. Lo caro va por `codex:*` siempre que el material lo permita.
- **Sin verificar contra la consola.** El 2026-11-06 la barra de la consola (40% semanal, 20%
  mensual) cuadraba con el modelo más cargado (`kimi-k3`), no con la suma ponderada (72% y 36%): o el
  esquema cambió después, o la doc lo describe distinto de como se aplica. Hoy solo tengo el texto
  de la doc. **La próxima vez que abras la consola, compara su barra con `go-budget`**; si no
  cuadran, manda la consola.

Hay **dos planes más**: **Go Plus de 40 USD/mes** (límites mayores por modelo: `glm-5.3-flash` 180,
`deepseek-v4.1-flash` 200, `kimi-k3` 60) y **Go Teams de 20 USD/miembro/mes** (mínimo 2 miembros;
cada uno con su bolsa, **5 USD más que Go en cada modelo**; arranca con Extra Usage encendido).
Antonio está en Go: en los 30 días al 2026-12-06 gastó ~5.0 USD de tarifa contable, que ponderados
son **~16% de la bolsa mensual** (el 2026-11-20 eran ~46%, casi todo mediciones con modelos de
límite 15). No necesita otro
plan mientras lo caro vaya por Codex. Cada respuesta de Go informa cuánto contó la petición en
`opencode.allowance`.

```bash
~/.claude/skills/cheap-fanout/bin/go-budget              # la bolsa en sus tres ventanas + aporte por modelo
~/.claude/skills/cheap-fanout/bin/go-budget --model kimi-k3.1-pro   # además, cuánto pesa 1 USD de ese modelo
GO_PLUS=1 ~/.claude/skills/cheap-fanout/bin/go-budget    # contra los límites de Go Plus (GO_TEAMS=1: Teams)
GO_PERIOD_DAY=9 ~/.claude/skills/cheap-fanout/bin/go-budget     # si sabes qué día renueva tu plan
```

**Lo que sí está automatizado:**

1. **Antes de un lote grande, mide.** `go-budget` lee la base local de opencode, pondera cada modelo
   con su límite **leído en vivo del endpoint** (caché de 24 h; tabla de respaldo si no hay red) y te
   da el % usado de la bolsa en las tres ventanas. Exit code: `0` holgado · `1` apretado (≥80% en
   alguna ventana) · `2` agotado (≥100%: ningún modelo de pago va a responder). El mes lo calcula
   como 30 días corridos salvo que le des `GO_PERIOD_DAY`: sin él, sobreestima tras renovar.
   **Con opencode 2.x** (que ya no trae `opencode db` y anota `cost=0` en opencode-go) lee la base
   con python3 y calcula cada mensaje con tokens × precio del endpoint; lo contrasté contra los
   1,043 mensajes que 1.x sí costeó y coincide salvo donde el precio cambió después.
2. **Durante el lote, el helper detecta la cuota y rescata a DeepSeek.** Al ver la firma `Provider
   rate limit exceeded` (o, en un gratuito, `Free usage limit reached`) como error del job (no cuando un informe solo la cita, ni en un job vencido
   por plazo), relanza el job en el gemelo free del mismo modelo **solo si está en
   `SAFE_FREE_TWINS`**: hoy, `opencode/deepseek-v4.1-flash-free` (ver *Modelos gratuitos*).
   `--on-quota off` lo desactiva del todo.
3. **Si no hay gemelo seguro o el gemelo también falla, el helper NO sustituye el modelo.** Deja el
   job en `.status=77` ("SIN CUOTA") y te lo reporta, para que decidas tú.

**Los cuatro presupuestos activos, independientes entre sí** (el quinto, Kimi directo, está pausado):

| Puerta | En `jobs.tsv` | Presupuesto | Para qué |
|---|---|---|---|
| Go | `deepseek-v4.1-flash` | **una bolsa** para todos los modelos de pago; cada dólar pesa 1/límite (ventanas 20%/50%/100%) | el ancho, por default |
| Free | `opencode/deepseek-v4.1-flash-free`, `hy4-flash-free` | gratis, "limited time", ~5 solicitudes al día por modelo | smoke tests y el rescate automático de `deepseek-v4.1-flash`; **ya no el ancho** |
| ChatGPT | `codex:gpt-6.2-sol` / `codex:<m>` | ventana 5h + semanal de ChatGPT | casi-frontier, pre-revisión de alto impacto, código, mecánico; **no** investigación web |
| Google | `agy:gemini-4-hydrogen-low` / `agy:<id>` | dos bolsas (Gemini; Claude y GPT) con ventanas de 5h y semanal; `agy-budget` | investigación sin URL (`search_web`), ancho cuando Go aprieta, casi-frontier Neon/Carbon; **solo material público o no sensible** — ver skill **google-fanout** |
| ~~Allegretto~~ | ~~`kimi-code-plan-cn/k3`~~ | **pausada por Antonio (2026-11-05)** | no rutear; K3 va por Go |

> **Ojo con "Extra Usage"** (antes "Use balance"): en la página de Go de la consola hay una opción
> que, al agotarse la bolsa, sigue sirviendo requests cobrando a tu saldo de la consola — o sea,
> **dinero real** (en Go Teams viene encendida de fábrica; en Go es opt-in). Si no la has activado a
> propósito, déjala apagada; el fallback bueno es `codex:*` o `agy:*`, no el de pago.

## Codex CLI — segundo presupuesto (suscripción ChatGPT)

`codex exec` corre **no-interactivo con el login de ChatGPT** (sin API key). En `jobs.tsv` usa
`codex:<model>`; el helper lo lanza como `codex exec --skip-git-repo-check --ephemeral -s read-only
-o out_file` (y `-C <dir>` con `--dir`). Verificado el 2026-11-20 con codex-cli **0.167.0**.

- **Modelos con login ChatGPT y su cuota en Plus (mensajes/5h, OpenAI 2026-11-20):**
  **`gpt-6.2-astra`** (**nuevo**; II 62; 6-50), **`gpt-6.2-sol`** (**nuevo**; II 57; 17-180),
  `gpt-6.1-terra` (II 42-51; 35-285), `gpt-6.1-sol` (II 50-55; 15-160), `gpt-6-astra` (II 55-57;
  5-45), `gpt-6-sol` (15-150) y `gpt-6-luna` (II 21-28; 350-3,000). II = AA v5.0.1 (los 6.2, a
  esfuerzo máximo). **GPT-6.2 domina a su generación anterior en índice y en cuota**: Sol 6.2 da más
  mensajes que Sol 6.1 y Astra 6.2 más que Astra 6; ya no hay razón para pedir `gpt-6.1-sol` ni
  `gpt-6-astra`. `gpt-6.2-terra` **no existe** con cuenta ChatGPT (*"not supported when using Codex
  with a ChatGPT account"*): Terra sigue en 6.1. **El default de `~/.codex/config.toml` hoy es
  `gpt-6-astra` con esfuerzo high** (cambia seguido: el 2026-11-05 era `gpt-6-luna`): un job `codex`
  pelado gasta la cuota más corta. **Pide siempre el modelo explícito**: `codex:gpt-6.2-sol`,
  `codex:gpt-6.1-terra`, `codex:gpt-6-luna`.
- **Para qué:** el asiento casi-frontier (`gpt-6.2-sol`; `gpt-6.2-astra` para la unidad más dura), la
  segunda pre-revisión de lotes de alto impacto (`gpt-6.1-terra`, 17s) y código/mecánico cuando Go
  escasea (`gpt-6-luna`, que también está en Go con 4,230 req/5h y límite 15: codex no suma un
  modelo, suma **cuota** aparte). Con la bolsa compartida de Go esto pesa más que antes: **todo lo
  caro que pueda ir por Codex no le quita nada al ancho**. **Para qué NO:** investigación web (sin
  web search) — eso siempre a opencode — ni material del cliente. En jobs codex, `out_file` trae solo
  el mensaje final; la traza va a `out_file.log`.
- **Sandbox:** `read-only` por default; los jobs que **editan** usan
  `CHEAP_FANOUT_CODEX_SANDBOX=workspace-write` con `--dir` a un worktree aislado, y revisas el diff.
  En Ubuntu 24.04 el sandbox necesita el perfil AppArmor `bwrap-userns-restrict`: sin él, **ni
  `read-only` lee archivos** (`bwrap … Failed RTM_NEWADDR`). En esta máquina ya está cargado
  (reverificado el 2026-11-20: tres modelos leyeron 17 archivos cada uno en `read-only`). Procedimiento
  oficial, verificación de contención, reversión e historial de versiones: `reference/codex.md`.

## K3 y Kimi — hoy solo por Go (Kimi directo pausado desde 2026-11-05)

> **La suscripción directa de Kimi (Allegretto, `kimi-code-plan-cn/*`) está pausada por Antonio:
> no la rutees ni la cuentes como presupuesto.** Verificado el 2026-11-05: las tres rutas (`k3`,
> `k3.1-pro`, `k3.1-pro-highspeed`) responden *"Your current subscription does not have access to Kimi
> Code right now"*. K3 y K3.1 Pro siguen disponibles **por Go** (`kimi-k3`, `kimi-k3.1-pro`, con cuota
> Go). El detalle de la puerta directa (credencial, ids, plan antiguo, velocidades) se conserva en
> `reference/kimi.md` por si se reactiva.

- **Guardrails:** K3 NUNCA en el ancho · máx 1-2 unidades por fan-out · **ya no es pre-revisor**
  (desde el 2026-11-06: ese puesto es de `codex:gpt-6.1-terra`) · su uso normal es el asiento Kimi del
  consejo · **no es el asiento casi-frontier** (eso es `codex:gpt-6.2-sol`). Por Go es el modelo más
  caro por token (3/15) con el límite más bajo (15 USD; 98 req/5h): cada job de opencode arranca con
  ~22.5K tokens de instrucciones y herramientas (~0.07 USD en K3 antes de hacer nada, **0.45% de la
  bolsa compartida** solo por arrancar).
  Mide con `go-budget` antes de repetirlo.
  `kimi-k3.1-pro` es otra historia desde el 2026-12-06: II 47, **límite 60 y 588 req/5h** (antes 15
  y 147) y rápido (14-18s en la extracción, 54s y 8/8 en la pre-revisión sembrada). Pasó a ser el
  semi-quirúrgico por Go y la unidad difícil del lote (ver *Ruteo por caso*). El 2026-11-05 venció a
  los 8 min en una pre-revisión semántica larga: dale plazo de `5m` y valida `===FIN===`.
- **Guardrail de latencia (vigente):** si un job K3 tarda >5 min, mátalo: un job cortado por plazo
  **se cobra pero opencode no lo registra** (`go-budget` lo subestima; el 2026-11-05 faltaron
  ~0.3-0.45 USD de un K3 vencido). Ningún job caro se cae a ti: veredicto imparseable o 429 → otro
  pre-revisor, y solo si ese también falla, revisión completa tuya.
- **Plantilla de pre-revisión** (sirve para cualquier pre-revisor; la línea de webfetch es clave —
  en el dry-run K3 verificó fuentes por iniciativa propia). **Modo por referencia:** el prompt NO
  lleva los contenidos, solo las RUTAS de los pares prompt→salida; el agente los abre con sus
  herramientas de archivo desde el cwd (los agentes de opencode sí leen archivos locales). La
  versión con todo concatenado es inutilizable en Windows con lotes medianos (~32 KB de argv). Dos
  mejoras del 2026-10-01: la sección `DISCREPANCIAS` (aquí fue lo que más valor dio) y **exigir
  explícitamente cita textual**, que `deepseek-v4.1-flash` pasó por alto y K3 no. Mejora del
  2026-11-05: preguntar **(d) si la unidad omite algo que su prompt exigía** y **(e) si quedó
  truncada**; con eso los pre-revisores detectaron los ids omitidos y el timeout:

  ```
  Eres pre-revisor de un lote. Abajo va la lista de N unidades como pares de RUTAS de archivo
  (prompt original → salida del agente barato). Abre cada archivo con tus herramientas de
  lectura desde el directorio actual; no asumas su contenido. Las salidas traen códigos ANSI y
  una cabecera '> build · modelo': ignóralos.
  Algunas unidades están duplicadas a propósito (.A/.B: dos modelos, mismo prompt): compáralas y
  reporta toda discrepancia numérica.
  ===PARES===
  U01: _fanout/prompt-U01.md → _fanout/U01.out
  U02: _fanout/prompt-U02.md → _fanout/U02.out
  ...
  Para cada unidad verifica: (a) ¿CADA número y hecho trae cita TEXTUAL entre comillas + URL (una
  URL sin cita no cuenta)?; (b) ¿contradice a otra unidad?; (c) ¿hay afirmaciones sin cita,
  inventadas o con fecha posterior a hoy?; (d) ¿qué quedó en NO_CUBIERTO, y la unidad omite algo
  que su prompt exigía sin declararlo?; (e) ¿la salida está completa o quedó truncada (timeout)?
  Puedes usar webfetch o abrir las fuentes locales para verificar una cita.
  Responde EXACTAMENTE en este formato:
  ===VEREDICTOS===
  U01: OK|DUDOSO|FALLO — razón breve con el dato clave
  ===DISCREPANCIAS===
  - unidad A vs B: dato → valor A vs valor B
  ===ALTO_IMPACTO===
  - dato → por qué el orquestador debe verificarlo en primaria
  ===BORRADOR===
  (síntesis solo de unidades OK, con URL fuente por dato)
  ===FIN===
  ```
- **Tres presupuestos activos, misma disciplina:** Go (el ancho barato; una bolsa compartida donde
  cada modelo pesa distinto) · free (solo los que no entrenan; a mano, salvo el rescate de DeepSeek) · ChatGPT/codex (casi-frontier y desborde).
  Kimi directo está pausado. El orquestador alterna por job en el campo `model` y conserva el
  veredicto final.

## Reglas de oro (lecciones caras)

1. **Ningún output barato aterriza sin revisión.** Revisión = el subteniente pre-revisa el lote + TÚ haces
   spot-check (DUDOSO/FALLO, 1-2 OK al azar, todo alto impacto contra fuente primaria); un
   falso-OK muestreado invalida el veredicto del lote entero. La síntesis final la escribes TÚ
   (baratos y el subteniente son materia prima, no la respuesta). Para código, TÚ lees el diff y corres los
   tests siempre.
2. **La `confidence` auto-reportada del agente no es señal** — casi siempre dice "high". Ignórala.
3. **Extracción factual: verifica contra la FUENTE PRIMARIA**, no por votos ni por tu prior. El
   consenso puede ser un prior compartido. Pide URL + cita textual; para valores raros/alto impacto,
   ve TÚ a la fuente oficial.
4. **Tu propio conocimiento de entrenamiento caduca.** Un dato *sourced* que te parezca "alucinación"
   puede ser correcto y tú estar desactualizado. Verifica en la primaria; no lo descartes por corazonada.
   *(Ejemplo real: DeepSeek-V4, MiMo-V2.5 y MiniMax-M3 —jul-2026— parecían inventados y eran reales.)*
5. **Los números de ESTE archivo caducan de verdad — relee la doc antes de una decisión cara.**
   Entre el 2026-08-09 y el 2026-08-28 cambió el ruteo entero: DeepSeek subió de precio (el alza
   que DeepSeek había anunciado "sin fecha" **se cumplió**), `deepseek-v4-flash` pasó de 31,650 a
   7,600 req/5h y perdió su gemelo free, aparecieron los **topes mensuales por modelo** y entraron
   seis modelos nuevos. **Y entre el 2026-08-28 y el 2026-10-01 volvió a cambiar:** desapareció el
   pozo global (límites por modelo), `glm-5.3-flash` pasó de límite 15 a 60, entraron `gpt-6-luna`,
   `deepseek-v4.1-flash` y `mimo-v2.6-*`, murieron los gemelos free de rescate, el proveedor de
   Kimi se renombró y rompió la ruta de K3, y el índice de benchmark se reescaló. **Y entre el
   2026-10-01 y el 2026-11-05, otra vez:** plan nuevo Go Teams; entraron `claude-haiku-5-5`,
   `gemini-4-argon`, `kimi-k3.1-pro`, `minimax-m3.1-flash`, `step-5-preview`, `hy4` y dos gratuitos;
   murieron `mimo-v2.5*`, `deepseek-v4-flash*` y tres free de Go; `deepseek-v4.1-flash` subió su
   límite a 100 **y a la vez se saturó**; el índice se reescaló por tercera vez (v5.0.1); y Kimi
   directo se pausó. **Y en quince días más, al 2026-11-20:** los límites por modelo pasaron a ser
   pesos de **una bolsa compartida**; la doc dejó de publicar la tabla de límites (ahora vive en la
   consola y en el endpoint); entraron `qwen4-max`, `hy4-flash-free` y `longcat-2.5-free`; murieron
   `glm-5.2` y el gemelo `glm-5.3-flash-free`; `gemini-4-argon` pasó de 0 a 55 días de retención y
   duplica su precio el 2026-12-01; `glm-5.3` tuvo una semana con límite de 500; y Codex recibió
   GPT-6.2 (Sol 57, Astra 62). **Y al 2026-12-06:** entraron `hy4-flash`, `glm-5.4`, `minimax-m4`,
   `step-5` y `beam-contributor` (que entrena); `longcat-2.5` dejó de ser gratis; `kimi-k3.1-pro`
   subió de límite 15 a 60; `glm-5.3` quedó en 200; los gratuitos se cortan a las ~5 solicitudes; y
   **opencode 2.x** quitó `opencode db` y `--dir` y dejó de anotar el costo de Go, con lo que
   `go-budget` y `--dir` del helper se rompieron en silencio. Nada de eso se avisa: se descubre
   releyendo.
   Hay además **DOS tablas de precios**. `opencode.ai/docs/go` = tu plan (10 USD/mes): sus precios no
   se te cobran, son la tarifa contable que consume los límites. `opencode.ai/docs/zen` =
   pay-as-you-go, dinero real. Pueden divergir mucho (el caso clásico era v4-pro, 4x más caro en
   Zen — al 2026-08-28 ya convergieron, así que ni siquiera el ejemplo aguanta). Esta tabla usa
   **Go**. Si un número te parece raro, revisa de cuál de las dos páginas viene antes de
   "corregirlo". *(Lección 2026-08-09: un borrador de este skill traía la cifra Zen de v4-pro en
   una tabla de ruteo Go — el número era real, el producto era el equivocado.)*
6. **Disciplina de tokens.** El orquestador solo en planear+revisar+síntesis final; el ancho, siempre barato.
7. **Mide la velocidad, no solo el precio.** Un modelo "barato por token" puede ser el caro por
   tarea: `mimo-v2.6-flash` (0.14/0.28) tarda 32-61s en lo que `minimax-m3.1-flash` (0.15/0.60) hace
   en 13s, y un pre-revisor de índice alto tardó 17 minutos (2026-10-01) y otro venció a los 8
   (2026-11-05) donde uno rápido tardó 2. **La velocidad es dato vivo, no del modelo:**
   `deepseek-v4.1-flash` se saturó el 2026-11-05 (8 de 13 corridas lentas o fallidas) y al día siguiente
   respondía en 19-55s. Y **cuando un modelo se vuelve lento, el costo real es que su trabajo cae en el
   orquestador** (Anthropic): la lentitud se atiende cambiando de modelo, no esperando; pero **re-mide
   antes de dejar el cambio fijo**, porque el modelo que dejaste puede ser el que menos gasta.
8. **Un índice de benchmark solo se compara dentro de su versión.** El "57" de `glm-5.3-flash`
   era Artificial Analysis v4.1.1; en la v4.3.2 el mismo modelo marca 42 y en la v5.0.1
   (2026-11-05) marca 28. Cita siempre la versión
   y no copies cifras de un laboratorio sobre su propio modelo como si fueran de un tercero.
9. **Un texto que *menciona* un error no es ese error.** Un informe que citaba "database is
   locked" no era un choque de arranque: el detector del helper lo tomó por uno y reintentó tres
   veces un job sano (2026-10-01). Acota las firmas de error por forma y tamaño, no por la mera
   presencia de la frase.
10. **Mira cuánto PESA cada job en la bolsa, no solo cuánto cuesta.** En Go todos los modelos de
   pago gastan de una sola bolsa y cada dólar pesa 1/límite del modelo (15 a 100 USD): 1 USD en
   `kimi-k3`, `qwen4-max`, `minimax-m4` o `claude-haiku-5-5` es 6.7% del mes; en `kimi-k3.1-pro`,
   1.7%; en `deepseek-v4.1-flash` o `hy4-flash`, 1%. El
   2026-11-05 un día de pre-revisiones y consejo con K3 por Go se llevó ~40% de la semana. Un modelo
   caro ya no solo se agota a sí mismo: **le quita presupuesto al ancho**. Por eso lo caro va por
   `codex:*` u `agy:*` (otras cuotas), y `go-budget` muestra qué modelo se está
   comiendo la bolsa.

## Troubleshooting

La tabla **síntoma → arreglo** (SQLite, timeouts, cuota, vetos, bots, codex, Kimi, precios
corruptos por `$N`) está en `reference/troubleshooting.md`: ábrela cuando un job falle. Los
`.status` del helper: `0` OK · `124`/`137` timeout · `77` sin cuota · `66` salida vacía · `65` soft-deny de agy · `64` prompt
> argv · `75` SQLite bloqueado tras reintentos · `76` proveedor saturado tras reintentos; exit `2` del helper sin correr nada = modelo vetado
o `jobs.tsv` inválido.
