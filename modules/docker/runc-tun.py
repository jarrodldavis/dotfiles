#!/usr/bin/env python3
import json
import os
import shutil
import sys
import tempfile

def mapped_id(mappings, id_):
    for mapping in mappings:
        offset = id_ - mapping["containerID"]
        if 0 <= offset < mapping["size"]:
            return mapping["hostID"] + offset

    raise ValueError(f"No namespace mapping for ID {id_}")


def configure_idmapped_mounts(spec):
    with open("/etc/docker/workspace-idmap.json") as f:
        config = json.load(f)

    linux = spec.get("linux", {})
    uid_mappings = linux.get("uidMappings", [])
    gid_mappings = linux.get("gidMappings", [])

    if not uid_mappings or not gid_mappings:
        return

    uid = config["uid"]
    gid = config["gid"]

    mapped_uid = mapped_id(uid_mappings, uid)
    mapped_gid = mapped_id(gid_mappings, gid)

    roots = [
        os.path.realpath(root)
        for root in config["roots"]
    ]

    for mount in spec.get("mounts", []):
        options = mount.get("options", [])

        if not {"bind", "rbind"}.intersection(options):
            continue

        source = mount.get("source", "")

        if not os.path.isabs(source):
            continue

        source = os.path.realpath(source)

        if not any(
            os.path.commonpath([root, source]) == root
            for root in roots
        ):
            continue

        if not os.path.isdir(source):
            continue

        if (
            "uidMappings" in mount
            or "gidMappings" in mount
            or {"idmap", "ridmap"}.intersection(options)
        ):
            raise ValueError(
                f"Existing ID mapping for {source}"
            )

        mount["options"] = [*options, "idmap"]

        mount["uidMappings"] = [{
            "containerID": uid,
            "hostID": mapped_uid,
            "size": 1
        }]

        mount["gidMappings"] = [{
            "containerID": gid,
            "hostID": mapped_gid,
            "size": 1
        }]

def configure_nested_procfs(spec):
    linux = spec.get("linux", {})

    if not linux.get("uidMappings"):
        return

    if not linux.get("gidMappings"):
        return

    for key in ("maskedPaths", "readonlyPaths"):
        if key in linux:
            linux[key] = [
                path
                for path in linux[key]
                if not path.startswith("/proc/")
            ]

args = sys.argv[1:]

if "create" in args or "run" in args:
    bundle = os.getcwd()

    for i, arg in enumerate(args):
        if arg in ("--bundle", "-b") and i + 1 < len(args):
            bundle = args[i + 1]
            break
        if arg.startswith("--bundle="):
            bundle = arg.split("=", 1)[1]
            break

    path = os.path.join(bundle, "config.json")

    with open(path) as f:
        spec = json.load(f)

    configure_idmapped_mounts(spec)
    configure_nested_procfs(spec)

    linux = spec.setdefault("linux", {})
    devices = linux.setdefault("devices", [])

    if not any(d.get("path") == "/dev/net/tun" for d in devices):
        devices.append({
            "path": "/dev/net/tun",
            "type": "c",
            "major": 10,
            "minor": 200,
            "fileMode": 0o666,
            "uid": 0,
            "gid": 0
        })

    resources = linux.setdefault("resources", {})
    rules = resources.setdefault("devices", [])

    if not any(
        r.get("allow") is True
        and r.get("type") == "c"
        and r.get("major") == 10
        and r.get("minor") == 200
        and set("rw").issubset(set(r.get("access", "")))
        for r in rules
    ):
        rules.append({
            "allow": True,
            "type": "c",
            "major": 10,
            "minor": 200,
            "access": "rwm"
        })

    fd, tmp = tempfile.mkstemp(dir=bundle)
    try:
        with os.fdopen(fd, "w") as f:
            json.dump(spec, f)
        shutil.copymode(path, tmp)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)

os.execv("/usr/bin/runc", ["runc", *args])
