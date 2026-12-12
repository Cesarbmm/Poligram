using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Text;
using System.Text.RegularExpressions;

// Supabase CLI publishes bare host ports. Docker Desktop can ignore the
// network's default binding address, so make it explicit on these invocations.
public static class DockerLoopback {
    public static int Main(string[] args) {
        string executable = Environment.GetEnvironmentVariable("POLIGRAM_REAL_DOCKER");
        if (String.IsNullOrEmpty(executable)) {
            Console.Error.WriteLine("POLIGRAM_REAL_DOCKER is missing.");
            return 1;
        }

        bool createsContainer = Array.IndexOf(args, "create") >= 0 || Array.IndexOf(args, "run") >= 0;
        if (createsContainer) {
            for (int i = 0; i < args.Length; i++) {
                if (args[i] == "-p" || args[i] == "--publish") {
                    if (i + 1 < args.Length) args[i + 1] = ToLoopback(args[i + 1]);
                } else if (args[i].StartsWith("--publish=")) {
                    args[i] = "--publish=" + ToLoopback(args[i].Substring("--publish=".Length));
                }
            }
        }

        var quoted = new List<string>();
        foreach (string arg in args) quoted.Add(Quote(arg));
        using (var process = Process.Start(new ProcessStartInfo(executable, String.Join(" ", quoted)) {
            UseShellExecute = false,
        })) {
            process.WaitForExit();
            return process.ExitCode;
        }
    }

    private static string ToLoopback(string value) {
        if (value.StartsWith("127.0.0.1:")) return value;
        if (!Regex.IsMatch(value, @"^[0-9]+:[0-9]+(/[a-z]+)?$"))
            throw new ArgumentException("Unsupported local Docker port binding.");
        return "127.0.0.1:" + value;
    }

    private static string Quote(string arg) {
        var result = new StringBuilder("\"");
        int slashes = 0;
        foreach (char character in arg) {
            if (character == '\\') {
                slashes++;
                continue;
            }
            if (character == '"') result.Append('\\', slashes + 1);
            result.Append('\\', slashes);
            slashes = 0;
            result.Append(character);
        }
        result.Append('\\', slashes * 2).Append('"');
        return result.ToString();
    }
}
