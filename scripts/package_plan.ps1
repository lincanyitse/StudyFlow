[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$SourceDir,
    [string]$Output,
    [string]$StartDate,
    [string]$ReminderTime,
    [string]$Title,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

if (-not (Test-Path -LiteralPath $SourceDir -PathType Container)) {
    Write-Error "源目录不存在：$SourceDir"
}
$resolvedSource = (Resolve-Path -LiteralPath $SourceDir).Path
$folderName = Split-Path -Leaf $resolvedSource
if ([string]::IsNullOrWhiteSpace($Output)) {
    $Output = Join-Path (Split-Path -Parent $resolvedSource) "$folderName.zip"
}
if ([string]::IsNullOrWhiteSpace($Title)) {
    $Title = $folderName
}
$Output = [System.IO.Path]::GetFullPath($Output)

if (-not [string]::IsNullOrWhiteSpace($StartDate)) {
    if ($StartDate -notmatch '^\d{4}-\d{2}-\d{2}$') {
        Write-Error "StartDate 必须是 YYYY-MM-DD：$StartDate"
    }
    try {
        [void][DateTime]::ParseExact($StartDate, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
    } catch {
        Write-Error "不存在的日期：$StartDate"
    }
}
if (-not [string]::IsNullOrWhiteSpace($ReminderTime)) {
    if ($ReminderTime -notmatch '^([01]\d|2[0-3]):[0-5]\d$') {
        Write-Error "ReminderTime 必须是 HH:mm（24 小时制）：$ReminderTime"
    }
}
if ((Test-Path -LiteralPath $Output) -and -not $Force) {
    Write-Error "输出文件已存在：$Output（如需覆盖请加 -Force）"
}

$files = @(Get-ChildItem -LiteralPath $resolvedSource -Recurse -File -Force | Where-Object {
    $rel = $_.FullName.Substring($resolvedSource.Length).TrimStart('\', '/')
    $parts = $rel -split '[\\/]'
    -not ($parts -contains '__MACOSX') -and
    -not ($parts -contains '.git') -and
    $_.Name -ne '.DS_Store' -and
    $_.Name -ne 'Thumbs.db' -and
    -not $_.Name.StartsWith('._')
})

if ($files.Count -eq 0) { Write-Error '源目录为空' }
if ($files.Count -gt 50) { Write-Error '目录内文件不能超过 50 个' }

$totalBytes = 0L
$relativePaths = [ordered]@{}
foreach ($file in $files) {
    $rel = $file.FullName.Substring($resolvedSource.Length).TrimStart('\', '/') -replace '\\', '/'
    if (($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        Write-Error "不允许包含符号链接：$rel"
    }
    if ($file.Extension -ieq '.zip') {
        Write-Error "不允许嵌套 zip：$rel"
    }
    if ($file.Length -gt 256KB) {
        Write-Error "单个文件不能超过 256 KB：$rel"
    }
    $totalBytes += $file.Length
    if ($totalBytes -gt 2MB) { Write-Error '目录总大小不能超过 2 MB' }
    $relativePaths[$rel] = $file.FullName
}

function Read-Utf8File([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        return [Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
    }
    $strict = New-Object Text.UTF8Encoding($false, $true)
    try { return $strict.GetString($bytes) } catch { Write-Error "文件不是有效的 UTF-8：$Path" }
}

function Get-RowValue($Row, [string[]]$Names) {
    foreach ($name in $Names) {
        $prop = $Row.PSObject.Properties[$name]
        if ($null -ne $prop -and $null -ne $prop.Value -and "$($prop.Value)".Trim().Length -gt 0) {
            return "$($prop.Value)".Trim()
        }
    }
    return ''
}

$hasRootPlan = $false
foreach ($key in $relativePaths.Keys) {
    if ($key -ieq 'plan.md' -or $key -ieq 'plan.csv') { $hasRootPlan = $true }
}
$generatedPlan = $null

if (-not $hasRootPlan -and (-not [string]::IsNullOrWhiteSpace($StartDate) -or -not [string]::IsNullOrWhiteSpace($ReminderTime))) {
    $csvCandidates = @($relativePaths.Keys | Where-Object {
        $_ -like '*.csv' -and ((Read-Utf8File $relativePaths[$_]) -split "`n")[0] -match '^(Day|day|date|日期),'
    })
    if ($csvCandidates.Count -eq 1) {
        $rows = @((Read-Utf8File $relativePaths[$csvCandidates[0]]) | ConvertFrom-Csv)
        $lines = @('---', "title: $Title")
        if (-not [string]::IsNullOrWhiteSpace($StartDate)) { $lines += "startDate: $StartDate" }
        if (-not [string]::IsNullOrWhiteSpace($ReminderTime)) { $lines += "reminderTime: `"$ReminderTime`"" }
        $lines += '---'
        $lines += ''
        $index = 0
        foreach ($row in $rows) {
            $index += 1
            $dayText = Get-RowValue $row @('Day', 'day', '天数')
            $day = if ($dayText) { [int]$dayText } else { $index }
            $topic = Get-RowValue $row @('主题', 'topic')
            $task = Get-RowValue $row @('核心任务', 'title', '任务')
            if ($topic -and $task -and $topic -ne $task) {
                $name = "$topic：$task"
            } elseif ($task) {
                $name = $task
            } else {
                $name = $topic
            }
            if (-not $name) { Write-Error "CSV 第 $($index + 1) 行缺少任务标题" }
            $item = "- [ ] Day $day · $name"
            $minutes = Get-RowValue $row @('minutes', '时长', '预计分钟')
            if ($minutes) { $item += "｜时长：$minutes" }
            $deliver = Get-RowValue $row @('成果', 'deliverable', '产出', '交付物')
            if ($deliver) { $item += "｜产出：$deliver" }
            $lines += $item
        }
        $generatedPlan = ($lines -join "`n") + "`n"
    }
}

if (-not $hasRootPlan -and -not $generatedPlan) {
    $mdTasks = @($relativePaths.Keys | Where-Object { $_ -match '\.(md|markdown)$' -and (Read-Utf8File $relativePaths[$_]) -match '(?m)^- \[ \]\s+\S' })
    $csvPlans = @($relativePaths.Keys | Where-Object { $_ -match '\.csv$' -and ((Read-Utf8File $relativePaths[$_]) -split "`n")[0] -match '^(Day|day|date|日期),' })
    if ($mdTasks.Count -eq 0 -and $csvPlans.Count -ne 1) {
        Write-Error '找不到唯一主计划；请添加 plan.md / plan.csv，或传入 -StartDate 从打卡 CSV 生成'
    }
}

$parent = Split-Path -Parent $Output
if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }

$stream = [IO.File]::Open($Output, [IO.FileMode]::CreateNew)
try {
    $archive = New-Object IO.Compression.ZipArchive($stream, [IO.Compression.ZipArchiveMode]::Create, $false, [Text.Encoding]::UTF8)
    try {
        foreach ($rel in ($relativePaths.Keys | Sort-Object)) {
            $entry = $archive.CreateEntry($rel, [IO.Compression.CompressionLevel]::Optimal)
            $entryStream = $entry.Open()
            try {
                $bytes = [IO.File]::ReadAllBytes($relativePaths[$rel])
                $entryStream.Write($bytes, 0, $bytes.Length)
            } finally { $entryStream.Dispose() }
        }
        if ($generatedPlan) {
            $entry = $archive.CreateEntry('plan.md', [IO.Compression.CompressionLevel]::Optimal)
            $entryStream = $entry.Open()
            try {
                $bytes = [Text.Encoding]::UTF8.GetBytes($generatedPlan)
                $entryStream.Write($bytes, 0, $bytes.Length)
            } finally { $entryStream.Dispose() }
        }
    } finally { $archive.Dispose() }
} catch {
    $stream.Dispose()
    Remove-Item -LiteralPath $Output -Force -ErrorAction SilentlyContinue
    throw
}
$stream.Dispose()

$count = $relativePaths.Count + $(if ($generatedPlan) { 1 } else { 0 })
$sizeKb = [math]::Round((Get-Item -LiteralPath $Output).Length / 1KB, 1)
Write-Output "已生成计划包：$Output（$sizeKb KB，含 $count 个文件）"
