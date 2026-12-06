# Hallazgos del 2026-12-06 — relectura del catálogo de Go y opencode 2.x

Lo pidió Antonio: "vuelve a revisar si es necesario actualizar los modelos de opencode". Lo hizo
Claude (Opus 5.5) en la máquina del autor, con opencode **2.4.5** recién actualizado.
La relectura anterior fue la del 2026-11-20 ([`hallazgos-2026-11-20.md`](hallazgos-2026-11-20.md)).

## 1. Fuentes leídas

| Fuente | Qué trajo |
|---|---|
| `https://opencode.ai/inference/go/v1/models` (sin llave) | 38 ids (32 de chat), precios, límites por plan, entrenamiento, ZDR, multiplicadores |
| `opencode.ai/docs/go` | reglas de la bolsa (sin cambios), tabla de privacidad, ZDR de DeepSeek hasta el 2026-12-31, endpoint de uso |
| `opencode.ai/docs/zen` | gratuitos nuevos y sus términos; la frase del gemelo de DeepSeek sigue igual |
| `opencode.ai/go` (página pública) | tabla *Est. requests / 5 hr* y límites por modelo, legible sin sesión |
| `artificialanalysis.ai/leaderboards/models` | Intelligence Index **v5.0.2** |
| `opencode models`, `opencode --help` y la base local | qué cambió en opencode 2.x |

## 2. opencode 2.x rompió dos piezas del skill, en silencio

1. **`opencode run` ya no acepta `--dir`**: `ERROR Unrecognized flag: --dir in command opencode run`,
   exit 1. Todo job lanzado con `cheap-fanout --dir REPO` fallaba. El directorio del job es el cwd
   del proceso (verificado: un agente leyó `dato.txt` del cwd y reportó la ruta). **Arreglo:** el
   helper corre `opencode run` en un subshell con `cd "$REPO"`; el prompt se lee y el `.out` se abre
   antes, desde el cwd del helper, para que las rutas relativas del `jobs.tsv` sigan valiendo.
2. **`opencode db` ya no existe** (`Unrecognized flag: --format`). Efectos:
   - el pre-vuelo del helper imprimía un aviso con la ayuda de opencode (inofensivo; el lote seguía);
   - `go-budget` salía con `no pude leer la base de opencode` y exit 3.
3. **La 2.x corre un servicio de fondo** (`opencode serve --service`) que abre la base; los `run` se
   conectan a él. La carrera de arranque de SQLite entre jobs ya no aplica: 12 jobs simultáneos,
   12/12 sin reintentos. **Arreglo del pre-vuelo:** con versión ≥ 2, `opencode service start`
   (idempotente: si ya corre, imprime su URL y sale con 0).
4. **La 2.x anota `cost: 0` en los mensajes de opencode-go** (tabla nueva `session_message`; la
   historia de `message` se migró completa: 1,043 mensajes de Go en 30 días en las dos tablas, mismo
   total). Aunque `go-budget` leyera la tabla nueva, mediría cero. **Arreglo:** `go-budget` lee la base
   con python3 en solo lectura y, cuando `cost` es 0, calcula tokens × precio del endpoint (tramos por
   contexto y multiplicador peak incluidos).
   - **Validación:** contra los 1,043 mensajes que 1.x sí costeó, la fórmula coincide al 0.1% en 13
     modelos. Solo difiere en `gemini-4-argon` (×2: el precio cambió el 2026-12-01) y en 22 mensajes de
     `deepseek-v4-pro` en peak (×2). 1.x **no aplicaba el multiplicador peak** al costo local; el
     endpoint lo declara, así que el cálculo nuevo probablemente se acerca más a lo que descuenta Go.
   - Sin catálogo del endpoint, usa los precios de `~/.cache/opencode/models.json` (sin peak ni tramos).

## 3. Cambios del catálogo desde el 2026-11-20

- **Nuevos de pago:** `hy4-flash` (2026-11-30; 0.07/0.281, límite 100, 60,700 req/5h), `glm-5.4`
  (2026-12-03; 1.40/4.40, límite 15, 198 req/5h, PDF), `minimax-m4` (2026-12-03; 0.80/3.10, límite
  15, 790 req/5h) y `step-5` (2026-11-30, sale de preview; 1.00/2.70, límite 15, 426 req/5h).
- **Cambiaron de estado:**
  - `longcat-2.5-free` pasó a pago como `longcat-2.5` (0.30/1.20, límite 60);
  - `beam-free` es ahora `beam-contributor`: gratis a cambio de entrenar con tus prompts, 30 días de
    retención; el workspace lo bloquea por default;
  - `subq-savant-1.4-free` es nuevo (hoy): no entrena, no es ZDR, 4M de contexto.
- **Límites:**
  - `kimi-k3.1-pro`: 15 → **60**, y 147 → **588** req/5h;
  - `glm-5.3`: 500 (promoción, vencida el 2026-11-22) → **200**, y 2,640 req/5h, sin aviso de promoción;
  - `gemini-4-argon`: 30 → 15, 566 → 142 req/5h, y precio 2/10 → 4/20.
- **Salieron:** `kimi-k2.7-code`, `longcat-2.0`, `step-5-preview`, `beam-free` y `longcat-2.5-free`.
- **Zen:** gratuitos nuevos `mimo-v2.6-flash-free` (privacidad ambigua), dos `nemotron-3.5-*`
  (NVIDIA, *trial use only*) y los stealth `tinsel-alpha-free` (no entrena, retiene 30 días),
  `tidepool-alpha-free` y `seaglass-alpha-free` (entrenan). `inkling-2-small-free` ya no aparece.
- **DeepSeek:** el acuerdo ZDR se renovó hasta el 2026-12-31.

## 4. Índice AA v5.0.2 (esfuerzo máximo)

MiniMax-M4 **47** · Kimi K3.1 Pro **47** (46 en la v5.0.1) · Qwen4 Max 43 · GLM-5.4 42 · Step 5 40 ·
Haiku 5.5 37 · Hy4 35 · DeepSeek V4.1 Flash 32 · GLM-5.3-Flash 28 · Hy4 Flash **24**.
Arriba: Fable 5.2 65 · GPT-6.2 Astra 62 · Gemini 4 Neon 62 · Opus 5.5 59 · GPT-6.2 Sol 57.
`glm-5.3` ya no aparece en la tabla.

## 5. Mediciones (domingo, off-peak; bancos del repo)

**Extracción de 31 filas** (`test/bench-extraccion`), 2 corridas por modelo, hasta 20
procesos simultáneos. Peso = tokens × precio ÷ límite.

| Modelo | seg | Calificación | Peso por job |
|---|---|---|---|
| `hy4-flash` | 19, 18 | 31/31 | **0.0021%** |
| `deepseek-v4.1-flash` | 15, 18 | 31/31 | 0.0040% |
| `glm-5.3` | 34, 28 | 31/31 | 0.020% |
| `longcat-2.5` | 46, 24 | 0/31 estricto, 31/31 tolerante (omite el `\|` final) | 0.021% |
| `kimi-k3.1-pro` | 18, 14 | 31/31 | 0.10% |
| `step-5` | 20, 14 | 0/31 estricto, 31/31 tolerante (numera las filas) | 0.12% |
| `minimax-m4` | 19, 19 | 31/31 | 0.15% |
| `qwen4-max` | 14, 15 | 31/31 | 0.25% |
| `glm-5.4` | 26, 38 | 31/31 | 0.30% |
| `hy4-flash-free` | 17, 17 | 31/31 | 0 |
| `opencode/mimo-v2.6-flash-free` | 32, 44 | 31/31 | 0 |
| `subq-savant-1.4-free` | 25, 77 | 31/31 | 0 |

**Pre-revisión sembrada** (`test/bench-prerevision`, 8 unidades, 6 fallas): todos los de pago
acertaron 8/8 sin falsas alarmas.

| Modelo | Tiempo | Peso |
|---|---|---|
| `step-5` | 32s | 0.22% |
| `hy4-flash` | 35s | 0.003% |
| `deepseek-v4.1-flash` | 41s | 0.007% |
| `qwen4-max` | 52s | 0.48% |
| `kimi-k3.1-pro` | 54s | 0.18% |
| `minimax-m4` | 55s | 0.19% |
| `glm-5.3` | 90s | 0.04% |
| `glm-5.4` | 208s | 1.3% |

**Tope diario de los gratuitos:** `hy4-flash-free` y `subq-savant-1.4-free` respondieron
`Error: Free usage limit reached. Connect a provider or subscribe to OpenCode Go to keep going, or
switch models.` (exit 1) en su **6.ª solicitud del día**. En ese momento `deepseek-v4.1-flash-free`,
`mimo-v2.6-flash-free` y `nemotron-3.5-lightning-free` seguían respondiendo: el tope es **por
modelo**. Un job agentic gasta 2-3 solicitudes, así que un gratuito aguanta ~2 jobs al día.

**Concurrencia con 2.x:** 12 jobs simultáneos de `hy4-flash` por el helper: 12/12, sin reintentos
de SQLite, en 6s.

## 6. Decisiones (1.8.0)

| Puesto | Antes (1.6.x) | Ahora | Por qué |
|---|---|---|---|
| Ancho por default | `deepseek-v4.1-flash` | igual | II 32 contra 24 de `hy4-flash`; la diferencia de peso es despreciable |
| Ancho al mínimo peso | `hy4-flash-free` (gratis) | **`hy4-flash`** (de pago) | el gratuito se corta a las ~5 solicitudes; el de pago pesa 0.002% por job |
| Respaldo de pago del ancho | `glm-5.3-flash` | `hy4-flash` · `glm-5.3-flash` | mitad de peso, sin peak |
| Semi-quirúrgico por Go | `qwen4-max` | **`kimi-k3.1-pro`**, luego `minimax-m4` | II 47 contra 43, menos de la mitad de peso, igual de rápido hoy |
| Unidad difícil | `claude-haiku-5-5` | **`kimi-k3.1-pro`**, luego Haiku | 10 puntos más de II, 0 días de retención, ~0.1% por unidad |
| Pre-revisor con material sensible | `qwen4-max` o `hy4-flash-free` | `kimi-k3.1-pro` o `minimax-m4` | mismo motivo |
| Sustituto de otro lab en el consejo | `qwen4-max` | `minimax-m4` primero | II 47, 0 días |
| Veto | — | **`beam-contributor`** | entrena con tus prompts: analogía exacta con `iceman-contributor-free`. **Antonio lo confirmó el 2026-12-06** |
| Detector de cuota | Go | Go + `Free usage limit reached` | un gratuito agotado daba status 1 genérico; ahora 77 |

## 7. Verificación

- **Pruebas locales en verde:** `detectores-y-vetos` (con la sección 7 nueva: un opencode 2.x falso
  rechaza `--dir` y no tiene `db`), `go-budget.sh` (nueva: esquemas 2.x y 1.x, costo calculado,
  tramos, peak, sin precio), `dos-lotes`, `sqlite-race`, `agy-puerta`, `agy-budget`, `install-agy` y
  las autopruebas de los dos bancos.
- **Las pruebas nuevas fallan contra el helper anterior** (5 de 5: veto de beam, tope de gratuitos,
  `--dir` y pre-vuelo en 2.x).
- **En vivo:** `--dir` con ruta relativa (el agente leyó el archivo del repo); 2/2 PONG en el
  smoke; 12/12 concurrentes; `go-budget` en sus modos tabla, `--tsv` y sin conexión.

## 8. Pendientes

- ~~Confirmar el veto de `beam-contributor`~~ — **confirmado por Antonio el 2026-12-06.**
- ~~¿Agregar `opencode/hy4-flash-free` a `SAFE_FREE_TWINS`?~~ — **Antonio decidió que no** (2026-12-06):
  el rescate automático sigue cubriendo solo a `deepseek-v4.1-flash`.
- **`kimi-k3.1-pro` como unidad difícil descansa en 3 jobs y el índice.** El 2026-11-05 venció a los
  8 min en una revisión semántica larga. Contrástalo con la próxima unidad difícil real.
- **El endpoint de uso de Go** (`rolling`, `weekly`, `monthly` con `percent`) daría la cifra
  autoritativa de la bolsa, pero pide la API key de Go. Integrarlo resolvería el "sin verificar
  contra la consola" de `go-budget`.
- **La promoción de `glm-5.3`**: el endpoint dice 200 sin fecha. Si baja, `go-budget` lo verá solo.
- **Al cambiar de mes**, releer el acuerdo ZDR de DeepSeek (hoy vale hasta el 2026-12-31).
