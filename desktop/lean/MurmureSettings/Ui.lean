import LeanUI.Defs
import LeanUI.Style
import LeanUI.Layout
import LeanUI.Scene
import LeanUI.Kit.Theme
import LeanUI.Kit.Icons
import LeanUI.Kit.Selection
import LeanUI.Kit.SidebarTree
import LeanUI.Kit.AppShell
import MurmureSettings.State
/-!
# MurmureSettings.Ui — Declarative `LeanUI.Kit.AppShell` Preferences View (`0` FFI)
-/
namespace MurmureSettings.Ui

open LeanUI
open LeanUI.Kit
open LeanUI.Kit.Theme
open LeanUI.Kit.Icons
open LeanUI.Kit.SidebarTree
open LeanUI.Kit.AppShell
open MurmureSettings

private def labelNode (wPx hPx : Nat) (st : TextStyle) (txt : String) (clip : Bool := true) : WidgetNode :=
  let box := BoxStyle.row 0 |>.withFixedSize (pxToSub wPx) (pxToSub hPx)
  let box' := if clip then { box with clip := true } else box
  WidgetNode.text box' st.lineHeightSub [unshapedRun st txt]

private def symPad (x y : SubPx) : Edges := Edges.trbl y x y x

private def pillButton (wid : Nat) (wPx hPx : Nat) (bg borderCol fg : Color)
    (txt : String) (mono : Bool := false) (theme : Theme) : WidgetNode :=
  let tStyle : TextStyle :=
    if mono then
      { Theme.telemetryNumberText theme with
        sizeSub := pxToSub 12, lineHeightSub := pxToSub 16, weight := 500, color := fg }
    else
      { Theme.bodyText theme with
        sizeSub := pxToSub 12, lineHeightSub := pxToSub 16, weight := 500, color := fg }
  WidgetNode.rrect
    (BoxStyle.row 0
      |>.withPadding (symPad (pxToSub 10) (pxToSub 5))
      |>.withAlign .center
      |>.withJustify .center
      |>.withFixedSize (pxToSub wPx) (pxToSub hPx))
    bg
    (CornerRadii.uniform (pxToSub 7))
    (BorderStyle.uniform (pxToSub 1) borderCol)
    [WidgetNode.text (BoxStyle.row 0) (pxToSub 16) [unshapedRun tStyle txt]]
    (some wid)

private def togglePill (wid : Nat) (on : Bool) (theme : Theme) : WidgetNode :=
  let pal := theme.palette
  let bg := if on then withAlpha pal.accent (if theme.isDark then 0x38 else 0x24) else pal.elevatedSurface
  let bd := if on then pal.accent else pal.border
  let fg := if on then (if theme.isDark then pal.textStrong else pal.accent) else pal.textMuted
  let knobCol := if on then pal.accent else pal.textMuted
  let dot :=
    WidgetNode.rrect
      (BoxStyle.row 0 |>.withFixedSize (pxToSub 8) (pxToSub 8))
      knobCol
      (CornerRadii.uniform (pxToSub 4))
  let lbl : TextStyle :=
    { Theme.telemetryNumberText theme with
      sizeSub := pxToSub 11, lineHeightSub := pxToSub 14, weight := 600, color := fg }
  WidgetNode.rrect
    (BoxStyle.row (pxToSub 6)
      |>.withPadding (symPad (pxToSub 10) (pxToSub 5))
      |>.withAlign .center
      |>.withFixedSize (pxToSub 64) (pxToSub 26))
    bg
    (CornerRadii.uniform (pxToSub 13))
    (BorderStyle.uniform (pxToSub 1) bd)
    (if on then
      [WidgetNode.text (BoxStyle.row 0) (pxToSub 14) [unshapedRun lbl "ON"], dot]
     else
      [dot, WidgetNode.text (BoxStyle.row 0) (pxToSub 14) [unshapedRun lbl "OFF"]])
    (some wid)

private def settingRow (theme : Theme) (cardInnerW : Nat) (title desc : String)
    (control : WidgetNode) (controlW : Nat) (showBottomBorder : Bool := true) : WidgetNode :=
  let pal := theme.palette
  let textColW := cardInnerW - min (cardInnerW - 80) (controlW + 48)
  let titleSt : TextStyle :=
    { Theme.bodyText theme with
      sizeSub := pxToSub 13, lineHeightSub := pxToSub 18, weight := 500, color := pal.textStrong }
  let descSt : TextStyle :=
    { Theme.mutedText theme with
      sizeSub := pxToSub 12, lineHeightSub := pxToSub 16, weight := 400, color := pal.textMuted }
  let rowBody :=
    WidgetNode.box
      (BoxStyle.row (pxToSub 16)
        |>.withPadding (symPad (pxToSub 16) (pxToSub 10))
        |>.withAlign .center
        |>.withJustify .spaceBetween
        |>.withFixedSize (pxToSub cardInnerW) (pxToSub 54))
      [ WidgetNode.box
          (BoxStyle.col (pxToSub 2) |>.withFixedSize (pxToSub textColW) (pxToSub 36))
          [ labelNode textColW 18 titleSt title
          , labelNode textColW 16 descSt desc ]
      , control ]
  if showBottomBorder then
    WidgetNode.box
      (BoxStyle.col 0 |>.withFixedSize (pxToSub cardInnerW) (pxToSub 55))
      [ rowBody
      , WidgetNode.rrect
          (BoxStyle.row 0 |>.withFixedSize (pxToSub cardInnerW) (pxToSub 1))
          pal.borderSubtle
          CornerRadii.zero ]
  else
    rowBody

private def buildCard (theme : Theme) (cardW : Nat) (headerTitle : String)
    (rows : List WidgetNode) (bodyH : Nat) : WidgetNode :=
  let pal := theme.palette
  let hdrSt : TextStyle :=
    { Theme.mutedText theme with
      sizeSub := pxToSub 11, lineHeightSub := pxToSub 16, weight := 600, color := pal.textMuted }
  WidgetNode.box
    (BoxStyle.col (pxToSub 6) |>.withFixedSize (pxToSub cardW) (pxToSub (bodyH + 22)))
    [ labelNode cardW 16 hdrSt headerTitle
    , WidgetNode.rrect
        (BoxStyle.col 0 |>.withFixedSize (pxToSub cardW) (pxToSub bodyH))
        pal.surface
        (CornerRadii.uniform (pxToSub 10))
        (BorderStyle.uniform (pxToSub 1) pal.border)
        rows ]

def buildSidebarRows (st : MurmureState) (theme : Theme) : Array SidebarRow :=
  let pal := theme.palette
  let daemonDot : Option Color := some (if st.voiced.reachable then pal.success else pal.danger)
  annotateTreeRails #[
    { widgetId := 100
      id := "hdr:prefs"
      kind := .sectionHeader
      title := "PREFERENCES" },
    { widgetId := 101
      id := SettingsTab.general.id
      kind := .nav
      title := "General & Shortcut"
      icon := "microphone" },
    { widgetId := 102
      id := SettingsTab.dictation.id
      kind := .nav
      title := "Dictation & Vocab"
      icon := "waveform"
      badgeText := st.prefs.language.code.toUpper },
    { widgetId := 103
      id := SettingsTab.daemon.id
      kind := .nav
      title := "Voice Daemon"
      icon := "server"
      statusDot := daemonDot
      badge := some st.voiced.clients },
    { widgetId := 104
      id := SettingsTab.audio.id
      kind := .nav
      title := "Audio & Timers"
      icon := "clock"
      badgeText := s!"0.{st.prefs.prebufferTenths}s" },
    { widgetId := 105
      id := "hdr:runtime"
      kind := .sectionHeader
      title := "SHARED RUNTIME" },
    { widgetId := 106
      id := "info:model"
      kind := .item
      depth := 1
      title := st.voiced.backend
      icon := "sparkles"
      isRunning := st.voiced.reachable && st.voiced.loaded },
    { widgetId := 107
      id := "info:vocab"
      kind := .item
      depth := 1
      title := "vocabulary.txt"
      icon := "book"
      badge := some st.prefs.vocabCount },
    { widgetId := 108
      id := "footer:status"
      kind := .footer
      title := if st.voiced.reachable then "voiced · Connected" else "voiced · Offline"
      icon := "check"
      statusDot := daemonDot }
  ]

def buildStageWidget (st : MurmureState) (theme : Theme) (stageW stageH : Nat) : WidgetNode :=
  let pal := theme.palette
  let padX : Nat := 32
  let contentW : Nat := max 520 (min 760 (stageW - min (stageW - 200) (padX * 2)))

  -- 1. Aligned 35px topbar (`y = 0..34`, `1px` border at `y = 35` matching sidebar topbar!)
  let crumbSt : TextStyle :=
    { Theme.bodyText theme with
      sizeSub := pxToSub 13, lineHeightSub := pxToSub 18, weight := 600, color := pal.textStrong }
  let statusFg := if st.voiced.reachable then pal.success else pal.danger
  let statusBg := withAlpha statusFg (if theme.isDark then 0x22 else 0x18)
  let statusTxt :=
    if st.voiced.reachable then
      s!"voiced.sock · {st.voiced.lastLatencyMs} ms · {st.voiced.clients} clients"
    else
      "voiced.sock · unreachable"
  let topbar :=
    WidgetNode.box
      (BoxStyle.col 0 |>.withFixedSize (pxToSub stageW) (pxToSub 35))
      [ WidgetNode.box
          (BoxStyle.row (pxToSub 10)
            |>.withPadding (symPad (pxToSub 18) 0)
            |>.withAlign .center
            |>.withJustify .spaceBetween
            |>.withFixedSize (pxToSub stageW) (pxToSub 34)
            |>.withBg pal.header)
          [ labelNode 300 18 crumbSt ("Murmure  /  " ++ st.activeTab.title)
          , WidgetNode.box
              (BoxStyle.row (pxToSub 8) |>.withAlign .center)
              [ pillButton widPingVoiced 252 24 statusBg (withAlpha statusFg 0x55) statusFg statusTxt true theme
              , pillButton widThemeToggle 78 24 pal.elevatedSurface pal.border pal.textSecondary
                  (if theme.isDark then "Dark" else "Light") false theme ] ]
      , WidgetNode.rrect
          (BoxStyle.row 0 |>.withFixedSize (pxToSub stageW) (pxToSub 1))
          pal.borderSubtle
          CornerRadii.zero ]

  -- 2. Header banner (`Murmure Sovereign Dictation`)
  let h1St : TextStyle :=
    { Theme.headingText theme with
      sizeSub := pxToSub 20, lineHeightSub := pxToSub 26, weight := 600, color := pal.textStrong }
  let subSt : TextStyle :=
    { Theme.mutedText theme with
      sizeSub := pxToSub 13, lineHeightSub := pxToSub 18, weight := 400, color := pal.textSecondary }
  let hero :=
    WidgetNode.box
      (BoxStyle.row (pxToSub 14)
        |>.withAlign .center
        |>.withFixedSize (pxToSub contentW) (pxToSub 52))
      [ WidgetNode.rrect
          (BoxStyle.row 0 |>.withAlign .center |>.withJustify .center
            |>.withFixedSize (pxToSub 42) (pxToSub 42))
          (withAlpha pal.accent (if theme.isDark then 0x26 else 0x1A))
          (CornerRadii.uniform (pxToSub 11))
          (BorderStyle.uniform (pxToSub 1) (withAlpha pal.accent 0x55))
          [Icons.icon "waveform" pal.accent 18]
      , WidgetNode.box
          (BoxStyle.col (pxToSub 3) |>.withFixedSize (pxToSub (contentW - 60)) (pxToSub 46))
          [ labelNode (contentW - 60) 24 h1St "Murmure Preferences"
          , labelNode (contentW - 60) 18 subSt "Private on-device dictation shared across Orb, Scribe & Hyprland via voiced" ] ]

  -- 3. Card 1: Shortcut & Bilingual Language
  let p := st.prefs
  let card1 :=
    buildCard theme contentW "SHORTCUT & BILINGUAL MODEL"
      [ settingRow theme contentW
          "Push-to-talk & toggle shortcut"
          "Tap once for hands-free dictation, or hold to talk (Esc cancels)"
          (pillButton widShortcut 132 28 pal.elevatedSurface pal.borderStrong pal.textStrong p.shortcut.label true theme)
          132 true
      , settingRow theme contentW
          "Recognition language"
          "Automatic French + English code-switching with zero-latency language ID"
          (pillButton widLanguage 148 28 (withAlpha pal.accent (if theme.isDark then 0x26 else 0x16))
            pal.accent (if theme.isDark then pal.textStrong else pal.accent) p.language.label false theme)
          148 true
      , settingRow theme contentW
          "Restore clipboard after paste"
          "Preserves Wayland wl-clipboard selection immediately after text injection"
          (togglePill widRestoreClip p.restoreClipboard theme)
          64 false ]
      (55 + 55 + 54)

  -- 4. Card 2: Dictation Pipeline & Personal Vocabulary
  let card2 :=
    buildCard theme contentW "DICTATION PIPELINE & CLEANUP"
      [ settingRow theme contentW
          "Remove filler words (um, uh, euh)"
          "Strips hesitation tokens and immediate stutters before committing text"
          (togglePill widDisfluency p.removeDisfluencies theme)
          64 true
      , settingRow theme contentW
          "Stream completed chunks inline"
          "Types finished clauses live while you continue speaking long paragraphs"
          (togglePill widStreamInl p.streamInline theme)
          64 true
      , settingRow theme contentW
          "Convert spoken numbers & metrics"
          "Formats compound spoken quantities into crisp digits (twenty five -> 25)"
          (togglePill widNumbers p.convertNumbers theme)
          64 false ]
      (55 + 55 + 54)

  -- 5. Card 3: Shared `voiced` Unix Socket Telemetry (`Lilex` tabular `tnum`)
  let resLabel := if st.voiced.loaded then "Resident · Ready" else "Unloaded · Idle"
  let prebufStr := s!"0.{p.prebufferTenths}s · {p.releaseTailMs}ms tail"
  let card3 :=
    buildCard theme contentW "SHARED VOICED SOCKET & AUDIO BUFFERS"
      [ settingRow theme contentW
          ("Unix socket  " ++ st.voiced.socketPath)
          ("Engine: " ++ st.voiced.backend ++ "  ·  Shared clients: " ++ toString st.voiced.clients)
          (pillButton widWarmModel 154 28 statusBg (withAlpha statusFg 0x55) statusFg resLabel true theme)
          154 true
      , settingRow theme contentW
          "Warm mic pre-buffer & release tail"
          "Keeps capture ring-buffer warm for 5 min so speech onset has 0 ms clipping"
          (pillButton widPrebuffer 176 28 pal.elevatedSurface pal.border pal.textSecondary prebufStr true theme)
          176 false ]
      (55 + 54)

  let bodyAreaH := stageH - min (stageH - 100) 35
  WidgetNode.box
    (BoxStyle.col 0 |>.withFixedSize (pxToSub stageW) (pxToSub stageH))
    [ topbar
    , WidgetNode.box
        (BoxStyle.col (pxToSub 16)
          |>.withPadding (Edges.trbl (pxToSub 20) (pxToSub padX) (pxToSub 20) (pxToSub padX))
          |>.withFixedSize (pxToSub stageW) (pxToSub bodyAreaH))
        [hero, card1, card2, card3] ]

def buildAppShellSpec (st : MurmureState) (widthPx heightPx : Nat) : AppShellFrameSpec :=
  let theme := resolveTheme .operational (if st.isDark then .dark else .light) (frosted := true)
  let sbW := st.shellLayout.effectiveSidebarWidthPx
  let stageW := max 320 (widthPx - min widthPx sbW)
  let rows := buildSidebarRows st theme
  let topbar : SidebarTopbarConfig := {
    showToggle := true
    showBackForward := false
    showSearch := false
    showNew := false
  }
  { theme := theme
    layout := st.shellLayout
    topbar := topbar
    sidebarRows := rows
    sidebarSelection := st.sidebarSelection
    hoveredHitId := st.hoveredHitId
    spinnerPhase := st.spinnerPhase
    stageWidget := some (buildStageWidget st theme stageW heightPx) }

end MurmureSettings.Ui
