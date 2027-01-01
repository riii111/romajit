// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Meltype Contributors
// Modified 2027-01-01 by Romajit contributors
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Runtime.InteropServices;
using System.Text;
using Meltype.Engine.Conversion;
using Meltype.Engine.Detection;
using Meltype.Engine.Lexicon;
using Meltype.Engine.Romaji;
using Meltype.Engine.Text;

internal record EditUnit(int Length, string Text);
internal record EditTail(string Prefix, bool Japanese, List<EditUnit> Units);

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase)]
[JsonSerializable(typeof(EditTail))]
[JsonSerializable(typeof(List<string[]>))]
internal partial class CandidateJson : JsonSerializerContext { }

internal static class Engine
{
    private static Func<LanguageDetector>? create;
    private static LanguageLexicon lexicon = null!;
    private static KanaKanjiConverter converter = null!;
    private static UserProperNouns userWords = null!;

    private static IReadOnlyList<KeyWord> ReadWords(LanguageDetector detector, string raw, out string readingRaw)
    {
        readingRaw = raw;
        var original = detector.ReadWords(raw).Words;
        if (!raw.Contains("rebyuu", StringComparison.Ordinal)) return original;

        var alternate = raw.Replace("rebyuu", "rebyu-", StringComparison.Ordinal);
        var words = detector.ReadWords(alternate).Words;
        var accepted = new StringBuilder(raw);
        for (int at = raw.IndexOf("rebyuu", StringComparison.Ordinal); at >= 0; at = raw.IndexOf("rebyuu", at + 6, StringComparison.Ordinal))
        {
            // Preserve registered English words even when their spelling contains the alias.
            if (original.Any(w => w.Kind == SpanKind.English && w.Start <= at && w.End >= at + 6 &&
                (userWords.IsRegistered(raw.AsSpan(w.Start, w.End - w.Start)) ||
                 lexicon.IsOwn(raw.AsSpan(w.Start, w.End - w.Start).ToString().ToLowerInvariant())))) continue;
            if (words.Any(w => w.Start == at && w.End == at + 6 && w.Kind == SpanKind.Japanese && w.Surface == "レビュー"))
                accepted[at + 5] = '-';
        }
        readingRaw = accepted.ToString();
        return readingRaw == raw ? original : readingRaw == alternate ? words : detector.ReadWords(readingRaw).Words;
    }

    [UnmanagedCallersOnly(EntryPoint = "offline_open")]
    public static int Open(IntPtr path, IntPtr userPath)
    {
        try
        {
            var root = Marshal.PtrToStringUTF8(path)!;
            var dictionary = SystemDictionary.Load(Path.Combine(root, "meltype.dic"));
            var romaji = new RomajiConverter(RomajiTable.CreateStandard());
            lexicon = LanguageLexicon.Load(dictionary, romaji, root);
            converter = new KanaKanjiConverter(dictionary);
            userWords = UserProperNouns.Load(Marshal.PtrToStringUTF8(userPath)!);
            // LanguageDetector caches the previous input. Never share it across calls.
            create = () => new LanguageDetector(lexicon, romaji, converter, userWords);
            return 1;
        }
        catch { return 0; }
    }

    [UnmanagedCallersOnly(EntryPoint = "offline_read")]
    public static IntPtr Read(IntPtr input)
    {
        try
        {
            var raw = Marshal.PtrToStringUTF8(input)!;
            var output = new StringBuilder();
            int offset = 0;
            var detector = create!();
            foreach (var w in ReadWords(detector, raw, out _))
            {
                if (w.Start != offset || w.End <= offset) return IntPtr.Zero;
                output.Append(w.Kind == SpanKind.Japanese && w.Surface.Length > 0 ? w.Surface : raw[w.Start..w.End]);
                offset = w.End;
            }
            return offset == raw.Length ? Marshal.StringToCoTaskMemUTF8(output.ToString()) : IntPtr.Zero;
        }
        catch { return IntPtr.Zero; }
    }

    private static bool CouldBeEnglish(string raw)
    {
        if (lexicon.IsOwn(raw) || userWords.HasPrefix(raw)) return true;
        var listed = lexicon.Listed;
        var range = listed.All;
        for (int i = 0; i < raw.Length; i++)
        {
            range = listed.GoingOnWith(range, i, raw[i]);
            if (range.First >= range.End) return false;
            // A complete English stem can continue into a compound such as garage + band.
            if (i >= 3 && listed.Length(range.First) == i + 1 && lexicon.IsEnglish(raw.AsSpan(0, i + 1))) return true;
        }
        return true;
    }

    [UnmanagedCallersOnly(EntryPoint = "offline_preview")]
    public static IntPtr Preview(IntPtr input)
    {
        try
        {
            var raw = Marshal.PtrToStringUTF8(input)!;
            if (raw.Length < 5 || raw.Any(c => c is < 'a' or > 'z') || CouldBeEnglish(raw)) return IntPtr.Zero;
            var detector = create!();
            var reading = detector.Romaji.Convert(raw);
            var units = reading.Units;
            if (units.Count == 0 || units.Any(u => !u.IsKana)) return IntPtr.Zero;

            // Bound reclassification to the last three units, enough for にゅ・う・りょ before 入力.
            for (int i = units.Count; i >= Math.Max(1, units.Count - 3); i--)
            {
                int split = i == units.Count ? raw.Length - reading.Pending.Length : units[i].RawStart;
                if (split == raw.Length) continue;
                if (split < 4) break;
                var words = detector.ReadWords(raw[..split]).Words;
                if (!words.Any() || words.Any(w => w.Kind != SpanKind.Japanese || w.Surface.Length == 0)) continue;
                var tail = string.Concat(units.Skip(i).Select(u => u.Text));
                return Marshal.StringToCoTaskMemUTF8(string.Concat(words.Select(w => w.Surface)) + tail + reading.Pending);
            }
            return IntPtr.Zero;
        }
        catch { return IntPtr.Zero; }
    }

    [UnmanagedCallersOnly(EntryPoint = "offline_candidates")]
    public static IntPtr Candidates(IntPtr input)
    {
        try
        {
            var raw = Marshal.PtrToStringUTF8(input)!;
            var detector = create!();
            var clauses = new List<string[]>();
            var run = new List<KeyWord>();
            var words = ReadWords(detector, raw, out var readingRaw);
            foreach (var w in words)
            {
                if (w.Kind == SpanKind.Japanese) run.Add(w);
                else
                {
                    AddJapanese(clauses, detector.Romaji, readingRaw, run);
                    run.Clear();
                    clauses.Add([raw[w.Start..w.End]]);
                }
            }
            AddJapanese(clauses, detector.Romaji, readingRaw, run);
            var json = JsonSerializer.Serialize(clauses, CandidateJson.Default.ListStringArray);
            return Marshal.StringToCoTaskMemUTF8(json);
        }
        catch { return IntPtr.Zero; }
    }

    // Adapted from LanguageSegments.Of: a consonant in the next word can complete っ.
    private static IEnumerable<RomajiUnit> ReadRun(RomajiConverter romaji, string raw, List<KeyWord> run)
    {
        for (int i = 0; i < run.Count;)
        {
            int start = run[i].Start;
            if (run[i].Reading is { } explicitReading)
            {
                yield return new RomajiUnit(start, run[i++].End, explicitReading, true);
                continue;
            }
            var loneNs = new List<int>();
            do
            {
                foreach (int n in run[i].LoneNs) loneNs.Add(n - start);
                i++;
            } while (i < run.Count && run[i].Reading is null);
            var result = romaji.Convert(raw.AsSpan(start, run[i - 1].End - start), true, loneNs.ToArray());
            foreach (var unit in result.Units)
                yield return unit with { RawStart = start + unit.RawStart, RawEnd = start + unit.RawEnd };
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "offline_form")]
    public static IntPtr Form(IntPtr input, int form, int isReading)
    {
        try
        {
            var raw = Marshal.PtrToStringUTF8(input)!;
            string value;
            if (form == 9) value = Kana.ToFullWidth(raw);
            else
            {
                var reading = isReading != 0 ? raw : KanaReading(raw);
                value = form switch
                {
                    6 => Kana.ToHiragana(reading),
                    7 => Kana.ToKatakana(reading),
                    8 => Kana.ToHalfWidthKatakana(reading),
                    _ => raw
                };
            }
            return Marshal.StringToCoTaskMemUTF8(value);
        }
        catch { return IntPtr.Zero; }
    }

    private static string KanaReading(string raw)
    {
        var detector = create!();
        var words = ReadWords(detector, raw, out var readingRaw);
        if (words.All(w => w.Kind != SpanKind.Japanese)) return detector.Romaji.ToKana(raw);
        var reading = new StringBuilder();
        for (int i = 0; i < words.Count;)
        {
            int start = i;
            if (words[i].Kind != SpanKind.Japanese)
            {
                reading.Append(raw[words[i].Start..words[i].End]);
                i++;
                continue;
            }
            while (i < words.Count && words[i].Kind == SpanKind.Japanese) i++;
            var run = words.Skip(start).Take(i - start).ToList();
            foreach (var unit in ReadRun(detector.Romaji, readingRaw, run)) reading.Append(unit.Text);
        }
        return reading.ToString();
    }

    [UnmanagedCallersOnly(EntryPoint = "offline_edit_tail")]
    public static IntPtr Edit(IntPtr input, int adjusted)
    {
        try
        {
            var raw = Marshal.PtrToStringUTF8(input)!;
            var detector = create!();
            var words = ReadWords(detector, raw, out var readingRaw);
            int first = words.Count - 1;
            if (first < 0) return IntPtr.Zero;
            bool japanese = words[first].Kind == SpanKind.Japanese;
            while (first > 0 && (words[first - 1].Kind == SpanKind.Japanese) == japanese) first--;
            var prefix = string.Concat(words.Take(first).Select(w =>
                w.Kind == SpanKind.Japanese && w.Surface.Length > 0 ? w.Surface : raw[w.Start..w.End]));
            var run = words.Skip(first).ToList();
            // Unknown Latin words can be classified as Japanese with an empty surface.
            japanese = japanese && (adjusted != 0 || run.Any(w => w.Surface.Length > 0 && w.Surface.Any(c => c > 127)));
            var units = japanese
                ? ReadRun(detector.Romaji, readingRaw, run).Select(u => new EditUnit(u.RawEnd - u.RawStart, u.Text)).ToList()
                : raw[run[0].Start..].Select(c => new EditUnit(1, c.ToString())).ToList();
            var tail = new EditTail(prefix, japanese, units);
            return Marshal.StringToCoTaskMemUTF8(JsonSerializer.Serialize(tail, CandidateJson.Default.EditTail));
        }
        catch { return IntPtr.Zero; }
    }

    [UnmanagedCallersOnly(EntryPoint = "offline_kana_candidates")]
    public static IntPtr KanaCandidates(IntPtr input)
    {
        try
        {
            var kana = Marshal.PtrToStringUTF8(input)!;
            var clauses = converter.Convert(kana, null, 32, TextBefore.Nothing)
                .Select(segment => Choices(segment.Reading, segment)).ToList();
            return Marshal.StringToCoTaskMemUTF8(JsonSerializer.Serialize(clauses, CandidateJson.Default.ListStringArray));
        }
        catch { return IntPtr.Zero; }
    }

    private static void AddJapanese(List<string[]> clauses, RomajiConverter romaji, string raw, List<KeyWord> run)
    {
        if (run.Count == 0) return;
        var readings = new string[run.Count];
        int index = 0;
        foreach (var unit in ReadRun(romaji, raw, run))
        {
            while (unit.RawStart >= run[index].End) index++;
            readings[index] += unit.Text;
        }
        for (int i = 0; i < readings.Length; i++) readings[i] ??= "";
        var segments = converter.Convert(string.Concat(readings), null, 32, TextBefore.Nothing);
        int start = clauses.Count;
        int word = 0;
        var preview = new StringBuilder();
        foreach (var segment in segments)
        {
            int covered = 0;
            while (covered < segment.Reading.Length && word < run.Count)
            {
                var w = run[word];
                preview.Append(w.Surface.Length == 0 ? raw[w.Start..w.End] : w.Surface);
                covered += readings[word++].Length;
            }
            if (covered != segment.Reading.Length)
            {
                // The kana lattice can split a detected word. Preserve that word as one selection.
                clauses.RemoveRange(start, clauses.Count - start);
                for (int i = 0; i < run.Count; i++)
                {
                    var w = run[i];
                    var options = converter.Convert(readings[i], null, 32, TextBefore.Nothing);
                    string first = w.Surface.Length == 0 ? raw[w.Start..w.End] : w.Surface;
                    clauses.Add(options.Count == 1 ? Choices(first, options[0])
                        : first == readings[i] || readings[i].Length == 0 ? [first] : [first, readings[i]]);
                }
                return;
            }
            clauses.Add(Choices(preview.ToString(), segment));
            preview.Clear();
        }
    }

    private static string[] Choices(string preview, Segment segment) =>
        segment.Candidates.Select(c => c.Surface).Prepend(preview).Append(segment.Reading)
            .Where(s => s.Length > 0).Distinct().ToArray();

    [UnmanagedCallersOnly(EntryPoint = "offline_free")]
    public static void Free(IntPtr output) => Marshal.ZeroFreeCoTaskMemUTF8(output);
}
