"""Windows client capture and physical keys for a single launched game."""

import ctypes as C
from ctypes import wintypes as W
import io
import os
import time


KEYS = {
    **{ch: ord(ch.upper()) for ch in "wasdejfqrt"},
    "up": 0x26, "down": 0x28, "left": 0x25, "right": 0x27,
    "space": 0x20, "shift": 0xA0, "enter": 0x0D, "escape": 0x1B, "f5": 0x74,
}
EXTENDED = {"up", "down", "left", "right"}


class FocusLost(RuntimeError):
    pass


class MouseInput(C.Structure):
    _fields_ = [("dx", W.LONG), ("dy", W.LONG), ("data", W.DWORD),
                ("flags", W.DWORD), ("time", W.DWORD), ("extra", C.c_size_t)]


class KeyInput(C.Structure):
    _fields_ = [("vk", W.WORD), ("scan", W.WORD), ("flags", W.DWORD),
                ("time", W.DWORD), ("extra", C.c_size_t)]


class Payload(C.Union):
    _fields_ = [("mouse", MouseInput), ("key", KeyInput)]


class Input(C.Structure):
    _fields_ = [("kind", W.DWORD), ("value", Payload)]


class GameWindow:
    def __init__(self, pid):
        if os.name != "nt":
            raise RuntimeError("This input adapter requires a Windows desktop")
        self.pid = pid
        self.user = C.WinDLL("user32", use_last_error=True)
        self.user.SetProcessDPIAware()
        self.user.GetForegroundWindow.restype = W.HWND
        self.user.GetWindowThreadProcessId.argtypes = [W.HWND, C.POINTER(W.DWORD)]
        self.user.SetForegroundWindow.argtypes = [W.HWND]
        self.user.GetClientRect.argtypes = [W.HWND, C.POINTER(W.RECT)]
        self.user.ClientToScreen.argtypes = [W.HWND, C.POINTER(W.POINT)]
        self.user.IsWindowVisible.argtypes = [W.HWND]
        self.user.SendInput.argtypes = [W.UINT, C.POINTER(Input), C.c_int]
        self.user.PostMessageW.argtypes = [W.HWND, W.UINT, W.WPARAM, W.LPARAM]
        self.held = set()
        self.hwnd = None

    def find(self):
        windows = []
        callback_type = C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)

        @callback_type
        def on_window(hwnd, _):
            pid = W.DWORD()
            self.user.GetWindowThreadProcessId(hwnd, C.byref(pid))
            if pid.value == self.pid and self.user.IsWindowVisible(hwnd):
                rect = W.RECT()
                self.user.GetClientRect(hwnd, C.byref(rect))
                if rect.right >= 640 and rect.bottom >= 360:
                    windows.append((rect.right * rect.bottom, hwnd))
            return True

        self.user.EnumWindows(on_window, 0)
        self.hwnd = max(windows, default=(0, None))[1]
        return self.hwnd

    def activate(self):
        if self.find():
            self.user.SetForegroundWindow(self.hwnd)
            return self.user.GetForegroundWindow() == self.hwnd
        return False

    def require_focus(self):
        if not self.hwnd or self.user.GetForegroundWindow() != self.hwnd:
            raise FocusLost("The exact game window lost foreground focus")

    def viewport(self):
        rect = W.RECT()
        origin = W.POINT()
        if not self.user.GetClientRect(self.hwnd, C.byref(rect)) or not self.user.ClientToScreen(self.hwnd, C.byref(origin)):
            raise FocusLost("The game client is unavailable")
        return origin.x, origin.y, origin.x + rect.right, origin.y + rect.bottom

    def frame(self, width=960):
        from PIL import ImageGrab

        self.require_focus()
        image = ImageGrab.grab(bbox=self.viewport(), all_screens=True).convert("RGB")
        self.require_focus()
        image.thumbnail((width, round(width * 9 / 16)))
        data = io.BytesIO()
        image.save(data, format="JPEG", quality=76)
        return data.getvalue()

    def request_close(self):
        pid = W.DWORD()
        if self.hwnd and self.user.GetWindowThreadProcessId(self.hwnd, C.byref(pid)) and pid.value == self.pid:
            return bool(self.user.PostMessageW(self.hwnd, 0x0010, 0, 0))
        return False

    def send(self, event):
        if self.user.SendInput(1, C.byref(event), C.sizeof(Input)) != 1:
            raise FocusLost(f"Windows rejected game input ({C.get_last_error()})")

    def key_event(self, key, up=False):
        flags = 0x0008 | (0x0002 if up else 0) | (0x0001 if key in EXTENDED else 0)
        scan_code = self.user.MapVirtualKeyW(KEYS[key], 0)
        self.send(Input(1, Payload(key=KeyInput(0, scan_code, flags, 0, 0))))

    def set_keys(self, keys):
        self.require_focus()
        desired = set(keys)
        for key in sorted(self.held - desired):
            self.key_event(key, True)
            self.held.remove(key)
        for key in sorted(desired - self.held):
            self.key_event(key)
            self.held.add(key)

    def release(self):
        # Release only the keys this driver actually pressed, even after loss of focus.
        for key in sorted(self.held):
            self.key_event(key, True)
            self.held.remove(key)

    def tap(self, key):
        self.require_focus()
        if key in self.held:
            return
        self.key_event(key)
        try:
            time.sleep(0.045)
        finally:
            self.key_event(key, True)

    def click(self, x, y):
        self.require_focus()
        left, top, right, bottom = self.viewport()
        self.user.SetCursorPos(left + int(x * (right - left - 1)), top + int(y * (bottom - top - 1)))
        self.require_focus()
        self.send(Input(0, Payload(mouse=MouseInput(0, 0, 0, 0x0002, 0, 0))))
        try:
            time.sleep(0.045)
        finally:
            self.send(Input(0, Payload(mouse=MouseInput(0, 0, 0, 0x0004, 0, 0))))
