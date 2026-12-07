# Generates the SVG cards in ../assets used by README.md.
#
# Usage (from the repo root, in PowerShell):
#   powershell -ExecutionPolicy Bypass -File scripts/make-cards.ps1
#
# Edit the texts below (hero, $about, $sections, $rotLines, tech stack), run the script,
# then commit the changed files in assets/. Icon sources are downloaded once into
# scripts/.cache (ignored by git); delete that folder to fetch them again, e.g. after
# changing $stackIds.

param(
  [string]$OutDir = (Join-Path $PSScriptRoot '..\assets'),
  [string]$CacheDir = (Join-Path $PSScriptRoot '.cache')
)
$ErrorActionPreference = 'Stop'
$enc = New-Object Text.UTF8Encoding $false
function Save($name, $svg) { [IO.File]::WriteAllText((Join-Path $OutDir $name), $svg.Replace("`r`n", "`n"), $enc); "wrote $name" }

# tech stack icons, in display order (ids from https://skillicons.dev)
$stackIds = 'ts,astro,angular,html,css,js,nodejs,git,github,figma,vscode'

# download icon sources once
New-Item -ItemType Directory -Force $OutDir, $CacheDir | Out-Null
$sources = [ordered]@{
  'skill-1row.svg'   = "https://skillicons.dev/icons?i=$stackIds&perline=11"
  'skill-2row.svg'   = "https://skillicons.dev/icons?i=$stackIds&perline=6"
  'claude-color.svg' = 'https://unpkg.com/@lobehub/icons-static-svg@latest/icons/claude-color.svg'
  'openai.svg'       = 'https://unpkg.com/@lobehub/icons-static-svg@latest/icons/openai.svg'
  'gemini-color.svg' = 'https://unpkg.com/@lobehub/icons-static-svg@latest/icons/gemini-color.svg'
}
foreach ($k in $sources.Keys) {
  $f = Join-Path $CacheDir $k
  if (-not (Test-Path $f)) { Invoke-WebRequest -UseBasicParsing $sources[$k] -OutFile $f; "downloaded $k" }
}
$font = "'Segoe UI', Ubuntu, 'Helvetica Neue', Arial, sans-serif"
$mono = "Consolas, 'Fira Code', 'SF Mono', Menlo, monospace"
$bg = '#1a1b27'
$purple = '#bb9af7'; $blue = '#7aa2f7'; $pink = '#f7768e'; $amber = '#e0af68'; $cyan = '#7dcfff'; $green = '#9ece6a'

# ---------- shared pieces ----------
function Style([string]$extra = '') {
@"
  <style>
    .glow { animation: pulse 4s ease-in-out infinite; }
    @keyframes pulse { 0%, 100% { opacity: 1; } 50% { opacity: .45; } }
    text { font-family: $font; }
    .t { font-size: 20px; font-weight: 700; fill: #e6edf3; }
    .d { font-size: 14px; fill: #a9b1d6; }
    .m { font-family: $mono; }
    .lbl { font-size: 12px; font-weight: 700; letter-spacing: 2px; fill: #565f89; }
$extra
    /* text that sits on the page background, not on a card: dark text on GitHub's light theme */
    .ot { fill: #e6edf3; }
    .od { fill: #a9b1d6; }
    @media (prefers-color-scheme: light) { .ot { fill: #1f2328; } .od { fill: #57606a; } }
  </style>
"@
}

# card background: dark fill, corner glow, gradient border
function Frame([int]$x, [int]$y, [int]$w, [int]$h, [string]$acc, [string]$acc2, [string]$id = '') {
  if (-not $acc2) { $acc2 = $acc }
  $iw = $w - 2; $ih = $h - 2; $x1 = $x + 1; $y1 = $y + 1
@"
  <defs>
    <linearGradient id="lk-b$id" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="$acc" stop-opacity=".9"/>
      <stop offset=".45" stop-color="$acc2" stop-opacity=".2"/>
      <stop offset="1" stop-color="#ffffff" stop-opacity=".06"/>
    </linearGradient>
    <radialGradient id="lk-g$id" cx="1" cy="0" r="1">
      <stop offset="0" stop-color="$acc2" stop-opacity=".2"/>
      <stop offset=".65" stop-color="$acc2" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect x="$x1" y="$y1" width="$iw" height="$ih" rx="16" fill="$bg"/>
  <rect x="$x1" y="$y1" width="$iw" height="$ih" rx="16" fill="url(#lk-g$id)" class="glow"/>
  <rect x="$x1" y="$y1" width="$iw" height="$ih" rx="16" fill="none" stroke="url(#lk-b$id)" stroke-width="1.5"/>
"@
}

# rounded icon tile with a 24x24 stroke icon centred in it
function Tile([int]$x, [int]$y, [int]$s, [string]$acc, [string]$icon) {
  $is = $s / 2; $sc = $is / 24; $o = ($s - $is) / 2; $sw = 2 / $sc; $r = [Math]::Round($s / 4)
  "<rect x=`"$x`" y=`"$y`" width=`"$s`" height=`"$s`" rx=`"$r`" fill=`"$acc`" fill-opacity=`".14`" stroke=`"$acc`" stroke-opacity=`".35`"/>" +
  "<g transform=`"translate($($x + $o) $($y + $o)) scale($sc)`" fill=`"none`" stroke=`"$acc`" stroke-width=`"$sw`" stroke-linecap=`"round`" stroke-linejoin=`"round`">$icon</g>"
}

# embed a downloaded SVG as a nested <svg> at the given box
function Nest([string]$svg, [double]$x, [double]$y, [double]$w, [double]$h) {
  $vb = [regex]::Match($svg, 'viewBox="([^"]+)"').Groups[1].Value
  $open = [regex]::Match($svg, '<svg[^>]*>')
  $inner = $svg.Substring($open.Index + $open.Length)
  $inner = $inner.Substring(0, $inner.LastIndexOf('</svg>'))
  $inner = $inner -replace '<title>[^<]*</title>', ''
  # keep a fill set on the outer <svg> (e.g. the OpenAI logo's colour), the paths inherit it
  $fill = [regex]::Match($open.Value, '\sfill="([^"]+)"')
  $fa = if ($fill.Success) { " fill=`"$($fill.Groups[1].Value)`"" } else { '' }
  "<svg x=`"$x`" y=`"$y`" width=`"$w`" height=`"$h`" viewBox=`"$vb`"$fa>$inner</svg>"
}
function VbRatio([string]$svg) { $p = [regex]::Match($svg, 'viewBox="([^"]+)"').Groups[1].Value -split '[\s,]+'; [double]$p[2] / [double]$p[3] }

$icons = @{
  bot    = '<path d="M12 8V4H8"/><rect x="4" y="8" width="16" height="12" rx="2"/><path d="M2 14h2"/><path d="M20 14h2"/><path d="M15 13v2"/><path d="M9 13v2"/>'
  code   = '<polyline points="16 18 22 12 16 6"/><polyline points="8 6 2 12 8 18"/>'
  pen    = '<path d="m12 19 7-7 3 3-7 7-3-3z"/><path d="m18 13-1.5-7.5L2 2l3.5 14.5L13 18l5-5z"/><path d="m2 2 7.586 7.586"/><circle cx="11" cy="11" r="2"/>'
  zap    = '<polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"/>'
  user   = '<path d="M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/>'
  layers = '<polygon points="12 2 2 7 12 12 22 7 12 2"/><polyline points="2 17 12 22 22 17"/><polyline points="2 12 12 17 22 12"/>'
  chart  = '<path d="M3 3v18h18"/><path d="M18 17V9"/><path d="M13 17V5"/><path d="M8 17v-3"/>'
  pulse  = '<polyline points="22 12 18 12 15 21 9 3 6 12 2 12"/>'
}

# ---------- About me cards (canvas has transparent padding so wrapped cards keep a gap) ----------
$about = @(
  @{ file = 'about-ai.svg'; acc = $purple; title = 'AI automation'; icon = $icons.bot
     lines = @('I bring <h>AI</h> into real workflows: automations,', 'integrations and tools that take repetitive', 'work off people''s hands.') },
  @{ file = 'about-web.svg'; acc = $blue; title = 'Web apps'; icon = $icons.code
     lines = @('I build web applications with <h>Angular</h> and', '<h>TypeScript</h>, with clean structure and code', 'that is easy to maintain and grow.') },
  @{ file = 'about-design.svg'; acc = $pink; title = 'Design to code'; icon = $icons.pen
     lines = @('I turn <h>Figma</h> designs into clean, responsive UI', 'that looks right on every screen, down to', 'the last pixel.') },
  @{ file = 'about-simpler.svg'; acc = $amber; title = 'Making work simpler'; icon = $icons.zap
     lines = @('I look for slow, manual tasks and use <h>code</h>', 'to make everyday work faster, simpler and', 'less error-prone.') }
)
function AboutCard($c, [int]$x, [int]$y, [int]$w, [string]$id) {
  $tsp = ''; $ly = $y + 112
  foreach ($l in $c.lines) { $tsp += "<tspan x=`"$($x + 28)`" y=`"$ly`">" + ($l -replace '<h>', "<tspan fill=`"$($c.acc)`" font-weight=`"600`">" -replace '</h>', '</tspan>') + '</tspan>'; $ly += 22 }
  (Frame $x $y $w 180 $c.acc $null $id) + "`n  " + (Tile ($x + 28) ($y + 26) 48 $c.acc $c.icon) +
  "`n  <text x=`"$($x + 92)`" y=`"$($y + 57)`" class=`"t`">$($c.title)</text>`n  <text class=`"d`">$tsp</text>`n"
}
$aboutLabel = (($about | ForEach-Object { $_.title + ': ' + (($_.lines -join ' ') -replace '</?h>', '') }) -join ' ')
$grid = ''; $stack = ''
for ($i = 0; $i -lt 4; $i++) {
  $grid += AboutCard $about[$i] (($i % 2) * 428) ([Math]::Floor($i / 2) * 196) 412 "$i"
  $stack += AboutCard $about[$i] 0 ($i * 196) 420 "$i"
}
Save 'about.svg' @"
<svg xmlns="http://www.w3.org/2000/svg" width="840" height="376" viewBox="0 0 840 376" role="img" aria-label="$aboutLabel">
$(Style)
$grid</svg>
"@
Save 'about-mobile.svg' @"
<svg xmlns="http://www.w3.org/2000/svg" width="420" height="768" viewBox="0 0 420 768" role="img" aria-label="$aboutLabel">
$(Style)
$stack</svg>
"@
# ---------- section headers ----------
$sections = @(
  @{ file = 'section-about.svg'; acc = $purple; title = 'About me'; icon = $icons.user },
  @{ file = 'section-stack.svg'; acc = $blue; title = 'Tech stack'; icon = $icons.layers },
  @{ file = 'section-stats.svg'; acc = $cyan; title = 'GitHub stats'; icon = $icons.chart },
  @{ file = 'section-snake.svg'; acc = $green; title = 'Snake eating my contributions'; icon = $icons.pulse }
)
foreach ($s in $sections) {
  Save $s.file @"
<svg xmlns="http://www.w3.org/2000/svg" width="420" height="76" viewBox="0 0 420 76" role="img" aria-label="$($s.title)">
$(Style)
  <!-- the top 40px are the gap to the previous section, so README needs no <br> spacers -->
  $(Tile 1 40 36 $s.acc $s.icon)
  <text x="50" y="65" class="t ot" style="font-size:20px">$($s.title)</text>
</svg>
"@
}

# ---------- hero ----------
$rotLines = @('AI automation that saves time', 'Angular + TypeScript', 'From Figma design to production', 'Code that makes work simpler')
function RotStyle {
@"
    .rot { opacity: 0; animation: rot 12s ease-in-out infinite; }
    .r2 { animation-delay: 3s; } .r3 { animation-delay: 6s; } .r4 { animation-delay: 9s; }
    @keyframes rot { 0% { opacity: 0; transform: translateY(6px); } 5%, 21% { opacity: 1; transform: translateY(0); } 25%, 100% { opacity: 0; transform: translateY(-6px); } }
    .caret { animation: blink 1s step-end infinite; }
    @keyframes blink { 50% { fill-opacity: 0; } }
    .hi { font-weight: 800; }
    .sub { font-weight: 700; fill: url(#lk-tg); }
"@
}
function RotText([int]$x, [int]$y, [int]$size) {
  $out = "<text x=`"$x`" y=`"$y`" class=`"m`" style=`"font-size:$($size)px`" fill=`"$purple`">&gt;</text>"
  $i = 1
  foreach ($l in $rotLines) {
    $t = $l.Replace('+', '+')
    $out += "<text x=`"$($x + [int]($size * 1.2))`" y=`"$y`" class=`"m rot r$i od`" style=`"font-size:$($size)px`">$t<tspan class=`"caret`" fill=`"$purple`">&#9612;</tspan></text>"
    $i++
  }
  $out
}
$tg = "<defs><linearGradient id=`"lk-tg`" x1=`"0`" y1=`"0`" x2=`"1`" y2=`"0`"><stop offset=`"0`" stop-color=`"$purple`"/><stop offset=`"1`" stop-color=`"$blue`"/></linearGradient></defs>"
$heroLabel = "Hi, I'm Luka. Master of Software Engineering, building AI automations and web apps that make work simpler."

$term = @"
  <rect x="500" y="32" width="310" height="196" rx="12" fill="#16161e" stroke="#2f334d"/>
  <circle cx="520" cy="51" r="5" fill="$pink"/><circle cx="537" cy="51" r="5" fill="$amber"/><circle cx="554" cy="51" r="5" fill="$green"/>
  <text x="655" y="55" class="m" style="font-size:11px" fill="#565f89" text-anchor="middle">~/luka</text>
  <line x1="500" y1="68" x2="810" y2="68" stroke="#2f334d"/>
  <text class="m" style="font-size:13px" fill="#a9b1d6">
    <tspan x="520" y="92"><tspan fill="$green">$</tspan> whoami</tspan>
    <tspan x="520" y="111">luka &#183; software engineer</tspan>
    <tspan x="520" y="137"><tspan fill="$green">$</tspan> cat focus.txt</tspan>
    <tspan x="536" y="157" fill="$purple">AI automation</tspan>
    <tspan x="536" y="175" fill="$blue">Web apps</tspan>
    <tspan x="536" y="193" fill="$pink">Design to code</tspan>
    <tspan x="536" y="211" fill="$amber">Making work simpler</tspan>
  </text>
  <circle cx="525" cy="153" r="3" fill="$purple"/><circle cx="525" cy="171" r="3" fill="$blue"/><circle cx="525" cy="189" r="3" fill="$pink"/><circle cx="525" cy="207" r="3" fill="$amber"/>
"@

Save 'hero.svg' @"
<svg xmlns="http://www.w3.org/2000/svg" width="840" height="203" viewBox="0 0 840 203" role="img" aria-label="$heroLabel">
$(Style (RotStyle))
$tg
<g transform="translate(0 -26)">
  <text x="2" y="92" class="hi ot" style="font-size:40px">Hi, I'm Luka <tspan>&#128075;</tspan></text>
  <text x="2" y="128" class="sub" style="font-size:18px">Master of Software Engineering</text>
  <text class="od" style="font-size:15px"><tspan x="2" y="160">Building AI automations and web apps</tspan><tspan x="2" y="182">that make work simpler.</tspan></text>
  $(RotText 2 218 15)
  <g transform="translate(28 0)">
$term
  </g>
</g>
</svg>
"@

Save 'hero-mobile.svg' @"
<svg xmlns="http://www.w3.org/2000/svg" width="420" height="172" viewBox="0 0 420 172" role="img" aria-label="$heroLabel">
$(Style (RotStyle))
$tg
<g transform="translate(0 -36)">
  <text x="2" y="72" class="hi ot" style="font-size:32px">Hi, I'm Luka <tspan>&#128075;</tspan></text>
  <text x="2" y="106" class="sub" style="font-size:17px">Master of Software Engineering</text>
  <text class="od" style="font-size:15px"><tspan x="2" y="138">Building AI automations and web apps</tspan><tspan x="2" y="160">that make work simpler.</tspan></text>
  $(RotText 2 200 14)
</g>
</svg>
"@

# ---------- tech stack ----------
$sk1 = Get-Content -Raw (Join-Path $CacheDir 'skill-1row.svg')
$sk2 = Get-Content -Raw (Join-Path $CacheDir 'skill-2row.svg')
$logo = @{
  claude = Get-Content -Raw (Join-Path $CacheDir 'claude-color.svg')
  openai = (Get-Content -Raw (Join-Path $CacheDir 'openai.svg')) -replace 'fill="currentColor"', 'fill="#ffffff"'
  gemini = Get-Content -Raw (Join-Path $CacheDir 'gemini-color.svg')
}
$ai = @(@{ k = 'claude'; n = 'Claude'; c = '#d97757' }, @{ k = 'openai'; n = 'OpenAI'; c = '#10a37f' }, @{ k = 'gemini'; n = 'Gemini'; c = '#4796e3' })
function Chips([int]$x, [int]$y, [int]$w, [int]$h, [int]$gap, [int]$logoSize, [int]$fs) {
  $out = ''
  foreach ($a in $ai) {
    $ly = $y + ($h - $logoSize) / 2
    $out += "<rect x=`"$x`" y=`"$y`" width=`"$w`" height=`"$h`" rx=`"12`" fill=`"$bg`"/>"
    $out += "<rect x=`"$x`" y=`"$y`" width=`"$w`" height=`"$h`" rx=`"12`" fill=`"$($a.c)`" fill-opacity=`".12`" stroke=`"$($a.c)`" stroke-opacity=`".45`"/>"
    $out += (Nest $logo[$a.k] ($x + 14) $ly $logoSize $logoSize)
    $out += "<text x=`"$($x + 22 + $logoSize)`" y=`"$($y + $h / 2 + $fs * 0.36)`" style=`"font-size:$($fs)px;font-weight:600`" fill=`"#e6edf3`">$($a.n)</text>"
    $x += $w + $gap
  }
  $out
}
$stackLabel = 'Tech stack: TypeScript, Astro, Angular, HTML, CSS, JavaScript, Node.js, Git, GitHub, Figma, VS Code. AI tools: Claude, OpenAI, Gemini.'

$h1 = 54; $w1 = $h1 * (VbRatio $sk1)
Save 'stack.svg' @"
<svg xmlns="http://www.w3.org/2000/svg" width="840" height="175" viewBox="0 0 840 175" role="img" aria-label="$stackLabel">
$(Style)
  <text x="2" y="9" class="lbl">LANGUAGES &amp; FRAMEWORKS</text>
  $(Nest $sk1 0 23 $w1 $h1)
  <text x="2" y="115" class="lbl">AI TOOLS</text>
  $(Chips 1 128 160 46 14 24 15)
</svg>
"@

$w2 = 418; $h2 = $w2 / (VbRatio $sk2)
$aiY = [int](23 + $h2 + 36)
$mh = $aiY + 13 + 46
Save 'stack-mobile.svg' @"
<svg xmlns="http://www.w3.org/2000/svg" width="420" height="$mh" viewBox="0 0 420 $mh" role="img" aria-label="$stackLabel">
$(Style)
  <text x="2" y="9" class="lbl">LANGUAGES &amp; FRAMEWORKS</text>
  $(Nest $sk2 0 23 $w2 $h2)
  <text x="2" y="$aiY" class="lbl">AI TOOLS</text>
  $(Chips 1 ($aiY + 13) 132 45 11 22 15)
</svg>
"@
