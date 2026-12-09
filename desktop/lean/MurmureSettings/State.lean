import LeanUI.Defs
import LeanUI.Style
import LeanUI.Json
import LeanUI.Kit.Theme
import LeanUI.Kit.Selection
import LeanUI.Kit.SidebarTree
import LeanUI.Kit.AppShell
/-!
# MurmureSettings.State — Pure Preferences & `voiced` Socket State Model (`0` FFI)
-/
namespace MurmureSettings

open LeanUI
open LeanUI.Kit
open LeanUI.Kit.Theme
open LeanUI.Kit.AppShell

inductive SettingsTab where
  | general
  | dictation
  | daemon
  | audio
  deriving DecidableEq, Repr, Inhabited

namespace SettingsTab

def id : SettingsTab → String
  | .general   => "tab:general"
  | .dictation => "tab:dictation"
  | .daemon    => "tab:daemon"
  | .audio     => "tab:audio"

def title : SettingsTab → String
  | .general   => "General & Shortcut"
  | .dictation => "Dictation & Vocab"
  | .daemon    => "Voice Daemon"
  | .audio     => "Audio & Timers"

def fromId? : String → Option SettingsTab
  | "tab:general"   => some .general
  | "tab:dictation" => some .dictation
  | "tab:daemon"    => some .daemon
  | "tab:audio"     => some .audio
  | _               => none

end SettingsTab

inductive LanguageMode where
  | autoBilingual
  | english
  | french
  deriving DecidableEq, Repr, Inhabited

namespace LanguageMode

def code : LanguageMode → String
  | .autoBilingual => "auto"
  | .english       => "en"
  | .french        => "fr"

def label : LanguageMode → String
  | .autoBilingual => "AUTO (FR + EN)"
  | .english       => "English (EN)"
  | .french        => "Français (FR)"

def next : LanguageMode → LanguageMode
  | .autoBilingual => .english
  | .english       => .french
  | .french        => .autoBilingual

def fromCode : String → LanguageMode
  | "en" => .english
  | "fr" => .french
  | _    => .autoBilingual

end LanguageMode

inductive ShortcutKey where
  | rightSuper
  | rightAlt
  | fnGlobe
  deriving DecidableEq, Repr, Inhabited

namespace ShortcutKey

def label : ShortcutKey → String
  | .rightSuper => "Right Super"
  | .rightAlt   => "Right Alt"
  | .fnGlobe    => "Fn / Globe"

def code : ShortcutKey → String
  | .rightSuper => "right_super"
  | .rightAlt   => "right_alt"
  | .fnGlobe    => "fn_globe"

def next : ShortcutKey → ShortcutKey
  | .rightSuper => .rightAlt
  | .rightAlt   => .fnGlobe
  | .fnGlobe    => .rightSuper

def fromCode : String → ShortcutKey
  | "right_alt" => .rightAlt
  | "fn_globe"  => .fnGlobe
  | _           => .rightSuper

end ShortcutKey

structure VoicedStatus where
  socketPath : String := "/run/user/1000/voiced.sock"
  reachable : Bool := true
  backend : String := "parakeet-tdt-0.6b-v3"
  loaded : Bool := true
  shared : Bool := true
  clients : Nat := 2
  lastLatencyMs : Nat := 12
  deriving DecidableEq, Repr, Inhabited

/-- Clamp `releaseTailMs` into `[50..1000]`. -/
@[inline] def clampReleaseTailMs (ms : Nat) : Nat :=
  max 50 (min 1000 ms)

/-- Clamp `prebufferTenthsSec` (`0.1s` units) into `[2..30]` (`0.2s..3.0s`). -/
@[inline] def clampPrebufferTenths (t : Nat) : Nat :=
  max 2 (min 30 t)

structure MurmurePrefs where
  shortcut : ShortcutKey := .rightSuper
  language : LanguageMode := .autoBilingual
  launchAtLogin : Bool := true
  restoreClipboard : Bool := true
  removeDisfluencies : Bool := true
  voiceCommands : Bool := false
  convertNumbers : Bool := true
  streamInline : Bool := true
  liveChunks : Bool := true
  releaseTailMs : Nat := 250
  prebufferTenths : Nat := 8
  keepWarmMinutes : Nat := 5
  autoStopSilenceSecs : Nat := 5
  vocabCount : Nat := 48
  deriving DecidableEq, Repr, Inhabited

structure MurmureState where
  isDark : Bool := true
  activeTab : SettingsTab := .general
  prefs : MurmurePrefs := {}
  voiced : VoicedStatus := {}
  shellLayout : ShellLayoutState := {}
  sidebarSelection : SelectionState String := ({} : SelectionState String).plainClick "tab:general"
  hoveredHitId : Option Nat := none
  spinnerPhase : Nat := 14
  dirtyConfig : Bool := false
  deriving Repr, Inhabited

/-- Widget IDs for interactive controls on the main stage. -/
def widThemeToggle : Nat := 9001
def widPingVoiced  : Nat := 9002
def widWarmModel   : Nat := 9003
def widShortcut    : Nat := 9101
def widLanguage    : Nat := 9102
def widLaunchLogin : Nat := 9103
def widRestoreClip : Nat := 9104
def widDisfluency  : Nat := 9105
def widVoiceCmds   : Nat := 9106
def widNumbers     : Nat := 9107
def widStreamInl   : Nat := 9108
def widReleaseTail : Nat := 9109
def widPrebuffer   : Nat := 9110

/-- Pure step reducer for a control click by widget ID. -/
def stepControlClick (st : MurmureState) (wid : Nat) : MurmureState :=
  let p := st.prefs
  if wid == widThemeToggle then
    { st with isDark := !st.isDark }
  else if wid == widShortcut then
    { st with prefs := { p with shortcut := p.shortcut.next }, dirtyConfig := true }
  else if wid == widLanguage then
    { st with prefs := { p with language := p.language.next }, dirtyConfig := true }
  else if wid == widLaunchLogin then
    { st with prefs := { p with launchAtLogin := !p.launchAtLogin }, dirtyConfig := true }
  else if wid == widRestoreClip then
    { st with prefs := { p with restoreClipboard := !p.restoreClipboard }, dirtyConfig := true }
  else if wid == widDisfluency then
    { st with prefs := { p with removeDisfluencies := !p.removeDisfluencies }, dirtyConfig := true }
  else if wid == widVoiceCmds then
    { st with prefs := { p with voiceCommands := !p.voiceCommands }, dirtyConfig := true }
  else if wid == widNumbers then
    { st with prefs := { p with convertNumbers := !p.convertNumbers }, dirtyConfig := true }
  else if wid == widStreamInl then
    { st with prefs := { p with streamInline := !p.streamInline }, dirtyConfig := true }
  else if wid == widReleaseTail then
    let nextMs := if p.releaseTailMs >= 450 then 150 else clampReleaseTailMs (p.releaseTailMs + 100)
    { st with prefs := { p with releaseTailMs := nextMs }, dirtyConfig := true }
  else if wid == widPrebuffer then
    let nextT := if p.prebufferTenths >= 14 then 6 else clampPrebufferTenths (p.prebufferTenths + 2)
    { st with prefs := { p with prebufferTenths := nextT }, dirtyConfig := true }
  else
    st

/-- Select a sidebar tab and synchronize `sidebarSelection`. -/
def selectTab (st : MurmureState) (tab : SettingsTab) : MurmureState :=
  { st with
    activeTab := tab
    sidebarSelection := st.sidebarSelection.plainClick tab.id }

/-- Parse a `voiced` `hello` JSON reply line into `VoicedStatus`. -/
def parseVoicedHello (socketPath : String) (line : String) (latencyMs : Nat := 1) : VoicedStatus :=
  if line.trimAscii.isEmpty then
    { socketPath, reachable := false, loaded := false, clients := 0, lastLatencyMs := 0 }
  else
    match LeanUI.Json.parse line with
    | .error _ =>
      { socketPath, reachable := false, loaded := false, clients := 0, lastLatencyMs := 0 }
    | .ok j =>
      let okFlag := (j.getObjValAs? Bool "ok").toOption.getD false
      let backend := (j.getObjValAs? String "backend").toOption.getD "parakeet-tdt-0.6b-v3"
      let loaded := (j.getObjValAs? Bool "loaded").toOption.getD false
      let shared := (j.getObjValAs? Bool "shared").toOption.getD true
      let clients := (j.getObjValAs? Nat "clients").toOption.getD 1
      { socketPath, reachable := okFlag, backend, loaded, shared, clients, lastLatencyMs := latencyMs }

/-- Encode `MurmurePrefs` deterministically as JSON for `~/.config/murmure/settings.json`. -/
def encodePrefsJson (p : MurmurePrefs) : String :=
  LeanUI.Json.compress <| LeanUI.Json.mkObj [
    ("shortcut", .str p.shortcut.code),
    ("language", .str p.language.code),
    ("launchAtLogin", .bool p.launchAtLogin),
    ("restoreClipboard", .bool p.restoreClipboard),
    ("removeDisfluencies", .bool p.removeDisfluencies),
    ("voiceCommands", .bool p.voiceCommands),
    ("convertNumbers", .bool p.convertNumbers),
    ("streamInline", .bool p.streamInline),
    ("liveChunks", .bool p.liveChunks),
    ("releaseTailMs", .num { mantissa := Int.ofNat (clampReleaseTailMs p.releaseTailMs) }),
    ("prebufferTenths", .num { mantissa := Int.ofNat (clampPrebufferTenths p.prebufferTenths) }),
    ("keepWarmMinutes", .num { mantissa := Int.ofNat p.keepWarmMinutes }),
    ("autoStopSilenceSecs", .num { mantissa := Int.ofNat p.autoStopSilenceSecs })
  ]

/-- Decode `MurmurePrefs` from JSON text, falling back cleanly to defaults. -/
def decodePrefsJson (raw : String) : MurmurePrefs :=
  match LeanUI.Json.parse raw with
  | .error _ => {}
  | .ok j =>
    let d : MurmurePrefs := {}
    { shortcut := ShortcutKey.fromCode ((j.getObjValAs? String "shortcut").toOption.getD d.shortcut.code)
      language := LanguageMode.fromCode ((j.getObjValAs? String "language").toOption.getD d.language.code)
      launchAtLogin := (j.getObjValAs? Bool "launchAtLogin").toOption.getD d.launchAtLogin
      restoreClipboard := (j.getObjValAs? Bool "restoreClipboard").toOption.getD d.restoreClipboard
      removeDisfluencies := (j.getObjValAs? Bool "removeDisfluencies").toOption.getD d.removeDisfluencies
      voiceCommands := (j.getObjValAs? Bool "voiceCommands").toOption.getD d.voiceCommands
      convertNumbers := (j.getObjValAs? Bool "convertNumbers").toOption.getD d.convertNumbers
      streamInline := (j.getObjValAs? Bool "streamInline").toOption.getD d.streamInline
      liveChunks := (j.getObjValAs? Bool "liveChunks").toOption.getD d.liveChunks
      releaseTailMs := clampReleaseTailMs ((j.getObjValAs? Nat "releaseTailMs").toOption.getD d.releaseTailMs)
      prebufferTenths := clampPrebufferTenths ((j.getObjValAs? Nat "prebufferTenths").toOption.getD d.prebufferTenths)
      keepWarmMinutes := (j.getObjValAs? Nat "keepWarmMinutes").toOption.getD d.keepWarmMinutes
      autoStopSilenceSecs := (j.getObjValAs? Nat "autoStopSilenceSecs").toOption.getD d.autoStopSilenceSecs
      vocabCount := d.vocabCount }

end MurmureSettings
