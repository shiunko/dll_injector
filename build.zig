const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{
        .default_target = .{
            .cpu_arch = .x86_64,
            .os_tag = .windows,
        },
    });

    const optimize = b.standardOptimizeOption(.{});

    // 获取 DLL 名称（可通过 -Ddll=name 指定）
    const dll_name = b.option([]const u8, "dll", "Target DLL name") orelse "D3DX9_43";

    // 创建模块
    const lib_mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    // Zig 0.16: linkSystemLibrary 已迁移到 Module，不再是 Compile 的方法
    lib_mod.linkSystemLibrary("kernel32", .{});
    lib_mod.linkSystemLibrary("user32", .{});

    // 创建动态库
    // 关键修复：通过 win32_module_definition 将 exports.def 传给链接器
    // 没有此选项，DLL 不会导出任何 D3DX9 函数，应用程序加载时立即崩溃
    const lib = b.addLibrary(.{
        .name = dll_name,
        .root_module = lib_mod,
        .linkage = .dynamic,
        .win32_module_definition = b.path("src/exports.def"),
    });

    // 安装产物到 zig-out/bin/
    b.installArtifact(lib);

    // 创建 bin 目录
    const mkdir_step = b.addSystemCommand(&.{ "mkdir", "-p" });
    mkdir_step.addArg("bin");

    // 复制 DLL 到项目根目录的 bin/ 目录
    const copy_step = b.addSystemCommand(&.{ "cp", "-f" });
    const dll_path = b.fmt("zig-out/bin/{s}.dll", .{dll_name});
    const dest_path = b.fmt("bin/{s}.dll", .{dll_name});
    copy_step.addArg(dll_path);
    copy_step.addArg(dest_path);
    copy_step.step.dependOn(&mkdir_step.step);
    copy_step.step.dependOn(&lib.step);

    // 确保在安装时执行复制
    b.getInstallStep().dependOn(&copy_step.step);
}
