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
