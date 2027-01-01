using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using Meltype.Engine.Conversion;

internal sealed class UserProperNouns : IUserWords
{
    private readonly HashSet<string> words;

    private UserProperNouns(HashSet<string> words) => this.words = words;

    internal static UserProperNouns Load(string path)
    {
        var words = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        try
        {
            foreach (var line in File.ReadAllLines(path, new UTF8Encoding(false, true)))
            {
                var word = line.Trim();
                if (word.Length is > 0 and <= 40 && word.All(char.IsAsciiLetter)) words.Add(word);
            }
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or DecoderFallbackException)
        {
            words.Clear();
        }
        return new UserProperNouns(words);
    }

    internal bool HasPrefix(string prefix) => words.Any(word => word.StartsWith(prefix, StringComparison.OrdinalIgnoreCase));
    public bool IsRegistered(ReadOnlySpan<char> letters) => words.GetAlternateLookup<ReadOnlySpan<char>>().Contains(letters);
    public IEnumerable<ExtraWord> ExtraWords(string reading) => [];
    public bool IsUnwanted(ReadOnlySpan<char> reading, string surface) => false;
    public int MaxExtraReadingLength => 0;
}
