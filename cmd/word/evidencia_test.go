package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// TestEvidenciaConANSIYControlEsXMLValido (#70): una evidencia con colores de
// terminal (vitest, Playwright) o con caracteres de control no puede romper
// el document.xml. Se quitan las secuencias ANSI y los controles, salvo el
// tabulador y el salto de línea, y el texto visible se conserva.
func TestEvidenciaConANSIYControlEsXMLValido(t *testing.T) {
	md := "<!-- evidencia: evidencias/pruebas.txt -->\n"
	ev := "\x1b[32m✓\x1b[39m src/a.test.tsx \x1b[2m(16 tests)\x1b[22m\n" +
		"\x1b]8;;https://ejemplo\x07enlace\x1b]8;;\x07\tOK\x07\n" +
		"\x1b[1m\x1b[32mTest Files\x1b[39m\x1b[22m 12 passed\x7f\n"
	tmp := t.TempDir()
	for n, c := range map[string]string{"01-a.md": md, "evidencias/pruebas.txt": ev} {
		if err := os.MkdirAll(filepath.Dir(filepath.Join(tmp, n)), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(tmp, n), []byte(c), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	d := convertirTodo(tmp, []string{"01-a.md"}, 200, 4)
	x := d.b.String()
	if err := xmlBienFormado(envolver(x)); err != nil {
		t.Fatalf("XML mal formado: %v", err)
	}
	for _, malo := range []string{"\x1b", "\x07", "\x7f", "[32m", "[39m", "]8;;"} {
		if strings.Contains(x, malo) {
			t.Errorf("quedó %q en el XML", malo)
		}
	}
	txt := textoDe(x)
	for _, bueno := range []string{"✓ src/a.test.tsx (16 tests)", "enlace", "OK", "Test Files 12 passed"} {
		if !strings.Contains(txt, bueno) {
			t.Errorf("falta %q en el texto: %q", bueno, txt)
		}
	}
	if len(d.avisos) > 0 || len(d.pendientes) > 0 {
		t.Errorf("avisos %q, pendientes %q", d.avisos, d.pendientes)
	}
}

func TestLimpiarEvidencia(t *testing.T) {
	casos := map[string]string{
		"sin cambios\ty tab":                  "sin cambios\ty tab",
		"\x1b[0;31mrojo\x1b[0m":               "rojo",
		"a\x1b[2Kb":                           "ab",
		"\x1b]0;título\x07texto":              "texto",
		"campana\x07 y borrar\x7f":            "campana y borrar",
		"línea\r\n":                           "línea\n",
		"\x1b[?25lcursor\x1b[?25h":            "cursor",
		"multi\nlínea\x1b[1m negrita\x1b[22m": "multi\nlínea negrita",
	}
	for in, quiero := range casos {
		if got := limpiarEvidencia(in); got != quiero {
			t.Errorf("limpiarEvidencia(%q) = %q, quiero %q", in, got, quiero)
		}
	}
}
