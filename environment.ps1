$jdk = $env:JAVA_HOME
if (-not $jdk) {
    $compiler = Get-Command javac.exe -ErrorAction SilentlyContinue
    if ($compiler) { $jdk = Split-Path (Split-Path $compiler.Source) }
    if (-not $jdk -or -not (Test-Path "$jdk\bin\jar.exe")) {
        $jdk = (Get-ChildItem "$env:ProgramFiles\Java" -Directory -Filter "jdk-*" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
    }
}
if (-not $jdk -or -not (Test-Path "$jdk\bin\javac.exe")) { throw '请将 JAVA_HOME 指向 JDK 21 或更高版本的安装目录。' }
$tomcat = $env:CATALINA_HOME
if (-not $tomcat) {
    $tomcat = @("$PSScriptRoot\tomcat","C:\tomcat9") + @(Get-ChildItem -Path 'D:\apache-tomcat-9*\apache-tomcat-9*','C:\apache-tomcat-9*' -Directory -ErrorAction SilentlyContinue | ForEach-Object FullName) | Where-Object { Test-Path "$_\bin\bootstrap.jar" } | Select-Object -First 1
}