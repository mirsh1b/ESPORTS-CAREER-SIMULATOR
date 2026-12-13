extends RefCounted

# A per-launch, local UX entitlement. Never consult a password, a remember
# file, a game save or a display name. No grant file, port or network service.
# The Windows supervisor already exists for every launched game. Its command
# contains code and a numeric parent PID only; it creates the nonce in memory.
static func prepare(launcher_pid: int) -> String:
	return """try {
        $dmParent=%d
        $dmNonce=[Guid]::NewGuid().ToString('N')
        $dmSha=[Security.Cryptography.SHA256]::Create()
        $env:FTL_DM_ONCE=[BitConverter]::ToString($dmSha.ComputeHash([Text.Encoding]::UTF8.GetBytes($dmNonce))).Replace('-','')
        $dmSha.Dispose()
    } catch { $env:FTL_DM_ONCE=$null }
""" % launcher_pid

# Only after Start-Process succeeded: bind the encrypted capability to the
# three live processes, including each start time to preclude PID reuse.
# Consume a single AutoReset signal. The mapping is local to this Windows
# session and expires even if the child never supports or requests it.
const ISSUE := """
    try {
        if ($env:FTL_DM_ONCE -cmatch '^[0-9A-F]{64}$') {
            Add-Type -AssemblyName System.Security
            $dmApp=Get-Process -Id $dmParent
            $dmBridge=Get-Process -Id $PID
            $dmNames='Local\\FTL.Measure.'+$env:FTL_DM_ONCE
            $dmScope='ftl:dm:1|{0}|{1}|{2}|{3}|{4}|{5}' -f $dmApp.Id,$dmApp.StartTime.ToUniversalTime().Ticks,$PID,$dmBridge.StartTime.ToUniversalTime().Ticks,$p.Id,$p.StartTime.ToUniversalTime().Ticks
            $dmExpires=[DateTime]::UtcNow.AddSeconds(60)
            $dmBytes=[Text.Encoding]::UTF8.GetBytes(('practice:demon2|{0}|{1}' -f $dmExpires.Ticks,$dmNonce))
            $dmCipher=[Security.Cryptography.ProtectedData]::Protect($dmBytes,[Text.Encoding]::UTF8.GetBytes($dmScope),[Security.Cryptography.DataProtectionScope]::CurrentUser)
            $dmMap=[IO.MemoryMappedFiles.MemoryMappedFile]::CreateNew($dmNames,4096)
            $dmWriter=$dmMap.CreateViewStream()
            try {
                $dmWriter.Write([BitConverter]::GetBytes([int]$dmCipher.Length),0,4)
                $dmWriter.Write($dmCipher,0,$dmCipher.Length)
                $dmWriter.Flush()
            } finally { $dmWriter.Dispose() }
            $dmSignal=[Threading.EventWaitHandle]::new($true,[Threading.EventResetMode]::AutoReset,$dmNames+'.ready')
        }
    } catch {} finally { $env:FTL_DM_ONCE=$null; $dmNonce=$null; $dmBytes=$null }
"""

const RETIRE := """
        if ($null -ne $dmMap -and [DateTime]::UtcNow -gt $dmExpires) {
            try { if ($null -ne $dmSignal) { $dmSignal.Dispose() }; $dmMap.Dispose() } catch {}
            $dmMap=$null
        }
"""
