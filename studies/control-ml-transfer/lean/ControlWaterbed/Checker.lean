import ControlWaterbed.Checker.Linear
import ControlWaterbed.Checker.Stability
import ControlWaterbed.Checker.Feedback
import ControlWaterbed.Checker.Loops
/-
All kinds of certificates under one roof: an empty list of faults implies the claim.
-/
namespace ControlWaterbed

inductive Certificate where
  | reach {n m : Nat} (c : ReachCert n m)
  | untouched {n m : Nat} (c : UntouchedCert n m)
  | cancelled {n m p r : Nat} (c : CancelledCert n m p r)
  | energy {n m : Nat} (c : EnergyCert n m)
  | stein {n : Nat} (c : SteinCert n)
  | schur (c : SchurCert)
  | hurwitz (c : HurwitzCert)
  | cayley {n : Nat} (c : CayleyCert n)
  | euler (c : EulerCert)
  | switching {n : Nat} (c : SwitchingCert n)
  | common {n q : Nat} (c : CommonCert n q)
  | dwell {n q : Nat} (c : DwellCert n q)
  | tradeoff (c : TradeoffCert)
  | waterbed (c : WaterbedCert)
  | undershoot {n : Nat} (c : UndershootCert n)
  | firstMove (c : FirstMoveCert)
  | delay (c : DelayCert)
  | smallGain (c : SmallGainCert)
  | passive (c : PassiveCert)
  | observer {n m p : Nat} (c : ObserverCert n m p)
  | saturation {n m p : Nat} (c : SaturationCert n m p)
  | runaway (c : RunawayCert)

namespace Certificate

def faults : Certificate → List Tag
  | reach c => c.faults
  | untouched c => c.faults
  | cancelled c => c.faults
  | energy c => c.faults
  | stein c => c.faults
  | schur c => c.faults
  | hurwitz c => c.faults
  | cayley c => c.faults
  | euler c => c.faults
  | switching c => c.faults
  | common c => c.faults
  | dwell c => c.faults
  | tradeoff c => c.faults
  | waterbed c => c.faults
  | undershoot c => c.faults
  | firstMove c => c.faults
  | delay c => c.faults
  | smallGain c => c.faults
  | passive c => c.faults
  | observer c => c.faults
  | saturation c => c.faults
  | runaway c => c.faults

def Claim : Certificate → Prop
  | reach c => c.Claim
  | untouched c => c.Claim
  | cancelled c => c.Claim
  | energy c => c.Claim
  | stein c => c.Claim
  | schur c => c.Claim
  | hurwitz c => c.Claim
  | cayley c => c.Claim
  | euler c => c.Claim
  | switching c => c.Claim
  | common c => c.Claim
  | dwell c => c.Claim
  | tradeoff c => c.Claim
  | waterbed c => c.Claim
  | undershoot c => c.Claim
  | firstMove c => c.Claim
  | delay c => c.Claim
  | smallGain c => c.Claim
  | passive c => c.Claim
  | observer c => c.Claim
  | saturation c => c.Claim
  | runaway c => c.Claim

/-- **Soundness for all kinds.** A certificate without faults proves its claim. -/
theorem sound {c : Certificate} (h : c.faults = []) : c.Claim := by
  cases c with
  | reach c => exact c.sound h
  | untouched c => exact c.sound h
  | cancelled c => exact c.sound h
  | energy c => exact c.sound h
  | stein c => exact c.sound h
  | schur c => exact c.sound h
  | hurwitz c => exact c.sound h
  | cayley c => exact c.sound h
  | euler c => exact c.sound h
  | switching c => exact c.sound h
  | common c => exact c.sound h
  | dwell c => exact c.sound h
  | tradeoff c => exact c.sound h
  | waterbed c => exact c.sound h
  | undershoot c => exact c.sound h
  | firstMove c => exact c.sound h
  | delay c => exact c.sound h
  | smallGain c => exact c.sound h
  | passive c => exact c.sound h
  | observer c => exact c.sound h
  | saturation c => exact c.sound h
  | runaway c => exact c.sound h

end Certificate

end ControlWaterbed
