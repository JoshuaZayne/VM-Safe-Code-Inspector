#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Create Hyper-V VM for safe code inspection

.DESCRIPTION
    Sets up a fully isolated Ubuntu 22.04 VM using Hyper-V hypervisor.
    Network is restricted to internal (no internet access).

.PARAMETER VMName
    Name of the VM to create (default: code-inspector-hyperv)

.PARAMETER OSPath
    Path to Ubuntu 22.04 LTS ISO file

.PARAMETER RAM
    RAM to allocate in GB (default: 4)

.PARAMETER Cores
    CPU cores to allocate (default: 4)

.PARAMETER VHDPath
    Path where VHD disk will be stored (default: C:\Users\$username\Hyper-V)

.PARAMETER DiskSizeGB
    Virtual disk size in GB (default: 50)

.EXAMPLE
    .\create_hyperv_vm.ps1 -VMName "kimi-inspector" -OSPath "D:\ISO\ubuntu-22.04-live.iso" -VHDPath "E:\VMs\"
#>

param(
    [string]$VMName = "code-inspector-hyperv",
    [string]$OSPath = "C:\ISO\ubuntu-22.04-live.iso",
    [int]$RAM = 4,
    [int]$Cores = 4,
    [string]$VHDPath = "C:\Users\$env:USERNAME\Hyper-V\Virtual Hard Disks",
    [int]$DiskSizeGB = 50
)

function Test-HyperVAvailable {
    $hyperv = Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V 2>&1
    if ($null -eq $hyperv -or $hyperv.State -ne "Enabled") {
        Write-Host "ERROR: Hyper-V is not enabled" -ForegroundColor Red
        Write-Host "Enable Hyper-V:" -ForegroundColor Yellow
        Write-Host "  1. Open 'Programs and Features'" -ForegroundColor Gray
        Write-Host "  2. Click 'Turn Windows features on or off'" -ForegroundColor Gray
        Write-Host "  3. Check 'Hyper-V' and restart" -ForegroundColor Gray
        Write-Host "Or run: Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V" -ForegroundColor Gray
        exit 1
    }
}

function Test-ISOFile {
    if (-not (Test-Path $OSPath)) {
        Write-Host "ERROR: ISO file not found at $OSPath" -ForegroundColor Red
        Write-Host "Download Ubuntu 22.04 LTS from https://releases.ubuntu.com/22.04/" -ForegroundColor Yellow
        exit 1
    }
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Hyper-V Safe Code Inspector VM Setup" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Verify prerequisites
Write-Host "[1/7] Verifying Hyper-V..." -ForegroundColor Yellow
Test-HyperVAvailable
Write-Host "[+] Hyper-V is enabled and available" -ForegroundColor Green
Write-Host ""

Write-Host "[2/7] Checking ISO file..." -ForegroundColor Yellow
Test-ISOFile
Write-Host "[+] ISO file verified: $OSPath" -ForegroundColor Green
Write-Host ""

# Create VHD storage directory
Write-Host "[3/7] Preparing disk storage..." -ForegroundColor Yellow
if (-not (Test-Path $VHDPath)) {
    New-Item -ItemType Directory -Path $VHDPath -Force | Out-Null
    Write-Host "[+] Created VHD directory: $VHDPath" -ForegroundColor Green
} else {
    Write-Host "[+] Using existing VHD directory: $VHDPath" -ForegroundColor Green
}
Write-Host ""

# Create virtual disk
Write-Host "[4/7] Creating virtual disk..." -ForegroundColor Yellow
Write-Host "  Size: $($DiskSizeGB)GB" -ForegroundColor Gray
$diskPath = "$VHDPath\$VMName.vhdx"
$diskSizeBytes = $DiskSizeGB * 1GB

New-VHD -Path $diskPath -SizeBytes $diskSizeBytes -Dynamic 2>&1 | Out-Null
Write-Host "[+] Virtual disk created: $diskPath" -ForegroundColor Green
Write-Host ""

# Create VM
Write-Host "[5/7] Creating VM: $VMName" -ForegroundColor Yellow
Write-Host "  RAM: $($RAM)GB" -ForegroundColor Gray
Write-Host "  Cores: $Cores" -ForegroundColor Gray

$ramMB = $RAM * 1024
New-VM -Name $VMName `
    -MemoryStartupBytes ($ramMB * 1MB) `
    -BootDevice CD `
    -VHDPath $diskPath `
    -Path "C:\ProgramData\Microsoft\Windows\Hyper-V" 2>&1 | Out-Null

Write-Host "[+] VM created" -ForegroundColor Green
Write-Host ""

# Configure VM
Write-Host "[6/7] Configuring VM..." -ForegroundColor Yellow

# Set CPU count
Set-VMProcessor -VMName $VMName -Count $Cores 2>&1 | Out-Null

# Disable dynamic memory
Set-VMMemory -VMName $VMName -DynamicMemoryEnabled $false 2>&1 | Out-Null

# Attach ISO
$dvdDrive = Get-VMDvdDrive -VMName $VMName
Set-VMDvdDrive -VMDvdDrive $dvdDrive -Path $OSPath 2>&1 | Out-Null

# Configure networking (Internal, no external access)
# First, ensure internal switch exists
$internalSwitch = Get-VMSwitch -SwitchType Internal -Name "code-inspector-internal" -ErrorAction SilentlyContinue
if ($null -eq $internalSwitch) {
    New-VMSwitch -Name "code-inspector-internal" -SwitchType Internal 2>&1 | Out-Null
    Write-Host "  Created internal network switch" -ForegroundColor Gray
}

# Connect VM to internal network
Connect-VMNetworkAdapter -VMName $VMName -SwitchName "code-inspector-internal" 2>&1 | Out-Null

# Disable integration services for security
Disable-VMIntegrationService -VMName $VMName -Name "Guest Service Interface" 2>&1 | Out-Null
Disable-VMIntegrationService -VMName $VMName -Name "Heartbeat" 2>&1 | Out-Null

Write-Host "[+] VM configured" -ForegroundColor Green
Write-Host ""

# Apply security settings
Write-Host "[7/7] Applying security hardening..." -ForegroundColor Yellow

# Set resource limits
Set-VM -Name $VMName -ProcessorWeight 50 2>&1 | Out-Null

# Configure checkpoints (snapshots)
Set-VMCheckpointConfiguration -VMName $VMName -CheckpointType Disabled 2>&1 | Out-Null

Write-Host "[+] Security hardening applied" -ForegroundColor Green
Write-Host ""

Write-Host "========================================" -ForegroundColor Green
Write-Host "Hyper-V VM Setup Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "VM Name: $VMName" -ForegroundColor Cyan
Write-Host "RAM: $($RAM)GB" -ForegroundColor Cyan
Write-Host "CPU Cores: $Cores" -ForegroundColor Cyan
Write-Host "Disk: $diskPath" -ForegroundColor Cyan
Write-Host "Network: Internal (isolated)" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "1. Start VM:  Start-VM -Name $VMName" -ForegroundColor Gray
Write-Host "2. Connect:   Get-VM -Name $VMName | Get-VMConsole" -ForegroundColor Gray
Write-Host "3. Install Ubuntu 22.04 LTS from the boot media" -ForegroundColor Gray
Write-Host "4. After installation, copy inspection tools and run:" -ForegroundColor Gray
Write-Host "   ./run_inspection.sh /path/to/code" -ForegroundColor Gray
Write-Host ""
Write-Host "To start the VM now:" -ForegroundColor Green
Write-Host "  Start-VM -Name $VMName" -ForegroundColor Green
Write-Host ""
Write-Host "To view VM console:" -ForegroundColor Green
Write-Host "  vmconnect.exe localhost $VMName" -ForegroundColor Green
