# VM Safe Code Inspector

**Safely inspect and validate untrusted code in isolated virtual environments before deploying to production.**

A comprehensive toolkit for sandboxing code evaluation with three isolation options: VirtualBox, WSL2, and Hyper-V.

---

## Features

✅ **Three VM Options** - VirtualBox, WSL2, Hyper-V (pick any or all)  
✅ **Automated Setup** - One-command VM creation and configuration  
✅ **Static Analysis** - Code inspection for dangerous functions  
✅ **Dynamic Analysis** - Memory sanitizers (AddressSanitizer, UBSan)  
✅ **GGUF Testing** - 1,250+ tests for ML model validation  
✅ **Fuzzing** - Malformed input testing  
✅ **Attestation** - SHA256 hashing and audit trails  
✅ **Automated Reports** - Inspection results with verdict  

---

## Quick Start

### **Option 1: VirtualBox (Recommended for Full Isolation)**

```bash
# Windows (PowerShell)
.\setup\vbox\create_vbox_vm.ps1 -VMName "code-inspector" -OSPath "ubuntu-22.04-live.iso"

# Then in Ubuntu VM:
bash ~/setup_inspection_env.sh
./run_inspection.sh /path/to/code
```

### **Option 2: WSL2 (Lightweight, No VM Overhead)**

```bash
# Windows (PowerShell)
.\setup\wsl2\setup_wsl2_inspection.ps1

# Then in WSL2:
bash ~/setup_inspection_env.sh
./run_inspection.sh /path/to/code
```

### **Option 3: Hyper-V (Windows-Native Hypervisor)**

```bash
# Windows (PowerShell, requires admin)
.\setup\hyperv\create_hyperv_vm.ps1 -VMName "code-inspector" -VHDPath "E:\VMs\"

# Then in Ubuntu VM:
bash ~/setup_inspection_env.sh
./run_inspection.sh /path/to/code
```

---

## Repository Structure

```
VM-Safe-Code-Inspector/
├── setup/
│   ├── vbox/
│   │   ├── create_vbox_vm.ps1          # VirtualBox VM creation
│   │   ├── ubuntu_setup.sh             # In-VM setup script
│   │   └── vbox_config.txt             # VM configuration template
│   ├── wsl2/
│   │   ├── setup_wsl2_inspection.ps1   # WSL2 environment setup
│   │   ├── ubuntu_setup.sh             # In-WSL2 setup script
│   │   └── wsl2_config.txt             # WSL2 configuration
│   └── hyperv/
│       ├── create_hyperv_vm.ps1        # Hyper-V VM creation
│       ├── ubuntu_setup.sh             # In-VM setup script
│       └── hyperv_config.txt           # VM configuration template
├── inspection_tools/
│   ├── static/
│   │   ├── code_analyzer.py            # Static code analysis
│   │   ├── dangerous_patterns.txt      # Function blacklist
│   │   └── security_patterns.py        # Security checks
│   ├── dynamic/
│   │   ├── build_with_sanitizers.sh    # Secure build script
│   │   ├── run_sanitized.sh            # Run with memory checks
│   │   └── fuzz_tester.py              # Fuzzing framework
│   └── gguf/
│       ├── gguf_comprehensive_test_suite.py
│       ├── gguf_test_execution_and_reporting.py
│       └── run_full_1250_tests.py
├── config/
│   ├── inspection_config.json          # Main configuration
│   ├── security_rules.json             # Security policy
│   └── build_flags.json                # Compiler flags
├── docs/
│   ├── ARCHITECTURE.md                 # System design
│   ├── USAGE.md                        # Detailed usage guide
│   ├── VM_OPTIONS.md                   # VM comparison
│   ├── INSPECTION_PROCESS.md           # Step-by-step process
│   └── TROUBLESHOOTING.md              # Common issues
├── results/
│   ├── .gitkeep
│   └── SAMPLE_REPORT.md                # Example inspection report
├── run_inspection.sh                    # Main inspection runner (Unix)
├── run_inspection.ps1                   # Main inspection runner (Windows)
└── README.md                            # This file
```

---

## Inspection Process

### **Phase 1: VM Setup**
- Create isolated environment with no internet access
- Install build tools, sanitizers, and inspection tools
- Configure security limits and resource caps

### **Phase 2: Code Transfer**
- Transfer code to VM via USB, network transfer, or git clone
- Verify checksums match production copy

### **Phase 3: Static Analysis**
- Scan for dangerous functions (strcpy, system, exec, fork)
- Check for credential handling
- Verify dependency list

### **Phase 4: Build Phase**
```bash
# Build with maximum security flags
cmake -B build \
  -DCMAKE_C_FLAGS="-fsanitize=address -fsanitize=undefined -fstack-protector-all" \
  -DCMAKE_CXX_FLAGS="-fsanitize=address -fsanitize=undefined -fstack-protector-all"
make -C build
```

### **Phase 5: Dynamic Testing**
- Run with AddressSanitizer (memory errors)
- Run with UBSan (undefined behavior)
- Test with fuzzing inputs
- Run GGUF comprehensive tests (if applicable)

### **Phase 6: Report & Decision**
- Generate inspection report with findings
- Create attestation (SHA256 hash)
- Decision: SAFE TO DEPLOY or QUARANTINE

### **Phase 7: Safe Transfer**
If passed: Transfer binary to production with attestation  
If failed: Document issues and keep in quarantine

---

## Configuration

### Main Config (`config/inspection_config.json`)

```json
{
  "inspection": {
    "timeout_seconds": 3600,
    "max_memory_gb": 8,
    "enable_sanitizers": true,
    "enable_fuzzing": true,
    "enable_gguf_tests": true,
    "fail_on_first_error": false
  },
  "security": {
    "dangerous_functions": ["system", "exec", "fork", "dlopen"],
    "check_credentials": true,
    "check_network": true,
    "check_privilege_escalation": true
  },
  "build": {
    "c_flags": "-fsanitize=address -fsanitize=undefined -fstack-protector-all",
    "cpp_flags": "-fsanitize=address -fsanitize=undefined -fstack-protector-all",
    "parallel_jobs": 4
  }
}
```

---

## Usage Examples

### **Example 1: Inspect Kimi K3 C Code**

```bash
# On VM:
cd /tmp/inspection
git clone https://github.com/FareedKhan-dev/kimi-k3-in-c.git

# Run inspection
./run_inspection.sh kimi-k3-in-c

# Results in: results/kimi-k3-in-c_REPORT_2026-12-16.json
```

### **Example 2: Inspect Python Package**

```bash
# Transfer code
scp -r untrusted-package user@vm-ip:/tmp/inspection/

# Run inspection
./run_inspection.sh untrusted-package

# Check report
cat results/untrusted-package_REPORT_2026-12-16.txt
```

### **Example 3: Fuzz Test Model Loading**

```bash
# Generate malformed inputs
python3 inspection_tools/dynamic/fuzz_tester.py --format gguf --count 100

# Run inspection with fuzzing
./run_inspection.sh code --enable-fuzzing

# Check if crashes detected
grep -i "crash\|segfault\|abort" results/*.log
```

---

## VM Comparison

| Feature | VirtualBox | WSL2 | Hyper-V |
|---------|-----------|------|---------|
| **Isolation** | Full | Partial | Full |
| **Overhead** | Medium | Low | Low |
| **Setup Time** | 10-15 min | 5 min | 10-15 min |
| **Linux Support** | Full | Native | Full |
| **Network Isolation** | ✅ | ⚠️ | ✅ |
| **Performance** | Good | Excellent | Excellent |
| **Linux Desktop** | ✅ | ❌ | ✅ |
| **Free** | ✅ | ✅ | ✅ |

**Recommendation:**
- **Full isolation needed?** → VirtualBox or Hyper-V
- **Quick setup, good enough?** → WSL2
- **Want to try all options?** → This toolkit supports all three!

---

## Security Model

### Threat Model

We assume untrusted code may:
- Execute arbitrary code
- Allocate unbounded memory
- Attempt privilege escalation
- Access unauthorized resources

### Our Defense

- **Isolation**: VM boundary prevents host access
- **Resource Limits**: Memory/CPU caps prevent DoS
- **Sanitizers**: Memory errors detected and logged
- **Analysis**: Code patterns flagged before execution
- **Logging**: All actions recorded for audit trail

### What We Detect

✅ Buffer overflows (AddressSanitizer)  
✅ Use-after-free errors  
✅ Memory leaks  
✅ Undefined behavior (UBSan)  
✅ Dangerous functions  
✅ Hardcoded credentials  
✅ Network connections  
✅ GGUF model anomalies  
✅ Fuzzing crashes  

### What We Don't Detect

❌ Logic bugs in safe code (use code review)  
❌ Performance issues (use benchmarking)  
❌ Cryptographic weaknesses (use crypto review)  

---

## Reports

Inspection generates three types of reports:

### **1. Summary Report** (JSON)
```json
{
  "timestamp": "2026-12-16T10:30:00",
  "verdict": "SAFE_TO_DEPLOY",
  "tests_passed": 349,
  "tests_failed": 0,
  "dangerous_functions": 0,
  "memory_errors": 0,
  "undefined_behavior": 0,
  "hash_sha256": "abc123..."
}
```

### **2. Detailed Report** (Markdown)
- Full test results by category
- Security findings
- Performance metrics
- Recommendations

### **3. Attestation** (Text)
```
Build Attestation

Binary: kimi-k3
Built in: VM (Isolated, secure build)
Build date: 2026-12-16
Tests: 349/349 passed
Memory errors: 0
Verdict: SAFE FOR PRODUCTION

Signed: Claude Inspector
Hash: sha256:abc123...
```

---

## Installation

### Prerequisites

**For VirtualBox:**
- VirtualBox 7.0+
- 8GB RAM available
- 50GB disk space
- Ubuntu 22.04 LTS ISO

**For WSL2:**
- Windows 10 (build 19041+) or Windows 11
- 4GB RAM available
- 20GB disk space

**For Hyper-V:**
- Windows 10/11 Pro, Enterprise, or Education
- 8GB RAM available
- 50GB disk space

### Quick Install

```bash
# Clone repository
git clone https://github.com/JoshuaZayne/VM-Safe-Code-Inspector.git
cd VM-Safe-Code-Inspector

# Choose your option and run setup
# Option 1: VirtualBox
.\setup\vbox\create_vbox_vm.ps1

# Option 2: WSL2
.\setup\wsl2\setup_wsl2_inspection.ps1

# Option 3: Hyper-V
.\setup\hyperv\create_hyperv_vm.ps1
```

---

## Documentation

- **[ARCHITECTURE.md](docs/ARCHITECTURE.md)** - System design and components
- **[USAGE.md](docs/USAGE.md)** - Detailed usage guide with examples
- **[VM_OPTIONS.md](docs/VM_OPTIONS.md)** - Detailed comparison of all three VMs
- **[INSPECTION_PROCESS.md](docs/INSPECTION_PROCESS.md)** - Step-by-step process
- **[TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)** - Common issues and solutions

---

## Examples

The `docs/` folder includes:
- Working inspection examples
- Sample reports
- Configuration templates
- Troubleshooting guides

---

## Contributing

Contributions welcome! Areas for enhancement:

- Additional sanitizers and tools
- More programming language support
- Enhanced reporting
- Performance improvements
- Documentation updates

---

## License

MIT License - See LICENSE file

---

## Security Disclaimer

This tool helps sandbox code for inspection but is not a substitute for:
- Professional security audits
- Code review by security experts
- Threat modeling and risk assessment
- Proper deployment procedures

Use in combination with other security practices.

---

## Support

Issues and questions:
- Create an issue on GitHub
- Check [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)
- Review [USAGE.md](docs/USAGE.md) examples

---

**Ready to safely inspect untrusted code?**

```bash
git clone https://github.com/JoshuaZayne/VM-Safe-Code-Inspector.git
cd VM-Safe-Code-Inspector
./run_inspection.sh /path/to/code
```

Generated: 2026-12-16  
Maintained by: Claude Security Team
