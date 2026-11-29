![](https://img.shields.io/badge/Signed-No-FF3333)
<!-- ![](https://img.shields.io/badge/Signed-Yes-00AA00) -->
<!-- ![](https://img.shields.io/badge/dynamic/json?query=downloads&url=https%3A%2F%2Fopenplanet.dev%2Fapi%2Fplugin%2F990&label=Downloads&color=purple) -->
<!-- ![](https://img.shields.io/badge/dynamic/json?query=version&url=https%3A%2F%2Fopenplanet.dev%2Fapi%2Fplugin%2F990&label=Version&color=red) -->
![](https://img.shields.io/badge/Game-TM-blue)
![](https://img.shields.io/badge/Game-MP4-blue)
![](https://img.shields.io/badge/Game-Turbo-blue)
![](https://img.shields.io/badge/Game-Forever-blue)

# Zipper

Handle archive files.

Currently, the plugin is quite limited:
- only supports decompression
- slow
- only supports PKZip files (`.zip` - the most common)
- very slow
- only supports store/deflate compression methods (the most common)
- incredibly slow, seriously do not use this on large files

## Exports
Access everything below through the `Zipper::` namespace

### Functions
```asc
// extract an archive file to a folder, returns number of files extracted
uint Extract(const string&in pathInFile, const string&in pathOutFolder, const bool force = false);

// extract a single zipped file in an archive
MemoryBuffer@ ExtractInMemory(PKZip::ZippedFile@ file);
```

### Classes
```asc
// an archive file
shared class Archive {}

namespace PKZip {
    // an archive file, usually with the extension .zip
    shared class Archive : Zipper::Archive {
        ZippedFile@[] files;

        Archive(MemoryBuffer@ buf);
    }

    // keeps record of files in the archive
    shared class CentralDirectoryFileHeader {
        CentralDirectoryFileHeader(MemoryBuffer@ buf);
    }

    // root structure placed at end of file, describes central directory
    shared class EndOfCentralDirectoryRecord {
        EndOfCentralDirectoryRecord(MemoryBuffer@ buf);
    }

    // a potentially compressed file inside an archive
    shared class ZippedFile {
        ZippedFile(MemoryBuffer@ buf);
    }

    // only present when bit 3 (0x8) of the file's flags is set (crc32 and file sizes unknown at time of writing header)
    shared class FileDataDescriptor {
        FileDataDescriptor(MemoryBuffer@ buf);
    }
}
```
