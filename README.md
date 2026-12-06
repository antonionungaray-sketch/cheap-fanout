# cheap-fanout

Dos skills de [Claude Code](https://claude.com/claude-code) para **orquestación barata**: un modelo
frontier planea y revisa, y el trabajo ancho lo absorben decenas de agentes baratos en paralelo.

La idea de fondo: en trabajo *ancho y superficial* — leer 20 páginas, aplicar el mismo cambio en 30
archivos, barrer un repo buscando un patrón — no hay razonamiento frontier por unidad. Mandar eso a
subagentes caros quema la ventana del plan en minutos. Aquí el frontier hace lo único que un modelo
barato no hace bien (**planear, rutear, revisar y sintetizar**) y el ancho cuesta centavos.

| Skill | Qué hace |
|---|---|
| **`cheap-fanout`** | El fan-out: descompone, rutea por modelo, dispara N agentes en paralelo, pre-revisa el lote y sintetiza |
| **`cheap-fanout-ultimate`** | Consejo multi-frontier: dos modelos frontier de labs distintos opinan **a ciegas** sobre el mismo problema y el orquestador arbitra con tabla de divergencias |

## Qué hay aquí

```
.claude-plugin/
  marketplace.json    manifiesto del marketplace (lo que lee `plugin marketplace add`)
  plugin.json         manifiesto del plugin; los skills se autodescubren desde skills/
skills/
  cheap-fanout/
    SKILL.md            metodología: roles, ruteo por caso, cuota, reglas de oro
    reference/          material bajo demanda: catálogo y mediciones, anti-bots, Codex, Kimi, troubleshooting
    PORTABLE-SPEC.md    spec autocontenida para llevarlo a otra máquina (helper embebido)
    bin/cheap-fanout    el dispatcher: lee un jobs.tsv y corre N agentes en paralelo
    bin/go-budget       medidor de consumo del plan OpenCode Go
    bin/agy-budget      medidor de la cuota de Google Antigravity (agy)
  google-fanout/
    SKILL.md            la puerta agy (Google Antigravity): reglas, ruteo, cuota, privacidad
    reference/agy.md    el CLI agy en headless: envelope, estados, firmas, fuentes
  cheap-fanout-ultimate/
    SKILL.md                   el consejo: asientos, arbitraje, kill criteria
    council-log.template.md    plantilla; la bitácora real vive en ~/.claude/cheap-fanout/
install.sh              enlaza los skills en ~/.claude/skills/
```

## Instalación

### Opción A — como plugin de Claude Code (recomendada)

El repo es un marketplace: los dos skills se instalan juntos y se actualizan con `claude plugin update`.

```bash
claude plugin marketplace add antonionungaray-sketch/cheap-fanout
claude plugin install cheap-fanout@cheap-fanout-marketplace
```

No hace falta autenticarse contra GitHub: el repo es público y el clon es anónimo.

### Opción B — clonar y enlazar a mano

```bash
git clone https://github.com/antonionungaray-sketch/cheap-fanout ~/Proyectos_local/cheap-fanout
cd ~/Proyectos_local/cheap-fanout
./install.sh --check     # diagnostica dependencias y credenciales de los proveedores
./install.sh             # crea los symlinks en ~/.claude/skills/
```

`install.sh` no pisa nada sin avisar: si ya existe algo en el destino, lo reporta y sigue. Útil si
quieres editar los skills en su repo y verlos en vivo, sin pasar por el ciclo de plugin.

## Requisitos

| | Para qué | Obligatorio |
|---|---|---|
| [OpenCode CLI](https://opencode.ai) ≥ 1.18 + plan **Go** (verificado con 2.4.5) | los agentes baratos | sí |
| `bash` + `timeout` (coreutils) | el dispatcher y sus plazos | sí |
| `python3`, `jq` y `curl` | `go-budget` (lee la base de opencode y los límites del endpoint de Go) | para medir la cuota |
| [Codex CLI](https://github.com/openai/codex) + login ChatGPT | jobs `codex`: un segundo presupuesto | no |
| [Antigravity CLI](https://antigravity.google/docs/cli/reference) (`agy`) + Google AI Pro/Ultra | jobs `agy:<id>`: un tercer presupuesto, con búsqueda web. Requiere apagar *Enable Telemetry* en `agy` → `/config` y dejar constancia en `~/.config/cheap-fanout/agy-telemetry-off` | no |
| Suscripción **Kimi For Coding** | **pausada en la máquina del autor desde 2026-11-05**: ya no se usa; K3 va por Go (`kimi-k3`) | no |

Las credenciales de opencode viven en `~/.local/share/opencode/auth.json`, una entrada por
proveedor (`opencode-go`, `kimi-code-plan-cn`, …; el de Kimi se llamaba `kimi-for-coding` hasta opencode
1.18.31). `./install.sh --check` te dice cuáles están activas y avisa si tu credencial de Kimi
sigue bajo el nombre viejo.

## Cómo funciona el dispatcher

Un `jobs.tsv` separado por TABs, un job por línea:

```
<modelo>	<archivo_de_prompt>	<archivo_de_salida>	[plazo]
```

```
deepseek-v4.1-flash	p01.md	o01.out	2m
claude-haiku-5-5	p02.md	o02.out	5m
codex:gpt-6.2-sol	p03.md	o03.out	4m
```

```bash
bin/cheap-fanout --parallel 6 jobs.tsv
```

El campo del modelo elige la **puerta**, y cada puerta es un presupuesto independiente:

| Forma | Corre por | Presupuesto |
|---|---|---|
| `deepseek-v4.1-flash` | `opencode run -m opencode-go/<id>` | plan Go |
| `hy4-flash-free` · `opencode/<id>-free` | `opencode run` | gratis (~5 solicitudes al día por modelo) |
| `<provider>/<id>` | `opencode run -m <ruta>` tal cual | el de ese proveedor |
| `codex` / `codex:<m>` | `codex exec` | suscripción ChatGPT |

Cada job deja `salida.out`, más `.status` (exit code), `.gate` (qué modelo lo sirvió de verdad) y
`.log` en los jobs codex.

## Las tres cosas que el dispatcher garantiza

**Termina siempre.** Cada job corre bajo `timeout` (15m por default, o el plazo de la 4ª columna).
Al vencer manda SIGTERM y, 15s después, SIGKILL; el `.status` queda en 124 y el resumen lo reporta.
Sin esto, un agente colgado bloquea el `wait` final para siempre.

**La cuota es una bolsa compartida y el dispatcher no decide por ti.** Desde la doc del 2026-11-20
el plan Go tiene **una sola bolsa** para todos los modelos de pago: cada dólar gastado en un modelo
consume 1/límite de la bolsa mensual (límites de 100, 60, 30, 20 o 15 USD según el modelo), con
ventanas de 5 horas (20%), semana (50%) y mes (100%). Agotarla bloquea a todos los modelos de pago:
cambiar de modelo ya no consigue presupuesto. Al detectar el error de cuota, el dispatcher **no**
cambia de modelo —es una decisión de calidad y es del orquestador—, con una sola excepción que no
cambia la calidad: si el job era de `deepseek-v4.1-flash`, lo relanza una vez en su gemelo gratuito
`opencode/deepseek-v4.1-flash-free` (mismo modelo, sin entrenamiento según la doc de Zen del
2026-11-20) y lo marca con `<salida>.rescued`. Cualquier otro modelo, o un gemelo que también falle,
queda en `.status=77`. El rescate se limita a una lista corta (`SAFE_FREE_TWINS`) porque la doc de Zen
avisa que otros gemelos "may use collected data to improve the model", el mismo motivo por el que
`muse-spark` está vetado; `--on-quota off` lo apaga y `CHEAP_FANOUT_ALLOW_TRAINING_TWINS=1` lo
extiende a cualquier gemelo, solo con material público.

**La carrera de arranque de SQLite no te alcanza.** Varios `opencode` arrancando a la vez contra
una base **fría** se pelean por crearla y migrarla: el perdedor muere con `database is locked` (o
con `Failed query: CREATE TABLE …`) y exit 1, antes incluso de que exista el logger —por eso
`--print-logs --log-level DEBUG` no muestra nada de este fallo. La causa es de opencode: instala
`PRAGMA busy_timeout` *después* de convertir la base a WAL, y su corredor de migraciones hace
check-then-act. Medido aquí: **15/30 arranques en frío simultáneos mueren; 0/30 con la base ya
caliente**. El dispatcher precalienta la base en pre-vuelo (una llamada en serie, ~1s, cero tokens,
con `flock` global para que dos lotes simultáneos tampoco se peleen) y, si aun así un job choca, lo
reintenta con backoff exponencial + jitter — gratis, porque el choque ocurre antes de llamar al
modelo. Si agota los reintentos deja `.status=75`. Detalle completo en
[`Bugs/sqlite-arranque-en-frio.md`](Bugs/sqlite-arranque-en-frio.md); regresión en
`skills/cheap-fanout/test/`.

**Saturación del proveedor.** Si un job termina con `Upstream request failed: [overloaded]` o
`[prefill_cap_refused]` (DeepSeek, 2026-11-05), el dispatcher lo relanza dos veces con espera
(10s, 20s + jitter) y, si persiste, deja `.status=76` para que lo mandes a otro modelo. Los
timeouts no se reintentan.

`bin/go-budget` te dice antes de lanzar cuánto llevas usado de la bolsa en sus tres ventanas y qué
modelo se la está comiendo, leyendo la base local de opencode y los límites vigentes del endpoint
de Go. Con opencode 2.x, que ya no trae `opencode db` y anota costo cero en los mensajes de Go, lee
la base con python3 y calcula cada mensaje con tokens × precio del endpoint:

```
Bolsa compartida del plan Go (límites: endpoint de Go)
ventana                         usado        USD
5h (20% del mes)                  22%    $1.0208 ██
semana (desde lun 00 UTC)          9%    $1.0208
mes (30d corridos)                16%    $5.0364 █

modelo                          gasto mes límite     mes  semana      5h
minimax-m3.1-flash                $1.1675     $20    5.8%    0.0%    0.0%
qwen4-max                         $0.3694     $15    2.5%    2.0%    4.9%
deepseek-v4.1-flash               $2.0848    $100    2.1%    0.1%    0.1%
```

Esa tabla es la que decide qué hacer ante un `.status=77`: si la bolsa se agotó, el job va a
`codex` o `agy` (los gratuitos se cortan a las ~5 solicitudes por modelo al día) (`GO_PLUS=1` y `GO_TEAMS=1` comparan contra los otros planes;
`GO_PERIOD_DAY=<día>` ajusta el mes a tu fecha de renovación).

## El invariante

Ningún output barato aterriza sin revisión. Los agentes baratos y el subteniente (un modelo rápido de Go; otro de familia distinta como segundo revisor) producen
**materia prima**, no la respuesta: el orquestador hace spot-check contra fuente primaria, escribe
la síntesis final y, en código, lee el diff y corre los tests. El skill documenta las lecciones
caras que sostienen esa regla — entre ellas que la `confidence` auto-reportada de un agente no es
señal, y que el conocimiento de entrenamiento del propio orquestador caduca.

## Estado

Uso personal, verificado sobre Linux con OpenCode **2.4.5** (2026-12-06; antes con 1.19.5) y
codex-cli 0.167.0. opencode 2.x quitó `opencode db` y `--dir`: el helper y `go-budget` anteriores al
2026-12-06 fallan con él. Los precios, límites e índices citados en los SKILL.md se releyeron en la
fuente el **2026-12-06** y **caducan** —cambiaron casi por completo entre el 2026-10-01 y esa fecha, y
antes entre el 2026-08-28 y el 2026-10-01—: la fuente de verdad es `opencode.ai/docs/go`. Ojo con no confundirla con `opencode.ai/docs/zen`, que cotiza los
mismos modelos a otro precio porque es pago-por-uso.

Qué cambió y con qué evidencia: [`CHANGELOG.md`](CHANGELOG.md) y
[`Bugs/hallazgos-2026-10-01.md`](Bugs/hallazgos-2026-10-01.md). La puerta agy (1.7.0) se midió con agy 1.5.18:
[`Bugs/hallazgos-2026-11-26.md`](Bugs/hallazgos-2026-11-26.md). La relectura del catálogo y la adaptación a opencode 2.x (1.8.0):
[`Bugs/hallazgos-2026-12-06.md`](Bugs/hallazgos-2026-12-06.md).
