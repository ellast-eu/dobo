"""Installe MPFB 2 comme extension de Blender (module Python bpy).

Usage : python3 setup_ext.py CHEMIN/mpfb2/src/mpfb
  (dépôt https://github.com/makehumancommunity/mpfb2 ; les paquets de
  ressources CC0 — system assets, skins01, hair01, eyebrows01, eyelashes01 —
  se décompressent ensuite dans le dossier data de l'extension).
"""
import sys, os, shutil
import bpy

src = sys.argv[1] if len(sys.argv) > 1 else "mpfb2/src/mpfb"
d = bpy.utils.user_resource('EXTENSIONS', path="user_default", create=True)
dst = os.path.join(d, "mpfb")
if not os.path.exists(dst):
    shutil.copytree(src, dst)
print("EXT", d)
