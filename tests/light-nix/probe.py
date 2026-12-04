#!/usr/bin/env python3
import struct
import sys

from PIL import Image, ImageFont


def words(path):
    data = open(path, "rb").read()
    return struct.unpack("<" + "I" * (len(data) // 4), data)


def main():
    command = sys.argv[1]
    if command == "words":
        print(" ".join(str(word) for word in words(sys.argv[2])))
    elif command == "word":
        print(words(sys.argv[2])[int(sys.argv[3])])
    elif command == "size":
        print(len(open(sys.argv[2], "rb").read()))
    elif command == "pixel":
        path, x, y, width = (
            sys.argv[2],
            int(sys.argv[3]),
            int(sys.argv[4]),
            int(sys.argv[5]),
        )
        data = open(path, "rb").read()
        index = (y * width + x) * 4
        print(*data[index : index + 4])
    elif command == "first-opaque":
        data = open(sys.argv[2], "rb").read()
        for index in range(0, len(data), 4):
            if data[index + 3] == 255:
                print(index // 4, *data[index : index + 4])
                return
        print(-1, 0, 0, 0, 0)
    elif command == "find-color":
        image = Image.open(sys.argv[2]).convert("RGBA")
        target = tuple(int(value) for value in sys.argv[3:6])
        for y in range(image.height):
            for x in range(image.width):
                pixel = image.getpixel((x, y))
                if pixel[:3] == target and pixel[3] == 255:
                    print(x, y)
                    return
        print(-1, -1)
    elif command == "border":
        meta = words(sys.argv[2])
        print((meta[2] - meta[4]) // 2)
    elif command == "cmp-content":
        image = Image.open(sys.argv[2]).convert("RGBA")
        data = open(sys.argv[3], "rb").read()
        meta = words(sys.argv[4])
        border = (meta[2] - meta[4]) // 2
        width = meta[2]
        for y in range(image.height):
            for x in range(image.width):
                if image.getpixel((x, y))[3] != 255:
                    continue
                index = ((y + border) * width + (x + border)) * 4
                if tuple(data[index : index + 4]) != image.getpixel((x, y)):
                    print(f"mismatch at {x},{y}")
                    sys.exit(1)
        sys.exit(0)
    elif command == "cmp-alpha":
        image = Image.open(sys.argv[2]).convert("RGBA")
        data = open(sys.argv[3], "rb").read()
        meta = words(sys.argv[4])
        border = (meta[2] - meta[4]) // 2
        width = meta[2]
        for y in range(image.height):
            for x in range(image.width):
                if image.getpixel((x, y))[3] != 255:
                    continue
                index = ((y + border) * width + (x + border)) * 4
                if data[index + 3] != image.getpixel((x, y))[3]:
                    print(f"alpha mismatch at {x},{y}")
                    sys.exit(1)
        sys.exit(0)
    elif command == "bbox":
        font = ImageFont.truetype(sys.argv[2], int(sys.argv[3]))
        left, top, right, bottom = font.getbbox(sys.argv[4])
        print(right - left, bottom - top)
    elif command == "check-rgba":
        path, width, height = sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
        size = len(open(path, "rb").read())
        if size != width * height * 4:
            print(f"size {size} != {width * height * 4}")
            sys.exit(1)
    else:
        raise SystemExit(f"unknown command: {command}")


if __name__ == "__main__":
    main()
