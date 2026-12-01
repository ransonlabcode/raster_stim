param(
    [string]$Code = 'hSI.startGrab;',
    [int]$Port = 5011,
    [string]$KeyFile = 'C:\temp\mlkey.txt'
)

$listenerKey = (Get-Content -LiteralPath $KeyFile -Raw).Trim()
$commandBytes = [Text.Encoding]::UTF8.GetBytes($listenerKey + ' NOWAIT ' + $Code)
$sender = New-Object Net.Sockets.UdpClient
try {
    [void]$sender.Send($commandBytes, $commandBytes.Length, '127.0.0.1', $Port)
} finally {
    $sender.Close()
}
# Deliberately no Receive(): delivery and execution are checked separately.
