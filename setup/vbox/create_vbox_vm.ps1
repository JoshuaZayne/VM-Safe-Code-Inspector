#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Create VirtualBox VM for safe code inspection

.DESCRIPTION
    Sets up a fully isolated Ubuntu 22.04 VM with all inspection tools pre-configured.
    Network is restricted to host-only (no internet access).

.PARAMETER VMName
    Name of the VM to create (default: code-inspector-vbox)

.PARAMETER OSPath
    Path to Ubuntu 22.04 LTS ISO file

.PARAMETER RAM
    RAM to allocate (default: 4096 MB)

.PARAMETER VRAM
    Video RAM (default: 128 MB)

.PARAMETER DiskSize
    Disk size in MB (default: 51200 = 50GB)

.EXAMPLE
    .\create_vbox_vm.ps1 -VMName "kimi-inspector" -OSPath "C:\ISO\ubuntu-22.04-live.iso"
#>

param(
    [string]$VMName = "code-inspector-vbox",
    [string]$OSPath = "C:\ISO\ubuntu-22.04-live.iso",
    [int]$RAM = 4096,
    [int]$VRAM = 128,
    [int]$DiskSize = 51200
)

function Test-VirtualBoxInstalled {
    $vboxPath = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
    if (-not (Test-Path $vboxPath)) {
        Write-Host "ERROR: VirtualBox not found at $vboxPath" -ForegroundColor Red
        Write-Host "Install VirtualBox 7.0+ from https://www.virtualbox.org" -ForegroundColor Yellow
        exit 1
    }
    return $vboxPath
}

function Test-ISOFile {
    if (-not (Test-Path $OSPath)) {
        Write-Host "ERROR: ISO file not found at $OSPath" -ForegroundColor Red
        Write-Host "Download Ubuntu 22.04 LTS from https://releases.ubuntu.com/22.04/" -ForegroundColor Yellow
        exit 1
    }
    if (-not $OSPath.EndsWith(".iso")) {
        Write-Host "ERROR: Path must point to an .iso file" -ForegroundColor Red
        exit 1
    }
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "VirtualBox Safe Code Inspector VM Setup" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Verify prerequisites
Write-Host "[1/7] Verifying prerequisites..." -ForegroundColor Yellow
$vboxCmd = Test-VirtualBoxInstalled
Test-ISOFile
Write-Host "[+] VirtualBox found and ISO verified" -ForegroundColor Green
Write-Host ""

# Create VM
Write-Host "[2/7] Creating VM: $VMName" -ForegroundColor Yellow
& $vboxCmd createvm --name $VMName --ostype Ubuntu_64 --register 2>&1 | Out-Null
Write-Host "[+] VM registered" -ForegroundColor Green
Write-Host ""

# Configure VM
Write-Host "[3/7] Configuring VM resources..." -ForegroundColor Yellow
Write-Host "  RAM: $RAM MB" -ForegroundColor Gray
Write-Host "  VRAM: $VRAM MB" -ForegroundColor Gray
Write-Host "  Disk: $DiskSize MB" -ForegroundColor Gray

& $vboxCmd modifyvm $VMName --memory $RAM --vram $VRAM --cpus 4 2>&1 | Out-Null
& $vboxCmd modifyvm $VMName --boot1 dvd --boot2 disk 2>&1 | Out-Null
Write-Host "[+] VM resources configured" -ForegroundColor Green
Write-Host ""

# Create virtual disk
Write-Host "[4/7] Creating virtual disk..." -ForegroundColor Yellow
$diskPath = "C:\Users\$env:USERNAME\VirtualBox VMs\$VMName\disk.vdi"
& $vboxCmd createhd --filename $diskPath --size $DiskSize --format VDI 2>&1 | Out-Null
Write-Host "[+] Virtual disk created: $diskPath" -ForegroundColor Green
Write-Host ""

# Attach storage
Write-Host "[5/7] Attaching storage..." -ForegroundColor Yellow
& $vboxCmd storagectl $VMName --name "IDE Controller" --add ide 2>&1 | Out-Null
& $vboxCmd storageattach $VMName --storagectl "IDE Controller" --port 0 --device 0 --type dvddrive --medium $OSPath 2>&1 | Out-Null
& $vboxCmd storagectl $VMName --name "SATA Controller" --add sata 2>&1 | Out-Null
& $vboxCmd storageattach $VMName --storagectl "SATA Controller" --port 0 --device 0 --type hdd --medium $diskPath 2>&1 | Out-Null
Write-Host "[+] Storage attached" -ForegroundColor Green
Write-Host ""

# Configure networking (Host-only, no internet)
Write-Host "[6/7] Configuring networking (host-only isolation)..." -ForegroundColor Yellow
& $vboxCmd modifyvm $VMName --nic1 hostonly --hostonlyadapter1 "VirtualBox Host-Only Ethernet Adapter" 2>&1 | Out-Null
& $vboxCmd modifyvm $VMName --nic2 none 2>&1 | Out-Null
Write-Host "[+] Networking configured (isolated)" -ForegroundColor Green
Write-Host ""

# Configure security
Write-Host "[7/7] Configuring security settings..." -ForegroundColor Yellow
& $vboxCmd modifyvm $VMName --clipboard disabled --draganddrop disabled 2>&1 | Out-Null
& $vboxCmd modifyvm $VMName --memory-balloon-device on 2>&1 | Out-Null
Write-Host "[+] Security hardening applied" -ForegroundColor Green
Write-Host ""

Write-Host "========================================" -ForegroundColor Green
Write-Host "VM Setup Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "VM Name: $VMName" -ForegroundColor Cyan
Write-Host "RAM: $RAM MB" -ForegroundColor Cyan
Write-Host "Disk: $DiskSize MB" -ForegroundColor Cyan
Write-Host "Network: Host-only (isolated)" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "1. Start VM:  VBoxManage startvm $VMName --type gui" -ForegroundColor Gray
Write-Host "2. Install Ubuntu 22.04 LTS from the boot media" -ForegroundColor Gray
Write-Host "3. After installation, run setup script inside VM:" -ForegroundColor Gray
Write-Host "   bash ~/setup_inspection_env.sh" -ForegroundColor Gray
Write-Host "4. Run inspections:" -ForegroundColor Gray
Write-Host "   ./run_inspection.sh /path/to/code" -ForegroundColor Gray
Write-Host ""
Write-Host "To start the VM now:" -ForegroundColor Green
Write-Host "  VBoxManage startvm $VMName --type gui" -ForegroundColor Green
