#!/usr/bin/env bash
# Evidencia para el informe (issue #29): verifica en MongoDB y Redis la cadena
# completa de UN entrenamiento (PR-40 H4):
#
#   entrenamiento terminado → su version_modelo → el modelo con ese _id y el
#   resumen de ese entrenamiento (entrenamientos.id) → predicciones de esa versión → claves pred:<versión>:*
#   en Redis con TTL positivo.
#
# Además muestra cuántos documentos e índices tiene cada colección.
#
# Uso (con las bases levantadas y después de entrenar y predecir con la API):
#   bash scripts/evidencia-bd.sh ent-20261117T183000-1a2b3c4d5e6f7a8b
#   bash scripts/evidencia-bd.sh            # el último entrenamiento terminado
#
# Sale con 1 si algún eslabón falta. La evidencia del informe debe venir de un
# entrenamiento del clúster en Compose, no de los tests (que usan otra base).
set -euo pipefail
cd "$(dirname "$0")/.."
# Las bases del despliegue (modo servicio del clúster, scripts/evidencia-api.sh).
COMPOSE=(docker compose -f deploy/docker-compose.yml -f deploy/docker-compose.api.yml)
BASE=${BASE:-cc65_dengue}
ID=${1:-}
if [[ -n "$ID" && ! "$ID" =~ ^[A-Za-z0-9-]+$ ]]; then
  echo "ID inválido: $ID" >&2
  exit 2
fi

echo "== MongoDB ($BASE)"
salida=$("${COMPOSE[@]}" exec -T mongo mongosh --quiet "$BASE" --eval "
const pedido = '$ID';
for (const c of ['modelos', 'entrenamientos', 'predicciones', 'usuarios']) {
  if (!db.getCollectionNames().includes(c)) { print('-- ' + c + ': (no existe)'); continue; }
  const col = db.getCollection(c);
  print('-- ' + c + ': ' + col.countDocuments() + ' documentos; índices ' +
    col.getIndexes().map(i => JSON.stringify(i.key) + (i.expireAfterSeconds ? ' TTL ' + i.expireAfterSeconds + 's' : '')).join(', '));
}
// Usuarios (ADR-0007, auditoría TB2 B11): cuántos hay por rol y que toda clave
// esté guardada como hash PBKDF2, sin imprimir correos completos ni hashes.
if (db.getCollectionNames().includes('usuarios')) {
  const roles = db.usuarios.aggregate([{\$group: {_id: '\$rol', n: {\$sum: 1}}}, {\$sort: {_id: 1}}]).toArray()
    .map(r => r._id + ' ' + r.n).join(', ');
  const total = db.usuarios.countDocuments();
  const pbkdf2 = db.usuarios.countDocuments({hash: /^pbkdf2-sha256\\\$[0-9]+\\\$/});
  print('-- usuarios por rol: ' + roles + '; claves guardadas como hash PBKDF2-SHA256: ' + pbkdf2 + ' de ' + total);
  if (total === 0 || pbkdf2 !== total) { print('FALTA: usuarios con la clave guardada como hash PBKDF2'); quit(1); }
}
const ent = pedido
  ? db.entrenamientos.findOne({_id: pedido})
  : db.entrenamientos.find({estado: 'terminado'}).sort({fin: -1}).limit(1).toArray()[0];
if (!ent) { print('FALTA: entrenamiento ' + (pedido || 'terminado')); quit(1); }
print('== Cadena del entrenamiento ' + ent._id);
print('   estado ' + ent.estado + ', ' + ent.epoca + '/' + ent.epocas + ' épocas, pérdida final ' + ent.perdida +
  ', ' + (ent.nodos || []).length + ' nodos, ' + ent.reasignaciones + ' reasignaciones');
if (ent.estado !== 'terminado' || !ent.version_modelo) { print('FALTA: el entrenamiento no terminó con un modelo'); quit(1); }
const v = ent.version_modelo;
const mod = db.modelos.findOne({_id: v, 'entrenamientos.id': ent._id});
if (!mod) { print('FALTA: modelo ' + v + ' con el resumen de ' + ent._id); quit(1); }
print('   modelo ' + v + ' publicado ' + mod.publicado.toISOString());
const n = db.predicciones.countDocuments({version_modelo: v});
const hits = db.predicciones.countDocuments({version_modelo: v, desde_cache: true});
if (n === 0) { print('FALTA: predicciones con la versión ' + v); quit(1); }
print('   predicciones con esa versión: ' + n + ' (' + hits + ' desde la caché)');
// El entrenamiento es determinista: corridas anteriores publican la misma
// versión y el volumen de MongoDB las conserva. Se separan las de esta corrida
// (registradas desde el inicio del entrenamiento) del acumulado (#70, O6).
const deCorrida = {version_modelo: v, fecha: {\$gte: ent.inicio}};
const nc = db.predicciones.countDocuments(deCorrida);
const hc = db.predicciones.countDocuments(Object.assign({desde_cache: true}, deCorrida));
print('   de esta corrida (desde el inicio del entrenamiento): ' + nc + ' (' + hc + ' desde la caché); el resto es de corridas anteriores con el mismo modelo');

// Un documento real de cada colección (#70, O6), con los arreglos largos
// recortados y sin datos sensibles: del usuario se muestran el prefijo del
// correo y el algoritmo e iteraciones del hash, nunca la sal ni la clave.
const recortar = (a, k) => Array.isArray(a) && a.length > 2 * k
  ? a.slice(0, k).concat(['… ' + (a.length - 2 * k) + ' más …'], a.slice(-k)) : a;
const json = d => EJSON.stringify(d, null, 2, {relaxed: true});
print('== Documentos de ejemplo (arreglos largos recortados)');
const m2 = db.modelos.findOne({_id: v}, {pesos: 1, umbral: 1, ajuste_prior: 1, generado: 1, publicado: 1,
  entrenamientos: {\$elemMatch: {id: ent._id}}});
m2.pesos = recortar(m2.pesos, 3);
(m2.entrenamientos || []).forEach(r => {
  r.historia = recortar(r.historia, 2);
  r.nodos = (r.nodos || []).length + ' nodos (el detalle está en el documento de entrenamientos)';
});
print('-- modelos (el _id es la versión; trae el resumen del entrenamiento que lo publicó)');
print(json(m2));
const e2 = Object.assign({}, ent);
e2.historia = recortar(ent.historia, 2);
print('-- entrenamientos (el que se sigue arriba)');
print(json(e2));
const filtro = nc > 0 ? deCorrida : {version_modelo: v};
for (const [titulo, cache] of [['calculada (MISS)', false], ['desde Redis (HIT)', true]]) {
  const p = db.predicciones.find(Object.assign({desde_cache: cache}, filtro)).sort({fecha: -1}).limit(1).toArray()[0];
  print('-- predicciones: una ' + titulo);
  print(p ? json(p) : '   (ninguna)');
}
const u = db.usuarios.findOne({rol: 'analista'}) || db.usuarios.findOne();
if (u) {
  const partes = String(u.hash).split('\$');
  u.hash = partes[0] + '\$' + partes[1] + '\$…';
  const arroba = u._id.indexOf('@');
  u._id = u._id.slice(0, 3) + '…' + (arroba >= 0 ? u._id.slice(arroba) : '');
  print('-- usuarios (correo y hash enmascarados)');
  print(json(u));
}
print('VERSION=' + v);
") || { echo "$salida"; exit 1; }
echo "$salida" | grep -v '^VERSION='
version=$(echo "$salida" | sed -n 's/^VERSION=//p')

echo "== Redis"
claves=$("${COMPOSE[@]}" exec -T redis redis-cli --scan --pattern "pred:${version}:*")
n=$(printf '%s' "$claves" | grep -c . || true)
if [ "$n" -eq 0 ]; then
  echo "FALTA: claves pred:${version}:* en Redis"
  exit 1
fi
# Sin pipe: con pipefail, `printf | head -1` muere por SIGPIPE (141) si hay
# más claves de las que caben en el buffer del pipe (~2000 tras benchapi).
primera=${claves%%$'\n'*}
ttl=$("${COMPOSE[@]}" exec -T redis redis-cli TTL "$primera" | tr -d '\r')
echo "   claves pred:${version}:*: $n; $primera con TTL ${ttl} s"
if [ "$ttl" -le 0 ]; then
  echo "FALTA: TTL positivo en $primera"
  exit 1
fi
# El valor guardado es el JSON de la predicción (contribuciones recortadas).
valor=$("${COMPOSE[@]}" exec -T redis redis-cli GET "$primera" | tr -d '\r')
[ -n "$valor" ] || { echo "FALTA: valor de $primera en Redis"; exit 1; }
echo "   GET $primera:"
echo "   ${valor:0:400}…"
echo "OK: cadena completa para la versión $version"
