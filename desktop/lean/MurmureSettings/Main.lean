import LeanUI
import LeanUI.Runtime
import LeanUI.Json
import LeanUI.Kit
import LeanUI.Kit.Shaper
import MurmureSettings.State
import MurmureSettings.Ui
/-!
# MurmureSettings.Main — Zero-GTK Native `LeanUI.Kit` Preferences Binary for Murmure + `voiced`
-/
namespace MurmureSettings

open LeanUI
open LeanUI.Kit
open LeanUI.Kit.Theme
open LeanUI.Kit.SidebarTree
open LeanUI.Kit.AppShell
open LeanUI.Kit.Shaper

@[extern "murmure_voiced_request"]
opaque voicedRequestRaw (sockPath : @& String) (reqLine : @& String) : IO String

/-- Resolve the canonical `voiced` Unix domain socket path across Linux & macOS. -/
def resolveVoicedSocketPath : IO String := do
  if let some p ← IO.getEnv "VOICED_SOCKET" then
    if !p.isEmpty then return p
  if let some rt ← IO.getEnv "XDG_RUNTIME_DIR" then
    if !rt.isEmpty then
      let cand := s!"{rt}/voiced.sock"
      if ← System.FilePath.pathExists cand then return cand
  if let some home ← IO.getEnv "HOME" then
    let linuxState := s!"{home}/.local/state/voiced/voiced.sock"
    if ← System.FilePath.pathExists linuxState then return linuxState
    let macSupport := s!"{home}/Library/Application Support/md.thomas.voice/voiced.sock"
    if ← System.FilePath.pathExists macSupport then return macSupport
  if let some rt ← IO.getEnv "XDG_RUNTIME_DIR" then
    if !rt.isEmpty then return s!"{rt}/voiced.sock"
  return "/run/user/1000/voiced.sock"

/-- Resolve `$XDG_CONFIG_HOME/murmure/settings.json` preferences path. -/
def resolveSettingsJsonPath : IO System.FilePath := do
  if let some p ← IO.getEnv "MURMURE_SETTINGS_PATH" then
    if !p.isEmpty then return System.FilePath.mk p
  if let some cfg ← IO.getEnv "XDG_CONFIG_HOME" then
    if !cfg.isEmpty then return System.FilePath.mk cfg / "murmure" / "settings.json"
  let home := (← IO.getEnv "HOME").getD "/tmp"
  return System.FilePath.mk home / ".config" / "murmure" / "settings.json"

/-- Probe `voiced` over `AF_UNIX` (`{"id":1,"op":"hello"}\n` or `"warmup"`). -/
def queryVoiced (sockPath : String) (op : String := "hello") : IO VoicedStatus := do
  let t0 ← IO.monoMsNow
  let raw ← voicedRequestRaw sockPath ("{\"id\":1,\"op\":\"" ++ op ++ "\"}\n")
  let dt := (← IO.monoMsNow) - t0
  return parseVoicedHello sockPath raw (max 1 dt)

def loadSavedPrefs : IO MurmurePrefs := do
  let path ← resolveSettingsJsonPath
  if ← path.pathExists then
    let raw ← IO.FS.readFile path
    return decodePrefsJson raw
  return {}

def savePrefsAtomically (prefs : MurmurePrefs) : IO Unit := do
  let path ← resolveSettingsJsonPath
  if let some dir := path.parent then
    IO.FS.createDirAll dir
  let tmp := System.FilePath.mk (path.toString ++ ".tmp")
  IO.FS.writeFile tmp (encodePrefsJson prefs ++ "\n")
  IO.FS.rename tmp path

/-- Run deterministic headless self-tests (`--self-test`). -/
def runSelfTest : IO Unit := do
  -- 1. Verify Operational Dark & Light tokens match `ui-style`
  let dark := resolveTheme .operational .dark (frosted := true)
  let light := resolveTheme .operational .light (frosted := true)
  unless dark.palette.canvas == 0x141414FF && dark.palette.sidebar == 0x121313C7 &&
         light.palette.canvas == 0xFFFFFFFF && light.palette.sidebar == 0xF6F6F4DB do
    throw <| IO.userError "murmure-settings self-test: operational theme token mismatch"

  -- 2. Verify JSON encode/decode round-trip & pure reducer transitions
  let st0 : MurmureState := {}
  let st1 := stepControlClick (stepControlClick st0 widLanguage) widShortcut
  let roundtrip := decodePrefsJson (encodePrefsJson st1.prefs)
  unless roundtrip.language == .english && roundtrip.shortcut == .rightAlt &&
         roundtrip.removeDisfluencies == true && roundtrip.releaseTailMs == 250 do
    throw <| IO.userError "murmure-settings self-test: preferences JSON round-trip mismatch"

  -- 3. Verify `voiced` `hello` protocol v1 parser
  let sampleHello := "{\"id\":1,\"ok\":true,\"shared\":true,\"clients\":3,\"backend\":\"parakeet-tdt-0.6b-v3\",\"loaded\":true}"
  let vs := parseVoicedHello "/run/user/1000/voiced.sock" sampleHello 9
  unless vs.reachable && vs.shared && vs.clients == 3 && vs.loaded && vs.lastLatencyMs == 9 do
    throw <| IO.userError "murmure-settings self-test: voiced hello parser mismatch"

  let offline ← queryVoiced "/tmp/nonexistent-voiced-selftest.sock"
  unless !offline.reachable do
    throw <| IO.userError "murmure-settings self-test: missing socket must report unreachable"

  -- 4. Verify HarfBuzz triad shaping + CPU/Vulkan scene assembly in both Dark and Light modes
  let fonts ← KitFontBank.openDefault
  try
    for isDark in [true, false] do
      let spec := Ui.buildAppShellSpec { st0 with isDark } 1120 700
      let atlas0 : Text.GlyphAtlasCache := { pageWidth := 1024, pageHeight := 1024, pad := 1 }
      let (_, _, scene, hits, _) ← composeAppShellScene (toTreeShaper fonts) atlas0 1120 700 120 spec
      unless scene.size > 40 && hits.length >= 10 do
        throw <| IO.userError s!"murmure-settings self-test: scene under-populated (dark={isDark})"
  finally
    fonts.close
  IO.println "murmure-settings self-test: ok"

/-- Render deterministic Dark & Light golden PNGs (`--headless-golden` / `--headless-golden-suite`). -/
def renderGoldenPng (outPath : System.FilePath) (isDark : Bool) (wPx : Nat := 1120) (hPx : Nat := 700) : IO Unit := do
  let fonts ← KitFontBank.openDefault
  try
    let st : MurmureState := { isDark }
    let spec := Ui.buildAppShellSpec st wPx hPx
    renderShellGoldenToPng fonts wPx hPx 120 spec outPath
  finally
    fonts.close

/-- Pure event reducer for `Runtime.runWindow`. -/
private def stepWindowEvent (rt : Runtime.RuntimeState MurmureState)
    (app : MurmureState) (ev : Event) : MurmureState × Damage :=
  let sc := max 1 rt.wayland.scale120
  let full := some rt.viewportDeviceRect
  match ev with
  | .pointerLeave =>
    if app.hoveredHitId.isSome then ({ app with hoveredHitId := none }, full)
    else (app, none)
  | .pointerMove px py =>
    let lx : Int := (px * 120) / (sc : Int)
    let (lay', dragged) := app.shellLayout.onDividerDrag lx
    let hitSubX := px * (subPerPx * 120 / (sc : Int))
    let hitSubY := py * (subPerPx * 120 / (sc : Int))
    let hovered := (rt.hitRegions.find? (fun (_, r) => r.contains hitSubX hitSubY)).map (·.1)
    let changed := dragged || hovered != app.hoveredHitId
    ({ app with shellLayout := lay', hoveredHitId := hovered }, if changed then full else none)
  | .pointerButton px _ btn down =>
    if btn == 0x110 then
      let lx : Int := (px * 120) / (sc : Int)
      let (lay', usedDiv) := app.shellLayout.onDividerButton lx down 0
      if usedDiv then ({ app with shellLayout := lay' }, full)
      else ({ app with shellLayout := lay' }, none)
    else (app, none)
  | .activate hid =>
    if hid == topbarToggleHitId then
      ({ app with shellLayout := app.shellLayout.toggleSidebar }, full)
    else if hid >= 101 && hid <= 104 then
      let tab :=
        if hid == 101 then SettingsTab.general
        else if hid == 102 then SettingsTab.dictation
        else if hid == 103 then SettingsTab.daemon
        else SettingsTab.audio
      (selectTab app tab, full)
    else
      (stepControlClick app hid, full)
  | _ => (app, none)

/-- Interactive Wayland + Vulkan 1.3 preferences window loop (`Runtime.runWindow`). -/
def runInteractive : IO Unit := do
  let sockPath ← resolveVoicedSocketPath
  let prefs ← loadSavedPrefs
  let voiced0 ← queryVoiced sockPath "hello"
  let initSt : MurmureState := {
    isDark := true
    prefs := prefs
    voiced := if voiced0.reachable then voiced0 else { voiced0 with socketPath := sockPath }
  }
  let fonts ← KitFontBank.openDefault
  try
    let rcfg : Runtime.RuntimeConfig := { width := 1120, height := 700, title := "Murmure Preferences" }
    let rt0 ← Runtime.openWindowRuntime rcfg "murmure-settings" initSt
    let shaper := toTreeShaper fonts
    let pollFrame (rt : Runtime.RuntimeState MurmureState) : IO (MurmureState × Damage) := do
      if rt.app.dirtyConfig then
        savePrefsAtomically rt.app.prefs
        let v ← queryVoiced sockPath "hello"
        return ({ rt.app with dirtyConfig := false, voiced := if v.reachable then v else rt.app.voiced },
                some rt.viewportDeviceRect)
      return (rt.app, none)
    let viewFrame (rt : Runtime.RuntimeState MurmureState) :
        IO (Runtime.FrameView × List Runtime.ScrollRegion) := do
      let sc := max 1 rt.wayland.scale120
      let devW := rt.vulkan.width
      let devH := rt.vulkan.height
      let logW := max 320 ((devW * 120) / sc)
      let logH := max 240 ((devH * 120) / sc)
      let spec := Ui.buildAppShellSpec rt.app logW logH
      let fv ← composeAppShellScene shaper rt.atlas devW devH sc spec
      return (fv, [])
    let rtFinal ← Runtime.runWindow rt0 stepWindowEvent viewFrame (pollFrame := pollFrame)
    Runtime.shutdownRuntime rtFinal
  finally
    fonts.close

end MurmureSettings

def main (args : List String) : IO UInt32 := do
  match args with
  | ["--self-test"] =>
    MurmureSettings.runSelfTest
    return 0
  | ["--headless-golden", outPath] =>
    MurmureSettings.renderGoldenPng (System.FilePath.mk outPath) true
    return 0
  | ["--headless-golden", outPath, "--light"] =>
    MurmureSettings.renderGoldenPng (System.FilePath.mk outPath) false
    return 0
  | ["--headless-golden", outPath, "--dark"] =>
    MurmureSettings.renderGoldenPng (System.FilePath.mk outPath) true
    return 0
  | ["--headless-golden-suite", outDir] =>
    let dir := System.FilePath.mk outDir
    IO.FS.createDirAll dir
    MurmureSettings.renderGoldenPng (dir / "murmure_settings_dark.png") true
    MurmureSettings.renderGoldenPng (dir / "murmure_settings_light.png") false
    IO.println s!"Rendered Murmure Dark & Light goldens to {outDir}"
    return 0
  | _ =>
    MurmureSettings.runInteractive
    return 0
