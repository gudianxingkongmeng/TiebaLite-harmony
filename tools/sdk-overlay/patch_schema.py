"""Adds the "alternateIcons" field to a modulecheck/app.json schema copy.

The 26.0.0 Beta1 SDK shipped with DevEco does not whitelist "alternateIcons" in
app.json5, so hvigor rejects it with:
    app -> must be equal to one of the allowed values
    app.alternateIcons -> property name must be valid

Usage: python patch_schema.py <app.json> [<app.json> ...]
Keep this file ASCII-only.
"""
import json
import sys

ALT_ICONS_PROP = {
    "description": "Indicates the alternate icons of the application, switchable at runtime by name.",
    "type": "array",
    "maxItems": 100,
    "items": {
        "type": "object",
        "required": ["name", "icon"],
        "propertyNames": {"enum": ["name", "icon"]},
        "properties": {
            "name": {
                "description": "Unique name of the alternate icon.",
                "type": "string",
                "maxLength": 255
            },
            "icon": {
                "description": "Index to the alternate icon resource, in the format of \"$media:icon_name\".",
                "type": "string",
                "pattern": "^[$]media:[0-9a-zA-Z_.]+$"
            }
        }
    }
}


def walk(node, stats):
    if isinstance(node, dict):
        pn = node.get("propertyNames")
        if isinstance(pn, dict):
            en = pn.get("enum")
            if isinstance(en, list) and "bundleName" in en and "icon" in en and "alternateIcons" not in en:
                en.insert(en.index("icon") + 1, "alternateIcons")
                stats["enums"] = stats.get("enums", 0) + 1
        props = node.get("properties")
        if isinstance(props, dict) and "bundleName" in props and "versionCode" in props:
            if "alternateIcons" not in props:
                new_props = {}
                for k, v in props.items():
                    new_props[k] = v
                    if k == "icon":
                        new_props["alternateIcons"] = ALT_ICONS_PROP
                node["properties"] = new_props
                stats["props"] = stats.get("props", 0) + 1
                props = new_props
        for k in list(node.keys()):
            walk(node[k], stats)
    elif isinstance(node, list):
        for item in node:
            walk(item, stats)


def patch(path):
    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)
    stats = {}
    walk(data, stats)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print("%s -> enums=%s props=%s" % (path, stats.get("enums", 0), stats.get("props", 0)))


for p in sys.argv[1:]:
    patch(p)
