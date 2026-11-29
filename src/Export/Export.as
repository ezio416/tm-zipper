namespace Zipper {
    import uint Extract(const string&in pathInFile, const string&in pathOutFolder, const bool force = false) from "Zipper";
    import MemoryBuffer@ ExtractInMemory(PKZip::ZippedFile@ file) from "Zipper";
}
