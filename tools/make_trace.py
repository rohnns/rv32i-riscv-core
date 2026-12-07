"""Generate the testbench's expected retire/store trace using Unicorn 2.1.4."""
import argparse
from pathlib import Path
import struct
from unicorn import Uc, UC_ARCH_RISCV, UC_MODE_RISCV32, UC_HOOK_MEM_WRITE
from unicorn.riscv_const import UC_RISCV_REG_PC, UC_RISCV_REG_X0

def generate(image):
    words = [int(w, 16) for w in image.read_text().split()]
    cpu = Uc(UC_ARCH_RISCV, UC_MODE_RISCV32)
    cpu.mem_map(0, 4096)
    cpu.reg_write(UC_RISCV_REG_PC, 0)
    cpu.mem_write(0, b"".join(struct.pack("<I", w) for w in words))
    store = []

    def observe_write(cpu, access, address, size, value, context):
        lane = address % 4
        mask = ((1 << size) - 1) << lane
        data = (value & ((1 << (8 * size)) - 1)) << (8 * lane)
        store.append((mask, address, data))

    cpu.hook_add(UC_HOOK_MEM_WRITE, observe_write)
    rows = []
    for _ in range(10000):
        pc = cpu.reg_read(UC_RISCV_REG_PC)
        insn = words[pc // 4]
        if insn == 0x00100073:
            rows.append(f"{pc:08x} ff 00000000 0 00000000 00000000")
            break
        # Only these base opcodes produce a GPR result. x0 writes are discarded.
        rd = (insn >> 7) & 31 if (insn & 127) in (0x03, 0x13, 0x17, 0x33, 0x37, 0x67, 0x6f) else 0
        store.clear()
        cpu.emu_start(pc, 0x1000, count=1)
        value = cpu.reg_read(UC_RISCV_REG_X0 + rd) if rd else 0
        mask, addr, data = store[0] if store else (0, 0, 0)
        rows.append(f"{pc:08x} {rd:02x} {value:08x} {mask:x} {addr:08x} {data:08x}")
    else:
        raise ValueError(f"{image}: missing terminating EBREAK")
    image.with_suffix(".trace").write_text("\n".join(rows) + "\n")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("images", type=Path, nargs="+")
    for image in parser.parse_args().images:
        generate(image)
