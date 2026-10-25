namespace Zipper {
    MemoryBuffer@ ExtractInMemory(PKZip::File@ file) {
        if (false
            or file is null
            or file.data is null
        ) {
            return null;
        }

        MemoryBuffer ret;
        if (true
            and file.uncompressedSize > 0x0
            and file.data.GetSize() > 0x0
        ) {
            Decompressor(BitInputStream(file.data), ret);
            ret.Seek(0x0);
        }
        return ret;
    }
}
