#!/usr/bin/env bash
# go-budget.sh — pruebas LOCALES de bin/go-budget: sin red, sin opencode real, sin cuota.
#
# Arma una base de opencode FALSA y un catálogo del endpoint FALSO y comprueba que:
#   1. con el esquema de opencode 2.x (`session_message`, cost=0 en opencode-go) el costo se
#      CALCULA con tokens × precio del catálogo, y la bolsa pondera con el límite del modelo;
#   2. un `cost` anotado (>0) se respeta tal cual;
#   3. los `-free` no cuentan ni se marcan "sin precio"; un modelo sin precio sí se marca;
#   4. el tramo por contexto (overrides) y el multiplicador peak del catálogo se aplican;
#   5. con el esquema de opencode 1.x (solo la tabla `message`) sigue leyendo el `cost` anotado;
#   6. exit 3 si la base no existe.
# COSTO: cero. Uso:  ./go-budget.sh
set -uo pipefail
D="$(cd "$(dirname "$0")/.." && pwd)"; GB="$D/bin/go-budget"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/go-budget-test.XXXXXX")" || { echo "FAIL: sin temporal"; exit 1; }
trap 'rm -rf "$WORK"' EXIT
fail=0; ok() { printf '   ✔ %s\n' "$1"; }; bad() { printf '   ✘ %s\n' "$1"; fail=$((fail + 1)); }
command -v python3 >/dev/null && command -v jq >/dev/null || { echo "SKIP: faltan python3 o jq"; exit 0; }

# opencode falso: go-budget solo exige que exista (la base se le pasa con GO_BUDGET_DB)
mkdir -p "$WORK/bin" "$WORK/cache/cheap-fanout"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/opencode"; chmod +x "$WORK/bin/opencode"

# Catálogo falso, fresco (<24h) en la caché: go-budget no toca la red.
#   m-plano:  10 USD/M de entrada, límite 100       m-tramo: 1 USD/M, 3 USD/M arriba de 1000 tokens
#   m-peak:   1 USD/M ×2 TODOS los días, todo el día     m-caro: límite 10 (para el cost anotado)
python3 -I - "$WORK/cache/cheap-fanout/go-models.json" <<'PY'
import json, sys
def m(i, price, lim, **kw):
    c = {"text": {"input": {"price": price, "cache": {"read": price / 10}}, "output": {"price": price * 4}}}
    c.update(kw.get("extra", {}))
    if "tramo" in kw: c["text"]["input"]["overrides"] = [{"when": {"context": {"gt": 1000}}, "price": kw["tramo"]}]
    return {"id": i, "type": "chat", "cost": c, "go": {"monthly_usage": {"go": lim, "go-plus": lim * 4, "go-teams": lim + 5}}}
dias = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
peak = {"multipliers": [{"when": {"utc_days": {"in": dias}, "any": [{"all": [{"utc_hours": {"gte": "00:00"}}]}]}, "factor": 2}]}
data = [m("m-plano", 10, 100), m("m-tramo", 1, 100, tramo=3), m("m-peak", 1, 100, extra=peak), m("m-caro", 1, 10)]
json.dump({"data": data}, open(sys.argv[1], "w"))
PY

mkdb() { # $1 = ruta, $2 = esquema (2|1), resto = filas "modelo|input|output|cost|minutos_atrás"
  python3 -I - "$@" <<'PY'
import json, sqlite3, sys, time
path, ver, rows = sys.argv[1], sys.argv[2], sys.argv[3:]
con = sqlite3.connect(path)
if ver == "2":
    con.execute("create table session_message (id text, session_id text, type text, seq int, time_created int, time_updated int, data text)")
con.execute("create table message (id text, session_id text, time_created int, time_updated int, data text)")
now = int(time.time() * 1000)
for k, r in enumerate(rows):
    mid, tin, tout, cost, ago = r.split("|")
    ts = now - int(ago) * 60000
    tok = {"input": int(tin), "output": int(tout), "reasoning": 0, "cache": {"read": 0, "write": 0}}
    prov = "opencode-go"
    if ver == "2":
        d = {"time": {"created": ts}, "model": {"id": mid, "providerID": prov}, "cost": float(cost), "tokens": tok}
        con.execute("insert into session_message values (?,?,?,?,?,?,?)", (str(k), "s", "assistant", k, ts, ts, json.dumps(d)))
    else:
        d = {"time": {"created": ts}, "modelID": mid, "providerID": prov, "cost": float(cost), "tokens": tok}
        con.execute("insert into message values (?,?,?,?,?)", (str(k), "s", ts, ts, json.dumps(d)))
con.commit()
PY
}
gb() { PATH="$WORK/bin:$PATH" XDG_CACHE_HOME="$WORK/cache" GO_BUDGET_DB="$1" "$GB" "${@:2}"; }

echo "== 1-4. esquema de opencode 2.x =="
# m-plano: 1M de entrada a 10 USD/M = 10 USD hace 1 min → 10% del mes, 20% semana, 50% de 5h
# m-caro: cost anotado 0.5 con límite 10 → 5% del mes
# m-tramo: 2000 tokens de entrada (contexto > 1000) → 3 USD/M = 0.006 USD
# m-peak: 1M a 1 USD/M ×2 = 2 USD
mkdb "$WORK/v2.db" 2 "m-plano|1000000|0|0|1" "m-caro|0|0|0.5|1" "m-tramo|2000|0|0|1" \
     "m-peak|1000000|0|0|1" "hy4-flash-free|5000|100|0|1" "m-fantasma|1000|0|0|1"
out="$(gb "$WORK/v2.db" --tsv)"; rc=$?
val() { printf '%s\n' "$out" | awk -F'\t' -v k="$1" -v c="$2" '$1==k{print $c; exit}'; }
[ "$(val model:m-plano 2)" = "10.000000" ] && [ "$(val model:m-plano 4)" = 10 ] \
  && ok "cost=0 de 2.x → calculado: 1M tokens × 10 USD/M = 10 USD, 10% del mes" \
  || bad "m-plano: [$(printf '%s\n' "$out" | grep m-plano)]"
[ "$(val model:m-plano 5)" = 20 ] && [ "$(val model:m-plano 6)" = 50 ] \
  && ok "la misma bolsa pesa 20% en la semana y 50% en la ventana de 5h" \
  || bad "ventanas de m-plano: [$(printf '%s\n' "$out" | grep m-plano)]"
[ "$(val model:m-caro 2)" = "0.500000" ] && [ "$(val model:m-caro 4)" = 5 ] \
  && ok "cost anotado (>0) se respeta: 0.5 USD con límite 10 = 5%" \
  || bad "m-caro: [$(printf '%s\n' "$out" | grep m-caro)]"
[ "$(val model:m-tramo 2)" = "0.006000" ] && ok "tramo por contexto: 2000 tokens a 3 USD/M" \
  || bad "m-tramo: [$(printf '%s\n' "$out" | grep m-tramo)]"
[ "$(val model:m-peak 2)" = "2.000000" ] && ok "multiplicador peak ×2 del catálogo" \
  || bad "m-peak: [$(printf '%s\n' "$out" | grep m-peak)]"
table="$(gb "$WORK/v2.db")"
if printf '%s' "$table" | grep -q 'Sin precio conocido.*m-fantasma' && ! printf '%s' "$table" | grep -q 'Sin precio.*hy4-flash-free'; then
  ok "modelo sin precio → avisado; el -free no se marca"
else bad "aviso sin precio: [$(printf '%s' "$table" | grep -i 'sin precio')]"; fi
[ "$rc" = 1 ] && [ "$(val 30d 4)" = 17 ] && [ "$(val 5h 4)" = 85 ] \
  && ok "bolsa = 10 + 5 + 0.006 + 2 ≈ 17% del mes y 85% de la ventana de 5h → exit 1 (apretado)" \
  || bad "bolsa del mes: rc=$rc [$(printf '%s\n' "$out" | head -3 | tr '\n' ' ')]"

echo "== 5. esquema de opencode 1.x =="
mkdb "$WORK/v1.db" 1 "m-plano|1000000|0|2.5|1"
out="$(gb "$WORK/v1.db" --tsv)"
[ "$(val model:m-plano 2)" = "2.500000" ] && ok "1.x: lee la tabla message y su cost anotado" \
  || bad "1.x: [$(printf '%s\n' "$out" | grep m-plano)]"

echo "== 6. sin base =="
gb "$WORK/no-existe.db" --quiet; rc=$?
[ "$rc" = 3 ] && ok "base inexistente → exit 3" || bad "base inexistente → exit $rc"

echo
if [ "$fail" = 0 ]; then echo "PASS: go-budget"; exit 0; fi
echo "FAIL: $fail comprobación(es) fallaron"; exit 1
