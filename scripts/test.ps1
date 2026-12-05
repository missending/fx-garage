$lua = if ($env:LUA) { $env:LUA } else { 'lua' }
$root = Split-Path -Parent $PSScriptRoot
& $lua (Join-Path $root 'tests\run.lua')
exit $LASTEXITCODE
