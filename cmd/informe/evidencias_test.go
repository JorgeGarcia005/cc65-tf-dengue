package main

import (
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
)

// Un hash PBKDF2 completo (algoritmo$iteraciones$sal$clave) o un JWT firmado
// no pueden quedar en una evidencia versionada: la evidencia de la base de
// datos muestra el hash enmascarado («pbkdf2-sha256$600000$…») y las de la API
// no imprimen tokens (#70, O6).
var (
	reHashCompleto = regexp.MustCompile(`pbkdf2-sha256\$[0-9]+\$[^$\s…]{8,}\$[^$\s]{8,}`)
	reJWT          = regexp.MustCompile(`eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}`)
)

func TestEvidenciasSinSecretos(t *testing.T) {
	if !reHashCompleto.MatchString("pbkdf2-sha256$600000$c2FsLWRlLXBydWViYQ$Y2xhdmUtZGUtcHJ1ZWJh") ||
		reHashCompleto.MatchString(`"hash": "pbkdf2-sha256$600000$…"`) {
		t.Fatal("el patrón del hash no distingue un hash completo de uno enmascarado")
	}
	t.Chdir(filepath.Join("..", ".."))
	archivos, _ := filepath.Glob("docs/informe/tb2/evidencias/*")
	for _, a := range archivos {
		b, err := os.ReadFile(a)
		if err != nil {
			t.Fatal(err)
		}
		s := string(b)
		if reHashCompleto.MatchString(s) {
			t.Errorf("%s: contiene un hash PBKDF2 completo", a)
		}
		if reJWT.MatchString(s) {
			t.Errorf("%s: contiene un JWT", a)
		}
	}
}

// TestEvidenciaBDMuestraDocumentos (#70, O6): cuando la evidencia de la base
// de datos ya trae los documentos de ejemplo, tiene uno de cada colección, una
// predicción calculada y otra desde Redis, y el valor de una clave de Redis.
func TestEvidenciaBDMuestraDocumentos(t *testing.T) {
	t.Chdir(filepath.Join("..", ".."))
	b, err := os.ReadFile("docs/informe/tb2/evidencias/bd.txt")
	if err != nil {
		t.Skip("todavía no hay evidencia de la base de datos")
	}
	s := string(b)
	if !strings.Contains(s, "== Documentos de ejemplo") {
		t.Skip("evidencia anterior a los documentos de ejemplo: se regenera en el paso 9")
	}
	for _, quiero := range []string{
		"-- modelos", "-- entrenamientos", "-- predicciones: una calculada (MISS)",
		"-- predicciones: una desde Redis (HIT)", `"desde_cache": false`, `"desde_cache": true`,
		`"microsegundos"`, "-- usuarios (correo y hash enmascarados)", "pbkdf2-sha256$", "   GET pred:",
	} {
		if !strings.Contains(s, quiero) {
			t.Errorf("bd.txt no tiene %q", quiero)
		}
	}
}
