package ystyle::create_cjxt_app

import tomlcj.*
import std.collection.ArrayList
import std.io.ByteBuffer

/** 模板元信息（templates/<name>/template.toml）。 */
public class TemplateManifest {
    public var name: String = ""
    public var title: String = ""
    public var description: String = ""
    /** 该模板支持的特性（特性名列表）；不在列表里的特性生成时报错。 */
    public var features: ArrayList<String> = ArrayList<String>()
    /** 未显式指定 --features 时默认勾选的特性。 */
    public var defaultFeatures: ArrayList<String> = ArrayList<String>()
    public init() {}
}

/** 特性元信息（features/<name>/feature.toml）。 */
public class FeatureManifest {
    public var name: String = ""
    public var title: String = ""
    public var description: String = ""
    /** 兼容的模板名；空表示全部模板可用。 */
    public var templates: ArrayList<String> = ArrayList<String>()
    /** 注入 src/main.cj 特性标记处的代码行（如 ".UseComponent()"）。 */
    public var wiring: ArrayList<String> = ArrayList<String>()
    /** 需要追加到项目 cjpm.toml [dependencies] 的依赖，形如 `mcp = "2.3.18"`。 */
    public var deps: ArrayList<String> = ArrayList<String>()
    /** 无法自动接入时给用户的手工步骤。 */
    public var manual: ArrayList<String> = ArrayList<String>()
    public init() {}
}

func parseTomlObject(bytes: Array<Byte>): ?TomlObject {
    try {
        return Some(Decoder(ByteBuffer(bytes)).decode())
    } catch (e: Exception) {
        return None
    }
}

func readStr(obj: TomlObject, key: String): String {
    match (obj.get(key)) {
        case Some(tv) =>
            try {
                tv.asString().value
            } catch (e: Exception) {
                ""
            }
        case None => ""
    }
}

func readStrArray(obj: TomlObject, key: String): ArrayList<String> {
    let out = ArrayList<String>()
    match (obj.get(key)) {
        case Some(tv) =>
            try {
                let arr = tv.asArray()
                for (i in 0..arr.size) {
                    out.add(arr[i].asString().value)
                }
            } catch (e: Exception) {
                // 非法数组按空处理，由调用方报「没有特性」
                ()
            }
        case None => ()
    }
    out
}

/** 解析 template.toml 文本；TOML 非法时返回带默认值的空清单（name 为空表示无效）。 */
public func parseTemplateManifest(tomlText: String): TemplateManifest {
    let m = TemplateManifest()
    match (parseTomlObject(tomlText.toArray())) {
        case Some(obj) =>
            m.name = readStr(obj, "name")
            m.title = readStr(obj, "title")
            m.description = readStr(obj, "description")
            m.features = readStrArray(obj, "features")
            m.defaultFeatures = readStrArray(obj, "default_features")
        case None => ()
    }
    m
}

/** 解析 feature.toml 文本；TOML 非法时返回带默认值的空清单。 */
public func parseFeatureManifest(tomlText: String): FeatureManifest {
    let m = FeatureManifest()
    match (parseTomlObject(tomlText.toArray())) {
        case Some(obj) =>
            m.name = readStr(obj, "name")
            m.title = readStr(obj, "title")
            m.description = readStr(obj, "description")
            m.templates = readStrArray(obj, "templates")
            m.wiring = readStrArray(obj, "wiring")
            m.deps = readStrArray(obj, "deps")
            m.manual = readStrArray(obj, "manual")
        case None => ()
    }
    m
}
