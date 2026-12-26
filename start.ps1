$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
$project = $PSScriptRoot
. (Join-Path $PSScriptRoot 'environment.ps1')
if (-not $tomcat) { throw '请将 CATALINA_HOME 指向 Tomcat 9 安装目录。' }
$baseDir = Join-Path $project 'target\tomcat-local'
$port = 18081
if (Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue) {
    Write-Host "端口 $port 已被占用。请先停止旧服务后再启动。"
    return
}

foreach ($requiredPath in @("$jdk\bin\java.exe", "$tomcat\bin\bootstrap.jar",
        "$tomcat\conf\server.xml", (Join-Path $project 'build.ps1'))) {
    if (-not (Test-Path -LiteralPath $requiredPath)) { throw "缺少启动文件：$requiredPath" }
}

& (Join-Path $project 'build.ps1')
if (-not (Test-Path -LiteralPath "$baseDir\conf\server.xml")) {
    New-Item -ItemType Directory -Path $baseDir -Force | Out-Null
    Copy-Item -LiteralPath "$tomcat\conf" -Destination (Join-Path $baseDir 'conf') -Recurse
}
$serverXml = Join-Path $baseDir 'conf\server.xml'
$serverConfig = [System.IO.File]::ReadAllText($serverXml)
$serverConfig = $serverConfig.Replace('port="8005"', 'port="18005"')
$serverConfig = $serverConfig.Replace('port="8080"', "port=`"$port`"")
$serverConfig = $serverConfig.Replace('port="18080"', "port=`"$port`"")
[System.IO.File]::WriteAllText($serverXml, $serverConfig, [System.Text.UTF8Encoding]::new($false))
foreach ($directory in @('webapps', 'logs', 'temp', 'work')) {
    New-Item -ItemType Directory -Path (Join-Path $baseDir $directory) -Force | Out-Null
}
Copy-Item -LiteralPath "$project\target\prepared-food-stock.war" -Destination "$baseDir\webapps\prepared-food-stock.war" -Force

$enteredPassword = $null
$passwordBuffer = [IntPtr]::Zero
$previousDbUser = $env:STOCK_DB_USER
$previousDbPassword = $env:STOCK_DB_PASSWORD
try {
    if ([string]::IsNullOrEmpty($env:STOCK_DB_PASSWORD)) {
        $enteredPassword = Read-Host '请输入 stock_app 的数据库密码' -AsSecureString
        $passwordBuffer = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($enteredPassword)
        $env:STOCK_DB_PASSWORD = [System.Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordBuffer)
    }
    if ([string]::IsNullOrEmpty($env:STOCK_DB_USER)) { $env:STOCK_DB_USER = 'stock_app' }
    & "$jdk\bin\java.exe" '-Dfile.encoding=UTF-8' '-Dstdout.encoding=UTF-8' '-Dstderr.encoding=UTF-8' -cp "$project\target\prepared-food-stock\WEB-INF\classes;$project\src\main\webapp\WEB-INF\lib\*" cn.edu.stock.util.DatabaseConnectionTest schema
    if ($LASTEXITCODE -ne 0) { throw '连接检查失败。请核对 stock_app 数据库密码、SQL Server 服务及数据库升级脚本，重新运行start.ps1。' }
    Write-Output "正在启动网站。保持此终端打开，访问 http://127.0.0.1:$port/prepared-food-stock/"
    $argsList = @(
        '-Dfile.encoding=UTF-8', '-Dstdout.encoding=UTF-8', '-Dstderr.encoding=UTF-8',
        "-Dcatalina.home=$tomcat",
        "-Dcatalina.base=$baseDir",
        "-Djava.io.tmpdir=$baseDir\temp",
        '-cp', "$tomcat\bin\bootstrap.jar;$tomcat\bin\tomcat-juli.jar",
        'org.apache.catalina.startup.Bootstrap', 'start'
    )
    & "$jdk\bin\java.exe" @argsList
    if ($LASTEXITCODE -ne 0) { throw "Tomcat 已退出，退出码：$LASTEXITCODE" }
} finally {
    $env:STOCK_DB_USER = $previousDbUser
    $env:STOCK_DB_PASSWORD = $previousDbPassword
    if ($passwordBuffer -ne [IntPtr]::Zero) {
        [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordBuffer)
    }
    if ($null -ne $enteredPassword) { $enteredPassword.Dispose() }
}
