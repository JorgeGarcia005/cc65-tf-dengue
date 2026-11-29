package main

import (
	"path/filepath"
	"testing"
)

// TestTB2SintesisUsaMaquinaDeReferencia (#70, O1): las cifras de síntesis del
// informe TB2 (tabla de objetivos, conclusiones) salen de los mismos
// benchmarks que sus figuras, los de maquinaPC4; antes LoaderMax tomaba el
// máximo de todas las máquinas y no coincidía con la figura 7.6. El speedup
// del CI y la equivalencia bit a bit siguen siendo de todas las máquinas.
func TestTB2SintesisUsaMaquinaDeReferencia(t *testing.T) {
	t.Chdir(filepath.Join("..", ".."))
	p, l, m := cargar()
	global := calcularSintesis(p, l, m)
	d := nuevoDatosTB2(global)

	quiero := 0.0
	for _, b := range deMaquina(l.Bench, func(b benchLoader) string { return b.Archivo }) {
		for _, x := range b.Mediciones {
			quiero = max(quiero, x.Speedup)
		}
	}
	if d.S.LoaderMax != quiero {
		t.Errorf("LoaderMax = %v, quiero %v (máximo de %s)", d.S.LoaderMax, quiero, maquinaPC4)
	}
	gold := mejorGrad(d.GradGold)
	if d.S.GradMax != gold.Speedup || d.S.GradWorkers != gold.Workers {
		t.Errorf("GradMax = %v con %d workers, quiero %v con %d (gold de %s)",
			d.S.GradMax, d.S.GradWorkers, gold.Speedup, gold.Workers, maquinaPC4)
	}
	if d.S.CIGrad != global.CIGrad || d.S.TodoBitABit != global.TodoBitABit {
		t.Errorf("CIGrad %v / TodoBitABit %v; quiero los globales %v / %v",
			d.S.CIGrad, d.S.TodoBitABit, global.CIGrad, global.TodoBitABit)
	}
	if len(d.S.L.Bench) != len(l.Bench) || len(d.S.M.Bench) != len(m.Bench) {
		t.Error("la síntesis del TB2 no debe recortar los benchmarks que ven las demás secciones")
	}
}
