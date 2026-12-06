# Changelog

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/). Las versiones siguen
`.claude-plugin/plugin.json`. Para la evidencia detrás de cada cambio, ver los documentos de
hallazgos en [`Bugs/`](Bugs/).

## [1.8.0] — 2026-12-06

> **Estado del release:** publicado el 2026-12-06. Lo pidió Antonio ("vuelve a revisar si es necesario
> actualizar los modelos de opencode"); lo hizo Claude Opus 5.5. Evidencia:
> [`Bugs/hallazgos-2026-12-06.md`](Bugs/hallazgos-2026-12-06.md).

### Corregido — opencode 2.x rompió dos piezas en silencio

- **`--dir` del helper fallaba**: opencode 2.x quitó la opción `--dir` de `opencode run`
  ("Unrecognized flag", status 1). El helper ahora corre cada job desde el directorio de `--dir`
  (un `cd` en un subshell); el prompt y el `.out` se resuelven antes, desde el cwd del helper.
- **`go-budget` salía con exit 3** ("no pude leer la base"): usaba `opencode db`, que la 2.x quitó.
  Ahora lee la base con python3 en solo lectura (`session_message` en 2.x, `message` en 1.x;
  `GO_BUDGET_DB` para otra ruta).
- **La 2.x anota `cost: 0` en los mensajes de opencode-go.** `go-budget` calcula esos mensajes con
  tokens × precio del endpoint de Go, con tramos por contexto y multiplicador peak. Coincide al 0.1%
  con los 1,043 mensajes que 1.x sí costeó, salvo donde el precio cambió después.
- **El pre-vuelo del helper** imprimía un aviso con la ayuda de opencode. Con opencode ≥ 2 ahora
  hace `opencode service start`; la carrera de SQLite entre jobs ya no aplica (12/12 simultáneos).

### Cambiado — ruteo

- **Semi-quirúrgico y unidad difícil: `kimi-k3.1-pro`.** Tiene II 47 y su límite subió de 15 a 60
  (588 req/5h). Pesa menos de la mitad que `qwen4-max` (II 43) y hoy es igual de rápido. Respaldo:
  `minimax-m4` (nuevo, II 47).
- **Ancho al mínimo peso: `hy4-flash`** (nuevo, de pago: 0.002% de la bolsa por job, sin peak). Lo
  usa en lugar de `hy4-flash-free`, porque los gratuitos se cortan a las ~5 solicitudes por modelo
  al día.
- **Pre-revisor con material sensible:** `kimi-k3.1-pro` o `minimax-m4`, en lugar de `qwen4-max` o
  `hy4-flash-free`.
- **Sustituto de otro lab en el consejo:** `minimax-m4` primero.
- **Sin cambios:** el default del ancho y del pre-revisor siguen en `deepseek-v4.1-flash` (II 32
  contra 24 de `hy4-flash`).
- **Catálogo, privacidad y gratuitos** releídos (`reference/catalogo-go.md`):
  - nuevos `glm-5.4`, `minimax-m4`, `step-5`, `hy4-flash` y `subq-savant-1.4-free`;
  - `longcat-2.5` ya es de pago y `glm-5.3` tiene límite 200;
  - Argon cuesta 4/20 con límite 15;
  - el ZDR de DeepSeek vale hasta el 2026-12-31;
  - índice AA v5.0.2.

### ⚠ Cambio de comportamiento

1. **`beam-contributor` queda vetado** en el helper y en `go-budget`: entrena con tus prompts, por
   analogía exacta con `iceman-contributor-free`. Antonio lo confirmó el 2026-12-06.
2. **`Free usage limit reached`** (el tope diario de un gratuito) cuenta como cuota: el job queda en
   77, en lugar de 1. Si era el rescate de DeepSeek, el resultado no cambia (77).
3. **`go-budget` incluye el ×2 de peak de DeepSeek** en lo que calcula. 1.x no lo aplicaba, así que
   la cifra puede salir más alta que antes por el mismo uso.
4. **`go-budget` necesita `python3`** (`install.sh --check` ahora lo lista, junto con `jq`).

### Verificación

- **Pruebas locales en verde:**
  - `detectores-y-vetos`: veto de beam, firma del tope gratuito y una sección 7 con un opencode 2.x
    falso;
  - `go-budget.sh`, nueva: esquemas 2.x y 1.x, costo calculado, tramos, peak y modelo sin precio;
  - las que ya existían: `dos-lotes`, `sqlite-race`, `agy-puerta`, `agy-budget`, `install-agy` y
    las autopruebas de los bancos.
- **Contra el helper anterior**, las 5 comprobaciones nuevas del helper fallan.
- **En vivo con opencode 2.4.5:**
  - `--dir` con ruta relativa;
  - 12 jobs simultáneos;
  - los dos bancos con 12 modelos (extracción) y 10 (pre-revisión).

## [1.7.0] — 2026-11-26

> **Estado del release:** publicado el 2026-11-26 (rama `feat/google-fanout` fusionada a `main`). Lo pidió Antonio; lo diseñó,
> implementó y probó Claude Opus 5.5. Spec: `docs/superpowers/specs/2026-11-21-google-fanout-design.md`.
> Mediciones: [`Bugs/hallazgos-2026-11-26.md`](Bugs/hallazgos-2026-11-26.md).

### Agregado

- **La puerta `agy:<id>`** (Google Antigravity CLI, cuota de Google AI Pro/Ultra) en `bin/cheap-fanout`:
  - corre `agy -p` en headless con `stream-json`;
  - deja la respuesta en `out_file`, la traza en `.log` y stderr en `.err`;
  - tiene pre-vuelo propio: `agy` en el PATH, la atestación de telemetría apagada y los ids validados
    contra `agy models`.
- **`bin/agy-budget`**, el gemelo de `go-budget` para las bolsas de Google: lee `agy -p /usage` y
  tiene `--model`, `--tsv` y `--quiet`; exit 0, 1, 2 o 3.
- **El skill `google-fanout`**: reglas duras, ruteo medido, cuota y mecánica, con su
  `reference/agy.md`. Se probó con RED/GREEN: 9 de 15 sin el skill, 25 de 25 con él y 2 de 2 bajo
  presión.
- **Bancos reutilizables:**
  - `test/bench-extraccion`: fixture determinista de 31 filas, calificación estricta y tolerante;
  - `test/bench-prerevision`: 8 unidades con 6 fallas sembradas.
- **Pruebas sin costo:** `test/agy-puerta.sh`, `test/agy-budget.sh` y `test/install-agy.sh`, con un
  agy falso (`test/fake-agy/agy`).

### ⚠ Cambio de comportamiento

1. **Lo que se fuerza en cada job agy**, sin importar el `settings.json` del usuario:
   - `useG1Credits:false`: nunca paga AI credits;
   - `allowNonWorkspaceAccess:false`;
   - `agentMode:auto`;
   - en modo de solo lectura (el default), una regla deny `write_file(*)`.
   `CHEAP_FANOUT_AGY_WRITE=1` la quita, para jobs que editan con `--dir` a un worktree aislado.
2. **El workspace de un job agy es un directorio temporal VACÍO que se borra al terminar**, salvo que
   pases `--dir`. Un job de agy nunca ve el cwd del helper.
3. **Estado nuevo `.status=65` (soft-deny de agy).** agy sale con 0 y `status: SUCCESS`, a veces sin
   respuesta, cuando niega en headless una acción que pedía aprobación. Ahora es fallo, con `.denied`.
4. **La cuota de Google** se confirma con `/usage` antes de dar 77 (con `.quota`). Sin confirmación,
   el fallo se trata como transitorio: se reintenta y deja 76 si persiste. No hay rescate entre
   modelos ni puertas. Los jobs que escriben nunca se reintentan solos.
5. **`bare_id()` también quita `agy:`**: los vetos aplican por esta puerta.
6. **`install.sh --check`** lista `agy` y dice si falta la atestación.

### Verificación

- **Pruebas locales, todas en verde:**
  - las 3 que ya existían: `detectores-y-vetos`, `dos-lotes` y `sqlite-race`;
  - las nuevas: `agy-puerta` (pre-vuelo, ejecución, cuota, transitorios, sesión y resumen),
    `agy-budget` e `install-agy`;
  - las autopruebas de los dos bancos.
- **En vivo, 2026-11-26, agy 1.5.18:**
  - smoke mixto 4/4;
  - 12 jobs simultáneos, 12/12 con 31/31;
  - extracción con todas las puertas;
  - pre-revisión sembrada: 8/8 en los cinco candidatos;
  - deny de `write_file` efectivo; el sandbox deja escribir solo en el workspace y en `/tmp`.
- **Sin verificar:** la firma real de cuota agotada de agy (no se pudo provocar; por eso se confirma
  con `/usage`) y Orchestrator en headless.
- **Defecto encontrado en vivo y corregido con test:** agy 1.5.18 renombró el Orchestrator de Argon
  (`…-g1-pro` → `gemini-pro-orchestrator-argon`) y reporta las ventanas sin uso con reset en la época
  0.

## [1.6.1] — 2026-11-20

> **Estado del release:** publicado el 2026-11-20. Cambio pedido por Antonio; implementado y probado
> por Claude Fable 5.2 (tests locales y una corrida en vivo contra el gemelo real).

### ⚠ Cambio de comportamiento

1. **Rescate automático por cuota, encendido para `deepseek-v4.1-flash`.** `SAFE_FREE_TWINS` deja de
   estar vacío: trae `opencode/deepseek-v4.1-flash-free` (doc de Zen del 2026-11-20: *"Its provider
   follows a zero-retention policy and does not use your data for model training"*). Un job de
   DeepSeek que choque con la cuota de Go se relanza una vez en ese gemelo y, si sale bien, termina
   con status 0, `<out>.rescued` y `.gate` apuntando al gemelo. Ningún otro modelo se rescata ni se
   sustituye: siguen quedando en `.status=77`, igual que si el gemelo también falla (tope diario) o
   si se corre con `--on-quota off`. El intento en el gemelo usa el mismo plazo: un job rescatado
   puede tardar hasta el doble.
2. **`is_quota_error` ya no se dispara por una cita.** Antes buscaba la firma en toda la salida:
   un informe sano que mencionara `Provider rate limit exceeded` (por ejemplo, un resumen de este
   mismo repo) salía con 77, y con el rescate encendido además se habría re-corrido y pisado. Ahora
   cuenta solo si el job falló (exit distinto de 0) o si la firma está en las últimas 15 líneas; un
   job vencido por plazo (124/137) o ya marcado como saturado (76) o bloqueado (75) no es cuota.
   **Sin verificar:** no pude provocar el error real de cuota; la firma viene del log y su forma en
   la salida se infiere de otros errores de proveedor (`[overloaded]`, `UnknownError`).

### Verificación

- `test/detectores-y-vetos.sh`: **45/45** (15 nuevas: gemelo seguro listado y no listado, detector
  de cuota con cita, timeout y exit code, y cinco casos de punta a punta con un `opencode` falso).
- En vivo: con una envoltura que simula "sin cuota" solo en `opencode-go/deepseek-v4.1-flash`, el
  helper rescató 2 de 2 jobs en el gemelo real (31/31 cada uno, 20s de pared, costo cero).

### Por archivo

- `skills/cheap-fanout/bin/cheap-fanout`: `SAFE_FREE_TWINS`, `QUOTA_RE` + `is_quota_error <out> [rc]`,
  guarda en el sitio de llamada, cabecera y mensaje final.
- `skills/cheap-fanout/test/detectores-y-vetos.sh`: sección 4 ampliada y sección 6 nueva.
- `skills/cheap-fanout/SKILL.md` (*Modelos gratuitos*, *Cuota Go*), `reference/troubleshooting.md`,
  `README.md`, `Bugs/hallazgos-2026-11-20.md` (§8 y §9), `.claude-plugin/*.json` (1.6.1).

## [1.6.0] — 2026-11-20

Evidencia completa: [`Bugs/hallazgos-2026-11-20.md`](Bugs/hallazgos-2026-11-20.md).

> **Estado del release:** publicado el 2026-11-20. Relectura de fuentes, mediciones y cambios de
> Claude Fable 5.2, que también revisó el resultado (tests locales y dos lotes reales). Sin revisión de otro modelo frontier. **Una cosa sin verificar:** el esquema de
> bolsa compartida sale del texto de la doc; no se contrastó con la barra de la consola.

### ⚠ Antes de actualizar: cambios de comportamiento

1. **La cuota de Go es una bolsa compartida.** La doc del 2026-11-20 dice que todos los modelos de
   pago gastan de una sola bolsa y que el límite de cada modelo es el **peso** de sus dólares
   (1.50 USD en un modelo de 15 = 10% del mes). "Cambiar de modelo siempre consigue presupuesto" deja
   de ser cierto: al agotarse, las salidas son un gratuito que no entrene o `codex:*`.
2. **`go-budget` se reescribió para medir esa bolsa.** Muestra el % usado en 5h, semana (desde el
   lunes 00:00 UTC, como dice la doc) y mes, y cuántos puntos aporta cada modelo. Lee los límites
   **en vivo del endpoint de Go** (caché de 24 h; tabla de respaldo sin red o con
   `GO_BUDGET_OFFLINE=1`), así que promociones como la de `glm-5.3` se reflejan solas.
   `GO_PERIOD_DAY=<día>` ajusta el mes a la fecha de renovación. **Exit codes:** `1` = bolsa ≥80% en
   una ventana; `2` = bolsa agotada (antes: "el `--model` pedido se agotó"). `--tsv` conserva la forma
   pero la 3ª columna de las filas de ventana ahora dice `bolsa` y los % son de la bolsa.
3. **El casi-frontier pasa a `codex:gpt-6.2-sol`** (II 57; 17-180 mensajes/5h en Plus) y, para la
   unidad más dura o el lote crítico, **`codex:gpt-6.2-astra`** (II 62, por encima de Opus 5.5).
   `gpt-6.1-sol` y `gpt-6-astra` quedan dominados en índice y en cuota. `gpt-6.2-terra` no existe con
   cuenta ChatGPT: la pre-revisión rápida sigue en `codex:gpt-6.1-terra`.
4. **`gemini-4-argon` sale de la lista de material sensible**: la doc ahora dice que retiene hasta 55
   días (antes 0), y su precio se duplica el 2026-12-01. El pre-revisor para material sensible pasa a
   `qwen4-max` o `hy4-flash-free`.
5. **Semi-quirúrgico por Go: `qwen4-max`** (nuevo; II 43, 1.50/4.50, 463 req/5h, 0 días) en lugar de
   `kimi-k3.1-pro` (II 46, pero más caro, un tercio de las solicitudes y se colgó como pre-revisor).
6. **Ancho a costo cero: `hy4-flash-free`** (nuevo; no entrena, 0 días; 17-19s, 31/31) y
   `opencode/deepseek-v4.1-flash-free` (9-19s, 31/31). `opencode/glm-5.3-flash-free` murió el
   2026-11-18. El rescate automático del helper sigue apagado (pendiente de OK).
7. **`deepseek-v4.1-flash` sigue de default del ancho y de pre-revisor**: 14-17s, 31/31 y el menor
   peso del pool (0.0045% de la bolsa por extracción; `minimax-m3.1-flash` 0.027%, `qwen4-max` 0.44%).
   El respaldo de pago pasa de `minimax-m3.1-flash` a `glm-5.3-flash` (pesa un tercio).

### Mediciones del 2026-11-20

- **Extracción** (31 filas con cita, 26 corridas, 6 simultáneas): DeepSeek 14/17s · Luna 12/17 · Haiku
  15/17 · `hy4-flash-free` 17/19 · minimax 17/24 · `glm-5.3-flash` 18/20 · gemelo free de DeepSeek
  9/19 · `hy3` 24/30 · `glm-5.3` 34/34 · `longcat-2.5-free` 47 · `qwen4-max` 62 · `qwen3.8-flash`
  62/64 · `hy4` 53/81 · `mimo-v2.6-flash` 77/83. Todas 31/31 salvo una de Haiku (30/31).
- **Pre-revisión** (8 unidades, 6 con fallas sembradas que exigían abrir la fuente): los 9 candidatos
  acertaron las 8, sin falsas alarmas. Terra 17s · Luna 39 · `hy4-flash-free` 44 · Astra 6.2 48 ·
  minimax 52 · Sol 6.2 61 · DeepSeek 91 · Qwen4 Max 98 · Argon 103. No discrimina calidad.
- **AA v5.0.1** (sin cambio de versión): Fable 5.2 = 65, GPT-6.2 Astra 62, Opus 5.5 59, GPT-6.2 Sol 57,
  Sonnet 5.5 55, GPT-6.1 Terra 51, Argon 50, K3.1 Pro 46, Qwen4 Max 43.

### Por archivo

- `skills/cheap-fanout/SKILL.md`: roles, flujo (fuentes de verdad), ruteo por caso con peso en la
  bolsa, pre-revisión (cuarto lote y regla), unidad difícil, catálogo, privacidad, gratuitos, *Cuota
  Go* (reescrita), *Codex CLI*, guardrails de K3, reglas de oro 5 y 10.
- `skills/cheap-fanout/bin/go-budget`: reescrito (bolsa compartida, límites en vivo, semana
  calendario, `GO_PERIOD_DAY`, `GO_BUDGET_OFFLINE`).
- `skills/cheap-fanout/bin/cheap-fanout`: solo textos (cabecera, mensaje de veto y de `.status=77`).
  Sin cambios de lógica; `SAFE_FREE_TWINS` sigue vacío. Tests: 30/30.
- `skills/cheap-fanout/reference/catalogo-go.md` (tabla y lote nuevos; lo anterior queda como
  histórico), `reference/codex.md` (bloque GPT-6.2), `reference/troubleshooting.md`.
- `skills/cheap-fanout-ultimate/SKILL.md`: asiento GPT en `codex:gpt-6.2-sol` (con `gpt-6.2-astra`
  como opción de máxima potencia), retención de Argon, `qwen4-max` como sustituto, bolsa compartida.
- `README.md`, `PORTABLE-SPEC.md` (aviso), `.claude-plugin/*.json` (1.6.0).

## [1.5.0] — 2026-11-06

Evidencia completa: [`Bugs/hallazgos-2026-11-06.md`](Bugs/hallazgos-2026-11-06.md).

> **Estado del release:** publicado el 2026-11-06. Investigación, mediciones y cambios de Claude Opus 5.5, que
> también revisó el resultado (tests locales y un lote real). Sin revisión de otro modelo frontier.

### ⚠ Antes de actualizar: cambios de comportamiento

1. **`deepseek-v4.1-flash` vuelve a ser el caballo del ancho** (y pre-revisor por default). Re-medido
   el 2026-11-06 en off-peak: 12/12 correctas en 19-55s, contra 41-76s de `minimax-m3.1-flash` en la
   misma ronda. A igual exactitud es el que menos gasta del plan: límite 100 contra 20 de minimax y
   caché de 0.003 contra 0.015 (medido: ~10x menos del límite propio por job). `minimax-m3.1-flash`
   queda de respaldo.
2. **Segundo pre-revisor en lotes de alto impacto: `codex:gpt-6.1-terra`** (antes `kimi-k3` por Go).
   Detectó 7/7 fallas sembradas en 30s, tiene II 42-51 y gasta cuota ChatGPT, no Go. Con impacto muy
   alto, `codex:gpt-6.1-sol`; con material sensible, `gemini-4-argon` (0 días de retención).
3. **`kimi-k3` sale de la pre-revisión.** Sin Kimi directo gasta de su límite Go de 15 USD (el más
   bajo) a 3/15 por millón de tokens (el más caro): un día de pre-revisiones y consejo lo llevó a ~40% de
   su semana. Queda para el asiento Kimi del consejo.
4. **El helper reintenta la saturación del proveedor**: `[overloaded]` y `[prefill_cap_refused]` se
   relanzan dos veces (10s, 20s + jitter; `CHEAP_FANOUT_CAP_RETRIES`, `CHEAP_FANOUT_CAP_RETRY_BASE`).
   Si persiste, **`.status=76`** (nuevo) y el resumen lo cuenta. Los timeouts no se reintentan.
5. **`go-budget` ordena por carga, no por dólares**, y pone arriba "más cargado: <modelo> — N% de su
   ventana": la barra única de la consola de Go cuadra con ese modelo, no con la suma (inferido).
   Avisa además que los jobs cortados por plazo se cobran pero opencode no los registra. El formato
   `--tsv` no cambia.

### Investigación: "los límites de Go se llenan muy rápido"

- La doc de Go del 2026-11-06 es idéntica a la del 2026-11-05: **no hubo recorte**. El límite de
  DeepSeek había subido de 60 a 100 USD el 2026-10-30.
- Casi todo el gasto de la semana y del mes fue del 2026-11-05 (mediciones del 1.4.0). La consola
  marcaba 40% semanal / 20% mensual: cuadra con ~3 USD de `kimi-k3` (límite 15), no con la suma de
  ~7 USD de todos los modelos (11% / 23% contra un pozo de 60, o 36% / 72% ponderando por límite).
- Cada job de opencode arranca con ~22.5K tokens de instrucciones y herramientas, aun para un PONG
  (~0.07 USD en K3 antes de hacer nada).

### Por archivo

- `skills/cheap-fanout/SKILL.md`: roles, paso 5, aviso de velocidad, tabla de ruteo, privacidad
  (DeepSeek con ZDR hasta el 2026-11-30; `codex:*` no para material del cliente), pre-revisión
  (lote del 2026-11-06 y regla nueva), guardrails de K3, saturación en *Uso del helper*, `.status=76`,
  reglas de oro 7 y 10 (nueva).
- `skills/cheap-fanout/bin/cheap-fanout`: `is_capacity_error`, `cap_backoff_secs`, reintento,
  `.capretried`, status 76 y resumen; mensaje de veto con DeepSeek primero.
- `skills/cheap-fanout/bin/go-budget`: orden por carga, línea "más cargado" y aviso de timeouts.
- `skills/cheap-fanout/test/detectores-y-vetos.sh`: sección 5 (detector + punta a punta con un
  `opencode` falso): 27/27.
- `skills/cheap-fanout/reference/catalogo-go.md`, `reference/troubleshooting.md`, `README.md`,
  `.claude-plugin/*.json` (1.5.0).

## [1.4.0] — 2026-11-05

Evidencia completa: [`Bugs/hallazgos-2026-11-05.md`](Bugs/hallazgos-2026-11-05.md).

> **Estado del release:** publicado el 2026-11-05 (datos de catálogo, precios y cuotas a esa fecha).
> La investigación, las mediciones y los cambios los hizo Claude Sonnet 5.5, y él mismo hizo la
> revisión de cierre (auditoría automática y pre-revisión barata verificada, ver
> `Bugs/hallazgos-2026-11-05.md` §11). **No hubo revisión independiente de otro modelo frontier** como
> la que tuvo el 1.3.0 con Fable 5.1.

### ⚠ Antes de actualizar: cambios de comportamiento

1. **El caballo del ancho cambió de `deepseek-v4.1-flash` a `minimax-m3.1-flash`.** DeepSeek pasó de
   17s a una latencia bimodal: 8 de 13 corridas del 2026-11-05 (la última tanda, ~1 h después de la
   primera) tardaron 117-216s, vencieron o fallaron con `[prefill_cap_refused] the cell is at capacity`
   o `[overloaded]`. `glm-5.3-flash` y `gpt-6-luna` son
   los segundos caballos. DeepSeek queda como fallback y para contexto ultra-largo (caché a 0.003);
   **re-mídelo antes de devolverle el puesto**. Un `jobs.tsv` con DeepSeek sigue funcionando.
2. **Pre-revisor por default: `minimax-m3.1-flash`** (163s; `gpt-6-luna` 86s como alternativa rápida).
   `glm-5.3-flash` y `claude-haiku-5-5` dieron falsos OK en el lote medido. Segundo revisor en lotes
   de alto impacto: `kimi-k3` **por Go** (196s).
3. **Veto nuevo: `iceman-contributor-free`** (pedido por Antonio el 2026-11-05; entrena con tus prompts
   y no es ZDR, igual que muse-spark). El helper lo rechaza en pre-vuelo con exit 2 —también como
   `opencode-go/…` y `opencode/…`—; `go-budget` lo marca si aparece con gasto. `CHEAP_FANOUT_ALLOW_VETOED=1`
   sigue siendo el único override.
4. **Kimi directo (`kimi-code-plan-cn/*`) queda fuera del ruteo**: Antonio pausó la suscripción y las
   tres rutas responden *"Your current subscription does not have access to Kimi Code right now"*.
   K3 va por Go. El helper conserva el alias `kimi-for-coding/*`; `reference/kimi.md` conserva todo.
5. **Unidad difícil: `claude-haiku-5-5`** (antes `glm-5.3-flash`). La razón anterior (II 42 ≈ K3) era
   de otra versión del índice: en la v5.0.1 `glm-5.3-flash` marca 28.
6. **Todos los índices II se releyeron en Artificial Analysis v5.0.1** (la tercera versión en dos
   meses; AA publica un valor por nivel de esfuerzo, así que van como rango). No los mezcles con los de
   versiones anteriores.
7. **`go-budget`**: tabla de límites de Go y Go Plus al 2026-11-05 (`deepseek-v4.1-flash` pasó de 60 a
   100 USD; entran `claude-haiku-5-5`, `gemini-4-argon`, `kimi-k3.1-pro`, `minimax-m3.1-flash`,
   `step-5-preview`, `hy4`, `beam-free`, `iceman-contributor-free`) y variable nueva `GO_TEAMS=1`
   (Go + 5 USD por modelo; la regla se verificó en las 39 filas de la doc). Sin cambios de formato.

8. **Codex y `cheap-fanout-ultimate`.** Codex ya estaba en 0.166.0 (la última); se reverificó y se actualizó
   lo que el skill decía (modelos, cuotas, default de `config.toml` = `gpt-6-luna`/high, `gpt-6.1-terra`
   nuevo). En `cheap-fanout-ultimate` el **asiento Kimi pasa a Go** (`kimi-k3`) porque la suscripción
   directa está pausada; sustitutos y plazos según una prueba real de los asientos (Sol 60s, `kimi-k3`
   61s, `gemini-4-argon` 62s, `kimi-k3.1-pro` 244s). `gpt-6.1-terra` y otros modelos de OpenAI **no**
   sirven de sustituto.

### Novedades del plan Go (doc del 2026-11-05)

- **Plan nuevo Go Teams** (20 USD/miembro/mes, límites de Go + 5 USD en cada modelo, solo para
  workspaces con varios miembros, con Extra Usage encendido de fábrica). Go y Go Plus siguen igual.
- **Modelos nuevos:** `claude-haiku-5-5`, `gemini-4-argon` (50% de descuento hasta el 2026-11-30),
  `kimi-k3.1-pro`, `minimax-m3.1-flash`, `step-5-preview`, `hy4`, `beam-free` e
  `iceman-contributor-free`.
- **Muertos:** `mimo-v2.5` y `mimo-v2.5-pro` (error duro de deprecación aunque la tabla de la doc los
  conserva), `deepseek-v4-flash`, `deepseek-v4-flash-vision-exp`, `kimi-k2.6`, `minimax-m2.7`, y los
  free de Go `longcat-2.5-preview-free`, `space-bunny-free` y `step-5-preview-free`.
- **Privacidad:** el acuerdo ZDR de DeepSeek vale hasta el 2026-11-30 (antes 10-31). El workspace
  bloquea por default los endpoints que entrenan: `iceman-contributor-free` responde con error.
- **Gemelos free seguros otra vez:** `opencode/glm-5.3-flash-free` y `opencode/deepseek-v4.1-flash-free`
  responden y declaran cero retención y cero entrenamiento.
- **Endpoint público** `https://opencode.ai/inference/go/v1/models` (sin llave): lista autoritativa de
  lo servible; el skill ya lo cita. La doc de Zen pasó a llamarse *Models* en la consola
  (`/v2/docs/console/models/`; la URL vieja sigue sirviendo lo mismo).
- Cada respuesta de Go informa cuánto contó la petición en `opencode.allowance`.

### Cambios por archivo

- `skills/cheap-fanout/SKILL.md`: roles, flujo (pre-revisión), tabla de ruteo entera, pre-revisión,
  unidad difícil, catálogo, peak DeepSeek, privacidad, vetos, gratuitos, cuota (Go Teams, Extra Usage),
  Kimi, plantilla de pre-revisión (+ "¿omite algo que el prompt exigía?" y "¿truncada?") y reglas de
  oro 5, 7 y 8.
- `skills/cheap-fanout/reference/catalogo-go.md`: reescrito (31 modelos, II v5.0.1, velocidades,
  comparación de pre-revisores del 2026-11-05, DeepSeek bimodal, prueba web). Las comparaciones del
  2026-10-01 se conservan como historia.
- `skills/cheap-fanout/reference/troubleshooting.md`: seis firmas de error nuevas y filas de Kimi/DeepSeek
  actualizadas. `reference/kimi.md`: banner de pausa. `README.md`: requisitos, ejemplo y gemelos.
- `skills/cheap-fanout/bin/go-budget`: tablas, `GO_TEAMS`, veto de `iceman-contributor-free` y el texto del estado AGOTADO.
- `skills/cheap-fanout/bin/cheap-fanout`: **solo** el veto de `iceman-contributor` (el id va sin `-free`
  porque `bare_id()` lo quita) y el **texto** de los mensajes (rechazo por veto y "sin cuota": ya no
  recomiendan DeepSeek, Kimi directo ni free muertos). La lógica no cambió. `test/detectores-y-vetos.sh` cubre las tres formas del id.
- `skills/cheap-fanout-ultimate/SKILL.md`: asientos, sustitutos, privacidad, plazos medidos, troubleshooting, vetados y referencias a Codex/Kimi. `reference/codex.md`: reescrito a 0.166.0.
- `install.sh`: `--check` ya no marca Kimi directo como "disponible" (la credencial existe, la suscripción está pausada).

### Pendiente de decisión (no aplicado)

1. **Habilitar el rescate por cuota en los dos gemelos seguros**: `SAFE_FREE_TWINS="opencode/glm-5.3-flash-free opencode/deepseek-v4.1-flash-free"`
   en `bin/cheap-fanout` (una línea; hay que ajustar el test de la sección 4).
2. **Reintentar con backoff `[prefill_cap_refused]`** en el helper, igual que la carrera de SQLite
   (el job muere antes de generar: reintentar es barato). Hoy sale con exit 1.
3. **opencode 2.x**: existe (v2.2.5, 2026-10-30) y 1.x sigue vivo. **El CLI local se actualizó de 1.18.35 a
   1.19.5** (la última 1.x; `opencode upgrade v1.19.5 -m curl`, con versión fija porque la 1.18.35 aún no
   conoce `--major`). Validado en 1.19.5: `opencode db`, `go-budget` (mismos totales), los flags que usa el
   helper (`--auto`, `--dir`, `-m`), `test/detectores-y-vetos.sh`, `test/dos-lotes.sh` y
   `test/sqlite-race.sh` (6/6 y 0 muertos sobre base fría) y un lote de 6 PONG por el helper; velocidad sin
   regresión (`minimax-m3.1-flash` 13-16s, `glm-5.3-flash` 17-21s, `gpt-6-luna` 10-12s). Respaldo de la
   1.18.35 y de la base en el scratchpad de la sesión. El salto a 2.x (`opencode upgrade --major`) sigue
   **sin validar**: el changelog no dice nada de `opencode db` ni del esquema SQLite.

### Abierto, no verificado

- La saturación de DeepSeek puede ser pasajera; la comparación de pre-revisores es de un lote de 5
  unidades (evidencia delgada); la calidad de `claude-haiku-5-5` en una unidad realmente difícil no se
  midió; las cuotas de Codex y el estado de Kimi directo no se releyeron más allá de la pausa.

## [1.3.0] — 2026-10-01

Evidencia completa: [`Bugs/hallazgos-2026-10-01.md`](Bugs/hallazgos-2026-10-01.md).

> **Estado del release:** publicado el 2026-10-01 (datos de catálogo, precios y cuotas a esa fecha).
> La investigación y los cambios base los hizo Claude Sonnet 5.5; la revisión previa a publicar
> (abajo, *Revisión antes de publicar*) la hizo Claude Fable 5.1 el mismo día.

### ⚠ Antes de actualizar: cambios de comportamiento

1. **La ruta de K3 cambió de proveedor.** `kimi-for-coding/k3` pasa a `kimi-code-plan-cn/k3`
   (models.dev renombró el proveedor; opencode ≥ 1.18.31 ya no encuentra la credencial vieja).
   El helper traduce la ruta vieja sola, pero **necesitas la credencial bajo el nombre nuevo**:
   copia la entrada de `~/.local/share/opencode/auth.json` de `kimi-for-coding` a
   `kimi-code-plan-cn`, o exporta `KIMI_API_KEY` solo para la sesión. `./install.sh --check` te
   dice si estás en ese caso.
2. **El rescate automático por cuota en el gemelo free está apagado.** Esos gemelos entrenan con
   tus prompts o ya murieron. Un job sin cuota queda en `.status=77` y decides tú.
   `CHEAP_FANOUT_ALLOW_TRAINING_TWINS=1` lo reactiva, solo para material público.
3. **Vetos nuevos:** `muse-spark-1.3-contributor` y `grok-4.7` (se suman a `muse-spark-1.2-contributor`
   y `grok-4.6`). El helper rechaza el lote entero en pre-vuelo; `CHEAP_FANOUT_ALLOW_VETOED=1` sigue
   siendo el único override.
4. **El caballo del ancho cambió** de `mimo-v2.5` a `deepseek-v4.1-flash` (Xiaomi depreca
   `mimo-v2.5` el 2026-10-21). Un `jobs.tsv` con `mimo-v2.5` seguirá funcionando mientras Go lo
   sirva, pero no cuentes con él después de esa fecha.
5. **`go-budget` cambió de significado.** Mide por modelo en tres ventanas; el pozo global ya no
   existe en la doc de Go. El exit code `2` ahora solo lo produce `--model`. Las filas por modelo de
   `--tsv` ganaron dos columnas **al final** (las anteriores no se movieron).
6. **El pre-revisor por default ya no es K3** sino `deepseek-v4.1-flash`; K3 queda como segundo
   revisor en paralelo para lotes de alto impacto.
7. **Codex:** el modelo `gpt-6.1-sol` exige codex-cli ≥ 0.159.1.

### Revisión antes de publicar (Fable 5.1, 2026-10-01)

Qué se validó y qué se corrigió sobre el trabajo de Sonnet antes de publicar:

- **Verificado en primaria:** la tabla de límites de `go-budget` (Go y Go Plus) coincide con
  `opencode.ai/docs/go` ("Last updated: Oct 1, 2026") modelo por modelo, incluidas las ventanas
  20/50/100% y la ausencia de pozo global; los comandos de AppArmor coinciden con la doc oficial de
  Codex (que hoy redirige a `learn.chatgpt.com/docs/sandboxing`; se añadió el `sudo apt update`
  previo que la doc incluye).
- **`SKILL.md` partido en núcleo + referencia bajo demanda** (de 711 líneas / 9,500 palabras a
  516 / 6,100): el catálogo completo y las mediciones, la cascada anti-bots, el detalle de Codex
  (sandbox, versiones), el de Kimi (credencial, plan, velocidades) y la tabla de troubleshooting
  viven ahora en `skills/cheap-fanout/reference/`. Cada invocación de `/cheap-fanout` carga
  ~35% menos tokens de Anthropic; el orquestador abre la referencia solo cuando un caso lo pide. Las
  decisiones (roles, flujo, ruteo por caso, vetos, cuota, reglas de oro, plantilla de pre-revisión)
  siguen en el `SKILL.md`. Ninguna línea se borró: se movió.
- **Descripción del skill** reescrita a 876 caracteres (la anterior medía 1,047 y el límite de la
  especificación es 1,024) y centrada en cuándo usarlo, con `go-budget` y "cuota de OpenCode Go"
  como triggers nuevos.
- **Helper:** el alias `kimi-for-coding/*` → `kimi-code-plan-cn/*` pasó a una función propia
  (`resolve_mpath`) y tiene test; `free_twin` ya no lanza `opencode models` (1-2 s y toca la base)
  cuando de todos modos no puede rescatar (sin gemelos seguros y sin override); `--help` imprimía
  solo las primeras 70 líneas de una cabecera de 100 y cortaba a media frase; comentarios que
  seguían hablando del pozo global.
- **`go-budget`:** la fila agregada informativa sigue al plan (`GO_PLUS=1` compara contra 24/60/120
  en vez de 12/30/60).
- **`install.sh --check`:** una sola llamada a `opencode models` en vez de tres (de ~4 s a ~2.5 s).
- **Test local ampliado** a 20 comprobaciones: alias de proveedor y rescate por cuota (nunca a un
  gemelo que entrena; el override sí lo permite; sin red, con un caché de modelos falso).
- **Manifiestos:** versión 1.3.0 y descripción sin "manejo automático de cuota" (el rescate está
  apagado; ahora dice "cuota medida por modelo").
- **Detalles:** cross-ref rota (*K3 subteniente* → `reference/kimi.md`), 78s → 79s en la respuesta
  de K3 del Index (la cifra de la tabla de AA en los hallazgos), `reference/` en el árbol del README.

### Añadido

- **Catálogo releído** de `opencode.ai/docs/go` (2026-10-01): 30 modelos con cuota, límite, precio,
  contexto, **índice de Artificial Analysis v4.3.2** y **velocidad medida** por columna.
- **Sección "Qué pre-revisa el lote"**: comparación medida de siete pre-revisores sobre el mismo
  lote (tiempo y cobertura) y la regla resultante.
- **Sección "Modelos gratuitos"**: cuáles responden, cuáles entrenan con tus prompts y cuáles
  murieron.
- **Soporte del plan Go Plus** en `go-budget` (`GO_PLUS=1`).
- **Plantilla de pre-revisión** con sección `DISCREPANCIAS` y exigencia explícita de cita textual.
- **Reglas de oro 7-9:** medir velocidad y no solo precio; un índice solo se compara dentro de su
  versión; un texto que menciona un error no es ese error.
- **Aviso al inicio del skill** sobre la sustitución de `$N` por el cargador (ver Corregido).
- **Test local** [`skills/cheap-fanout/test/detectores-y-vetos.sh`](skills/cheap-fanout/test/detectores-y-vetos.sh):
  sin red ni cuota; cubre el detector de SQLite (choque real, informe largo, override) y los vetos
  por cualquier puerta (`id`, `opencode/<id>-free`, `codex:<id>`).
- **Detección en `install.sh --check`** de la credencial de Kimi con el nombre viejo, y advertencia
  sobre los modelos free que entrenan.
- Documentos de respaldo: [`Bugs/hallazgos-2026-10-01.md`](Bugs/hallazgos-2026-10-01.md) y este
  changelog.

### Cambiado

- **Roles.** Subteniente: `deepseek-v4.1-flash` (141s medido) y, opcionalmente, K3 en paralelo
  (271s). Casi-frontier: `codex:gpt-6.1-sol` (índice 52) en vez de K3 (44). Ancho:
  `deepseek-v4.1-flash` con `glm-5.3-flash` de segundo.
- **Ruteo por caso** reescrito (`hy3` baja a fallback del código acotado: menor índice y 6x menos
  cuota que `deepseek-v4.1-flash`): la unidad difícil sigue en `glm-5.3-flash` (ahora con límite 60 y
  doble función como segundo caballo del ancho); el razonamiento algorítmico pasa a
  `mimo-v2.6-pro` / `glm-5.3`; el bug-fixing a `glm-5.3-flash` / `glm-5.3`.
- **Mecánica de cuota:** límites por modelo (5h = 20%, semana = 50%, mes = 100% de su límite
  mensual) en lugar de pozo global más tope.
- **Guardrail de latencia de K3:** si un job tarda más de 5 minutos se cae al siguiente
  pre-revisor rápido y **no al orquestador**; solo si fallan los dos, revisión completa del
  orquestador.
- **Codex:** default local `gpt-6-astra` documentado, límites por modelo y plan, retiro de GPT-5.5
  el 2026-10-14, y el sandbox de Linux (ver abajo).
- **Privacidad:** tabla de retención actualizada (Grok y GPT Luna 30 días; Muse Spark entrena;
  DeepSeek con ZDR hasta el 2026-10-31) y la discrepancia de LongCat documentada.
- **Skill del consejo (`cheap-fanout-ultimate`):** asientos `codex:gpt-6.1-sol` (o
  `codex:gpt-6-astra` con un Codex anterior) y `kimi-code-plan-cn/k3`; sustitutos `qwen3.8-max`,
  `glm-5.3` y `mimo-v2.6-pro`; vetos y troubleshooting actualizados.
- **README:** requisitos, ejemplo de `jobs.tsv`, sección de cuota, ejemplo de `go-budget` y estado.
- **`PORTABLE-SPEC.md`:** solo un aviso al inicio. Es una foto congelada (verificada el
  2026-07-14, con secciones del 2026-08-28) con una copia vieja del helper embebida: `SKILL.md` y
  `bin/` son la fuente vigente.

### Corregido

- **K3 daba `UnknownError`** por el renombre del proveedor (ver arriba). Causa raíz verificada con
  curl directo al endpoint (HTTP 200) y con `opencode models`.
- **Falso positivo del detector de SQLite** (`is_lock_error`): un informe largo que *citaba*
  "database is locked" se tomaba por el choque de arranque, se reintentaba tres veces y quedaba
  con `.status=75`. Ahora la firma solo cuenta si el `.out` pesa ≤ 2 KB
  (`CHEAP_FANOUT_LOCK_OUT_MAX`); el choque real muere antes de llamar al modelo y deja un `.out`
  diminuto.
- **Precios del skill corruptos al invocarlo con argumentos.** El cargador sustituye cada `$N` por
  el argumento N de `/cheap-fanout …` (`$0.14` llegaba como `analiza.14`, `$15` como `OpenAI`). Los
  `SKILL.md` ahora escriben los precios como números y "USD", sin `$` pegado a un dígito (150
  apariciones en 56 líneas, más 2 en el skill del consejo).
- **Sandbox de Codex en Ubuntu 24.04:** `bwrap` fallaba con `RTM_NEWADDR` y ningún job codex podía
  ni leer archivos. Documentado el procedimiento oficial (perfil AppArmor `bwrap-userns-restrict`,
  con sudo), sus verificaciones y la reversión. **Es un cambio del sistema, no del repo**: no se
  versiona; el skill lo documenta y el troubleshooting lo enlaza.
- **Muse Spark 1.3 y Grok 4.7** quedaban fuera del veto aunque cumplen las razones de los ya
  vetados.
- **`go-budget` medía un pozo que ya no existe**; ahora mide por modelo.

### Retirado del ruteo (el código no cambia)

`mimo-v2.5` y `mimo-v2.5-pro` (deprecados 2026-10-21), `deepseek-v4-flash` y
`deepseek-v4-flash-vision-exp` (DeepSeek los retiró y rutean a V4.1-Flash), `deepseek-v4-pro`
(superado por V4.1-Flash en el índice, 39 contra 36), `glm-5.2` y `glm-5.1`, `hy4-preview` (responde pero
con latencia errática), `longcat-2.0` como fallback de contexto largo (índice 19), y `gpt-5.6-luna` (superado por `gpt-6-luna`). Los gemelos
`opencode/*-free` de rescate.

### Seguridad y privacidad

- El rescate por gemelo free **dejó de enviar prompts a endpoints que entrenan**.
- Vetos ampliados (ver arriba).
- La credencial de Kimi se movió con escritura atómica y permisos 0600, sin imprimirla ni dejar
  copias; no se pidió ni se usó `KIMI_API_KEY` en el perfil del shell a propósito.
- No se desactivó ninguna restricción global del sistema: el perfil de AppArmor concede user
  namespaces **solo a `/usr/bin/bwrap`**.

### Archivos tocados

| Archivo | Qué |
|---|---|
| `skills/cheap-fanout/SKILL.md` | Roles, flujo, ruteo, catálogo, privacidad, vetos, modelos gratuitos, cuota, Codex, K3/Kimi, reglas de oro 5/7/8/9, troubleshooting, precios en USD |
| `skills/cheap-fanout/bin/cheap-fanout` | `VETOED` (+2), `SAFE_FREE_TWINS` / `ALLOW_TRAINING_TWINS`, `LOCK_OUT_MAX`, alias `kimi-for-coding/*`, mensajes y cabecera |
| `skills/cheap-fanout/bin/go-budget` | Reescrito: límites por modelo, `GO_PLUS=1`, agregado informativo, 35 entradas de límites, nuevo significado de exit `2` |
| `skills/cheap-fanout/test/detectores-y-vetos.sh` | **Nuevo** (20 comprobaciones: detector de SQLite, vetos, alias de proveedor, rescate por cuota) |
| `skills/cheap-fanout/reference/{catalogo-go,bloqueo-bots,codex,kimi,troubleshooting}.md` | **Nuevos**: material movido del `SKILL.md`, se lee bajo demanda |
| `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json` | Versión 1.3.0; descripción del plugin |
| `skills/cheap-fanout-ultimate/SKILL.md` | Asientos, sustitutos, vetos, privacidad, troubleshooting, precios en USD |
| `skills/cheap-fanout/PORTABLE-SPEC.md` | Aviso de foto congelada |
| `install.sh` | Chequeo de `kimi-code-plan-*` y aviso de modelos free |
| `README.md` | Requisitos, ejemplos, cuota, `go-budget`, estado |
| `Bugs/hallazgos-2026-10-01.md`, `CHANGELOG.md` | **Nuevos** |

### Verificación

- `skills/cheap-fanout/test/dos-lotes.sh`: **PASS** (6/6 jobs sobre base fría compartida).
- `skills/cheap-fanout/test/sqlite-race.sh`: **PASS** (6/6 jobs simultáneos sobre base fría).
- `skills/cheap-fanout/test/detectores-y-vetos.sh`: **PASS** (20 comprobaciones: 4 del detector, 7 vetos, 5 del alias de proveedor, 4 del rescate por cuota).
  La prueba del informe largo fallaría con el detector anterior: con el tope subido a 999,999 bytes
  el informe sí se confunde.
- `bash -n` en `bin/cheap-fanout`, `bin/go-budget` e `install.sh`.
- Helper de punta a punta con la credencial nueva y sin `KIMI_API_KEY`: `kimi-code-plan-cn/k3`,
  `kimi-for-coding/k3` (alias), `deepseek-v4.1-flash`, `glm-5.3-flash`, `codex:gpt-6-luna` y
  `codex:gpt-6.1-sol`: todos con status 0.
- Codex tras el perfil de AppArmor: lectura 84/84 en `read-only`, escritura en `workspace-write`,
  y contención de ambos modos comprobada.
- Las tablas de `SKILL.md`, `reference/*.md` y el skill del consejo tienen el mismo número de
  columnas por bloque y ningún `$<dígito>`; cada línea del `SKILL.md` anterior está en el nuevo o
  en un archivo de `reference/` (contabilidad por script, salvo las 25 reescritas a propósito).
- Smoke de punta a punta tras la revisión: `kimi-for-coding/k3` (alias) y `deepseek-v4.1-flash` por
  el helper, status 0 (ver *Revisión antes de publicar*).

### Límites conocidos

La comparación de pre-revisores es de un solo lote; las latencias se midieron con ~9 procesos
`opencode` simultáneos; las velocidades de Artificial Analysis son dato vivo; no se midió agentic
propio. Detalle y seguimiento en la §11 de los hallazgos.

## [1.2.1] — 2026-09-11

### Corregido

- La carrera de SQLite al arrancar `opencode` en frío: el helper precalienta la base
  (`opencode db "SELECT 1"`, con `flock` global) y reintenta con backoff exponencial y jitter.
  Detecta las tres caras del fallo (`database is locked`, colisión de migraciones y salida vacía con
  status 0). Detalle en [`Bugs/sqlite-arranque-en-frio.md`](Bugs/sqlite-arranque-en-frio.md).

## [1.2.0] — 2026-08-28

### Añadido

- Escalón intermedio para la unidad difícil del lote: `glm-5.3-flash`.

## [1.1.0] — 2026-08-28

### Añadido

- Tope mensual por modelo de OpenCode Go y reruteo del pool.
- Veto de `muse-spark-1.2-contributor` y `grok-4.6`.

## [1.0.2] — 2026-08-11

### Corregido

- Tres hallazgos operativos de la sesión del 2026-08-11 en Windows (salida vacía con status 0,
  `Argument list too long` con prompts grandes y menores). Ver
  [`Bugs/hallazgos-2026-08-11.md`](Bugs/hallazgos-2026-08-11.md).

Las versiones anteriores a 1.0.2 (conversión del repo en marketplace de Claude Code y cascada de
tres escalones para páginas que bloquean bots, entre otras) están en `git log`.
