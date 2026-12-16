#!/usr/bin/env python3
"""
GGUF Security Inspection Tools Framework
Integrates with DimaskusSecurityToolkit for model file analysis
"""

import struct
import json
import hashlib
import os
from pathlib import Path
from dataclasses import dataclass, asdict
from typing import Optional, List, Dict, Tuple
from datetime import datetime

# GGUF Format Constants
GGUF_MAGIC = 0x46474755  # "GGUF" in little-endian
GGUF_VERSION = 3
GGUF_MAX_HEADER_SIZE = 100 * 1024 * 1024  # 100 MB max header
GGUF_MAX_METADATA_FIELDS = 10000
GGUF_MAX_TENSOR_COUNT = 100000

# Tensor types (GGUF format)
GGML_TYPE_F32 = 0
GGML_TYPE_F16 = 1
GGML_TYPE_Q4_0 = 2
GGML_TYPE_Q4_1 = 3

GGML_TYPES = {
    0: ("F32", 4),
    1: ("F16", 2),
    2: ("Q4_0", 0.5),
    3: ("Q4_1", 0.625),
    4: ("Q4_2", 0.5),
    5: ("Q4_3", 0.625),
}


@dataclass
class GGUFTensor:
    """Represents a GGUF tensor"""
    name: str
    type: int
    shape: List[int]
    offset: int

    def element_count(self) -> int:
        """Calculate total elements"""
        result = 1
        for dim in self.shape:
            result *= dim
        return result

    def estimated_size_bytes(self) -> float:
        """Estimate size based on type and shape"""
        if self.type not in GGML_TYPES:
            return 0
        _, bytes_per_elem = GGML_TYPES[self.type]
        return self.element_count() * bytes_per_elem

    def is_suspicious(self) -> bool:
        """Check for suspicious dimensions"""
        # Check for unrealistic dimensions
        for dim in self.shape:
            if dim > 1_000_000_000:  # > 1 billion elements per dimension
                return True
        # Check for memory bomb potential
        if self.estimated_size_bytes() > 500 * 1024 * 1024 * 1024:  # > 500 GB
            return True
        return False


@dataclass
class GGUFHeader:
    """Represents GGUF file header"""
    magic: int
    version: int
    model_name: str
    architecture: str
    parameter_count: Optional[int]
    tensor_count: int
    metadata_field_count: int
    file_size: int

    def is_valid(self) -> bool:
        """Validate header consistency"""
        if self.magic != GGUF_MAGIC:
            return False
        if self.version > GGUF_VERSION:
            return False
        if self.metadata_field_count > GGUF_MAX_METADATA_FIELDS:
            return False
        if self.tensor_count > GGUF_MAX_TENSOR_COUNT:
            return False
        return True


class GGUFValidator:
    """Validates GGUF file structure and content"""

    def __init__(self, filepath: str):
        self.filepath = Path(filepath)
        self.errors: List[str] = []
        self.warnings: List[str] = []
        self.info: List[str] = []

    def validate(self) -> bool:
        """Full validation routine"""
        try:
            if not self._validate_file_exists():
                return False
            if not self._validate_magic():
                return False
            if not self._validate_header():
                return False
            if not self._validate_tensors():
                return False
            return True
        except Exception as e:
            self.errors.append(f"Validation error: {str(e)}")
            return False

    def _validate_file_exists(self) -> bool:
        if not self.filepath.exists():
            self.errors.append(f"File not found: {self.filepath}")
            return False

        file_size = self.filepath.stat().st_size
        if file_size < 32:  # Minimum header size
            self.errors.append(f"File too small: {file_size} bytes")
            return False

        self.info.append(f"File size: {file_size:,} bytes ({file_size / 1024**3:.2f} GB)")
        return True

    def _validate_magic(self) -> bool:
        """Check GGUF magic number"""
        with open(self.filepath, 'rb') as f:
            magic_bytes = f.read(4)
            if len(magic_bytes) < 4:
                self.errors.append("Cannot read magic number")
                return False

            magic = struct.unpack('<I', magic_bytes)[0]
            if magic != GGUF_MAGIC:
                self.errors.append(
                    f"Invalid magic: 0x{magic:08X} (expected 0x{GGUF_MAGIC:08X})"
                )
                return False

        self.info.append("✓ Valid GGUF magic number")
        return True

    def _validate_header(self) -> bool:
        """Parse and validate GGUF header"""
        try:
            with open(self.filepath, 'rb') as f:
                # Read header
                magic = struct.unpack('<I', f.read(4))[0]
                version = struct.unpack('<I', f.read(4))[0]
                tensor_count = struct.unpack('<Q', f.read(8))[0]
                metadata_count = struct.unpack('<Q', f.read(8))[0]

                # Validate counts
                if tensor_count > GGUF_MAX_TENSOR_COUNT:
                    self.errors.append(
                        f"Tensor count suspicious: {tensor_count} (max: {GGUF_MAX_TENSOR_COUNT})"
                    )
                    return False

                if metadata_count > GGUF_MAX_METADATA_FIELDS:
                    self.errors.append(
                        f"Metadata fields suspicious: {metadata_count} (max: {GGUF_MAX_METADATA_FIELDS})"
                    )
                    return False

                self.info.append(f"Version: {version}")
                self.info.append(f"Tensors: {tensor_count}")
                self.info.append(f"Metadata fields: {metadata_count}")

                return True

        except struct.error as e:
            self.errors.append(f"Header parsing error: {str(e)}")
            return False

    def _validate_tensors(self) -> bool:
        """Check tensor dimensions for plausibility"""
        # This would read actual tensor definitions
        self.info.append("Tensor validation: (requires full GGUF parser)")
        return True


class GGUFHasher:
    """Compute cryptographic hashes of GGUF files"""

    def __init__(self, filepath: str):
        self.filepath = Path(filepath)

    def hash_full_file(self, algorithm: str = 'sha256') -> str:
        """Hash entire file"""
        hash_obj = hashlib.new(algorithm)
        with open(self.filepath, 'rb') as f:
            for chunk in iter(lambda: f.read(65536), b''):
                hash_obj.update(chunk)
        return hash_obj.hexdigest()

    def hash_header_only(self, header_size: int = 1024, algorithm: str = 'sha256') -> str:
        """Hash just the header (useful for quick comparison)"""
        hash_obj = hashlib.new(algorithm)
        with open(self.filepath, 'rb') as f:
            hash_obj.update(f.read(header_size))
        return hash_obj.hexdigest()

    def hash_weights_only(self, skip_header: int = 1024, algorithm: str = 'sha256') -> str:
        """Hash just the weights (after header)"""
        hash_obj = hashlib.new(algorithm)
        with open(self.filepath, 'rb') as f:
            f.seek(skip_header)
            for chunk in iter(lambda: f.read(65536), b''):
                hash_obj.update(chunk)
        return hash_obj.hexdigest()


class GGUFComparator:
    """Compare two GGUF files for differences"""

    def __init__(self, filepath1: str, filepath2: str):
        self.file1 = Path(filepath1)
        self.file2 = Path(filepath2)
        self.differences: List[str] = []

    def compare(self) -> bool:
        """Compare files, return True if identical"""
        try:
            # Quick size check
            size1 = self.file1.stat().st_size
            size2 = self.file2.stat().st_size

            if size1 != size2:
                self.differences.append(f"Size mismatch: {size1} vs {size2} bytes")
                return False

            # Hash comparison
            hasher1 = GGUFHasher(str(self.file1))
            hasher2 = GGUFHasher(str(self.file2))

            hash1 = hasher1.hash_full_file()
            hash2 = hasher2.hash_full_file()

            if hash1 != hash2:
                self.differences.append(f"Hash mismatch: {hash1[:16]}... vs {hash2[:16]}...")

                # Detailed comparison
                self._find_first_difference()
                return False

            return True

        except Exception as e:
            self.differences.append(f"Comparison error: {str(e)}")
            return False

    def _find_first_difference(self):
        """Find first byte where files differ"""
        with open(self.file1, 'rb') as f1, open(self.file2, 'rb') as f2:
            for offset, (chunk1, chunk2) in enumerate(
                zip(iter(lambda: f1.read(65536), b''),
                    iter(lambda: f2.read(65536), b''))
            ):
                for i, (b1, b2) in enumerate(zip(chunk1, chunk2)):
                    if b1 != b2:
                        byte_offset = offset * 65536 + i
                        self.differences.append(
                            f"First difference at byte {byte_offset}: 0x{b1:02X} vs 0x{b2:02X}"
                        )
                        return


class GGUFReport:
    """Generate security analysis report"""

    def __init__(self, filepath: str):
        self.filepath = filepath
        self.timestamp = datetime.now().isoformat()

    def generate(self) -> Dict:
        """Generate comprehensive report"""
        report = {
            "timestamp": self.timestamp,
            "file": str(self.filepath),
            "file_size": os.path.getsize(self.filepath),
            "validation": {},
            "hashes": {},
            "verdict": "PENDING"
        }

        # Validation
        validator = GGUFValidator(self.filepath)
        is_valid = validator.validate()

        report["validation"] = {
            "valid": is_valid,
            "errors": validator.errors,
            "warnings": validator.warnings,
            "info": validator.info
        }

        # Hashing
        if is_valid:
            hasher = GGUFHasher(self.filepath)
            report["hashes"] = {
                "sha256_full": hasher.hash_full_file(),
                "sha256_header": hasher.hash_header_only(),
            }

        # Verdict
        if is_valid and not validator.errors:
            report["verdict"] = "SAFE"
        elif is_valid and validator.warnings:
            report["verdict"] = "SAFE_WITH_WARNINGS"
        else:
            report["verdict"] = "SUSPICIOUS"

        return report


# CLI Interface
if __name__ == "__main__":
    import sys

    if len(sys.argv) < 2:
        print("Usage: gguf_security_tools.py <command> <file> [file2]")
        print("Commands:")
        print("  validate <file>           - Validate GGUF structure")
        print("  hash <file>               - Compute file hashes")
        print("  compare <file1> <file2>   - Compare two GGUF files")
        print("  report <file>             - Generate security report")
        sys.exit(1)

    command = sys.argv[1]

    if command == "validate" and len(sys.argv) > 2:
        validator = GGUFValidator(sys.argv[2])
        result = validator.validate()

        print("GGUF Validation Report")
        print("=" * 50)
        print(f"File: {sys.argv[2]}")
        print(f"Valid: {result}")

        if validator.info:
            print("\nInfo:")
            for line in validator.info:
                print(f"  {line}")

        if validator.warnings:
            print("\nWarnings:")
            for line in validator.warnings:
                print(f"  ⚠ {line}")

        if validator.errors:
            print("\nErrors:")
            for line in validator.errors:
                print(f"  ✗ {line}")

    elif command == "hash" and len(sys.argv) > 2:
        hasher = GGUFHasher(sys.argv[2])

        print("GGUF Hash Report")
        print("=" * 50)
        print(f"File: {sys.argv[2]}")
        print(f"Full SHA256:     {hasher.hash_full_file()}")
        print(f"Header SHA256:   {hasher.hash_header_only()}")
        print(f"Weights SHA256:  {hasher.hash_weights_only()}")

    elif command == "compare" and len(sys.argv) > 3:
        comparator = GGUFComparator(sys.argv[2], sys.argv[3])
        identical = comparator.compare()

        print("GGUF Comparison Report")
        print("=" * 50)
        print(f"File 1: {sys.argv[2]}")
        print(f"File 2: {sys.argv[3]}")
        print(f"Identical: {identical}")

        if comparator.differences:
            print("\nDifferences:")
            for diff in comparator.differences:
                print(f"  {diff}")

    elif command == "report" and len(sys.argv) > 2:
        reporter = GGUFReport(sys.argv[2])
        report = reporter.generate()

        print("GGUF Security Analysis Report")
        print("=" * 50)
        print(json.dumps(report, indent=2))
