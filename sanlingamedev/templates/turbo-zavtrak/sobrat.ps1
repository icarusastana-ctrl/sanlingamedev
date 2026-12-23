# Собирает игру «Турбо-Завтрак» нужного этапа в один файл. Это тот же сборщик, что sobrat.py,
# только для Windows без Python: PowerShell есть на каждом компьютере с Windows.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File sobrat.ps1 1 --set player=Али --set paint=cobalt
#   powershell -NoProfile -ExecutionPolicy Bypass -File sobrat.ps1 2 --iz turbo-zavtrak.html
#   powershell -NoProfile -ExecutionPolicy Bypass -File sobrat.ps1 4 --iz old.html --out new.html --set nitro=2
#   powershell -NoProfile -ExecutionPolicy Bypass -File sobrat.ps1 8 --iz turbo-zavtrak.html --dobavki moi.js
#
# Ключи и ответ такие же, как у sobrat.py. Код игры не трогает.

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$HERE = Split-Path -Parent $MyInvocation.MyCommand.Path
$LAST = 8
$ENGINE_TAG = '<script src="dvizhok.js"></script>'
$PULT_START = 'const GAME = {'
$LATER = '// ОТЛОЖЕНО до следующих этапов: '
$EXTRA_START = '// МОИ-ДОБАВКИ-НАЧАЛО'
$EXTRA_END = '// МОИ-ДОБАВКИ-КОНЕЦ'
$ORD = [System.StringComparison]::Ordinal
$NL = [string][char]10
# значение, которое точно не сломает игру: текст в кавычках, число или true/false
$RX_GOOD = New-Object System.Text.RegularExpressions.Regex('^("(?:[^"\\]|\\.)*"|''(?:[^''\\]|\\.)*''|-?\d+(\.\d+)?|true|false)$')
# строка пульта:   ключ: значение,   // пояснение
$RX_LINE = New-Object System.Text.RegularExpressions.Regex('^(\s*)(\w+)(:\s*)("(?:[^"\\]|\\.)*"|''(?:[^''\\]|\\.)*''|[^,/]*?)(\s*,?)(\s*)(//.*)?$')
$RX_NUMBER = New-Object System.Text.RegularExpressions.Regex('^-?\d+(\.\d+)?$')

function Stop-Build([string]$message) {
  [Console]::Error.WriteLine($message)
  exit 1
}

function Read-Text([string]$path) {
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { Stop-Build ('Нет файла: ' + $path) }
  $full = (Resolve-Path -LiteralPath $path).ProviderPath
  return [System.IO.File]::ReadAllText($full, (New-Object System.Text.UTF8Encoding($false))).Replace("`r`n", $NL)
}

function Get-StageFile([int]$number) {
  $found = Get-ChildItem -LiteralPath $HERE -File | Where-Object { $_.Name -match ('^' + $number + '-.*\.html$') } | Sort-Object Name | Select-Object -First 1
  if (-not $found) { Stop-Build ('Нет страницы этапа ' + $number + ' в папке ' + $HERE) }
  return $found.FullName
}

# длина как в Python: в буквах, а не в половинках эмодзи
function Get-Length([string]$s) {
  $n = $s.Length
  foreach ($c in $s.ToCharArray()) { if ([char]::IsHighSurrogate($c)) { $n-- } }
  return $n
}

# номера строк пульта: после «const GAME = {» и до «};»
function Get-PultBounds([string[]]$lines) {
  $start = -1
  for ($i = 0; $i -lt $lines.Length; $i++) { if ($lines[$i].Trim() -ceq $PULT_START) { $start = $i; break } }
  if ($start -lt 0) { return $null }
  for ($i = $start + 1; $i -lt $lines.Length; $i++) { if ($lines[$i].Trim() -ceq '};') { return @(($start + 1), $i) } }
  return $null
}

function New-Dict { return New-Object System.Collections.Specialized.OrderedDictionary }

function Get-PultValues([string]$text) {
  $lines = $text.Split([char]10)
  $bounds = Get-PultBounds $lines
  $values = New-Dict
  if ($bounds) {
    for ($i = $bounds[0]; $i -lt $bounds[1]; $i++) {
      $line = $lines[$i]
      $m = $RX_LINE.Match($line)
      if ($m.Success -and -not $line.Trim().StartsWith('//', $ORD) -and $RX_GOOD.IsMatch($m.Groups[4].Value.Trim())) {
        $values[$m.Groups[2].Value] = $m.Groups[4].Value.Trim()
      }
    }
  }
  return ,$values
}

# настройки, отложенные до следующих этапов (строка «ОТЛОЖЕНО» под пультом)
function Get-LaterValues([string]$text) {
  $found = New-Dict
  foreach ($line in $text.Split([char]10)) {
    $t = $line.Trim()
    if ($t.StartsWith($LATER, $ORD)) {
      foreach ($pair in [System.Text.RegularExpressions.Regex]::Split($t.Substring($LATER.Length), ';\s+(?=\w+=)')) {
        $at = $pair.IndexOf('=', $ORD)
        if ($at -ge 0) {
          $v = $pair.Substring($at + 1)
          if ($RX_GOOD.IsMatch($v)) { $found[$pair.Substring(0, $at)] = $v } elseif ($found.Contains($pair.Substring(0, $at))) { $found.Remove($pair.Substring(0, $at)) }
        }
      }
      break
    }
  }
  return ,$found
}

# значение из --set: текстовые настройки берём в кавычки, числа и true/false оставляем как есть
function Get-Typed([string]$raw, [string]$sample) {
  $raw = $raw.Trim()
  if ($sample.StartsWith('"', $ORD) -or $sample.StartsWith("'", $ORD)) {
    return '"' + $raw.Trim([char]34, [char]39).Replace('\', '').Replace('"', "'") + '"'
  }
  if ($sample -ceq 'true' -or $sample -ceq 'false') {
    if ($raw -ceq 'true' -or $raw -ceq 'false') { return $raw }
    Stop-Build ('Значение «' + $raw + '» не подходит: здесь нужно true или false')
  }
  if ($RX_NUMBER.IsMatch($raw)) { return $raw }
  Stop-Build ('Значение «' + $raw + '» не подходит: здесь нужно число, например 1.3')
}

function Get-Extras([string]$text) {
  $a = $text.IndexOf($EXTRA_START, $ORD); $b = $text.IndexOf($EXTRA_END, $ORD)
  if ($a -lt 0 -or $b -lt $a) { return '' }
  return $text.Substring($a + $EXTRA_START.Length, $b - $a - $EXTRA_START.Length).Trim([char]10)
}

function Join-Pairs($dict) {
  $parts = New-Object System.Collections.Generic.List[string]
  foreach ($k in @($dict.Keys)) { $parts.Add([string]$k + '=' + [string]$dict[[object]$k]) }
  return ,$parts
}

# ---------- ключи ----------
$etapRaw = $null; $iz = $null; $out = 'turbo-zavtrak.html'; $dobavki = $null
$sets = New-Object System.Collections.Generic.List[string]
$rest = @($args | ForEach-Object { [string]$_ })
for ($i = 0; $i -lt $rest.Count; $i++) {
  $a = $rest[$i]
  if ($a.StartsWith('--', $ORD)) {
    $name = $a; $value = $null
    $eq = $a.IndexOf('=', $ORD)
    if ($eq -gt 0) { $name = $a.Substring(0, $eq); $value = $a.Substring($eq + 1) }
    elseif ($i + 1 -lt $rest.Count) { $i++; $value = $rest[$i] }
    else { Stop-Build ('После ключа ' + $a + ' нужно значение') }
    switch -CaseSensitive ($name) {
      '--iz' { $iz = $value }
      '--out' { $out = $value }
      '--set' { $sets.Add($value) }
      '--dobavki' { $dobavki = $value }
      default { Stop-Build ('Нет ключа ' + $name + '. Бывают: --iz, --out, --set, --dobavki') }
    }
  }
  elseif ($null -eq $etapRaw) { $etapRaw = $a }
  else { Stop-Build ('Лишнее слово в команде: ' + $a) }
}
$etap = 0
if (-not [int]::TryParse([string]$etapRaw, [ref]$etap)) { Stop-Build 'Напиши номер этапа: sobrat.ps1 1' }
if ($etap -lt 1 -or $etap -gt $LAST) { Stop-Build ('Этапы бывают от 1 до ' + $LAST) }

# ---------- сборка ----------
$page = Read-Text (Get-StageFile $etap)
$engine = (Read-Text (Join-Path $HERE 'dvizhok.js')).Trim()
$known = Get-PultValues (Read-Text (Get-StageFile $LAST))  # все настройки, какие бывают, с обычными значениями
if ($page.IndexOf($ENGINE_TAG, $ORD) -lt 0) { Stop-Build 'В странице этапа нет места для движка' }

$values = New-Dict; $mine = ''
if ($iz) {
  $old = Read-Text $iz
  $later0 = Get-LaterValues $old
  foreach ($k in @($later0.Keys)) { $values[[object]$k] = $later0[[object]$k] }
  $pult0 = Get-PultValues $old
  foreach ($k in @($pult0.Keys)) { $values[[object]$k] = $pult0[[object]$k] }
  $mine = Get-Extras $old
}
foreach ($item in $sets) {
  $eq = $item.IndexOf('=', $ORD)
  if ($eq -lt 0) { Stop-Build 'Пиши так: --set ключ=значение' }
  $key = $item.Substring(0, $eq).Trim()
  if (-not $known.Contains($key)) { Stop-Build ('Нет настройки «' + $key + '». Бывают: ' + (@($known.Keys) -join ', ')) }
  $values[[object]$key] = Get-Typed $item.Substring($eq + 1) ([string]$known[[object]$key])
}
foreach ($k in @($values.Keys)) { if (-not $known.Contains($k)) { $values.Remove($k) } }

# вписываем значения в пульт; чему на этом этапе места ещё нет, уходит в строку «ОТЛОЖЕНО»
$changed = New-Object System.Collections.Generic.List[string]
$lines = New-Object System.Collections.Generic.List[string]
$lines.AddRange([string[]]$page.Split([char]10))
$bounds = Get-PultBounds $lines.ToArray()
if (-not $bounds) { Stop-Build 'В странице этапа не найден блок GAME' }
$left = New-Dict
foreach ($k in @($values.Keys)) { $left[[object]$k] = $values[[object]$k] }
for ($i = $bounds[0]; $i -lt $bounds[1]; $i++) {
  $m = $RX_LINE.Match($lines[$i])
  if (-not $m.Success -or $lines[$i].Trim().StartsWith('//', $ORD)) { continue }
  $key = $m.Groups[2].Value
  if (-not $left.Contains($key)) { continue }
  $new = [string]$left[[object]$key]
  $left.Remove($key)
  if ($new -cne $m.Groups[4].Value.Trim()) { $changed.Add($key + '=' + $new) }
  # пояснение остаётся на своём месте, если значение не длиннее старого
  $pad = 0
  if ($m.Groups[7].Success) { $pad = [Math]::Max(1, (Get-Length $m.Groups[4].Value) + (Get-Length $m.Groups[6].Value) - (Get-Length $new)) }
  $lines[$i] = $m.Groups[1].Value + $key + $m.Groups[3].Value + $new + ',' + (' ' * $pad) + $m.Groups[7].Value
}
if ($left.Count -gt 0) { $lines.Insert($bounds[1] + 1, $LATER + ((Join-Pairs $left) -join '; ')) }
$page = [string]::Join($NL, $lines.ToArray())

if ($dobavki) { $mine = (Read-Text $dobavki).Trim([char]10) }
if ($mine.IndexOf($EXTRA_START, $ORD) -ge 0 -or $mine.IndexOf($EXTRA_END, $ORD) -ge 0 -or $mine.ToLowerInvariant().IndexOf('</script', $ORD) -ge 0) {
  Stop-Build 'В своих добавках не должно быть строк-меток и тега </script>'
}
if ($mine.Trim().Length -gt 0) {
  $start = $page.IndexOf($EXTRA_START, $ORD) + $EXTRA_START.Length
  $page = $page.Substring(0, $start) + $NL + $mine + $NL + $page.Substring($page.IndexOf($EXTRA_END, $ORD))
}

$at = $page.IndexOf($ENGINE_TAG, $ORD)
$page = $page.Substring(0, $at) + '<script>' + $NL + $engine + $NL + '    </script>' + $page.Substring($at + $ENGINE_TAG.Length)
$outFull = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine((Get-Location).ProviderPath, $out))
[System.IO.File]::WriteAllText($outFull, $page, (New-Object System.Text.UTF8Encoding($false)))

$kb = [Math]::Floor((Get-Item -LiteralPath $outFull).Length / 1024)
Write-Output ('Готово: ' + $out + ' (этап ' + $etap + ' из ' + $LAST + ', ' + $kb + ' КБ)')
Write-Output ('Пульт: ' + ((Join-Pairs (Get-PultValues $page)) -join ', '))
if ($changed.Count -gt 0) { Write-Output ('Не как в исходной игре: ' + ($changed -join ', ')) }
if ($left.Count -gt 0) { Write-Output ('Отложено до следующих этапов: ' + ((Join-Pairs $left) -join ', ')) }
if ($mine.Trim().Length -gt 0) { Write-Output ('Свои добавки: ' + $mine.Split([char]10).Length + ' строк') }
