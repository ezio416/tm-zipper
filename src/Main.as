const string  PLUGIN_COLOR            = "\\$f0a";
const string  PLUGIN_ICON             = Icons::Code;
Meta::Plugin@ PLUGIN_META             = Meta::ExecutingPlugin();
const string  PLUGIN_TITLE            = PLUGIN_COLOR + PLUGIN_ICON + "\\$g " + PLUGIN_META.Name;
const string  TEST_FILE               = "test.op";
// const string  TEST_FILE               = "hi.zip";

Zipper::Archive@ g_archive;

void Main() {
    IO::FileSource testFile(TEST_FILE);
    auto buf = testFile.Read(testFile.Size());

    auto zip = Zipper::PKZip::Archive(buf);
    // print(zip.ToString());
    @g_archive = zip;

    Zipper::PKZip::File@[] sourceFiles;
    Zipper::PKZip::File@   toml;

    for (uint i = zip.files.Length; i --> 0;) {
        Zipper::PKZip::File@ file = zip.files[i];

        if (true
            and toml is null
            and file.fileName == "info.toml"
        ) {
            @toml = file;

        } else if (Path::GetExtension(file.fileName) == ".as") {
            sourceFiles.InsertLast(file);
        }
    }

    // if (toml !is null) {
    //     print("toml: " + toml.ToString());
    //     MemoryBuffer uncompressed;
    //     if (true
    //         and toml.uncompressedSize > 0x0
    //         and toml.data !is null
    //         and toml.data.GetSize() > 0x0
    //     ) {
    //         Decompressor(BitInputStream(toml.data), uncompressed);
    //     }
    //     uncompressed.Seek(0x0);
    //     print(uncompressed.ReadString(uncompressed.GetSize()));
    // }

    // for (uint i = 0; i < sourceFiles.Length; i++) {
    //     print("source file: " + sourceFiles[i].ToString());
    //     MemoryBuffer uncompressed;
    //     if (true
    //         and sourceFiles[i].uncompressedSize > 0x0
    //         and sourceFiles[i].data !is null
    //         and sourceFiles[i].data.GetSize() > 0x0
    //     ) {
    //         Decompressor(BitInputStream(sourceFiles[i].data), uncompressed);
    //     }
    //     uncompressed.Seek(0x0);
    //     print(uncompressed.ReadString(uncompressed.GetSize()));
    // }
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
        UI::Text(cast<Zipper::PKZip::Archive>(g_archive).ToString());
    }
}
