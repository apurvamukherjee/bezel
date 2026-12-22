"""Intel Open Image Denoise through ctypes, from the copy that ships inside the bpy wheel."""
import ctypes as C
import glob
import os
import sysconfig

import numpy as np


class Denoiser:
    HIGH, BALANCED, FAST = 6, 5, 4

    def __init__(self, quality=BALANCED):
        self.quality, self.kept = quality, {}
        lib = os.path.join(sysconfig.get_paths()["platlib"], "bpy", "lib")
        self.o = o = C.CDLL(glob.glob(lib + "/libOpenImageDenoise.so*")[0])
        o.oidnNewDevice.restype = o.oidnNewFilter.restype = C.c_void_p
        o.oidnNewDevice.argtypes = [C.c_int]
        o.oidnCommitDevice.argtypes = [C.c_void_p]
        o.oidnNewFilter.argtypes = [C.c_void_p, C.c_char_p]
        o.oidnSetSharedFilterImage.argtypes = [C.c_void_p, C.c_char_p, C.c_void_p, C.c_int] + [C.c_size_t] * 5
        o.oidnSetFilterBool.argtypes = [C.c_void_p, C.c_char_p, C.c_bool]
        o.oidnSetFilterInt.argtypes = [C.c_void_p, C.c_char_p, C.c_int]
        for f in ("oidnCommitFilter", "oidnExecuteFilter", "oidnReleaseFilter"):
            getattr(o, f).argtypes = [C.c_void_p]
        o.oidnGetDeviceError.argtypes = [C.c_void_p, C.POINTER(C.c_char_p)]
        self.dev = o.oidnNewDevice(1)
        o.oidnCommitDevice(self.dev)

    def _filter(self, name, shape, guides, hdr):
        """A filter with its own buffers, built once: committing one is the slow part."""
        key = (name, shape)
        if key not in self.kept:
            o, f = self.o, self.o.oidnNewFilter(self.dev, b"RT")
            names = [name, *guides, "output"]
            buf = {k: np.zeros(shape, np.float32) for k in names}
            for k, a in buf.items():
                o.oidnSetSharedFilterImage(f, k.encode(), a.ctypes.data, 3, shape[1], shape[0], 0, 0, 0)
            if hdr:
                o.oidnSetFilterBool(f, b"hdr", True)
                o.oidnSetFilterBool(f, b"cleanAux", True)
            o.oidnSetFilterInt(f, b"quality", self.quality)
            o.oidnCommitFilter(f)
            self.kept[key] = f, buf
        return self.kept[key]

    def _run(self, name, guides, hdr, **images):
        f, buf = self._filter(name, images[name].shape, guides, hdr)
        for k, a in images.items():
            np.copyto(buf[k], a)
        self.o.oidnExecuteFilter(f)
        msg = C.c_char_p()
        if self.o.oidnGetDeviceError(self.dev, C.byref(msg)):
            raise RuntimeError(msg.value.decode())
        return buf["output"].copy()

    def __call__(self, colours, albedo, normal):
        """Cleans the guides once, then every picture with them."""
        a = self._run("albedo", (), False, albedo=albedo)
        n = self._run("normal", (), False, normal=normal)
        return {k: self._run("color", ("albedo", "normal"), True, color=c, albedo=a, normal=n) for k, c in colours.items()}
