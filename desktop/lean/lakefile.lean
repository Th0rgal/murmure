import Lake
open System Lake DSL

package «MurmureSettings» where
  leanOptions := #[⟨`autoImplicit, false⟩, ⟨`warningAsError, true⟩]
  moreLinkArgs := #[
    "-lwayland-client",
    "-lxkbcommon",
    "-lfreetype",
    "-lharfbuzz",
    "-lfontconfig",
    "-ldl"
  ]

require «lean-ui» from ".lake/packages/lean-ui/lean"

extern_lib libmurmure_voiced_c pkg := do
  let cDir := pkg.dir / ".." / "c"
  let leanIncludeDir ← getLeanIncludeDir
  let cc := (← IO.getEnv "LEAN_CC").getD "cc"
  let oFile ← buildO
    (pkg.buildDir / "c" / "murmure_voiced_ipc.o")
    (← inputTextFile <| cDir / "murmure_voiced_ipc.c")
    #["-I", leanIncludeDir.toString]
    #["-std=gnu11", "-O2", "-Wall", "-Wextra", "-Werror", "-fPIC"]
    cc
  buildStaticLib (pkg.staticLibDir / nameToStaticLib "murmure_voiced_c") #[oFile]

@[default_target]
lean_lib «MurmureSettings» where
  roots := #[`MurmureSettings]
  precompileModules := false

lean_lib «MurmureSettingsSpec» where
  roots := #[`MurmureSettings.Spec]
  precompileModules := false

lean_exe «murmure-settings» where
  root := `MurmureSettings.Main
  supportInterpreter := false
