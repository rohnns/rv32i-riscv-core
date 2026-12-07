"""Assemble and link RV32I .S files at PC zero; emit 256 little-endian words."""
import argparse
from pathlib import Path
import struct
import subprocess
import tempfile

def assemble(source, prefix):
    with tempfile.TemporaryDirectory() as tmp:
        obj, elf, binary = (Path(tmp) / name for name in ("code.o", "code.elf", "code.bin"))
        subprocess.run([prefix + "as", "-march=rv32i", "-mabi=ilp32", "-mno-relax",
                        "-o", obj, source], check=True)
        subprocess.run([prefix + "ld", "-m", "elf32lriscv", "--no-relax", "-e", "_start",
                        "-Ttext=0", "-o", elf, obj], check=True)
        subprocess.run([prefix + "objcopy", "-O", "binary", "-j", ".text", elf, binary], check=True)
        data = binary.read_bytes()
    if not data or len(data) > 1024 or len(data) % 4:
        raise ValueError(f"{source}: expected 1 to 256 complete instruction words")
    words = struct.iter_unpack("<I", data.ljust(1024, b"\0"))
    source.with_suffix(".mem").write_text("".join(f"{w:08x}\n" for w, in words))

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--prefix", default="riscv64-unknown-elf-")
    parser.add_argument("sources", type=Path, nargs="+")
    args = parser.parse_args()
    for source in args.sources:
        assemble(source, args.prefix)
