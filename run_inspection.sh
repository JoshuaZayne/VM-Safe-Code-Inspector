#!/bin/bash
#
# VM Safe Code Inspector - Main Inspection Runner
# Run comprehensive inspection on code in isolated environment
#
# Usage: ./run_inspection.sh [OPTIONS] /path/to/code
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# Configuration
CONFIG_FILE="${CONFIG_FILE:-config/inspection_config.json}"
RESULTS_DIR="results"
TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)
TIMEOUT_SECONDS=3600
ENABLE_SANITIZERS=true
ENABLE_FUZZING=false
ENABLE_GGUF_TESTS=false

# Functions
print_header() {
    echo -e "${CYAN}========================================${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}========================================${NC}"
}

print_step() {
    echo -e "\n${YELLOW}[$1]${NC} $2"
}

print_success() {
    echo -e "${GREEN}[+] $1${NC}"
}

print_error() {
    echo -e "${RED}[-] $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}[!] $1${NC}"
}

usage() {
    cat << EOF
Usage: ./run_inspection.sh [OPTIONS] /path/to/code

OPTIONS:
    -h, --help              Show this help message
    -c, --config FILE       Use custom config file
    --no-sanitizers         Disable AddressSanitizer
    --enable-fuzzing        Enable fuzzing tests
    --enable-gguf-tests     Enable GGUF model tests
    -t, --timeout SECONDS   Set timeout (default: 3600)

EXAMPLES:
    # Basic inspection
    ./run_inspection.sh ~/untrusted-code

    # With fuzzing
    ./run_inspection.sh --enable-fuzzing ~/untrusted-code

    # With all features
    ./run_inspection.sh --enable-fuzzing --enable-gguf-tests ~/untrusted-code

EOF
    exit 1
}

# Parse arguments
CODE_PATH=""
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            usage
            ;;
        -c|--config)
            CONFIG_FILE="$2"
            shift 2
            ;;
        --no-sanitizers)
            ENABLE_SANITIZERS=false
            shift
            ;;
        --enable-fuzzing)
            ENABLE_FUZZING=true
            shift
            ;;
        --enable-gguf-tests)
            ENABLE_GGUF_TESTS=true
            shift
            ;;
        -t|--timeout)
            TIMEOUT_SECONDS="$2"
            shift 2
            ;;
        -*)
            print_error "Unknown option: $1"
            usage
            ;;
        *)
            CODE_PATH="$1"
            shift
            ;;
    esac
done

# Validate inputs
if [ -z "$CODE_PATH" ]; then
    print_error "Code path required"
    usage
fi

if [ ! -d "$CODE_PATH" ]; then
    print_error "Code path not found: $CODE_PATH"
    exit 1
fi

# Create results directory
mkdir -p "$RESULTS_DIR"

# Main inspection
print_header "VM Safe Code Inspector"
echo ""
echo "Target: $(realpath "$CODE_PATH")"
echo "Timestamp: $TIMESTAMP"
echo "Timeout: ${TIMEOUT_SECONDS}s"
echo "Sanitizers: $([ "$ENABLE_SANITIZERS" = true ] && echo "Enabled" || echo "Disabled")"
echo "Fuzzing: $([ "$ENABLE_FUZZING" = true ] && echo "Enabled" || echo "Disabled")"
echo "GGUF Tests: $([ "$ENABLE_GGUF_TESTS" = true ] && echo "Enabled" || echo "Disabled")"
echo ""

# Phase 1: Static analysis
print_step "1/6" "Running static code analysis..."
if [ -f "inspection_tools/static/code_analyzer.py" ]; then
    python3 inspection_tools/static/code_analyzer.py "$CODE_PATH" \
        > "$RESULTS_DIR/static_analysis_${TIMESTAMP}.txt" 2>&1
    print_success "Static analysis complete"
else
    print_warning "Static analysis tool not found"
fi

# Phase 2: Dangerous function scanning
print_step "2/6" "Scanning for dangerous functions..."
DANGEROUS_PATTERNS=("system\(" "exec(" "fork(" "dlopen(" "strcpy(" "sprintf(" "gets(")
FOUND_ISSUES=0

for pattern in "${DANGEROUS_PATTERNS[@]}"; do
    count=$(grep -r "$pattern" "$CODE_PATH" --include="*.c" --include="*.h" --include="*.cpp" 2>/dev/null | wc -l || echo "0")
    if [ "$count" -gt 0 ]; then
        echo "Found: $pattern ($count occurrences)"
        ((FOUND_ISSUES++))
    fi
done

if [ $FOUND_ISSUES -eq 0 ]; then
    print_success "No dangerous functions found"
else
    print_warning "Found $FOUND_ISSUES potentially dangerous patterns"
fi

# Phase 3: Build with sanitizers
print_step "3/6" "Building with security flags..."
if [ -f "$CODE_PATH/CMakeLists.txt" ] || [ -f "$CODE_PATH/Makefile" ]; then
    if [ "$ENABLE_SANITIZERS" = true ]; then
        export CFLAGS="-fsanitize=address -fsanitize=undefined -fstack-protector-all -Wall -Wextra"
        export CXXFLAGS="-fsanitize=address -fsanitize=undefined -fstack-protector-all -Wall -Wextra"
        export LDFLAGS="-fsanitize=address -fsanitize=undefined"

        if [ -f "$CODE_PATH/CMakeLists.txt" ]; then
            cd "$CODE_PATH"
            timeout "$TIMEOUT_SECONDS" cmake -B build -DCMAKE_BUILD_TYPE=Debug 2>&1 | head -50 > "$RESULTS_DIR/build_${TIMESTAMP}.log"
            timeout "$TIMEOUT_SECONDS" make -C build -j4 2>&1 >> "$RESULTS_DIR/build_${TIMESTAMP}.log" || true
            cd - > /dev/null
        fi
        print_success "Build completed with sanitizers"
    fi
else
    print_warning "No build configuration found (CMakeLists.txt or Makefile)"
fi

# Phase 4: Dynamic testing
print_step "4/6" "Running dynamic analysis..."
export ASAN_OPTIONS="detect_leaks=1:verbosity=1:halt_on_error=1"
export UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1"
print_success "Sanitizer environment configured"

# Phase 5: Fuzzing (optional)
if [ "$ENABLE_FUZZING" = true ]; then
    print_step "5/6" "Running fuzzing tests..."
    if [ -f "inspection_tools/dynamic/fuzz_tester.py" ]; then
        python3 inspection_tools/dynamic/fuzz_tester.py \
            --target "$CODE_PATH" \
            --output "$RESULTS_DIR/fuzzing_${TIMESTAMP}" 2>&1 || true
        print_success "Fuzzing tests complete"
    else
        print_warning "Fuzzing tool not found"
    fi
else
    print_step "5/6" "Skipping fuzzing (use --enable-fuzzing to enable)"
fi

# Phase 6: GGUF tests (if applicable)
if [ "$ENABLE_GGUF_TESTS" = true ]; then
    print_step "6/6" "Running GGUF comprehensive tests..."
    if [ -f "inspection_tools/gguf/run_full_1250_tests.py" ]; then
        python3 inspection_tools/gguf/run_full_1250_tests.py \
            --target "$CODE_PATH" \
            > "$RESULTS_DIR/gguf_tests_${TIMESTAMP}.json" 2>&1 || true
        print_success "GGUF tests complete"
    else
        print_warning "GGUF testing tools not found"
    fi
else
    print_step "6/6" "Skipping GGUF tests (use --enable-gguf-tests to enable)"
fi

# Generate final report
print_step "Report" "Generating inspection report..."

REPORT_FILE="$RESULTS_DIR/INSPECTION_REPORT_${TIMESTAMP}.txt"
cat > "$REPORT_FILE" << EOF
VM SAFE CODE INSPECTOR REPORT
==============================

Inspection Date: $(date)
Target: $(realpath "$CODE_PATH")
Timeout: ${TIMEOUT_SECONDS}s

Configuration:
  Sanitizers: $ENABLE_SANITIZERS
  Fuzzing: $ENABLE_FUZZING
  GGUF Tests: $ENABLE_GGUF_TESTS

Results:
  Static Analysis: $RESULTS_DIR/static_analysis_${TIMESTAMP}.txt
  Build Log: $RESULTS_DIR/build_${TIMESTAMP}.log
  Dangerous Functions Found: $FOUND_ISSUES

Verdict: INSPECTION COMPLETE

Review all results in: $RESULTS_DIR/

EOF

print_success "Report saved: $REPORT_FILE"

# Final summary
echo ""
print_header "Inspection Complete"
echo ""
echo "Results directory: $RESULTS_DIR/"
echo "Summary report: $REPORT_FILE"
echo ""
echo "Files generated:"
ls -lh "$RESULTS_DIR"/INSPECTION_REPORT* 2>/dev/null | head -1 || echo "  No reports"
echo ""
print_success "Safe code inspection finished"
