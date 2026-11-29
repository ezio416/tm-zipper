namespace Zipper {
    uint Extract(const string&in pathInFile, const string&in pathOutFolder, const bool force = false) {
        if (!IO::FileExists(pathInFile)) {
            warn("file not found: " + pathInFile);
            return 0;
        }

        if (IO::FolderExists(pathOutFolder)) {
            warn("output folder exists already: " + pathOutFolder);
            if (!force) {
                return 0;
            }
        }

        try {
            IO::CreateFolder(pathOutFolder);
        } catch {
            error("failed to create output folder: " + pathOutFolder + " | " + getExceptionInfo());
            return 0;
        }

        IO::File input(pathInFile, IO::FileMode::Read);
        MemoryBuffer@ buf = input.Read(input.Size());
        input.Close();

        uint ret = 0;

        PKZip::Archive arch(buf);
        for (uint i = 0; i < arch.files.Length; i++) {
            PKZip::ZippedFile@ file = arch.files[i];

            MemoryBuffer@ extracted;
            try {
                @extracted = ExtractInMemory(file);
            } catch {
                error("failed to extract file: " + file.fileName + " | " + getExceptionInfo());
                continue;
            }

            if (false
                or extracted is null
                or extracted.GetSize() == 0x0
            ) {
                warn("empty extract buffer: " + file.fileName);
                continue;
            }

            const string outPath = Path::Join(pathOutFolder, file.fileName);
            if (IO::FileExists(outPath)) {
                warn("file exists already: " + outPath);
                if (!force) {
                    continue;
                }
            }

            const string outDir = Path::GetDirectoryName(outPath);
            try {
                IO::CreateFolder(outDir);
            } catch {
                error("failed to create folder: " + outDir + " | " + getExceptionInfo());
                continue;
            }

            try {
                IO::File output(outPath, IO::FileMode::Write);
                output.Write(extracted);
                output.Close();
            } catch {
                error("failed to write file: " + outPath + " | " + getExceptionInfo());
                continue;
            }

            ret++;
        }

        return ret;
    }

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
