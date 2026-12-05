"""Import the full-equipment PMD and pack its textures in a private Blender file.

Blender arguments after -- are SOURCE_PMD MMD_TOOLS_CHECKOUT OUTPUT_BLEND.
MMD Tools' OpenCC wheel is unpacked beside the local output for file-based dictionaries.
"""
import argparse
import importlib
from pathlib import Path
import sys
from zipfile import ZipFile

import bpy


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("plugin", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    source = args.source.resolve(strict=True)
    plugin = args.plugin.resolve(strict=True)
    out = args.output.resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    deps = out.parent / "mmd-import-deps"
    wheel, = (plugin/"mmd_tools/wheels").glob("opencc_python_reimplemented-*.whl")
    with ZipFile(wheel) as archive:
        archive.extractall(deps)
    sys.path[:0] = [str(plugin), str(deps)]
    importlib.import_module("mmd_tools").register()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    result = bpy.ops.mmd_tools.import_model(filepath=str(source), scale=1.0,
                                           types={"MESH", "ARMATURE", "MORPHS"}, rename_bones=False)
    if result != {"FINISHED"}:
        raise RuntimeError(f"MMD Tools could not import {source.name}")
    # The source's stock toon lookup is not included; the game uses new physically lit materials.
    for image in list(bpy.data.images):
        if image.source == "FILE" and not image.has_data and not Path(bpy.path.abspath(image.filepath)).is_file():
            bpy.data.images.remove(image)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(out))


if __name__ == "__main__":
    main()
