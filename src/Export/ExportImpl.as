namespace Zipper {
    MemoryBuffer@ ExtractInMemory(PKZip::ZippedFile@ file) {
        if (false
            or file is null
            or file.data is null
        ) {
            return null;
        }

        switch (file.compressionMethod) {
            case 0:  // store
                return file.data;

            case 8: {  // deflate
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

            default:
                return null;  // for AS compiler
        }
    }
}
