param(
	[int]$Port = 8080,
	[switch]$Rebuild,
	[switch]$NoBrowser
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$webDir = Join-Path $root "dist\web"

if ($Rebuild -or -not (Test-Path (Join-Path $webDir "index.html"))) {
	& (Join-Path $root "build-web.ps1")
}

$mime = @{
	".html" = "text/html; charset=utf-8"
	".js"   = "application/javascript; charset=utf-8"
	".wasm" = "application/wasm"
	".pck"  = "application/octet-stream"
	".png"  = "image/png"
	".svg"  = "image/svg+xml"
	".ico"  = "image/x-icon"
	".json" = "application/json; charset=utf-8"
	".css"  = "text/css; charset=utf-8"
}

$url = "http://localhost:$Port/"
$baseFull = [System.IO.Path]::GetFullPath($webDir)
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $Port)
$listener.Start()
Write-Host "삼국지 침착전 로컬 웹 서버 실행 중: $url (종료: Ctrl+C)"

if (-not $NoBrowser) {
	Start-Process $url
}

try {
	while ($true) {
		$client = $listener.AcceptTcpClient()
		try {
			$stream = $client.GetStream()
			$reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::ASCII, $false, 4096, $true)
			$reqLine = $reader.ReadLine()
			if ([string]::IsNullOrEmpty($reqLine)) { continue }
			while (-not [string]::IsNullOrEmpty($reader.ReadLine())) {}
			$parts = $reqLine.Split(" ")
			$rawPath = if ($parts.Length -ge 2) { $parts[1].Split("?")[0] } else { "/" }
			$reqPath = [System.Uri]::UnescapeDataString($rawPath.TrimStart("/"))
			if ([string]::IsNullOrEmpty($reqPath)) { $reqPath = "index.html" }
			$fullPath = [System.IO.Path]::GetFullPath((Join-Path $webDir ($reqPath -replace "/", "\")))
			if ($fullPath.StartsWith($baseFull, [System.StringComparison]::OrdinalIgnoreCase) -and (Test-Path $fullPath -PathType Leaf)) {
				$ext = [System.IO.Path]::GetExtension($fullPath).ToLowerInvariant()
				$ct = if ($mime.ContainsKey($ext)) { $mime[$ext] } else { "application/octet-stream" }
				$info = [System.IO.FileInfo]::new($fullPath)
				$header = "HTTP/1.1 200 OK`r`nContent-Type: $ct`r`nContent-Length: $($info.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
				$hBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
				$stream.Write($hBytes, 0, $hBytes.Length)
				if ($parts[0] -ne "HEAD") {
					$fs = [System.IO.File]::OpenRead($fullPath)
					try { $fs.CopyTo($stream) } finally { $fs.Dispose() }
				}
			} else {
				$body = [System.Text.Encoding]::UTF8.GetBytes("404 Not Found")
				$header = "HTTP/1.1 404 Not Found`r`nContent-Type: text/plain; charset=utf-8`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n"
				$hBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
				$stream.Write($hBytes, 0, $hBytes.Length)
				$stream.Write($body, 0, $body.Length)
			}
			$stream.Flush()
		} catch {
		} finally {
			$client.Close()
		}
	}
} finally {
	$listener.Stop()
}
