namespace Zipper {
    // an archive file
    shared class Archive {
        MemoryBuffer@ buf;

        Json::Value@ ToJson() {
            Json::Value json = Json::Object();

            if (buf !is null) {
                const uint64 pos = buf.GetPosition();
                buf.Seek(0x0);
                json["buf"] = "0x" + buf.ReadToHex(buf.GetSize());
                buf.Seek(pos);
            }

            return json;
        }
    }
}
