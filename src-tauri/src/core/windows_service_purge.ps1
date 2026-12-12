$ErrorActionPreference = 'Stop'
$ownerKey = '__CAT_OWNER_KEY__'
$uninstaller = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('__CAT_UNINSTALLER_BASE64__'))
$serviceRemoved = $false

function Get-ServiceImagePath {
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SYSTEM\CurrentControlSet\Services\clash_verge_service', $false)
    if ($null -eq $key) { return $null }
    try {
        $value = $key.GetValue('ImagePath', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        if ($null -eq $value) { throw 'Service registration has no image path' }
        return [Environment]::ExpandEnvironmentVariables([string]$value)
    } finally { $key.Dispose() }
}

function Start-ServiceUninstaller([string]$path) {
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $path
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.WindowStyle = [Diagnostics.ProcessWindowStyle]::Hidden
    $systemDirectory = [Environment]::GetFolderPath([Environment+SpecialFolder]::System)
    if (-not [IO.Path]::IsPathRooted($systemDirectory)) { throw 'Windows system directory unavailable' }
    $info.WorkingDirectory = $systemDirectory
    $info.EnvironmentVariables['PATH'] = $systemDirectory
    $process = [Diagnostics.Process]::Start($info)
    if ($null -eq $process) { throw 'Could not start service uninstaller' }
    try { $process.WaitForExit(); return $process.ExitCode } finally { $process.Dispose() }
}

function Assert-TrustedDirectory([string]$directory) {
    # The elevated deletion must never race a directory writable by an unprivileged user.
    $acl = [IO.Directory]::GetAccessControl($directory)
    $trusted = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
    $owner = $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value
    if ($trusted -notcontains $owner) { throw 'Service directory owner is not trusted' }
    $writeMask = [Security.AccessControl.FileSystemRights]::WriteData -bor `
        [Security.AccessControl.FileSystemRights]::AppendData -bor `
        [Security.AccessControl.FileSystemRights]::WriteAttributes -bor `
        [Security.AccessControl.FileSystemRights]::WriteExtendedAttributes -bor `
        [Security.AccessControl.FileSystemRights]::Delete -bor `
        [Security.AccessControl.FileSystemRights]::DeleteSubdirectoriesAndFiles -bor `
        [Security.AccessControl.FileSystemRights]::ChangePermissions -bor `
        [Security.AccessControl.FileSystemRights]::TakeOwnership
    foreach ($rule in $acl.Access) {
        if ($rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
        if (($rule.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) -ne 0) { continue }
        $sid = $rule.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
        if ($trusted -notcontains $sid -and ($rule.FileSystemRights -band $writeMask) -ne 0) {
            throw 'Service directory is writable by an untrusted identity'
        }
    }

}

function Check-ServiceDirectory([string]$root) {
    if (-not [IO.Directory]::Exists($root)) { return }
    $attributes = [IO.File]::GetAttributes($root)
    if (($attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Service root is a reparse point' }

    $users = Join-Path $root 'users'
    if ([IO.Directory]::Exists($users)) {
        if (([IO.File]::GetAttributes($users) -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Users directory is a reparse point' }
        foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($users)) {
            if ([IO.Path]::GetFileName($entry) -cne $ownerKey) { throw 'OTHER_USER_DATA' }
        }
    }

    # Walk without following links; reject junctions, mounted folders and symlinks.
    $pending = New-Object 'System.Collections.Generic.Stack[string]'
    $pending.Push($root)
    while ($pending.Count -gt 0) {
        $directory = $pending.Pop()
        Assert-TrustedDirectory $directory
        foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($directory)) {
            $attributes = [IO.File]::GetAttributes($entry)
            if (($attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Service data contains a reparse point' }
            if (($attributes -band [IO.FileAttributes]::Directory) -ne 0) { $pending.Push($entry) }
        }
    }
}

try {
    if ($ownerKey -notmatch '^[0-9a-f]{64}$') { exit 10 }
    if (-not [IO.Path]::IsPathRooted($uninstaller) -or -not [IO.File]::Exists($uninstaller)) { exit 10 }
    if (([IO.File]::GetAttributes($uninstaller) -band [IO.FileAttributes]::ReparsePoint) -ne 0) { exit 10 }
    $base = [Environment]::GetFolderPath([Environment+SpecialFolder]::CommonApplicationData)
    if (-not [IO.Path]::IsPathRooted($base)) { exit 10 }
    $root = [IO.Path]::GetFullPath((Join-Path $base 'clash-verge-service'))
    if ([IO.Path]::GetFileName($root) -ine 'clash-verge-service') { exit 10 }
    $servicePath = Get-ServiceImagePath
    if ($null -ne $servicePath) {
        $expected = Join-Path $root 'bin\clash-verge-service.exe'
        if ($servicePath.Trim('"') -ine $expected) { exit 12 }
    }
    Check-ServiceDirectory $root
    $result = Start-ServiceUninstaller $uninstaller
    $remaining = Get-ServiceImagePath
    if ($null -ne $remaining) { exit 13 }
    $serviceRemoved = $true
    if ($result -ne 0) { exit 20 }
    Check-ServiceDirectory $root
    $records = Join-Path $root 'core-firewall-rules'
    if ([IO.Directory]::Exists($records) -and @([IO.Directory]::EnumerateFileSystemEntries($records)).Count -gt 0) { exit 21 }
    if ([IO.Directory]::Exists($root)) { [IO.Directory]::Delete($root, $true) }
    exit 0
} catch {
    if ($serviceRemoved) { exit 20 }
    if ($_.Exception.Message -like '*OTHER_USER_DATA*') { exit 11 }
    exit 10
}
