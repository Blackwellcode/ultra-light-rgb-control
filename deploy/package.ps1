# Builds the release zip: dist\UltraLightRgb-<version>-win-x64.zip with app\, install and uninstall
# scripts, example configuration, README and licence texts. Needs the .NET 8 SDK; no elevation.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
[xml]$proj = Get-Content (Join-Path $root 'src\UltraLightRgb\UltraLightRgb.csproj')
$version = ($proj.Project.PropertyGroup | Where-Object { $_.Version } | Select-Object -First 1).Version
if (-not $version) { throw 'Version not found in UltraLightRgb.csproj' }

$name = "UltraLightRgb-$version-win-x64"
$stage = Join-Path $root "dist\$name"
$zip = Join-Path $root "dist\$name.zip"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
if (Test-Path $zip) { Remove-Item $zip -Force }

foreach ($p in 'src\UltraLightRgb\UltraLightRgb.csproj', 'src\UltraLightRgb.Switch\UltraLightRgb.Switch.csproj') {
    dotnet publish (Join-Path $root $p) -c Release -o (Join-Path $stage 'app') -nologo -v q
    if ($LASTEXITCODE -ne 0) { throw "dotnet publish $p failed with exit code $LASTEXITCODE" }
}
# debug symbols are not needed to run it and only grow the download
Get-ChildItem (Join-Path $stage 'app') -Filter *.pdb | Remove-Item

Copy-Item (Join-Path $root 'deploy\install.ps1'), (Join-Path $root 'deploy\uninstall.ps1') $stage
Copy-Item (Join-Path $root 'devices.example.json') (Join-Path $stage 'app')
Copy-Item (Join-Path $root 'README.md'), (Join-Path $root 'LICENSE'), (Join-Path $root 'THIRD-PARTY-NOTICES.md') $stage
$stageLicenses = Join-Path $stage 'licenses'
New-Item -ItemType Directory -Path $stageLicenses -Force | Out-Null
Copy-Item -Path (Join-Path $root 'licenses\*') -Destination $stageLicenses -Recurse -Force

# Rewrite relative docs/ and image links in the staged copies only; repo files stay relative.
$repoBase = 'https://github.com/Blackwellcode/ultra-light-rgb-control'
$blobBase = "$repoBase/blob/main"
$rawBase = "$repoBase/raw/main"
$utf8NoBom = New-Object Text.UTF8Encoding($false)

$stagedReadme = Join-Path $stage 'README.md'
$readme = [IO.File]::ReadAllText($stagedReadme, $utf8NoBom)
$readme = $readme -replace 'src="(docs/images/[^"]+)"', ('src="' + $rawBase + '/$1"')
$readme = $readme -replace '!\[([^\]]*)\]\((docs/images/[^)]+)\)', ('![$1](' + $rawBase + '/$2)')
$readme = $readme -replace '\[([^\]]*)\]\((docs/[^)]+)\)', ('[$1](' + $blobBase + '/$2)')
$readme = $readme.Replace('](CHANGELOG.md)', "]($blobBase/CHANGELOG.md)").Replace('](../../releases', "]($repoBase/releases")
[IO.File]::WriteAllText($stagedReadme, $readme, $utf8NoBom)

$stagedExample = Join-Path $stage 'app\devices.example.json'
$example = [IO.File]::ReadAllText($stagedExample, $utf8NoBom)
$example = $example -replace '(?<![A-Za-z0-9_/:.-])(docs/[A-Za-z0-9_./-]*[A-Za-z0-9_-])', ($blobBase + '/$1')
[IO.File]::WriteAllText($stagedExample, $example, $utf8NoBom)

foreach ($req in 'LICENSE', 'THIRD-PARTY-NOTICES.md', 'licenses\LGPL-2.1.txt') {
    if (-not (Test-Path -LiteralPath (Join-Path $stage $req))) { throw "Missing in package stage: $req" }
}

Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
# published next to the zip; same format as sha256sum: "<hash>  <file name>"
$sums = Join-Path $root 'dist\SHA256SUMS'
# LF line ending: with CRLF, "sha256sum -c" on Linux or Git Bash reads the CR as part of the file name
[IO.File]::WriteAllText($sums, ('{0}  {1}' -f $hash, (Split-Path $zip -Leaf)) + "`n", (New-Object Text.ASCIIEncoding))
"zip=$zip"
"bytes=$((Get-Item $zip).Length)"
"sha256=$hash"
"sums=$sums"
