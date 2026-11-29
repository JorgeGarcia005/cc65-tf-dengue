package main

import (
	"os"
	"strings"
)

// evidenciaServicio es la evidencia del paso «servicio» de la guía #70, que
// lista las imágenes del despliegue con docker image ls (scripts/evidencias-tb2.sh).
const evidenciaServicio = "docs/informe/tb2/evidencias/servicio.txt"

// TamanoImagen devuelve el tamaño de la imagen repo según la evidencia del
// paso «servicio», para la tabla de imágenes de la sección 5 (#70, O3). Así el
// tamaño no se escribe a mano y el CI no necesita las imágenes construidas.
func (d datosTB2) TamanoImagen(repo string) string {
	b, err := os.ReadFile(evidenciaServicio)
	if err != nil {
		return "—"
	}
	return tamanoImagen(string(b), repo)
}

// tamanoImagen busca repo en el bloque «-- imágenes del despliegue» de la
// evidencia (columnas REPOSITORY, TAG y SIZE) y lo devuelve con coma decimal y
// la unidad separada ("25.2MB" → "25,2 MB"); «—» si no está.
func tamanoImagen(evidencia, repo string) string {
	dentro := false
	for _, l := range strings.Split(evidencia, "\n") {
		switch {
		case strings.HasPrefix(l, "-- imágenes del despliegue"):
			dentro = true
		case strings.HasPrefix(l, "-- "):
			dentro = false
		case dentro:
			if f := strings.Fields(l); len(f) >= 3 && f[0] == repo {
				return formatearTamano(f[len(f)-1])
			}
		}
	}
	return "—"
}

func formatearTamano(s string) string {
	i := strings.IndexFunc(s, func(r rune) bool { return (r < '0' || r > '9') && r != '.' })
	if i <= 0 {
		return s
	}
	return strings.Replace(s[:i], ".", ",", 1) + " " + s[i:]
}
