// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
global using System;
using System.Runtime.InteropServices;
using Meltype.Libraries.CodeText;

namespace Meltype.Config;

// Compile the upstream classifier without the settings loader or its storage dependencies.
internal sealed class Settings
{
    public bool CodeCommentSlash => true;
    public bool CodeCommentBlock => true;
    public bool CodeCommentHtml => true;
    public bool CodeCommentHash => true;
    public bool CodeCommentDash => true;
    public bool CodeCommentRem => true;

    [UnmanagedCallersOnly(EntryPoint = "offline_terminal_prose")]
    public static int TerminalProse(IntPtr input)
    {
        try
        {
            var line = Marshal.PtrToStringUTF8(input)!;
            return CodeText.Classify(line, new Settings(), terminal: true) == LineKind.Code ? 0 : 1;
        }
        catch { return 0; }
    }
}
