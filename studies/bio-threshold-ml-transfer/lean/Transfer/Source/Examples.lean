import Transfer.Source.Checker
namespace BioThreshold.Suite
def timing_at_peak : TimingCert :=
  ⟨4/5,
   2/5,
   49/50,
   1/50,
   1/4,
   12,
   10,
   10,
   12,
   60,
   1553/5000⟩
theorem timing_at_peak_verdict : timing_at_peak.faults = [] := by decide +kernel
theorem timing_at_peak_claim : timing_at_peak.Claim := timing_at_peak.sound timing_at_peak_verdict

def timing_before_peak : TimingCert :=
  ⟨1/2,
   1/4,
   99/100,
   1/100,
   1/4,
   12,
   19,
   18,
   23,
   90,
   3189/10000⟩
theorem timing_before_peak_verdict : timing_before_peak.faults = [] := by decide +kernel
theorem timing_before_peak_claim : timing_before_peak.Claim := timing_before_peak.sound timing_before_peak_verdict
def collapse_forty : CollapseCert :=
  ⟨40,
   19/20,
   47/50,
   10,
   1,
   [721439/1000000000000, 3140357/500000000000, 22973421/250000000000, 282159989/250000000000, 390547439/40000000000, 55778719453/1000000000000],
   104498158921003212947678500351152475269301479357067/3298534883328000000000000000000000000000000000000000,
   40000⟩
theorem collapse_forty_verdict : collapse_forty.faults = [] := by decide +kernel
theorem collapse_forty_claim : collapse_forty.Claim := collapse_forty.sound collapse_forty_verdict
end BioThreshold.Suite
