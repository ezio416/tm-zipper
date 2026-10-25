const uint PKZIP_CDFH_SIG = 0x02014b50;  // central directory file header
const uint PKZIP_EOCD_SIG = 0x06054b50;  // end of central directory record
const uint PKZIP_LFH_SIG  = 0x04034b50;  // local file header

class PKZip : Archive {
    PKZipCentralDirectoryFileHeader@[] directoryEntries;
    PKZipEndOfCentralDirectoryRecord@  endRecord;
    PKZipFile@[]                       files;

    PKZip(const string&in path, MemoryBuffer@ buf) {
        this.path = path;
        @this.buf = buf;

        if (buf.GetSize() < 0x16) {
            throw("buffer too small");
        }

        if (buf.GetSize() > 0xffffffff) {
            throw("buffer too large");
        }

        buf.Seek(0x0);
        if (buf.ReadString(0x2) != "PK") {
            throw("not a PKZip file");
        }

        for (uint64 pos = buf.GetSize() - 0x16;; pos--) {
            buf.Seek(pos);
            if (buf.ReadUInt32() == PKZIP_EOCD_SIG) {
                buf.Seek(pos);
                break;
            }
            if (pos == 0x0) {
                throw("didn't find central directory end record");
            }
        }

        @endRecord = PKZipEndOfCentralDirectoryRecord(buf);

        if (endRecord.totalEntries == 0) {
            return;
        }

        buf.Seek(endRecord.directoryOffset);
        if (buf.GetSize() - buf.GetPosition() < endRecord.directorySize + endRecord.size) {
            throw("buffer too small");
        }

        for (uint i = 0; i < endRecord.totalEntries; i++) {
            directoryEntries.InsertLast(PKZipCentralDirectoryFileHeader(buf));
            if (buf.GetPosition() > endRecord.directoryOffset + endRecord.directorySize) {
                throw("not finished iterating central directory file headers");
            }
        }

        for (uint i = 0; i < directoryEntries.Length; i++) {
            buf.Seek(directoryEntries[i].localHeaderOffset);
            files.InsertLast(PKZipFile(buf));
        }
    }

    Json::Value@ ToJson() override {
        Json::Value json = Archive::ToJson();

        json["directoryEntries"] = Json::Array();
        for (uint i = 0; i < directoryEntries.Length; i++) {
            json["directoryEntries"].Add(directoryEntries[i].ToJson());
        }
        json["endRecord"] = endRecord.ToJson();
        json["files"] = Json::Array();
        for (uint i = 0; i < files.Length; i++) {
            json["files"].Add(files[i].ToJson());
        }

        return json;
    }

    string ToString() {
        return "PKZip: " + Json::Write(ToJson(), true);
    }
}

class PKZipCentralDirectoryFileHeader {
    uint          compressedSize;
    uint16        compressionMethod;
    uint          crc32;
    uint16        diskNumStart;
    uint          externalAttributes;  // TODO external attributes
    MemoryBuffer@ extraField;          // TODO extra field
    uint16        extraFieldLen;
    string        fileComment;
    uint16        fileCommentLen;
    string        fileName;
    uint16        fileNameLen;
    uint16        flags;               // TODO flags
    uint16        internalAttributes;  // TODO internal attributes
    uint          localHeaderOffset;
    uint16        modifyDate;          // TODO modify date
    uint16        modifyTime;          // TODO modify time
    uint          signature = PKZIP_CDFH_SIG;
    uint          uncompressedSize;
    uint16        version;
    uint16        versionNeeded;

    PKZipCentralDirectoryFileHeader(MemoryBuffer@ buf) {
        if (buf.GetSize() - buf.GetPosition() < 0x46) {
            throw("buffer too small");
        }

        if (buf.ReadUInt32() != signature) {
            throw("mismatched signature");
        }

        version            = buf.ReadUInt16();
        versionNeeded      = buf.ReadUInt16();
        flags              = buf.ReadUInt16();
        compressionMethod  = buf.ReadUInt16();
        modifyTime         = buf.ReadUInt16();
        modifyDate         = buf.ReadUInt16();
        crc32              = buf.ReadUInt32();
        compressedSize     = buf.ReadUInt32();
        if (compressedSize == 0xffffffff) {
            throw("64-bit zip files are not supported");
        }
        uncompressedSize   = buf.ReadUInt32();
        fileNameLen        = buf.ReadUInt16();
        extraFieldLen      = buf.ReadUInt16();
        fileCommentLen     = buf.ReadUInt16();
        diskNumStart       = buf.ReadUInt16();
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

    Json::Value@ ToJson() {
        Json::Value json = Json::Object();

        json["compressedSize"]     = compressedSize;
        json["compressionMethod"]  = compressionMethod;
        json["crc32"]              = crc32;
        json["diskNumStart"]       = diskNumStart;
        json["externalAttributes"] = externalAttributes;
        // json["extraField"]         = extraField;
        json["extraFieldLen"]      = extraFieldLen;
        json["fileComment"]        = fileComment;
        json["fileCommentLen"]     = fileCommentLen;
        json["fileName"]           = fileName;
        json["fileNameLen"]        = fileNameLen;
        json["flags"]              = flags;
        json["internalAttributes"] = internalAttributes;
        json["localHeaderOffset"]  = localHeaderOffset;
        json["modifyDate"]         = modifyDate;
        json["modifyTime"]         = modifyTime;
        json["signature"]          = signature;
        json["uncompressedSize"]   = uncompressedSize;
        json["version"]            = version;
        json["versionNeeded"]      = versionNeeded;

        return json;
    }

    string ToString() {
        return "PKZipCentralDirectoryFileHeader: " + Json::Write(ToJson(), true);
    }
}

class PKZipEndOfCentralDirectoryRecord {
    string comment;
    uint16 commentLen;
    uint   directoryOffset;
    uint   directorySize;
    uint16 diskNum;
    uint16 diskNumCD;
    uint16 diskEntries;
    uint   offset;
    uint   signature = PKZIP_EOCD_SIG;
    uint   size;
    uint16 totalEntries;

    PKZipEndOfCentralDirectoryRecord(MemoryBuffer@ buf) {
        offset = buf.GetPosition();

        if (buf.GetSize() - offset < 0x16) {
            throw("buffer too small");
        }

        if (buf.ReadUInt32() != signature) {
            throw("mismatched signature");
        }

        diskNum = buf.ReadUInt16();
        if (diskNum == 0xffff) {
            throw("64-bit zip files are not supported");
        }
        if (diskNum > 0) {
            throw("multi-disk zip files are not supported");
        }
        diskNumCD = buf.ReadUInt16();
        diskEntries = buf.ReadUInt16();
        totalEntries = buf.ReadUInt16();
        directorySize = buf.ReadUInt32();
        directoryOffset = buf.ReadUInt32();
        commentLen = buf.ReadUInt16();
        if (commentLen > 0) {
            comment = buf.ReadString(commentLen);
        }

        size = 0x16 + commentLen;
    }

    Json::Value@ ToJson() {
        Json::Value json = Json::Object();

        json["signature"]       = signature;
        json["diskNum"]         = diskNum;
        json["diskNumCD"]       = diskNumCD;
        json["diskEntries"]     = diskEntries;
        json["totalEntries"]    = totalEntries;
        json["directorySize"]   = directorySize;
        json["directoryOffset"] = directoryOffset;
        json["commentLen"]      = commentLen;
        json["comment"]         = comment;

        json["offset"]          = offset;
        json["size"]            = size;

        return json;
    }

    string ToString() {
        return "PKZipEndOfCentralDirectoryRecord: " + Json::Write(ToJson(), true);
    }
}

class PKZipFile {
    uint                     compressedSize;
    uint16                   compressionMethod;
    uint                     crc32;
    MemoryBuffer@            data;
    PKZipFileDataDescriptor@ dataDescriptor;
    MemoryBuffer@            extraField;  // TODO extra field
    uint16                   extraFieldLen;
    string                   fileName;
    uint16                   fileNameLen;
    uint16                   flags;       // TODO flags
    uint16                   modifyDate;  // TODO modify date
    uint16                   modifyTime;  // TODO modify time
    uint                     signature = PKZIP_LFH_SIG;
    uint                     uncompressedSize;
    uint16                   version;

    PKZipFile(MemoryBuffer@ buf) {
        if (buf.GetSize() - buf.GetPosition() < 0x1e) {
            throw("buffer too small");
        }

        if (buf.ReadUInt32() != signature) {
            throw("mismatched signature");
        }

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
        if (flags & 0x8 == 0x8) {
            @dataDescriptor = PKZipFileDataDescriptor(buf.ReadBuffer(0xc));
        }
    }

    // MemoryBuffer@ Decompress() {
    //     if (false
    //         or uncompressedSize == 0
    //         or data is null
    //         or data.GetSize() == 0x0
    //     ) {
    //         return null;
    //     }

    //     MemoryBuffer outp;
    //     Decompressor(BitInputStream(data), outp);
    //     outp.Seek(0x0);
    //     return outp;
    // }

    Json::Value@ ToJson() {
        Json::Value json = Json::Object();

        json["compressedSize"]    = compressedSize;
        json["compressionMethod"] = compressionMethod;
        json["crc32"]             = crc32;
        // json["data"]              = data;
        json["dataDescriptor"]    = dataDescriptor !is null ? dataDescriptor.ToJson() : Json::Value();
        // json["extraField"]        = extraField;
        json["extraFieldLen"]     = extraFieldLen;
        json["fileName"]          = fileName;
        json["fileNameLen"]       = fileNameLen;
        json["flags"]             = flags;
        json["modifyDate"]        = modifyDate;
        json["modifyTime"]        = modifyTime;
        json["signature"]         = signature;
        json["uncompressedSize"]  = uncompressedSize;
        json["version"]           = version;

        return json;
    }

    string ToString() {
        return "PKZipFile: " + Json::Write(ToJson(), true);
    }
}

class PKZipFileDataDescriptor {
    uint compressedSize;
    uint crc32;
    uint uncompressedSize;

    PKZipFileDataDescriptor(MemoryBuffer@ buf) {
        crc32            = buf.ReadUInt32();
        compressedSize   = buf.ReadUInt32();
        uncompressedSize = buf.ReadUInt32();
    }

    Json::Value@ ToJson() {
        Json::Value json = Json::Object();

        json["compressedSize"]   = compressedSize;
        json["crc32"]            = crc32;
        json["uncompressedSize"] = uncompressedSize;

        return json;
    }

    string ToString() {
        return "PKZipFileDataDescriptor: " + Json::Write(ToJson(), true);
    }
}
