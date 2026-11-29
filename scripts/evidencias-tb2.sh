#!/usr/bin/env bash
# Evidencias del informe TB2 (#70): ejecuta cada paso de la guía
# docs/guias/jose-70.md y guarda en docs/informe/tb2/evidencias/<paso>.txt lo
# que el informe muestra, con una cabecera (fecha, máquina, commit) y, solo si
# el paso salió bien, la última línea «# resultado: OK». Cuando la salida
# completa es larga (logs de Docker), va aparte en <paso>.log y el .txt trae
# las líneas que importan. cmd/word incrusta los .txt en el informe y
# scripts/paso70.sh los usa para no dejar avanzar al paso siguiente.
#
# Las evidencias NUNCA se editan a mano: si un paso falla, se corrige la causa
# y se vuelve a correr el mismo paso.
#
# Uso (desde la raíz del repo, en WSL o Git Bash, con Docker Desktop):
#   bash scripts/evidencias-tb2.sh <paso>
# Pasos, en orden: entorno parte-a cluster caida servicio entrenamiento
#                  benchapi bd evaluacion spin pruebas seguridad e2e contratos informe; y apagar
#
# Variables: PUERTO_API (8080), PUERTO_WEB (8081), NODOS (3), QUITAR (texto de
# la carátula que cmd/word borra, p. ej. el nombre de un exintegrante).
set -euo pipefail
cd "$(dirname "$0")/.."
# Sin colores de terminal: vitest y Playwright los imprimen aunque la salida
# vaya a un archivo, y un ESC (U+001B) hace que cmd/word rechace el Word (#70).
export NO_COLOR=1

EVID=docs/informe/tb2/evidencias
mkdir -p "$EVID" reports data
PUERTO_API=${PUERTO_API:-8080}
PUERTO_WEB=${PUERTO_WEB:-8081}
export NODOS=${NODOS:-3}
URL=http://localhost:$PUERTO_API
BASE=(docker compose --ansi never -f deploy/docker-compose.yml)
SERV=(docker compose --ansi never -f deploy/docker-compose.yml -f deploy/docker-compose.api.yml)
# En Linux/WSL los contenedores escriben en data/ y reports/ con el usuario propio.
if [[ "$(uname -s)" == Linux ]]; then export USUARIO="${USUARIO:-$(id -u):$(id -g)}"; fi

falla() { echo "ERROR: $*" >&2; exit 1; }

# cabecera <paso> <descripción>
cabecera() {
  echo "# evidencia: $1 — $2"
  echo "# fecha: $(date '+%Y-%m-%d %H:%M:%S %z')"
  echo "# máquina: $(hostname) ($(uname -sm))"
  echo "# commit: $(git rev-parse --short HEAD) ($(git rev-parse --abbrev-ref HEAD))"
  echo
}

# registrar <paso> <descripción> <función>: corre la función, guarda todo en
# evidencias/<paso>.txt y agrega «# resultado: OK» solo si terminó bien.
registrar() {
  local paso=$1 desc=$2 fn=$3 archivo="$EVID/$1.txt" tmp
  # La evidencia anterior de este paso se borra antes de correrlo: si había
  # fallado, los tests del paso «pruebas» la leerían y el reintento fallaría
  # siempre (TestEvidenciasSoloDelScript, TestInformesSinAvisos).
  rm -f "$archivo"
  tmp=$(mktemp)
  cabecera "$paso" "$desc" >"$tmp"
  echo "== $desc"
  # Fuera de un «if»: así set -e sí detiene la función en la primera orden que
  # falle (dentro de la condición de un if, bash lo desactiva).
  set +e
  ( set -eo pipefail; "$fn" ) 2>&1 | tee -a "$tmp"
  local estado=${PIPESTATUS[0]}
  set -e
  if [[ $estado -eq 0 ]]; then
    echo "# resultado: OK" >>"$tmp"
    mv "$tmp" "$archivo"
    echo "== OK → $archivo"
  else
    echo "# resultado: FALLÓ" >>"$tmp"
    mv "$tmp" "$archivo"
    falla "el paso «$paso» falló; revisa $archivo, corrige la causa y vuelve a correrlo"
  fi
}

# Variables de deploy/.env sin ejecutarlo (puede tener caracteres de shell).
env_de() { sed -n "s/^$1=//p" deploy/.env | tail -1 | tr -d '\r'; }

login() {
  curl -sS -X POST -H 'Content-Type: application/json' \
    -d "{\"correo\":\"$1\",\"clave\":\"$2\"}" "$URL/api/v1/auth/login" |
    sed -n 's/.*"token":"\([^"]*\)".*/\1/p'
}

# --- Pasos ---------------------------------------------------------------------

p_entorno() {
  echo "-- herramientas"
  go version
  echo "node $(node -v)"
  docker version --format 'docker cliente {{.Client.Version}}, servidor {{.Server.Version}} ({{.Server.Os}}/{{.Server.Arch}})'
  docker compose version
  echo "-- CPU"
  if command -v lscpu >/dev/null; then lscpu | grep -E 'Model name|^CPU\(s\)'; else echo "$PROCESSOR_IDENTIFIER, $NUMBER_OF_PROCESSORS hilos"; fi
  echo "-- dataset (sha256 contra data/MANIFEST.sha256)"
  sha256sum -c data/MANIFEST.sha256
  echo "-- rama y último commit"
  git log -1 --format='%h %s (%an)'
}

p_parte_a() {
  echo "-- construcción de la imagen cc65-tf-datos (salida en parte-a.log)"
  "${BASE[@]}" --profile datos build loader >"$EVID/parte-a.log" 2>&1
  echo "-- docker compose --profile datos up entrenar (loader → gold → entrenar)"
  "${BASE[@]}" --profile datos up --no-build entrenar >>"$EVID/parte-a.log" 2>&1 || true
  local fallos=0 c
  for s in loader gold entrenar; do
    c=$("${BASE[@]}" --profile datos ps -a --format '{{.ExitCode}}' "$s" | tail -1)
    echo
    echo "-- $s (código de salida: $c; últimas líneas de su log)"
    "${BASE[@]}" --profile datos logs --no-color --no-log-prefix --tail 12 "$s"
    [[ "$c" == 0 ]] || fallos=1
  done
  echo
  echo "-- archivos generados"
  ls -l data/silver/dengue.csv data/gold/train.bin data/gold/test.bin data/gold/modelo.json data/gold/shard_*.bin
  return $fallos
}

p_cluster() {
  "${BASE[@]}" down --remove-orphans >/dev/null 2>&1 || true
  "${BASE[@]}" build coordinator >"$EVID/cluster.log" 2>&1
  echo "-- NODOS=$NODOS VERIFICAR=true docker compose up --exit-code-from coordinator (log completo en cluster.log)"
  VERIFICAR=true "${BASE[@]}" up --no-build --exit-code-from coordinator >>"$EVID/cluster.log" 2>&1
  echo "-- log del coordinador"
  "${BASE[@]}" logs --no-color --no-log-prefix coordinator |
    grep -E "escuchando|shards|registr|época|epoca|entrenamiento distribuido|verificado|escrito" | head -60
  "${BASE[@]}" logs --no-color coordinator | grep -q "verificado: pesos e historia idénticos" ||
    { echo "no aparece «verificado» en el log del coordinador"; return 1; }
  "${BASE[@]}" down --remove-orphans >/dev/null 2>&1
}

p_caida() {
  echo "-- bash scripts/prueba-caida.sh (log completo en caida.log)"
  bash scripts/prueba-caida.sh >"$EVID/caida.log" 2>&1 || { tail -n 40 "$EVID/caida.log"; return 1; }
  tail -n 30 "$EVID/caida.log"
}

p_servicio() {
  [[ -f deploy/.env ]] || { echo "falta deploy/.env (cp deploy/.env.example deploy/.env y completarlo)"; return 1; }
  [[ -n "$(env_de JWT_SECRETO)" ]] || { echo "deploy/.env sin JWT_SECRETO"; return 1; }
  "${SERV[@]}" down --remove-orphans >/dev/null 2>&1 || true
  API=:8080 "${SERV[@]}" build >"$EVID/servicio.log" 2>&1
  API=:8080 DEMO=true PUERTO_API=$PUERTO_API PUERTO_WEB=$PUERTO_WEB "${SERV[@]}" up --no-build -d >>"$EVID/servicio.log" 2>&1
  echo "-- esperando a que los $NODOS nodos se registren"
  for _ in $(seq 1 180); do
    "${SERV[@]}" logs --no-color coordinator 2>/dev/null | grep -q "la API acepta entrenamientos" && break
    sleep 1
  done
  "${SERV[@]}" logs --no-color coordinator | grep -q "la API acepta entrenamientos" ||
    { echo "los nodos no se registraron en 3 minutos"; "${SERV[@]}" logs --no-color coordinator; return 1; }
  # cmd/informe lee este bloque para la columna de tamaños de #tab:imagenes.
  echo "-- imágenes del despliegue (docker image ls)"
  docker image ls --filter 'reference=cc65-tf*' --filter 'reference=mongo:7.0.14' --filter 'reference=redis:7.4.1' \
    --format 'table {{.Repository}}\t{{.Tag}}\t{{.Size}}'
  echo "-- docker compose ps"
  "${SERV[@]}" ps --format 'table {{.Service}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'
  echo "-- log de arranque del coordinador"
  "${SERV[@]}" logs --no-color --no-log-prefix coordinator | head -40
  echo "-- GET /healthz"
  curl -sS -i "$URL/healthz" | tr -d '\r'
}

p_entrenamiento() {
  local admin resp ubic e version
  admin=$(login "$(env_de VIGIA_ADMIN_CORREO)" "$(env_de VIGIA_ADMIN_CLAVE)")
  [[ -n "$admin" ]] || { echo "no se pudo iniciar sesión como admin (¿servicio arriba? ¿deploy/.env?)"; return 1; }
  echo "login admin: token recibido (no se muestra)"
  local auth=(-H "Authorization: Bearer $admin")
  echo "-- POST /api/v1/entrenamientos (mismos parámetros que el modelo inicial)"
  resp=$(curl -sS -i -X POST "${auth[@]}" -H 'Content-Type: application/json' \
    -d '{"epocas":600,"tasa":2,"lambda":0.0001}' "$URL/api/v1/entrenamientos" | tr -d '\r')
  echo "$resp"
  ubic=$(printf '%s\n' "$resp" | awk -F': ' 'tolower($1)=="location"{print $2}')
  [[ -n "$ubic" ]] || { echo "la API no devolvió Location"; return 1; }
  for _ in $(seq 1 900); do
    e=$(curl -sS "${auth[@]}" "$URL$ubic")
    grep -q '"estado":"en_curso"' <<<"$e" || break
    sleep 2
  done
  echo "-- GET $ubic (sin la historia de la pérdida)"
  sed 's/"historia":\[[^]]*\]/"historia":[…]/' <<<"$e"
  echo
  grep -q '"estado":"terminado"' <<<"$e" || { echo "el entrenamiento no terminó bien"; return 1; }
  version=$(curl -sS "$URL/healthz" | sed -n 's/.*"version_modelo":"\([^"]*\)".*/\1/p')
  echo "version_modelo publicada: $version"
}

p_benchapi() {
  BENCH_CORREO=$(env_de VIGIA_ANALISTA_CORREO) BENCH_CLAVE=$(env_de VIGIA_ANALISTA_CLAVE) \
    go run ./cmd/benchapi -url "$URL" -maquina deez -exigir-p95 100ms -salida reports/bench_api_deez_jwt.json
}

p_bd() {
  bash scripts/evidencia-bd.sh
}

p_evaluacion() {
  go run ./cmd/evaluacion -api reports/bench_api_deez_jwt.json
  local api arch
  api=$(curl -sS "$URL/healthz" | sed -n 's/.*"version_modelo":"\([^"]*\)".*/\1/p')
  arch=$(sed -n 's/.*"version_modelo": *"\([^"]*\)".*/\1/p' reports/evaluacion.json | head -1)
  echo "versión del modelo en la API: $api"
  echo "versión evaluada (reports/evaluacion.json): $arch"
  [[ -n "$api" && "$api" == "$arch" ]] || { echo "la evaluación no es del modelo que sirve la API"; return 1; }
}

p_spin() {
  bash spin/verificar.sh
}

# Pruebas que sustentan las tablas del informe (observación PC4-2): limpieza
# determinista, secuencial = distribuido bit a bit, caída y reasignación,
# corte de un nodo por la API en modo demo, y caché fría sin repeticiones y
# caliente desde Redis. Se corren con -v para que la evidencia muestre cada una.
PRUEBAS_CLAVE=(
  TestMapearEnOrdenEsDeterministaYSinCarreras TestLimpiezaConcurrenteIgualALaSecuencial
  TestEquivalencia TestShardsReproducenElGradienteGlobal
  TestEquivalenciaClusterSecuencialBitABit TestCortarNodoEnLaEpocaKReasignaYEsIgualAlSecuencial
  TestCaidaEscalonadaPorEOFYPlazoNoDescartaAlNodoSano TestServicioDemoCortarNodoPorLaAPI
  TestDemoCortarNodoYRitmo TestMedirSeparaCacheFriaYCaliente TestGeneradorNoRepiteConsultas
)
PAQUETES_CLAVE=(./internal/ingest ./internal/ml ./internal/gold ./internal/cluster ./internal/api ./cmd/coordinator ./cmd/benchapi)

p_pruebas() {
  # Los reportes de los pasos 3 a 11 cambian las cifras del informe; sin esto,
  # TestInformeTB2AlDia falla hasta el paso 17.
  echo "-- go run ./cmd/informe (cifras del informe al día con los reportes de los pasos anteriores)"
  go run ./cmd/informe 2>&1 | { grep -vE ' escrito | regiones regeneradas ' || true; }
  echo "-- go test -race ./... (requiere gcc: en WSL)"
  go test -race -count=1 ./... 2>&1 | grep -v 'no test files'
  echo "-- pruebas que sustentan las tablas del informe (go test -race -v)"
  local salida n
  salida=$(go test -race -v -count=1 -run "^($(IFS='|'; echo "${PRUEBAS_CLAVE[*]}"))\$" "${PAQUETES_CLAVE[@]}" 2>&1) ||
    { printf '%s\n' "$salida" | tail -40; return 1; }
  printf '%s\n' "$salida" | grep -E '^(=== RUN   Test[^/]*$|--- (PASS|FAIL): |ok  |FAIL)'
  n=$(printf '%s\n' "$salida" | grep -cE '^--- PASS: Test')
  [[ $n -eq ${#PRUEBAS_CLAVE[@]} ]] ||
    { echo "se esperaban ${#PRUEBAS_CLAVE[@]} pruebas en PASS y hubo $n (¿se renombró alguna?)"; return 1; }
  echo "-- SPA: tipos y tests (Vitest)"
  ( cd web && npm ci --no-audit --no-fund >/dev/null && npx tsc -b && npx vitest run )
}

p_seguridad() {
  echo "-- go run ./cmd/seguridad (secreto y cuentas de deploy/.env; escribe reports/seguridad.json)"
  JWT_SECRETO=$(env_de JWT_SECRETO) \
    VIGIA_ADMIN_CORREO=$(env_de VIGIA_ADMIN_CORREO) VIGIA_ADMIN_CLAVE=$(env_de VIGIA_ADMIN_CLAVE) \
    VIGIA_ANALISTA_CORREO=$(env_de VIGIA_ANALISTA_CORREO) VIGIA_ANALISTA_CLAVE=$(env_de VIGIA_ANALISTA_CLAVE) \
    go run ./cmd/seguridad -url "$URL" -origen "http://localhost:$PUERTO_WEB" -salida reports/seguridad.json
}

p_e2e() {
  echo "-- Playwright contra la SPA en http://localhost:$PUERTO_WEB (capturas en docs/informe/tb2/capturas/)"
  (
    cd web
    npm ci --no-audit --no-fund >/dev/null
    [[ -n "${CHROME:-}" ]] || npx playwright install chromium >/dev/null
    VIGIA_URL="http://localhost:$PUERTO_WEB" VIGIA_API="$URL" E2E_EXIGIR_VERSION=1 \
      VIGIA_ADMIN_CORREO=$(cd .. && env_de VIGIA_ADMIN_CORREO) VIGIA_ADMIN_CLAVE=$(cd .. && env_de VIGIA_ADMIN_CLAVE) \
      VIGIA_ANALISTA_CORREO=$(cd .. && env_de VIGIA_ANALISTA_CORREO) VIGIA_ANALISTA_CLAVE=$(cd .. && env_de VIGIA_ANALISTA_CLAVE) \
      npx playwright test --reporter=list
  )
  echo "-- capturas"
  ls -l docs/informe/tb2/capturas/e2e-*.png
}

p_informe() {
  # La evidencia de gestión (sección 19) se toma aquí, justo antes de armar el
  # Word, para que refleje la historia completa del repositorio.
  registrar gestion "Ramas, etiquetas, Pull Requests y commits por autor" p_gestion
  echo "-- go run ./cmd/informe (cifras, figuras y fragmentos desde reports/)"
  # La salida se guarda primero: así cuenta el código de go run, y no el de
  # grep, que da 1 cuando no queda ninguna región por regenerar (paso repetido).
  local salida
  salida=$(go run ./cmd/informe 2>&1)
  grep -v "^.* escrito " <<<"$salida" || true
  echo "-- el informe coincide con el repositorio y no tiene referencias rotas"
  go test -count=1 ./cmd/informe ./cmd/word
  echo "-- go run ./cmd/word -final (falla si falta una captura o una evidencia)"
  if [[ -n "${QUITAR:-}" ]]; then go run ./cmd/word -final -quitar "$QUITAR"; else go run ./cmd/word -final; fi
  ls -l entregables/1ACC0065_TB2_*.docx
}

# muestra <esperado> <método> <ruta> <quién: analista|admin|-> [cuerpo] [máx. caracteres
# del cuerpo de la respuesta]: imprime la petición y la respuesta (estado,
# cabeceras útiles y cuerpo, recortado si es largo), sin tokens ni claves, y
# falla si el código no es el esperado.
muestra() {
  local esperado=$1 metodo=$2 ruta=$3 quien=$4 cuerpo=${5:-} max=${6:-700}
  local args=(-sS -i -X "$metodo") resp cab body codigo
  echo ">>> $metodo $ruta"
  case "$quien" in
    analista) args+=(-H "Authorization: Bearer $TOK_ANALISTA"); echo "Authorization: Bearer <JWT del analista>" ;;
    admin)    args+=(-H "Authorization: Bearer $TOK_ADMIN");    echo "Authorization: Bearer <JWT del admin>" ;;
  esac
  if [[ -n "$cuerpo" ]]; then
    args+=(-H 'Content-Type: application/json' -d "$cuerpo")
    echo "Content-Type: application/json"
    echo
    sed 's/"clave":"[^"]*"/"clave":"<clave omitida>"/' <<<"$cuerpo"
  fi
  resp=$(curl "${args[@]}" "$URL$ruta" | tr -d '\r')
  cab=${resp%%$'\n\n'*}
  body=${resp#*$'\n\n'}
  [[ "$body" == "$resp" ]] && body=""
  codigo=$(head -1 <<<"$cab" | awk '{print $2}')
  # El estado de la caché queda en un archivo: muestra también se usa dentro de $( ).
  grep -i '^x-cache:' <<<"$cab" | awk '{print toupper($2)}' > "${XCACHE_ARCH:-/dev/null}" || true
  echo "<<< $(head -1 <<<"$cab")"
  grep -iE '^(content-type|x-cache|location|retry-after|cache-control):' <<<"$cab" || true
  body=$(sed -E 's/"(token|ticket)":"[^"]*"/"\1":"<\1 omitido>"/g' <<<"$body")
  if ((${#body} > max)); then
    printf '\n%s… (%d caracteres en total)\n\n' "${body:0:max}" "${#body}"
  else
    printf '\n%s\n\n' "$body"
  fi
  [[ "$codigo" == "$esperado" ]] || { echo "se esperaba HTTP $esperado y llegó $codigo"; return 1; }
}

p_contratos() {
  export LC_ALL=C.UTF-8
  local ca cc
  ca=$(env_de VIGIA_ANALISTA_CORREO); cc=$(env_de VIGIA_ANALISTA_CLAVE)
  TOK_ANALISTA=$(login "$ca" "$cc")
  TOK_ADMIN=$(login "$(env_de VIGIA_ADMIN_CORREO)" "$(env_de VIGIA_ADMIN_CLAVE)")
  [[ -n "$TOK_ANALISTA" && -n "$TOK_ADMIN" ]] ||
    { echo "no se pudo iniciar sesión (¿sistema arriba? API=:8080 DEMO=true docker compose -f deploy/docker-compose.yml -f deploy/docker-compose.api.yml up -d)"; return 1; }
  echo "-- 1. Inicio de sesión del analista"
  muestra 200 POST /api/v1/auth/login - "{\"correo\":\"$ca\",\"clave\":\"$cc\"}"
  echo "-- 2. Predicción de un caso: la primera vez se calcula (MISS); repetida, sale de Redis (HIT)"
  # Semana y edad al azar en cada corrida (como el caso 5 de Postman), para que
  # la primera predicción sea nueva aunque el paso se repita sin reiniciar
  # Redis; si por azar ya estaba en la caché, se elige otra (hasta 5 veces).
  XCACHE_ARCH=$(mktemp)
  local caso intento salida xc=""
  for intento in 1 2 3 4 5; do
    caso="{\"departamento\":\"LORETO\",\"ano\":2025,\"semana\":$((RANDOM % 52 + 1)),\"edad\":$((RANDOM % 80 + 1)),\"tipo_edad\":\"A\",\"sexo\":\"F\"}"
    salida=$(muestra 200 POST /api/v1/predicciones analista "$caso" 1400)
    xc=$(cat "$XCACHE_ARCH")
    [[ "$xc" == MISS ]] && break
  done
  printf '%s\n\n' "$salida"
  [[ "$xc" == MISS ]] || { echo "la primera predicción debía calcularse (X-Cache: MISS) y llegó «$xc»"; return 1; }
  muestra 200 POST /api/v1/predicciones analista "$caso" 300
  xc=$(cat "$XCACHE_ARCH")
  [[ "$xc" == HIT ]] || { echo "la predicción repetida debía salir de Redis (X-Cache: HIT) y llegó «$xc»"; return 1; }
  rm -f "$XCACHE_ARCH"; XCACHE_ARCH=""
  echo "-- 3. Consulta inválida: falta la edad"
  muestra 400 POST /api/v1/predicciones analista '{"departamento":"LORETO","ano":2025,"semana":9,"sexo":"F"}'
  echo "-- 4. Modelo publicado, riesgo para el mapa y evaluación (respuestas recortadas)"
  muestra 200 GET /api/v1/modelo analista
  muestra 200 GET /api/v1/riesgo analista "" 500
  muestra 200 GET /api/v1/evaluacion analista "" 500
  echo "-- 5. Autorización: sin token, rol sin permiso y admin"
  muestra 401 GET /api/v1/modelo -
  muestra 403 GET /api/v1/cluster analista
  muestra 200 GET /api/v1/cluster admin "" 900
  echo "-- 6. Ticket de un uso para el WebSocket (solo admin)"
  muestra 200 POST /api/v1/ws/ticket admin
}

p_gestion() {
  git fetch -q origin 2>/dev/null || true
  echo "-- ramas principales y de entrega en origin"
  git branch -r --format='%(refname:short)' | grep -E '^origin/(main|develop|integracion/tb2|release/)' || true
  echo "-- cantidad de ramas por tipo en origin (feature/, fix/, release/, revision/)"
  for t in feature fix release revision; do
    printf '%-9s %s\n' "$t/" "$(git branch -r --format='%(refname:short)' | grep -c "^origin/$t/" || true)"
  done
  echo "-- etiquetas de entrega"
  git tag -l --format='%(refname:short)  %(creatordate:short)  %(subject)'
  echo "-- Pull Requests integrados en integracion/tb2 (TB2): por squash hasta el #85, con merge commit desde el #86"
  git log --first-parent --format='%h %ad %s' --date=short origin/integracion/tb2 ^origin/develop | grep -E '\(#[0-9]+\)|Merge pull request' || true
  echo "-- Pull Requests integrados hasta la PC4 (develop; squash y merge commits)"
  git log --first-parent --format='%s' origin/develop | grep -cE '\(#[0-9]+\)|Merge pull request' || true
  echo "-- commits por autor en todas las ramas (sin correos)"
  git shortlog -sn --all --no-merges
}

p_apagar() {
  "${SERV[@]}" down --remove-orphans
}

paso=${1:-}
case "$paso" in
  entorno)       registrar entorno "Herramientas, CPU y dataset" p_entorno ;;
  parte-a)       registrar parte-a "Parte A en Docker: loader → gold → entrenar" p_parte_a ;;
  cluster)       registrar cluster "Entrenamiento único en el clúster con VERIFICAR=true" p_cluster ;;
  caida)         registrar caida "Caída de un nodo a mitad del entrenamiento" p_caida ;;
  servicio)      registrar servicio "Modo servicio: contenedores y arranque del coordinador" p_servicio ;;
  entrenamiento) registrar entrenamiento "Entrenamiento distribuido lanzado por la API" p_entrenamiento ;;
  benchapi)      registrar benchapi "Latencia de la API con JWT (cmd/benchapi)" p_benchapi ;;
  bd)            registrar bd "Cadena del entrenamiento en MongoDB y Redis" p_bd ;;
  evaluacion)    registrar evaluacion "Evaluación del modelo en el conjunto de prueba" p_evaluacion ;;
  spin)          registrar spin "Verificación del protocolo con Spin" p_spin ;;
  pruebas)       registrar pruebas "Pruebas de Go (-race) y de la SPA" p_pruebas ;;
  contratos)     registrar contratos "Peticiones y respuestas reales de la API" p_contratos ;;
  seguridad)     registrar seguridad "Controles de seguridad desde fuera (cmd/seguridad)" p_seguridad ;;
  e2e)           registrar e2e "Pruebas de punta a punta con Playwright y capturas" p_e2e ;;
  informe)       registrar informe "Informe final: cmd/informe y cmd/word -final" p_informe ;;
  apagar)        p_apagar ;;
  *) echo "uso: bash scripts/evidencias-tb2.sh <entorno|parte-a|cluster|caida|servicio|entrenamiento|benchapi|bd|evaluacion|spin|pruebas|seguridad|e2e|contratos|informe|apagar>" >&2; exit 2 ;;
esac
