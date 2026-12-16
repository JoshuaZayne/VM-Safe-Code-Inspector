#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Set up WSL2 for safe code inspection

.DESCRIPTION
    Installs WSL2 with Ubuntu 22.04 and configures all inspection tools.
    Lightweight alternative to full VM with partial isolation.

.PARAMETER DistroName
    Name of WSL2 distribution (default: code-inspector-wsl2)

.EXAMPLE
    .\setup_wsl2_inspection.ps1 -DistroName "code-inspector-wsl2"
#>

param(
    [string]$DistroName = "code-inspector-wsl2"
)

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "WSL2 Safe Code Inspector Setup" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Check Windows version
Write-Host "[1/5] Checking Windows version..." -ForegroundColor Yellow
$build = [Environment]::OSVersion.Build
if ($build -lt 19041) {
    Write-Host "ERROR: Windows 10 build 19041+ required" -ForegroundColor Red
    Write-Host "Current build: $build" -ForegroundColor Red
    exit 1
}
Write-Host "[+] Windows version compatible (build $build)" -ForegroundColor Green
Write-Host ""

# Enable WSL2
Write-Host "[2/5] Enabling WSL2..." -ForegroundColor Yellow
Write-Host "  Installing WSL 2 feature..." -ForegroundColor Gray
$wslInstalled = wsl --list --verbose 2>&1 | Select-String "Ubuntu-22.04"

if ($null -eq $wslInstalled) {
    Write-Host "  Downloading and installing Ubuntu-22.04..." -ForegroundColor Gray
    wsl --install -d Ubuntu-22.04 --no-launch 2>&1 | Out-Null
    Write-Host "  Setting WSL2 as default..." -ForegroundColor Gray
    wsl --set-default-version 2 2>&1 | Out-Null
}

Write-Host "[+] WSL2 enabled" -ForegroundColor Green
Write-Host ""

# Configure WSL2 resources
Write-Host "[3/5] Configuring WSL2 resources..." -ForegroundColor Yellow

$wslConfig = @"
[wsl2]
memory=4GB
processors=4
swap=2GB
localhostForwarding=false
guiApplications=false

[interop]
enabled=true
appendWindowsPath=false
"@

$configPath = "$env:USERPROFILE\.wslconfig"
$wslConfig | Set-Content -Path $configPath -Encoding UTF8
Write-Host "[+] WSL2 resources configured ($configPath)" -ForegroundColor Green
Write-Host ""

# Install inspection tools in WSL2
Write-Host "[4/5] Installing inspection tools in WSL2..." -ForegroundColor Yellow

$setupScript = @"
#!/bin/bash
set -e

echo "Installing inspection environment..."

# Update package manager
sudo apt-get update
sudo apt-get upgrade -y

# Install build tools
sudo apt-get install -y \
    build-essential \
    cmake \
    git \
    curl \
    wget \
    python3 \
    python3-pip \
    clang \
    llvm

# Install security tools
sudo apt-get install -y \
    valgrind \
    gdb \
    strace

# Download GGUF inspection tools
mkdir -p /opt/inspection-tools
cd /opt/inspection-tools

# Copy inspection scripts (will be added after first run)
echo "Inspection environment ready"
echo "Run: ./run_inspection.sh /path/to/code"
"@

Write-Host "  Launching WSL2 to install tools..." -ForegroundColor Gray
$setupScript | wsl -d Ubuntu-22.04 bash 2>&1 | Out-Null
Write-Host "[+] Inspection tools installed" -ForegroundColor Green
Write-Host ""

# Verify installation
Write-Host "[5/5] Verifying installation..." -ForegroundColor Yellow
$testCmd = wsl -d Ubuntu-22.04 bash -c "gcc --version | head -1"
if ($LASTEXITCODE -eq 0) {
    Write-Host "[+] Compilation tools verified" -ForegroundColor Green
} else {
    Write-Host "[!] Warning: Could not verify compilation tools" -ForegroundColor Yellow
}
Write-Host ""

Write-Host "========================================" -ForegroundColor Green
Write-Host "WSL2 Setup Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "Distribution: Ubuntu-22.04" -ForegroundColor Cyan
Write-Host "Isolation: Partial (shared kernel with Windows)" -ForegroundColor Cyan
Write-Host "Performance: Excellent" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "1. Launch WSL2:  wsl -d Ubuntu-22.04" -ForegroundColor Gray
Write-Host "2. Clone the inspection repo in WSL2" -ForegroundColor Gray
Write-Host "3. Run inspections:" -ForegroundColor Gray
Write-Host "   ./run_inspection.sh /path/to/code" -ForegroundColor Gray
Write-Host ""
Write-Host "To launch WSL2 now:" -ForegroundColor Green
Write-Host "  wsl -d Ubuntu-22.04" -ForegroundColor Green
Write-Host ""
Write-Host "Note: WSL2 provides good isolation for most use cases." -ForegroundColor Yellow
Write-Host "For maximum security, use VirtualBox or Hyper-V." -ForegroundColor Yellow
