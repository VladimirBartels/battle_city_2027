#!/usr/bin/env python3
"""Makes a library for the iOS Simulator on Apple silicon out of the one for an iPhone.

    simulator_library.py <library for the iPhone> <new library for the simulator>

The export templates of Godot 4.8 have no arm64 code for the simulator, only x86_64, and the simulators of Xcode 27 run
nothing but arm64. The code for the iPhone is arm64 as well. What keeps it out of the simulator is a note in every
object file that names the platform. This changes the note in a copy, no code is touched.
"""
import mmap
import shutil
import struct
import sys

ARCHIVE_MAGIC = b"!<arch>\n"
MEMBER_HEADER_SIZE = 60
MACH_O_64_MAGIC = 0xFEEDFACF
MACH_O_HEADER_SIZE = 32
CPU_ARM64 = 0x0100000C
LC_BUILD_VERSION = 0x32
PLATFORM_IOS = 2
PLATFORM_IOS_SIMULATOR = 7


def change_object(data, start: int) -> int:
    """Returns the number of notes changed in the object file at this place."""
    cpu, command_count = struct.unpack_from("<I8xI", data, start + 4)
    if cpu != CPU_ARM64:
        raise ValueError("the library has code that is not arm64")
    changed = 0
    position = start + MACH_O_HEADER_SIZE
    for _ in range(command_count):
        command, size = struct.unpack_from("<II", data, position)
        if command == LC_BUILD_VERSION:
            platform = struct.unpack_from("<I", data, position + 8)[0]
            if platform != PLATFORM_IOS:
                raise ValueError(f"an object file is for platform {platform}, not for iOS")
            struct.pack_into("<I", data, position + 8, PLATFORM_IOS_SIMULATOR)
            changed += 1
        position += size
    return changed


def change_library(data) -> int:
    """Returns the number of object files changed."""
    if data[: len(ARCHIVE_MAGIC)] != ARCHIVE_MAGIC:
        raise ValueError("this is not a static library")
    objects = 0
    position = len(ARCHIVE_MAGIC)
    while position + MEMBER_HEADER_SIZE <= len(data):
        header = data[position : position + MEMBER_HEADER_SIZE]
        size = int(header[48:58])
        content = position + MEMBER_HEADER_SIZE
        # A long name stands in front of the content and counts as a part of it.
        name_size = int(header[3:16]) if header.startswith(b"#1/") else 0
        start = content + name_size
        if size - name_size >= MACH_O_HEADER_SIZE and struct.unpack_from("<I", data, start)[0] == MACH_O_64_MAGIC:
            if change_object(data, start) != 1:
                raise ValueError("an object file does not name its platform")
            objects += 1
        position = content + size + size % 2
    if objects == 0:
        raise ValueError("the library has no object files")
    return objects


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit("Usage: simulator_library.py <library for the iPhone> <new library for the simulator>")
    source, target = sys.argv[1:]
    shutil.copyfile(source, target)
    with open(target, "r+b") as file, mmap.mmap(file.fileno(), 0) as data:
        try:
            objects = change_library(data)
        except ValueError as error:
            sys.exit(f"{source}: {error}")
    print(f"{objects} object files are for the simulator now")


if __name__ == "__main__":
    main()
