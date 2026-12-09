import MurmureSettings.State
/-!
# MurmureSettings.Spec — Zero-`sorry` Lean 4 Contract Proofs for Murmure Preferences
-/
namespace MurmureSettings.Spec

open MurmureSettings

/-- Cycling `LanguageMode.next` three times returns to the starting mode. -/
theorem languageMode_cycle_three (m : LanguageMode) :
    m.next.next.next = m := by
  cases m <;> rfl

/-- Cycling `ShortcutKey.next` three times returns to the starting shortcut. -/
theorem shortcutKey_cycle_three (k : ShortcutKey) :
    k.next.next.next = k := by
  cases k <;> rfl

/-- `LanguageMode.fromCode` inverts `LanguageMode.code`. -/
theorem languageMode_code_roundtrip (m : LanguageMode) :
    LanguageMode.fromCode m.code = m := by
  cases m <;> rfl

/-- `ShortcutKey.fromCode` inverts `ShortcutKey.code`. -/
theorem shortcutKey_code_roundtrip (k : ShortcutKey) :
    ShortcutKey.fromCode k.code = k := by
  cases k <;> rfl

/-- `clampReleaseTailMs` always produces a value inside `[50, 1000]`. -/
theorem clampReleaseTailMs_bounds (ms : Nat) :
    50 ≤ clampReleaseTailMs ms ∧ clampReleaseTailMs ms ≤ 1000 := by
  simp only [clampReleaseTailMs]
  omega

/-- `clampPrebufferTenths` always produces a value inside `[2, 30]`. -/
theorem clampPrebufferTenths_bounds (t : Nat) :
    2 ≤ clampPrebufferTenths t ∧ clampPrebufferTenths t ≤ 30 := by
  simp only [clampPrebufferTenths]
  omega

/-- Toggling `removeDisfluencies` twice restores the original preferences. -/
theorem disfluency_toggle_involutive (st : MurmureState) :
    (stepControlClick (stepControlClick st widDisfluency) widDisfluency).prefs = st.prefs := by
  rcases st with ⟨_, _, p, _, _, _, _, _, _⟩
  rcases p with ⟨_, _, _, _, d, _, _, _, _, _, _, _, _, _⟩
  cases d <;> rfl

/-- Toggling `isDark` twice restores the original theme polarity. -/
theorem theme_toggle_involutive (st : MurmureState) :
    (stepControlClick (stepControlClick st widThemeToggle) widThemeToggle).isDark = st.isDark := by
  rcases st with ⟨dark, _, _, _, _, _, _, _, _⟩
  cases dark <;> rfl

end MurmureSettings.Spec
