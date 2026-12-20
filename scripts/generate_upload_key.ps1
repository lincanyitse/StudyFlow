$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$androidDir = Join-Path $repoRoot 'android'
$keystorePath = Join-Path $androidDir 'upload-keystore.jks'
$keyPropertiesPath = Join-Path $androidDir 'key.properties'
$alias = 'upload'

if ((Test-Path $keystorePath) -or (Test-Path $keyPropertiesPath)) {
    Write-Error "android/upload-keystore.jks 或 android/key.properties 已存在。为防止覆盖正式上传密钥，脚本已中止；如需重新生成请先手动移走旧文件并确认后果。"
}

function Get-FlutterJdkDir {
    $settingsPaths = @()
    if ($env:APPDATA) { $settingsPaths += (Join-Path $env:APPDATA '.flutter_settings') }
    if ($env:USERPROFILE) { $settingsPaths += (Join-Path $env:USERPROFILE '.flutter_settings') }
    foreach ($path in $settingsPaths) {
        if (Test-Path $path) {
            try {
                $settings = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
                $jdkDir = $settings.'jdk-dir'
                if ($jdkDir -is [string] -and $jdkDir.Trim().Length -gt 0) {
                    return $jdkDir
                }
            } catch {
                # Ignore unreadable settings and try the next location.
            }
        }
    }
    return $null
}

function Find-JavaHome {
    if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin\keytool.exe'))) {
        return $env:JAVA_HOME
    }
    $flutterJdk = Get-FlutterJdkDir
    if ($flutterJdk -and (Test-Path (Join-Path $flutterJdk 'bin\keytool.exe'))) {
        return $flutterJdk
    }
    $cmd = Get-Command keytool -ErrorAction SilentlyContinue
    if ($cmd) {
        return Split-Path -Parent (Split-Path -Parent $cmd.Source)
    }

    $patterns = @()
    if ($env:ProgramFiles) {
        $patterns += (Join-Path $env:ProgramFiles 'Eclipse Adoptium\jdk-*')
        $patterns += (Join-Path $env:ProgramFiles 'Microsoft\jdk-*')
        $patterns += (Join-Path $env:ProgramFiles 'Java\jdk-*')
        $patterns += (Join-Path $env:ProgramFiles 'Android\Android Studio\jbr')
    }
    if ($env:LOCALAPPDATA) {
        $patterns += (Join-Path $env:LOCALAPPDATA 'Programs\Android Studio\jbr')
    }
    foreach ($pattern in $patterns) {
        $candidates = @(Get-Item $pattern -ErrorAction SilentlyContinue | Sort-Object FullName -Descending)
        foreach ($candidate in $candidates) {
            if (Test-Path (Join-Path $candidate.FullName 'bin\keytool.exe')) {
                return $candidate.FullName
            }
        }
    }
    return $null
}

function Read-SecretText([string]$Prompt) {
    $secure = Read-Host -Prompt $Prompt -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try {
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    } finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
}

$javaHome = Find-JavaHome
if (-not $javaHome) {
    Write-Error "未找到 JDK。请安装 JDK 17+（或执行 flutter config --jdk-dir=<JDK路径>），或在已安装 JDK 的机器上运行本脚本生成后拷回 android/upload-keystore.jks。"
}
$keytool = Join-Path $javaHome 'bin\keytool.exe'
$env:JAVA_HOME = $javaHome
$env:PATH = (Join-Path $javaHome 'bin') + ';' + $env:PATH
Write-Host "使用 JDK：$javaHome"

Write-Host "使用 $keytool 生成 Upload Key（RSA 2048，有效期 10000 天）..."
Write-Host "接下来 keytool 会交互式询问密钥库密码、姓名/组织信息与密钥密码（直接回车则密钥密码与密钥库密码相同）。"
Write-Host "注意：确认判别名信息（...是否正确?）时必须输入英文 y 后回车，输入中文「是」会被当作未确认而重新提问。"
& $keytool -genkeypair -v -keystore $keystorePath -alias $alias -keyalg RSA -keysize 2048 -validity 10000
if ($LASTEXITCODE -ne 0) {
    if (Test-Path $keystorePath) { Remove-Item $keystorePath -Force }
    Write-Error "keytool 执行失败（退出码 $LASTEXITCODE）。"
}

$storePassword = Read-SecretText '请输入刚才设置的密钥库密码（用于写入本机 android/key.properties）'
$keyPassword = Read-SecretText '请输入密钥密码（若与密钥库密码相同请直接回车）'
if ([string]::IsNullOrEmpty($keyPassword)) {
    $keyPassword = $storePassword
}

$propertiesContent = @"
storeFile=upload-keystore.jks
storePassword=$storePassword
keyAlias=$alias
keyPassword=$keyPassword
"@
[System.IO.File]::WriteAllText($keyPropertiesPath, $propertiesContent + "`n", [System.Text.UTF8Encoding]::new($false))

$base64Path = Join-Path $env:TEMP 'studyflow-keystore-base64.txt'
$base64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($keystorePath))
[System.IO.File]::WriteAllText($base64Path, $base64, [System.Text.ASCIIEncoding]::new())
try {
    Set-Clipboard -Value $base64
    $clipboardNote = '（已复制到剪贴板）'
} catch {
    $clipboardNote = ''
}

Write-Host ''
Write-Host 'Upload Key 已生成：'
Write-Host "  密钥库：$keystorePath"
Write-Host "  配置：  $keyPropertiesPath（均已被 .gitignore 忽略，不会提交）"
Write-Host ''
Write-Host '请务必离线备份 upload-keystore.jks 与上述密码（如密码管理器 / 加密 U 盘）；丢失后将无法以同一签名更新应用。'
Write-Host "Base64 已写入仓库外的临时文件：$base64Path $clipboardNote"
Write-Host '请在 GitHub 仓库 Settings -> Secrets and variables -> Actions 中添加以下 Secrets：'
Write-Host '  ANDROID_KEYSTORE_BASE64   = 上述 Base64 内容'
Write-Host "  ANDROID_KEYSTORE_PASSWORD = 密钥库密码"
Write-Host "  ANDROID_KEY_ALIAS         = $alias"
Write-Host '  ANDROID_KEY_PASSWORD      = 密钥密码'
