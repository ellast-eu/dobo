import importlib, sys, addon_utils, bpy
def boot():
    addon_utils.enable("bl_ext.user_default.mpfb", default_set=True, persistent=True)
def mod(path, key):
    for amod in list(sys.modules):
        if amod.endswith(path):
            return getattr(importlib.import_module(amod), key)
    raise ValueError(path)
