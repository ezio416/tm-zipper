class Archive {
    MemoryBuffer@ buf;
    string        path;

    Json::Value@ ToJson() {
        Json::Value json = Json::Object();

        json["path"] = path;

        return json;
    }
}
