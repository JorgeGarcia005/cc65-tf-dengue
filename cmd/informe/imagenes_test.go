package main

import "testing"

// TestTamanoImagenDeEvidencia (#70, O3): el tamaño de cada imagen sale de la
// evidencia del paso «servicio» (docker image ls), con coma decimal; si la
// evidencia todavía no tiene el bloque, la celda queda en «—» y no se inventa.
func TestTamanoImagenDeEvidencia(t *testing.T) {
	ev := "# evidencia: servicio — Modo servicio\n" +
		"-- imágenes del despliegue (docker image ls)\n" +
		"REPOSITORY      TAG       SIZE\n" +
		"cc65-tf-web     latest    16MB\n" +
		"cc65-tf         latest    25.2MB\n" +
		"cc65-tf-datos   latest    15.3MB\n" +
		"redis           7.4.1     175MB\n" +
		"mongo           7.0.14    1.06GB\n" +
		"-- docker compose ps\n" +
		"cc65-tf         Up 3 seconds   9000/tcp\n"
	casos := map[string]string{
		"cc65-tf": "25,2 MB", "cc65-tf-web": "16 MB", "cc65-tf-datos": "15,3 MB",
		"redis": "175 MB", "mongo": "1,06 GB", "postgres": "—",
	}
	for repo, quiero := range casos {
		if got := tamanoImagen(ev, repo); got != quiero {
			t.Errorf("tamanoImagen(%q) = %q, quiero %q", repo, got, quiero)
		}
	}
	if got := tamanoImagen("# evidencia sin el bloque\n-- docker compose ps\ncc65-tf  Up\n", "cc65-tf"); got != "—" {
		t.Errorf("sin bloque de imágenes: %q, quiero «—»", got)
	}
}
