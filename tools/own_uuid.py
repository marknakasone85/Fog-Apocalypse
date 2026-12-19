#!/usr/bin/env python3
"""Gives a Mac program its own Mach-O UUID (the app must be signed again afterwards).

   own_uuid.py PROGRAM NAME        NAME: anything that is different for every game and every build

Why: every game exported from the same Godot version is the same program file, so they all carry the same
UUID. macOS keeps its "Local Network" permission by that UUID, and with several apps sharing one it goes
wrong: no question is asked and the game is silently kept off the Wi-Fi (Apple TN3179). That is what
stopped two Macs joining each other, in this game and in Goat War Front."""
import struct, sys, uuid

LC_UUID = 0x1B


def slices(data):
    magic = struct.unpack_from(">I", data, 0)[0]
    if magic in (0xCAFEBABE, 0xCAFEBABF):                      # several chips in one file
        wide = magic == 0xCAFEBABF
        n = struct.unpack_from(">I", data, 4)[0]
        for i in range(n):
            if wide:
                cpu, _, off, _size, _, _ = struct.unpack_from(">IIQQII", data, 8 + i * 32)
            else:
                cpu, _, off, _size, _ = struct.unpack_from(">IIIII", data, 8 + i * 20)
            yield cpu, off
    else:
        yield struct.unpack_from("<I", data, 4)[0], 0


def main():
    path, name = sys.argv[1], sys.argv[2]
    data = bytearray(open(path, "rb").read())
    done = 0
    for cpu, off in slices(data):
        magic, _cpu, _sub, _type, ncmds, _size = struct.unpack_from("<IIIIII", data, off)
        if magic != 0xFEEDFACF:
            sys.exit("%s: not a 64-bit Mach-O program at %d" % (path, off))
        at = off + 32
        for _ in range(ncmds):
            cmd, size = struct.unpack_from("<II", data, at)
            if cmd == LC_UUID:
                new = uuid.uuid5(uuid.NAMESPACE_URL, "%s/%x" % (name, cpu))
                data[at + 8:at + 24] = new.bytes
                print("  chip %x: %s" % (cpu, str(new).upper()))
                done += 1
            at += size
    if done == 0:
        sys.exit("%s: no UUID found to change" % path)
    open(path, "wb").write(data)


main()
