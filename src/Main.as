const uint    PKZIP_CENTRAL_SIGNATURE = 0x02014b50;
const uint    PKZIP_FILE_SIGNATURE    = 0x04034b50;
const string  PLUGIN_COLOR            = "\\$f0a";
const string  PLUGIN_ICON             = Icons::Code;
Meta::Plugin@ PLUGIN_META             = Meta::ExecutingPlugin();
const string  PLUGIN_TITLE            = PLUGIN_COLOR + PLUGIN_ICON + "\\$g " + PLUGIN_META.Name;
const string  TEST_FILE               = "test.op";

Archive@ g_archive;

void Main() {
    IO::FileSource testFile(TEST_FILE);
    auto buf = testFile.Read(testFile.Size());
    if (buf.GetSize() < 0x20) {
        return;
    }

    buf.Seek(0x0);

    const uint sig = buf.ReadUInt32();
    buf.Seek(buf.GetPosition() - 0x4);
    if (sig != PKZIP_FILE_SIGNATURE) {
        return;
    }

    auto zip = PKZip(TEST_FILE, buf);
    @g_archive = zip;

    PKZipFile@[] sourceFiles;
    PKZipFile@   toml;

    for (uint i = zip.files.Length; i --> 0;) {
        PKZipFile@ file = zip.files[i];

        if (true
            and toml is null
            and file.fileName == "info.toml"
        ) {
            @toml = file;

        } else if (Path::GetExtension(file.fileName) == ".as") {
            sourceFiles.InsertLast(file);
        }
    }

    if (toml !is null) {
        print("toml: " + toml.ToString());
        MemoryBuffer@ buf = toml.Decompress();
        print("  buf len: " + buf.GetSize());
        buf.Seek(0x0);
        print(buf.ReadString(buf.GetSize()));
        // string hex = "" + buf.ReadToHex(buf.GetSize());
        // print(hex);
        // print(Text::DecodeHex(hex));
    }

    for (uint i = 0; i < sourceFiles.Length; i++) {
        print("--------------------------------------------------------------------------");
        print("source file: " + sourceFiles[i].ToString());
        MemoryBuffer@ buf = sourceFiles[i].Decompress();
        print(buf.ReadString(buf.GetSize()));
    }
}

void Render() {
    if (false
        or !S_Enabled
        or (true
            and S_HideWithGame
            and !UI::IsGameUIVisible()
        )
        or (true
            and S_HideWithOP
            and !UI::IsOverlayShown()
        )
    ) {
        return;
    }

    if (UI::Begin(PLUGIN_TITLE + "###main-" + PLUGIN_META.ID, S_Enabled)) {
        RenderWindow();
    }
    UI::End();
}

void RenderMenu() {
    if (UI::MenuItem(PLUGIN_TITLE, "", S_Enabled)) {
        S_Enabled = !S_Enabled;
    }
}

void RenderWindow() {
    if (g_archive !is null) {
        UI::Text(cast<PKZip>(g_archive).ToString());
    }
}

class Archive {
    MemoryBuffer@ buf;
    string        path;

    string ToString() {
        return "Archive()";
    }
}

class PKZip : Archive {
    PKZipCentralDirectory@ centralDirectory;
    PKZipFile@[]           files;

    PKZip(const string&in path, MemoryBuffer@ buf) {
        this.path = path;
        @this.buf = buf;

        buf.Seek(0x0);

        while (!buf.AtEnd()) {
            if (buf.GetPosition() < buf.GetSize() - 0x4) {
                const uint sig = buf.ReadUInt32();
                buf.Seek(buf.GetPosition() - 0x4);
                if (sig == PKZIP_FILE_SIGNATURE) {
                    files.InsertLast(PKZipFile(buf));
                } else if (sig == PKZIP_CENTRAL_SIGNATURE) {
                    @centralDirectory = PKZipCentralDirectory(buf);
                } else {
                    break;
                }
            }
        }
    }

    string ToString() override {
        string ret = "PKZip(\n";
        for (uint i = 0; i < files.Length; i++) {
            ret += files[i].ToString() + ",\n";
        }
        if (centralDirectory !is null) {
            ret += centralDirectory.ToString() + ",\n";
        }
        return ret + ")";
    }
}

class PKZipFile {
    private uint MAGIC_CRC32 = 0xdebb20e3;  // little-endian

    uint                     compressedSize    = 0;
    uint16                   compressionMethod = 0;
    uint                     crc32             = 0;
    MemoryBuffer@            data;
    PKZipFileDataDescriptor@ dataDescriptor;
    MemoryBuffer@            extraField;             // TODO extra field
    uint16                   extraFieldLen     = 0;
    string                   fileName;
    uint16                   fileNameLen       = 0;
    uint16                   flags             = 0;  // TODO flags
    uint16                   modifyDate        = 0;  // TODO modify date
    uint16                   modifyTime        = 0;  // TODO modify time
    string                   path;
    uint                     signature         = 0;
    uint                     uncompressedSize  = 0;
    uint16                   version           = 0;

    PKZipFile(MemoryBuffer@ buf) {
        // buf.Seek(0x0);

        signature         = buf.ReadUInt32();
        version           = buf.ReadUInt16();
        flags             = buf.ReadUInt16();
        compressionMethod = buf.ReadUInt16();
        modifyTime        = buf.ReadUInt16();
        modifyDate        = buf.ReadUInt16();
        crc32             = buf.ReadUInt32();
        compressedSize    = buf.ReadUInt32();
        uncompressedSize  = buf.ReadUInt32();
        fileNameLen       = buf.ReadUInt16();
        extraFieldLen     = buf.ReadUInt16();
        if (fileNameLen > 0) {
            fileName = buf.ReadString(fileNameLen);
        }
        if (extraFieldLen > 0) {
            @extraField = buf.ReadBuffer(extraFieldLen);
        }
        @data = buf.ReadBuffer(compressedSize);
        if (flags & 0x4 == 0x4) {
            @dataDescriptor = PKZipFileDataDescriptor(buf.ReadBuffer(0xc));
        }
    }

    MemoryBuffer@ Decompress() {
        if (false
            or uncompressedSize == 0
            or data is null
            or data.GetSize() == 0x0
        ) {
            return null;
        }

        MemoryBuffer outp;
        Decompressor(BitInputStream(data), outp);
        outp.Seek(0x0);
        return outp;
    }

    string ToString() {
        string ret = "  PKZipFile(\n";
        ret += Text::Format("    signature=0x%x,\n", signature);
        ret += "    version=" + version + ",\n";
        ret += Text::Format("    flags=0x%x,\n", flags);
        ret += "    compressionMethod=" + compressionMethod + ",\n";
        ret += "    modifyTime=" + modifyTime + ",\n";
        ret += "    modifyDate=" + modifyDate + ",\n";
        ret += Text::Format("    crc32=0x%x,\n", crc32);
        ret += "    compressedSize=" +compressedSize + ",\n";
        ret += "    uncompressedSize=" + uncompressedSize + ",\n";
        ret += "    fileName='" + fileName + "',\n";
        if (extraField !is null) {
            extraField.Seek(0x0);
            ret += "    extraField=0x" + extraField.ReadToHex(extraField.GetSize()) + ",\n";
        }
        if (data !is null) {
            data.Seek(0x0);
            ret += "    data=0x" + data.ReadToHex(data.GetSize()) + ",\n";
        }
        if (dataDescriptor !is null) {
            ret += dataDescriptor.ToString() + ",\n";
        }
        return ret + "  )";
    }
}

class PKZipFileDataDescriptor {
    uint compressedSize   = 0;
    uint crc32            = 0;
    uint uncompressedSize = 0;

    PKZipFileDataDescriptor(MemoryBuffer@ buf) {
        // buf.Seek(0x0);

        crc32            = buf.ReadUInt32();
        compressedSize   = buf.ReadUInt32();
        uncompressedSize = buf.ReadUInt32();
    }

    string ToString() {
        string ret = "    PKZipFileDataDescriptor(\n";
        ret += Text::Format("      crc32=0x%x,\n", crc32);
        ret += "      compressedSize=" + compressedSize + ",\n";
        ret += "      uncompressedSize=" + uncompressedSize + ",\n";
        return ret + "    )";
    }
}

class PKZipCentralDirectory {
    uint                     compressedSize     = 0;
    uint16                   compressionMethod  = 0;
    uint                     crc32              = 0;
    uint16                   diskNumberStart    = 0;
    MemoryBuffer@            extraField;              // TODO extra field
    uint16                   extraFieldLen      = 0;
    uint                     externalAttributes = 0;  // TODO external attributes
    string                   fileComment;
    uint16                   fileCommentLen     = 0;
    string                   fileName;
    uint16                   fileNameLen        = 0;
    uint16                   flags              = 0;  // TODO flags
    uint16                   internalAttributes = 0;  // TODO internal attributes
    uint                     localHeaderOffset  = 0;
    uint16                   modifyDate         = 0;  // TODO modify date
    uint16                   modifyTime         = 0;  // TODO modify time
    uint                     signature          = 0;
    uint                     uncompressedSize   = 0;
    uint16                   version            = 0;
    uint16                   versionNeeded      = 0;

    PKZipCentralDirectory(MemoryBuffer@ buf) {
        signature          = buf.ReadUInt32();
        version            = buf.ReadUInt16();
        versionNeeded      = buf.ReadUInt16();
        flags              = buf.ReadUInt16();
        compressionMethod  = buf.ReadUInt16();
        modifyTime         = buf.ReadUInt16();
        modifyDate         = buf.ReadUInt16();
        crc32              = buf.ReadUInt32();
        compressedSize     = buf.ReadUInt32();
        uncompressedSize   = buf.ReadUInt32();
        fileNameLen        = buf.ReadUInt16();
        extraFieldLen      = buf.ReadUInt16();
        fileCommentLen     = buf.ReadUInt16();
        diskNumberStart    = buf.ReadUInt16();
        internalAttributes = buf.ReadUInt16();
        externalAttributes = buf.ReadUInt32();
        localHeaderOffset  = buf.ReadUInt32();
        if (fileNameLen > 0) {
            fileName = buf.ReadString(fileNameLen);
        }
        if (extraFieldLen > 0) {
            extraField = buf.ReadBuffer(extraFieldLen);
        }
        if (fileCommentLen > 0) {
            fileComment = buf.ReadString(fileCommentLen);
        }
    }

    string ToString() {
        string ret = "  PKZipCentralDirectory(\n";
        ret += Text::Format("    signature=0x%x,\n", signature);
        ret += "    version=" + version + ",\n";
        ret += "    versionNeeded=" + versionNeeded + ",\n";
        ret += Text::Format("    flags=0x%x,\n", flags);
        ret += "    compressionMethod=" + compressionMethod + ",\n";
        ret += "    modifyTime=" + modifyTime + ",\n";
        ret += "    modifyDate=" + modifyDate + ",\n";
        ret += Text::Format("    crc32=0x%x,\n", crc32);
        ret += "    compressedSize=" + compressedSize + ",\n";
        ret += "    uncompressedSize=" + uncompressedSize + ",\n";
        ret += "    diskNumberStart=" + diskNumberStart + ",\n";
        ret += Text::Format("    internalAttributes=0x%x,\n", internalAttributes);
        ret += Text::Format("    externalAttributes=0x%x,\n", externalAttributes);
        ret += Text::Format("    localHeaderOffset=0x%x,\n", localHeaderOffset);
        ret += "    fileName='" + fileName + "',\n";
        if (extraField !is null) {
            extraField.Seek(0x0);
            ret += "    extraField=0x" + extraField.ReadToHex(extraField.GetSize()) + ",\n";
        }
        ret += "    fileComment='" + fileComment + "',\n";
        return ret + "  )";
    }
}
