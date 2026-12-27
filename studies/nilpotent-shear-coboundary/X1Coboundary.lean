import X1Coboundary.Matrix
import X1Coboundary.Poly
import X1Coboundary.Coboundary
import X1Coboundary.Counterexamples

/-! Axiom audit: at most `propext`, `Classical.choice`, `Quot.sound`. -/

-- Pillar 1
#print axioms X1Coboundary.newton_bounded
#print axioms X1Coboundary.polyDiv_iff_shift
#print axioms X1Coboundary.polyEvalMat_fPoly
#print axioms X1Coboundary.polyEvalMat_shift
#print axioms X1Coboundary.necessity
#print axioms X1Coboundary.periodic_cancellation_iff
#print axioms X1Coboundary.periodic_cancellation_iff_shift
#print axioms X1Coboundary.exists_nilpotence_index
#print axioms X1Coboundary.shearF_eq_sum

-- Pillar 2
#print axioms X1Coboundary.gauge_inverse
#print axioms X1Coboundary.gauge_coboundary
#print axioms X1Coboundary.chord_linear
#print axioms X1Coboundary.periodic_gauge_coboundary

-- Pillar 3
#print axioms X1Coboundary.affMat_mul
#print axioms X1Coboundary.affine_coboundary_iff
#print axioms X1Coboundary.affine_telescope_iff
#print axioms X1Coboundary.affine_block_coboundary

-- Pillar 4
#print axioms X1Coboundary.cex_drop_involution
#print axioms X1Coboundary.cex_drop_nilpotent_E
#print axioms X1Coboundary.cex_additive_vs_multiplicative
#print axioms X1Coboundary.walshE_eq
#print axioms X1Coboundary.witness_walsh_r2
#print axioms X1Coboundary.walsh_bounded_iff
