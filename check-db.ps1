$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
$DatabaseUser = if ($env:STOCK_DB_USER) { $env:STOCK_DB_USER } else { 'stock_app' }
$project = $PSScriptRoot
. (Join-Path $PSScriptRoot 'environment.ps1')
$jdbcJar = Join-Path $project 'src\main\webapp\WEB-INF\lib\mssql-jdbc-13.6.0.jre11.jar'
$source = Join-Path $project 'src\main\java\cn\edu\stock\util\DatabaseConnectionTest.java'
$testClasses = Join-Path $project 'target\connection-test'

foreach ($requiredPath in @("$jdk\bin\javac.exe", "$jdk\bin\java.exe", $jdbcJar, $source)) {
    if (-not (Test-Path -LiteralPath $requiredPath)) {
        throw "缺少测试文件：$requiredPath"
    }
}

New-Item -ItemType Directory -Path $testClasses -Force | Out-Null
& "$jdk\bin\javac.exe" -encoding UTF-8 --release 17 -cp $jdbcJar -d $testClasses $source
if ($LASTEXITCODE -ne 0) { throw '数据库测试程序编译失败' }

$databasePassword = Read-Host "请输入 $DatabaseUser 的数据库密码" -AsSecureString
$passwordBuffer = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($databasePassword)
$previousDbUser = $env:STOCK_DB_USER
$previousDbPassword = $env:STOCK_DB_PASSWORD
try {
    $env:STOCK_DB_USER = $DatabaseUser
    $env:STOCK_DB_PASSWORD = [System.Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordBuffer)
    & "$jdk\bin\java.exe" '-Dfile.encoding=UTF-8' '-Dstdout.encoding=UTF-8' '-Dstderr.encoding=UTF-8' -cp "$testClasses;$jdbcJar" cn.edu.stock.util.DatabaseConnectionTest
    if ($LASTEXITCODE -ne 0) { throw '数据库连接测试失败，请查看上方错误信息' }
} finally {
    $env:STOCK_DB_USER = $previousDbUser
    $env:STOCK_DB_PASSWORD = $previousDbPassword
    [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordBuffer)
    $databasePassword.Dispose()
}
