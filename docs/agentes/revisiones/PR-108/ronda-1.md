# Veredicto — PR-108 · Ronda 1

- **Juez:** Antigravity · modelo: Gemini
- **Rama revisada:** `feature/107-informe-tb2-bloque5` @ `82269e3`
- **Fecha:** 2026-11-28
- **Decisión:** APROBADO

El PR cierra el bloque 5 y último del informe final TB2 (`#107`, parte de `#71`), completando las secciones 17 (evaluación experimental), 18 (respuesta a la pregunta de impacto social), 19 (gestión del proyecto), 20 (conclusiones), 21 (recomendaciones) y 23 (anexos), dejando `docs/informe/tb2/*.md` sin ningún marcador `<!-- pendiente:` y habilitando el paso 17 de la guía de José (`#70`):

1. **Evaluación experimental honesta y reproducible (sección 17):** genera `@tab:metricas`, `@tab:confusion` y `@tab:calibracion` desde `reports/evaluacion.json` y enlaza `@tab:coeficientes` desde `reports/entrenamiento.json`; interpreta con rigor epidemiológico el poder de discriminación moderado (`AUC = 0,6221`, propio de variables demográficas, geográficas y temporales sin datos clínicos ni de laboratorio) frente a la buena calibración por deciles (`Brier = 0,1078`, del `6,33 %` al `21,55 %`), que sustenta el uso de **casos esperados** para planificación agregada y descarta decisiones clínicas individuales; y sintetiza las pruebas funcionales y de rendimiento en los dos niveles de paralelismo y en la API.
2. **Respuesta a la pregunta de impacto social calculada por código (sección 18):** `cmd/informe/impacto.go` calcula directamente sobre el cubo `riesgo.celdas` y `prioridades` de `reports/evaluacion.json` dónde reforzar (`4` de los `21` departamentos/grupos concentran el `54,31 %` de los casos esperados, separando departamentos por volumen —`razón ≤ 1`: Lima, La Libertad, Lambayeque, Ica y Tumbes— frente a departamentos amazónicos por riesgo —`razón ≥ 1,25`: Loreto, San Martín, Ucayali y Madre de Dios—), cuándo reforzar (ventana consecutiva mínima con al menos el `50 %` anual: `15` semanas, de la `8` a la `22`, con `50,47 %` y pico en la semana `20`), a quién priorizar (niños de 0–11 años por mayor riesgo relativo `1,18×` y adultos de 30–59 años por volumen `33,29 %`) y el alcance operativo del plan (`29,44 %` de los casos esperados del país concentrando recursos en el `5,49 %` de las celdas departamento × semana, equivalentes a ~`2 347` casos con signos de alarma o graves por año promedio en los `15` años del periodo).
3. **Gestión, conclusiones, recomendaciones y anexos generados desde el repositorio (secciones 19–21 y 23):** genera `@tab:revisiones` desde `docs/agentes/revisiones/PR-*/ronda-*.md` (`cmd/informe/revisiones.go`, probado con `TestRevisionesCuentaVeredictos`) y `@tab:catalogo-pruebas` parseando el AST de `*_test.go` y los tests de Vitest/Playwright (`cmd/informe/pruebas.go`); registra `evidencias/gestion.txt` dentro de `p_informe` y añade `m-kanban.png` en `docs/guias/jose-70.md` (detectada automáticamente por `scripts/paso70.sh`); redacta conclusiones verificadas en línea y recomendaciones separadas en salud pública, modelo y sistema; y documenta en el Anexo C la trazabilidad completa de las observaciones de PC1 a PC4.
4. **Cierre íntegro de PR-104 H1 y H2:** actualiza el rango de *workers* en `07-limpieza.md:210` (`1 a 32 workers`), matiza la caída y recuperación de nodo en `09-cluster.md:379-381` y `16-interfaz.md:80`, aclara la media recortada frente a las medias aritméticas del desglose en `plantillas/cluster.tmpl:9` (`11-escalabilidad.md:46`), elimina las asignaciones duplicadas en `cmd/informe/sintesis.go:229-241` e incorpora `<!-- generado:plantilla:coeficientes -->` en `17-evaluacion.md:65`.

Todas las verificaciones automáticas (`gofmt`, `go vet`, `go test -race -count=1 ./...` en las 26 suites con 0 carreras, `tsc -b` + Vitest con 186/186 tests en `web/`, idempotencia de `go run ./cmd/informe` y los 7 trabajos del CI en GitHub Actions) están en verde. Se dejan dos observaciones **MENORES** (**H1** y **H2**, no bloqueantes) que pueden incorporarse opcionalmente en el ajuste previo al paso final de `#70`.

## Verificación automática

```text
$ git rev-parse --short HEAD
82269e3

$ git diff --check origin/integracion/tb2...origin/feature/107-informe-tb2-bloque5
(vacío = ok)

$ grep -rn "<!-- pendiente:" docs/informe/tb2/
(vacío = ok)

$ gofmt -l .
(vacío = ok)

$ go vet ./... && go vet -tags integracion ./...
(vacío = ok)

$ bash -n scripts/evidencias-tb2.sh && bash -n scripts/paso70.sh && bash scripts/check-skills-sync.sh
skills: ok

$ go run ./cmd/informe >/dev/null && git status --short
(vacío = ok)

$ go test -race -count=1 ./...
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/benchapi	11.016s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/benchmark	9.333s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/coordinator	6.782s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/entrenar	1.030s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/evaluacion	1.731s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/gold	1.256s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/informe	3.486s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/node	1.429s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/revalidar	1.020s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/seguridad	58.280s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/usuarios	3.570s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/web	1.049s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/cmd/word	7.968s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/almacen	1.025s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/almacen/mongo	4.064s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/api	27.061s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/auth	12.709s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/cluster	9.493s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/cluster/protocolo	3.800s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/estadistica	1.039s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/evaluacion	1.956s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/features	1.021s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/gold	1.086s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/ingest	6.709s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/maquina	1.023s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/ml	13.135s
ok  	github.com/JorgeGarcia005/cc65-tf-dengue/internal/ws	1.794s

$ (cd web && npm ci --no-audit --no-fund >/dev/null && npx tsc -b && npx vitest run)
Test Files  12 passed (12)
     Tests  186 passed (186)

$ gh pr checks 108 -R JorgeGarcia005/cc65-tf-dengue   # run 46163901679 sobre 82269e3
Docker (imagen, clúster y caída de un nodo)	pass	2m33s
Ecosistema de agentes                       	pass	10s
Go (gofmt, vet, test -race)                 	pass	1m30s
MongoDB y Redis (tests de integración)      	pass	56s
OpenAPI 3 válido                            	pass	21s
SPA (tipos, tests, build e imagen)          	pass	1m1s
Spin (modelo del protocolo y mutantes)      	pass	2m0s
```

| Chequeo | Resultado |
|---|---|
| gofmt / vet (`./...` y `-tags integracion`) | ✅ |
| `go test -race ./...` | ✅ (`26/26` suites con tests en verde, carreras: 0) |
| Equivalencia secuencial = distribuido | no aplica (no modifica `internal/ml` ni `internal/cluster`; pasa dentro de la suite y en el job Docker del CI) |
| Latencia API p95 < 100 ms | no aplica (no modifica `internal/api`; resumida en `@tab:resumen-rendimiento` desde `reports/bench_api_jorge-pc_jwt.json`) |
| Sincronía de informe, impacto, gestión y Word (`cmd/informe`, `cmd/word`, `web`) | ✅ (`TestInformeTB2AlDia`, `TestRevisionesCuentaVeredictos`, `TestInformesSinAvisos` y `186/186` tests de Vitest en verde) |

## Puntaje de rúbrica en juego

| Criterio | Peso | Este PR lo deja en | Comentario |
|---|---|---|---|
| Planteamiento | 3 | 3.0 / 3 | Responde de forma cuantitativa, accionable y vinculada al ODS 3 (meta 3.3) la pregunta de impacto social (sección 18 y conclusión 1) sin una sola cifra escrita a mano. |
| Implementación | 8 | consolidado en evaluación y anexos | Sintetiza los resultados experimentales y la verificación de equivalencia de ambos niveles de paralelismo y de la API (`@tab:resumen-rendimiento`) y cataloga automáticamente las pruebas del repositorio (`@tab:catalogo-pruebas`). |
| Interfaz | 5 | conectado con impacto y evaluación | Enlaza las vistas de inicio, mapa y evaluación con las tablas generadas desde `reports/evaluacion.json` (`@tab:prioridades`, `@tab:metricas`, `@tab:calibracion`). |
| Informe | 2 | 2.0 / 2 (texto completo, pendiente de correr `#70`) | Completa las 23 secciones del informe final TB2 sin marcadores `<!-- pendiente:`, documenta Git Flow, Kanban y ecosistema multiagente, y traza en el Anexo C todas las observaciones de PC1 a PC4. |
| Video | 2 | sin cambios | No afecta el video. |

## Hallazgos

### H1 — Idempotencia de `p_informe` al repetir el paso 17 y cobertura de PRs integrados por *squash* en `p_gestion` · MENOR

- **Dónde:** `scripts/evidencias-tb2.sh:236,316-317` y `docs/informe/tb2/19-gestion.md:28`
- **Evidencia:**
  1. En `scripts/evidencias-tb2.sh:236` (dentro de `p_informe`, ejecutado bajo `set -eo pipefail` por `registrar` en `55`), la línea `go run ./cmd/informe 2>&1 | grep -v "^.* escrito "` sale con código `1` cuando `cmd/informe` no tiene regiones `.md` pendientes de actualizar (porque `cmd/informe` solo imprime líneas `escrito docs/informe/tb2/fig/...` y `grep -v` selecciona `0` líneas). En la primera corrida del paso 17 sobre `feature/70-evidencias` se regeneran `13-latencia.md` y `15-seguridad.md` (`regiones regeneradas en ...`), pero si José repite el paso 17 tras retomar una captura —como indica expresamente `docs/guias/jose-70.md:164` (*«repite el paso 17»*)—, `p_informe` aborta en la línea `236` antes de correr `go test` y `cmd/word -final`.
  2. En `scripts/evidencias-tb2.sh:316-317`, `git log --merges --first-parent ... origin/integracion/tb2 ^origin/develop | grep 'Merge pull request'` lista únicamente los PRs desde el `#86` en adelante, omitiendo los primeros 12 PRs de la TB2 (`#74` a `#85`, integrados con *squash* antes de pasar a *merge commit* en `#86`, verificable con `git log --first-parent --oneline origin/integracion/tb2 ^origin/develop`). En paralelo, `19-gestion.md:28` afirma *«Integración con merge commit en la TB2»* sin precisar esa transición desde `#86`.
- **Corrección sugerida:** En `p_informe` (`scripts/evidencias-tb2.sh:236`), ejecutar `salida=$(go run ./cmd/informe 2>&1)` (para conservar el código de salida de `go run`) seguido de `grep -v "^.* escrito " <<<"$salida" || true`; en `p_gestion` (`316-317`), usar `git log --first-parent --format='%h %ad %s' --date=short origin/integracion/tb2 ^origin/develop | grep -E '\(#[0-9]+\)|Merge pull request' || true` (como ya hace la línea `319` para `develop`) y precisar en `19-gestion.md:28` el paso de *squash* (`#74`–`#85`) a *merge commit* (`#86` en adelante).

### H2 — Sufijos tras la severidad en `reHallazgo`, bloques `it.each` en `reCasoJS` y ramas `revision/PR-*` por integrar · MENOR

- **Dónde:** `cmd/informe/revisiones.go:18`, `cmd/informe/pruebas.go:59,132,145` y `docs/informe/tb2/19-gestion.md:57-75`
- **Evidencia:**
  1. En `cmd/informe/revisiones.go:18`, `reHallazgo = regexp.MustCompile("(?m)^###\\s+H\\d+\\b.*·\\s*(BLOQUEANTE|MAYOR|MENOR)\\s*$")` exige fin de línea tras la severidad, por lo que no contabiliza 5 hallazgos ya presentes en `docs/agentes/revisiones/` que añaden una acotación al final (`PR-40/ronda-2.md:61` con `· MAYOR · Nuevo` y `PR-85/ronda-2.md:154`, `PR-86/ronda-1.md:139`, `PR-90/ronda-1.md:143`, `PR-98/ronda-1.md:99` con `· MENOR *(no bloqueante)*`, además de `PR-104/ronda-1.md:74,87`). Asimismo, las ramas `origin/revision/PR-74`, `origin/revision/PR-104` y `origin/revision/PR-106` (aprobadas en primera ronda, más `origin/revision/PR-108`) aún no están fusionadas en `integracion/tb2`; conviene integrarlas y correr `go run ./cmd/informe` (requerido por `TestInformeTB2AlDia`) antes del paso 17 para que `@tab:revisiones` refleje todos los PRs revisados de la TB2 junto con la nota de `#88` y `#100` en `19-gestion.md:75`.
  2. En `cmd/informe/pruebas.go:59`, `reCasoJS = regexp.MustCompile("(?m)^\\s*(it|test)\\(")` no cuenta los 6 bloques parametrizados `it.each(...)` de `web/src/pruebas/*.test.ts*` (`156` frente a `162` bloques declarados, que Vitest expande a los `186` casos mostrados por `evidencias/pruebas.txt` en la sección 17.3), y `descripcionPaquete[p]` (`132`) dejaría una celda vacía si en el futuro se agregara un paquete nuevo sin entrada en el mapa.
- **Corrección sugerida:** Cambiar el final de `reHallazgo` en `cmd/informe/revisiones.go:18` de `\s*$` a `\b`, integrar en `integracion/tb2` las ramas `revision/PR-*` pendientes regenerando `cmd/informe`, ampliar `reCasoJS` en `cmd/informe/pruebas.go:59` a `(?m)^\s*(it|test)(\.each)?\(` mencionando `it.each` en la `Nota:` (`145`) y validar `descripcionPaquete[p] != ""`.

## Seguimiento de rondas previas

Primera ronda para este PR (además, se verificaron como `RESUELTO` los hallazgos diferidos **H1** y **H2** de `PR-104` en el commit `7130e85`).

## Cómo explicarlo en la sustentación

Las secciones 17 a 23 cierran el ciclo completo del proyecto mostrando qué tan bien predice el modelo, cómo responde la pregunta de salud pública con cifras calculadas por código y cómo se garantizó la calidad de extremo a extremo. Aunque el AUC sobre los `190 819` casos de prueba es moderado (`0,6221`) porque los datos abiertos del MINSA no contienen clínica ni laboratorio, la calibración por deciles (`Brier = 0,1078`) demuestra que la suma de probabilidades —los **casos esperados**— estima con precisión la carga real de dengue con signos de alarma en cada grupo: cuatro departamentos reúnen más de la mitad de la carga nacional (distinguiendo refuerzo de camas por volumen en la costa frente a vigilancia clínica temprana por mayor severidad en la Amazonía), la mitad del año se concentra entre las semanas `8` y `22`, los niños tienen el mayor riesgo por caso (`1,18×`) y focalizar un plan en esas `4 × 15` celdas cubre el `29,44 %` de los casos graves esperados del país actuando sobre apenas el `5,49 %` del territorio-tiempo (~`2 347` casos graves atendidos por año). Finalmente, tanto el resumen de revisiones cruzadas del ecosistema multiagente como el catálogo de pruebas y la evidencia de Git Flow se extraen automáticamente del propio repositorio, manteniendo la regla de cero cifras escritas a mano en las 23 secciones.
