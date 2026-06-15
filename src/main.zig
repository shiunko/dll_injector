const std = @import("std");
const windows = std.os.windows;
const hello = @import("hello.zig");

// DLL 通知常量 (Windows SDK 定义)
const DLL_PROCESS_ATTACH: windows.DWORD = 1;
const DLL_PROCESS_DETACH: windows.DWORD = 0;
const DLL_THREAD_ATTACH: windows.DWORD = 2;
const DLL_THREAD_DETACH: windows.DWORD = 3;

// 外部 Windows API 函数
extern "kernel32" fn OutputDebugStringW(lpOutputString: windows.LPCWSTR) callconv(.winapi) void;
extern "kernel32" fn LoadLibraryW(lpLibFileName: windows.LPCWSTR) callconv(.winapi) ?windows.HMODULE;
extern "kernel32" fn FreeLibrary(hLibModule: windows.HMODULE) callconv(.winapi) windows.BOOL;

// 全局变量保存原始 DLL 句柄
// 修复：使用 HMODULE 而非 HANDLE。
// 在 Zig 0.16 中两者是不同类型：HANDLE = *anyopaque，HMODULE = *opaque {}
var real_dll: ?windows.HMODULE = null;

// 线程入口函数，在新线程中执行消息框
fn messageThread() void {
    hello.showMessage();
}

// DLL 入口
// 修复：reserved 参数使用 ?*anyopaque（可为 null），符合 Windows 实际行为
export fn DllMain(hinst: windows.HINSTANCE, reason: windows.DWORD, reserved: ?*anyopaque) callconv(.winapi) windows.BOOL {
    _ = hinst;

    if (reason == DLL_PROCESS_ATTACH) {
        // 1. 加载改名后的原 DLL
        real_dll = LoadLibraryW(std.unicode.utf8ToUtf16LeStringLiteral("D3DX9_43_original.dll"));
        if (real_dll == null) return .FALSE;

        // 2. 调试输出
        OutputDebugStringW(std.unicode.utf8ToUtf16LeStringLiteral("Zig Hijack Loaded Success!\n"));

        // 3. 在新线程中非阻塞弹出消息框
        const thread = std.Thread.spawn(.{}, messageThread, .{}) catch {
            OutputDebugStringW(std.unicode.utf8ToUtf16LeStringLiteral("Failed to create thread!\n"));
            return .TRUE;
        };
        thread.detach();
    } else if (reason == DLL_PROCESS_DETACH) {
        // reserved 为 null 说明是显式 FreeLibrary 调用，需要释放原 DLL
        // reserved 非 null 说明进程正在终止，OS 会自动清理，不应在此时调用 FreeLibrary
        if (reserved == null) {
            if (real_dll) |dll| {
                _ = FreeLibrary(dll);
                real_dll = null;
            }
        }
    }

    // 修复：使用枚举字面量 .TRUE 替代不存在的 windows.TRUE
    // Zig 0.16 将 BOOL 重构为枚举类型，windows.TRUE/FALSE 顶级常量已删除
    return .TRUE;
}
