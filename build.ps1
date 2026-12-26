$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'environment.ps1')
$project=$PSScriptRoot
$target=Join-Path $project 'target'
$app=Join-Path $target 'prepared-food-stock'
if (Test-Path -LiteralPath $app) {
    $resolvedProject = [System.IO.Path]::GetFullPath($project).TrimEnd('\') + '\'
    $resolvedApp = [System.IO.Path]::GetFullPath($app)
    if (-not $resolvedApp.StartsWith($resolvedProject, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw '构建目录不在工程目录内'
    }
    Remove-Item -LiteralPath $app -Recurse -Force
}
New-Item -ItemType Directory -Path "$app\WEB-INF\classes" -Force | Out-Null
Copy-Item -Path "$project\src\main\webapp\*" -Destination $app -Recurse -Force
$sources=Get-ChildItem -LiteralPath "$project\src\main\java" -Filter '*.java' -Recurse | ForEach-Object FullName
$compileClasspath="$project\lib\*;$project\src\main\webapp\WEB-INF\lib\*"
& "$jdk\bin\javac.exe" -encoding UTF-8 --release 21 -cp $compileClasspath -d "$app\WEB-INF\classes" $sources
if($LASTEXITCODE -ne 0){throw 'Java编译失败'}
& "$jdk\bin\jar.exe" --create --file "$target\prepared-food-stock.war" -C $app .
if($LASTEXITCODE -ne 0){throw 'WAR打包失败'}
Write-Output "构建成功：$target\prepared-food-stock.war"
