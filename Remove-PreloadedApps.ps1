<#
.SYNOPSIS
Finds and optionally removes installed and provisioned Windows Appx packages by wildcard name.

.DESCRIPTION
The script previews matching packages by default. Pass -Execute to remove installed
packages for all users. Pass -RemoveProvisionedPackages as well to also remove
matching packages from the Windows image so they are not provisioned for new users.
Use -WhatIf with -Execute to preview the removal operations.

.PARAMETER NamePattern
One or more wildcard patterns matched against package names (for example, *Xbox*).

.PARAMETER Execute
Perform removal. Without this switch, the script only lists matching packages.

.PARAMETER RemoveProvisionedPackages
Also remove matching provisioned packages from the online Windows image.

.EXAMPLE
.\Remove-PreloadedApps.ps1 -NamePattern '*Xbox*','*Zune*'

.EXAMPLE
.\Remove-PreloadedApps.ps1 -NamePattern '*Xbox*','*Zune*' -Execute -WhatIf

.EXAMPLE
.\Remove-PreloadedApps.ps1 -NamePattern '*Xbox*','*Zune*' -Execute -RemoveProvisionedPackages
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param (
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateNotNullOrEmpty()]
    [string[]] $NamePattern,

    [switch] $Execute,

    [switch] $RemoveProvisionedPackages
)

$ErrorActionPreference = 'Stop'

function Test-PackageNameMatch {
    param (
        [Parameter(Mandatory = $true)]
        [string] $PackageName
    )

    foreach ($pattern in $NamePattern) {
        if ($PackageName -like $pattern) {
            return $true
        }
    }

    return $false
}

if ($Execute -and -not $WhatIfPreference) {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Run this script from an elevated PowerShell session when using -Execute.'
    }
}

Write-Host "Searching installed Appx packages for: $($NamePattern -join ', ')"
$installedPackages = @(Get-AppxPackage -AllUsers | Where-Object {
    Test-PackageNameMatch -PackageName $_.Name
})

if ($installedPackages.Count -eq 0) {
    Write-Host 'No installed packages matched.'
}
else {
    $installedPackages |
        Select-Object Name, PackageFullName, PackageUserInformation |
        Format-Table -AutoSize

    if ($Execute) {
        $failures = [System.Collections.Generic.List[string]]::new()
        foreach ($package in $installedPackages) {
            $target = "$($package.Name) ($($package.PackageFullName))"
            if ($PSCmdlet.ShouldProcess($target, 'Remove Appx package for all users')) {
                try {
                    Remove-AppxPackage -Package $package.PackageFullName -AllUsers -ErrorAction Stop
                    Write-Host "Removed installed package: $target"
                }
                catch {
                    $failures.Add("Installed package $target : $($_.Exception.Message)")
                }
            }
        }
    }
}

if ($RemoveProvisionedPackages) {
    Write-Host "Searching provisioned packages for: $($NamePattern -join ', ')"
    $provisionedPackages = @(Get-AppxProvisionedPackage -Online | Where-Object {
        Test-PackageNameMatch -PackageName $_.DisplayName
    })

    if ($provisionedPackages.Count -eq 0) {
        Write-Host 'No provisioned packages matched.'
    }
    else {
        $provisionedPackages |
            Select-Object DisplayName, PackageName, Version |
            Format-Table -AutoSize

        if ($Execute) {
            if (-not $failures) {
                $failures = [System.Collections.Generic.List[string]]::new()
            }
            foreach ($package in $provisionedPackages) {
                $target = "$($package.DisplayName) ($($package.PackageName))"
                if ($PSCmdlet.ShouldProcess($target, 'Remove provisioned package from the online image')) {
                    try {
                        Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName -ErrorAction Stop |
                            Out-Null
                        Write-Host "Removed provisioned package: $target"
                    }
                    catch {
                        $failures.Add("Provisioned package $target : $($_.Exception.Message)")
                    }
                }
            }
        }
    }
}

if ($Execute -and $failures -and $failures.Count -gt 0) {
    $failureSummary = $failures -join [Environment]::NewLine
    throw "One or more package removals failed:$([Environment]::NewLine)$failureSummary"
}

if (-not $Execute) {
    Write-Host 'Preview only. Add -Execute to perform removals.'
}
